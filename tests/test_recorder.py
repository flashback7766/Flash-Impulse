"""Run the real recorder controller without opening a screen or an audio source."""
import importlib.util
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import time
import unittest
from unittest.mock import Mock, patch

SCRIPTS = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/videos"
spec = importlib.util.spec_from_file_location("recorder", SCRIPTS / "record.py")
recorder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(recorder)
SCREENS = [
    dict(name="eDP-1", x=0, y=0, width=1920, height=1200, scale=1, focused=True),
    dict(name="HDMI-A-1", x=-1280, y=-100, width=1920, height=1080, scale=1.5),
]


class Geometry(unittest.TestCase):
    def test_global_logical_region(self):
        self.assertEqual(recorder.find_output(SCREENS, None), "eDP-1")
        self.assertEqual(recorder.find_output(SCREENS, "-1280,-100 1280x720"), "HDMI-A-1")
        rotated = dict(SCREENS[1], transform=1)
        self.assertEqual(recorder.find_output([rotated], "-1280,-100 720x1280"), "HDMI-A-1")
        for bad in ("-20,0 30x30", "1,2 0x1", "0,0 1x1", "bad", "", "9999,9999 20x20"):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                recorder.find_output(SCREENS, bad)


class Finalization(unittest.TestCase):
    @patch.object(recorder, "finalized", return_value=True)
    @patch.object(recorder, "still_writing", return_value=False)
    def test_closed_file_and_stuck_wayland_callback(self, writing, valid):
        child = Mock(returncode=-9)
        child.poll.side_effect = [None, -9]
        child.wait.side_effect = [subprocess.TimeoutExpired("wf-recorder", 3), -9]
        self.assertTrue(recorder.finish(child, "movie.mp4"))
        writing.assert_called_once_with(child, "movie.mp4")
        child.kill.assert_called_once()
        valid.assert_called_once_with("movie.mp4")

    @patch.object(recorder, "still_writing", return_value=True)
    def test_active_muxer_is_not_killed(self, writing):
        child = Mock(returncode=0)
        child.poll.side_effect = [None, None, 0]
        child.wait.side_effect = [subprocess.TimeoutExpired("wf-recorder", 3), 0]
        self.assertTrue(recorder.finish(child, "movie.mp4"))
        writing.assert_called_once()
        child.kill.assert_not_called()


class Recording(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        instance = self.root / "hypr" / "test"
        instance.mkdir(parents=True)
        self.events = socket.socket(socket.AF_UNIX)
        self.addCleanup(self.events.close)
        self.events.bind(str(instance / ".socket2.sock"))
        self.events.listen()
        self.events.settimeout(4)
        self.env = dict(os.environ, HOME=str(self.root), XDG_RUNTIME_DIR=str(self.root),
                        XDG_CONFIG_HOME=str(self.root), HYPRLAND_INSTANCE_SIGNATURE="test",
                        PATH=f"{self.root}:{os.environ['PATH']}")
        self.script("hyprctl", f"print({json.dumps(SCREENS)!r})")
        self.script("notify-send", "pass")
        self.script("qs", "import sys, pathlib; pathlib.Path('ipc').write_text(sys.argv[-1])")
        self.script("pactl", "import sys; assert sys.argv[1:] == ['get-default-sink']; print('test-sink')")
        self.script("wf-recorder", """
import json, pathlib, signal, sys
video = pathlib.Path(sys.argv[sys.argv.index("-f") + 1])
with video.open("xb") as f:
    def finish(sig, frame):
        f.write(b"finalized")
        sys.exit(0)
    signal.signal(signal.SIGINT, finish)
    pathlib.Path("args").write_text(json.dumps(sys.argv))
    signal.pause()
""")

    def script(self, name, body):
        path = self.root / name
        path.write_text("#!/usr/bin/env python3\n" + body + "\n")
        path.chmod(0o755)

    def command(self, *args):
        return [str(SCRIPTS / "record.sh"), *args]

    def launch(self, *args):
        proc = subprocess.Popen(self.command(*args), cwd=self.root, env=self.env)
        def cleanup():
            if proc.poll() is None:
                proc.terminate()
                proc.wait(6)
        self.addCleanup(cleanup)
        channel, _ = self.events.accept()
        self.addCleanup(channel.close)
        for _ in range(200):
            if (self.root / "args").exists() and (self.root / "args").stat().st_size:
                break
            time.sleep(.01)
        argv = json.loads((self.root / "args").read_text())
        return proc, channel, argv, Path(argv[argv.index("-f") + 1])

    def test_disconnect_only_recorded_screen(self):
        proc, channel, argv, video = self.launch("--region=-1200,-70 280x160", "--sound")
        self.assertEqual(argv[argv.index("-o") + 1], "HDMI-A-1")
        self.assertIn("--audio=test-sink.monitor", argv)
        self.assertEqual(video.parent, self.root / "Videos")
        channel.sendall(b"monitorremoved>>eDP-1\nmonitorremoved>>HDMI-A-10\nmonitorrem")
        with self.assertRaises(subprocess.TimeoutExpired):
            proc.wait(.15)
        channel.sendall(b"oved>>HDMI-A-1\n")
        self.assertEqual(proc.wait(5), 0)
        self.assertEqual(video.read_bytes(), b"finalized")
        self.assertEqual((self.root / "ipc").read_text(), "recordingFinished")

    def test_stop_before_selection_and_with_custom_folder(self):
        folder = self.root / "private recordings"
        config = self.root / "flash-impulse/config.json"
        config.parent.mkdir()
        config.write_text(json.dumps({"screenRecord": {"savePath": str(folder)}}))
        def stop():
            return subprocess.run(self.command("--stop"), cwd=self.root, env=self.env, timeout=3).returncode
        self.assertEqual(stop(), 1)
        proc, _, argv, video = self.launch("--fullscreen")
        self.assertEqual(argv[argv.index("-o") + 1], "eDP-1")
        self.assertFalse(any(arg.startswith("--audio") for arg in argv))
        self.assertEqual(video.parent, folder)
        self.assertEqual(stop(), 0)
        self.assertEqual(proc.wait(5), 0)
        self.assertEqual(video.read_bytes(), b"finalized")
        self.assertEqual(stop(), 1)

    def test_compositor_exit(self):
        proc, channel, _, video = self.launch("--fullscreen")
        channel.close()
        self.assertEqual(proc.wait(5), 0)
        self.assertEqual(video.read_bytes(), b"finalized")
