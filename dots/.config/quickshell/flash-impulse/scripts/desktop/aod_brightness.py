"""Temporarily cap physical brightness while the shell holds the pipe open."""
import concurrent.futures
import time
import signal
import subprocess
import sys
import threading
from dataclasses import dataclass


def run(*args):
    try:
        return subprocess.check_output(args, text=True, timeout=2.5, stdin=subprocess.DEVNULL,
                                       stderr=subprocess.DEVNULL).strip()
    except (OSError, subprocess.SubprocessError, UnicodeError):
        return None


@dataclass(frozen=True)
class Display:
    name: str
    ddc: bool = False

    def read(self):
        if self.ddc:
            data = (run("ddcutil", "-b", self.name, "getvcp", "10", "--brief") or "").split()
            if len(data) != 5 or data[0] != "VCP" or data[2] != "C":
                return None
            raw, maximum = data[-2:]
        else:
            data = (run("brightnessctl", "-c", "backlight", "-d", self.name, "-m") or "").split(",")
            if len(data) != 5 or data[:2] != [self.name, "backlight"]:
                return None
            raw, maximum = data[2], data[4]
        if raw.isdecimal() and maximum.isdecimal() and 0 < int(raw) <= int(maximum):
            return int(raw), int(maximum)
        return None

    def write(self, raw):
        if self.ddc:
            return run("ddcutil", "-b", self.name, "setvcp", "10", str(raw)) is not None
        return run("brightnessctl", "-c", "backlight", "-d", self.name, "-q", "set", str(raw)) is not None


def displays(buses):
    # Match only active DDC outputs already identified by the shell. Never
    # probe unrelated I²C buses or touch keyboard LEDs during a lock.
    for bus in dict.fromkeys(buses):
        if bus.isdecimal():
            yield Display(bus, True)
    for line in (run("brightnessctl", "-c", "backlight", "-ml") or "").splitlines():
        parts = line.split(",")
        if len(parts) == 5 and parts[1] == "backlight" and parts[0] and "*" not in parts[0]:
            yield Display(parts[0])


def adjust(display, current, target, maximum, stop=None):
    # DDC transactions are slow. One VCP write per direction, and only
    # a few small hardware steps for a laptop. Never poll while idle.
    steps = 1 if display.ddc else min(9, abs(target - current))
    start = current
    for i in range(1, steps + 1):
        if stop and stop.is_set():
            break
        t = i / steps
        value = round(start + (target - start) * t * t * (3 - 2 * t))
        if value == current:
            continue
        # Idle dimming or a hardware key may have taken over during a ramp.
        if display.read() != (current, maximum) or not display.write(value):
            break
        current = value
        if i != steps:
            if stop is None:
                time.sleep(0.018)
            elif stop.wait(0.024):
                break
    return current


def hold(display, percent, stop):
    reading = display.read()
    if not reading or stop.is_set():
        return
    original, maximum = reading
    target = max(1, round(maximum * percent / 100))
    if target >= original:
        return
    applied = adjust(display, original, target, maximum, stop)
    if applied == original:
        return
    try:
        stop.wait()
    finally:
        # Restoring a stale slider value can override the user's adjustment
        # or hypridle's own restore. Compare raw levels on this exact device.
        if display.read() == (applied, maximum):
            adjust(display, applied, original, maximum)


def main(percent, buses):
    if not 1 <= percent < 100:
        return
    stop = threading.Event()
    def terminate(*_):
        raise SystemExit

    signal.signal(signal.SIGTERM, terminate)
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        try:
            for display in displays(buses):
                pool.submit(hold, display, percent, stop)
            # The write end belongs to Quickshell. Wake, unlock, exit or a
            # lost parent all release the cap, with no persistent state file.
            sys.stdin.buffer.read(1)
        finally:
            stop.set()


if __name__ == "__main__":
    main(int(sys.argv[1]), sys.argv[2:])
