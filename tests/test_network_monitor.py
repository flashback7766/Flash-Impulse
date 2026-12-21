"""Use a private shell and a fake nmcli. Never touch the host's radio."""
import os
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path


SHELL = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse"
REQUIRED = ("qs", "setpriv")


@unittest.skipUnless(Path("/proc/self").exists() and all(shutil.which(c) for c in REQUIRED),
                     "needs Linux, Quickshell and util-linux")
class NetworkMonitorTests(unittest.TestCase):
    def test_burst_empty_scan_and_shell_exit(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "services").mkdir()
            shutil.copy(SHELL / "services/Network.qml", root / "services")
            shutil.copytree(SHELL / "services/network", root / "services/network")
            (root / "probe.qml").write_text(r'''
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        running: true
        repeat: true
        interval: 90
        property int step: 0
        onTriggered: {
            const net = Network
            if (step === 0 && net.wifi && net.wifiEnabled && net.ethernet
                    && net.wifiNetworks.length === 1 && net.active?.ssid === "Office:Wi\\Fi"
                    && net.networkStrength === 45
                    && net.active.bssid === "aa:bb:cc:dd:ee:ff" && net.networkName === "Office:Wi\\Fi") {
                console.log("NETWORK_INITIAL")
                step++
            } else if (step === 1 && !net.ethernet && net.networkName === "" && !net.active
                    && !net.wifi && net.wifiStatus === "disconnected") {
                step++
                net.rescanWifi()
                net.rescanWifi()
            } else if (step === 2 && net.wifiScanning) {
                step++
            } else if (step === 3 && !net.wifiScanning && !net.active && net.networkStrength === 0
                    && net.wifiNetworks.length === 1 && net.wifiNetworks[0].ssid === "Cafe") {
                step++
                console.log("NETWORK_DONE")
            }
        }
    }
}
''')
            nmcli = root / "nmcli"
            nmcli.write_text(r'''#!/bin/sh
case "$*" in
  "monitor")
      echo "$$" > "$HOME/listener"
      while [ ! -f "$HOME/start" ]; do sleep .03; done
      seq 24
      exec sleep 25 ;;
  "-t -f TYPE,STATE d status")
      echo status >> "$HOME/queries"
      if [ -f "$HOME/start" ]; then echo wifi:disconnected
      else printf 'wifi:connected\nethernet:connected\n'; fi ;;
  "-t -f CONNECTIVITY g") echo full ;;
  "-g NAME --escape no c show --active")
      if [ ! -f "$HOME/start" ]; then echo 'Office:Wi\Fi'; fi ;;
  "radio wifi") echo enabled ;;
  "dev wifi list --rescan yes")
      echo scan >> "$HOME/scans"
      sleep .45
      touch "$HOME/ready"
      exit 1 ;;
  "-g ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY d w list --rescan no")
      if [ ! -f "$HOME/start" ]; then
          printf '%s\n' 'no:90:2412 MHz:Office\:Wi\\Fi:aa\:bb\:cc\:dd\:ee\:01:WPA2'
          printf '%s\n' 'yes:45:2452 MHz:Office\:Wi\\Fi:aa\:bb\:cc\:dd\:ee\:ff:WPA2'
      elif [ -f "$HOME/ready" ]; then
          printf '%s\n' 'no:65:2412 MHz:Cafe:aa\:bb\:cc\:dd\:ee\:02:'
      fi ;;
  *) echo unexpected >> "$HOME/errors"; exit 1 ;;
esac
''')
            nmcli.chmod(0o700)
            env = dict(HOME=tmp, PATH=f"{tmp}:{os.environ['PATH']}", XDG_RUNTIME_DIR=tmp,
                       DBUS_SESSION_BUS_ADDRESS=f"unix:path={tmp}/no-bus",
                       QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                       QS_NO_RELOAD_POPUP="1", XDG_CONFIG_HOME=str(root / "config"))
            log = root / "probe.log"
            with log.open("w") as stream:
                proc = subprocess.Popen(["qs", "--no-color", "-p", "probe.qml"],
                                        cwd=tmp, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                        start_new_session=True)
                try:
                    for marker in ("NETWORK_INITIAL", "NETWORK_DONE"):
                        for _ in range(120):
                            if marker in log.read_text() or proc.poll() is not None:
                                break
                            time.sleep(.04)
                        self.assertIn(marker, log.read_text(), log.read_text()[-1200:])
                        if marker == "NETWORK_INITIAL":
                            (root / "start").touch()
                    self.assertFalse((root / "errors").exists())
                    self.assertEqual((root / "scans").read_text().splitlines(), ["scan"])
                    self.assertEqual((root / "queries").read_text().splitlines(), ["status", "status"])
                    # Stop only the isolated parent. Its listener should leave
                    # immediately, without waiting for another network event.
                    listener = Path("/proc") / (root / "listener").read_text().strip()
                    self.assertEqual(listener.joinpath("stat").read_text().split()[3], str(proc.pid))
                    proc.kill()
                    proc.wait(timeout=4)
                    for _ in range(50):
                        try:
                            if listener.joinpath("stat").read_text().split()[2] == "Z":
                                break
                        except FileNotFoundError:
                            break
                        time.sleep(.03)
                    else:
                        self.fail("network monitor survived its shell")
                finally:
                    try:
                        os.killpg(proc.pid, signal.SIGTERM)
                    except ProcessLookupError:
                        pass
                    proc.wait(timeout=4)
