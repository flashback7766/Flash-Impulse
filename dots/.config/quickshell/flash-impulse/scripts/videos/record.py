"""Own one wf-recorder child per Hyprland session, including across shell reloads."""
import argparse
import contextlib
import datetime
import fcntl
import json
import os
from pathlib import Path
import re
import selectors
import signal
import socket
import stat
import subprocess as sp
import sys


def notify(title, body):
    with contextlib.suppress(OSError, sp.TimeoutExpired):
        sp.run(["notify-send", "-a", "Recorder", title, body], timeout=2)


def destination():
    config = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config")
    directory = Path.home() / "Videos"
    try:
        settings = json.loads((config / "flash-impulse/config.json").read_text())
        path = settings["screenRecord"]["savePath"]
        if isinstance(path, str) and path.strip():
            directory = Path(path).expanduser()
    except (OSError, ValueError, KeyError, TypeError):
        pass
    directory.mkdir(parents=True, exist_ok=True)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d_%H.%M.%S.%f")
    return directory.absolute() / f"recording_{stamp}.mp4"


def find_output(monitors, region):
    if region is None:
        for monitor in monitors:
            if monitor.get("focused"):
                return monitor["name"]
        raise ValueError("No active output")
    match = re.fullmatch(r"(-?\d+),(-?\d+) (\d+)x(\d+)", region)
    if not match:
        raise ValueError("Invalid selection")
    x, y, w, h = map(int, match.groups())
    if w < 2 or h < 2:
        raise ValueError("Selection is too small")
    for monitor in monitors:
        width, height = monitor["width"], monitor["height"]
        if monitor.get("transform", 0) % 2:
            width, height = height, width
        scale = monitor.get("scale", 1)
        if (0 <= x - monitor["x"] <= round(width / scale) - w
                and 0 <= y - monitor["y"] <= round(height / scale) - h):
            return monitor["name"]
    raise ValueError("Select a region inside one display")


def output_removed(line, name):
    action, _, data = line.partition(b">>")
    if action == b"monitorremovedv2":
        data = data.split(b",", 2)
        return len(data) > 1 and data[1] == name.encode()
    return action == b"monitorremoved" and data == name.encode()


def wait_for_stop(child, control, events, output):
    with selectors.DefaultSelector() as watch:
        watch.register(control, selectors.EVENT_READ)
        watch.register(events, selectors.EVENT_READ)
        pidfd = os.pidfd_open(child.pid)
        try:
            watch.register(pidfd, selectors.EVENT_READ)
            pending = b""
            while True:
                for key, _ in watch.select():
                    if key.fileobj is not events:
                        return
                    chunk = events.recv(16384)
                    if not chunk:
                        return
                    *lines, pending = (pending + chunk).split(b"\n")
                    if any(output_removed(line, output) for line in lines):
                        return
        finally:
            os.close(pidfd)


def finalized(video):
    try:
        if not video.is_file() or not video.stat().st_size:
            return False
        probe = sp.run(["ffprobe", "-v", "error", "-select_streams", "v:0",
                        "-show_entries", "stream=codec_type", "-of", "csv=p=0", video],
                       capture_output=True, timeout=4)
        return probe.returncode == 0 and probe.stdout.strip() == b"video"
    except (OSError, sp.TimeoutExpired):
        return False


def still_writing(child, video):
    try:
        target = video.stat()
        for entry in Path(f"/proc/{child.pid}/fd").iterdir():
            try:
                if os.path.samestat(entry.stat(), target):
                    return True
            except FileNotFoundError:
                continue
        return False
    except FileNotFoundError:
        return False
    except OSError:
        return True


def finish(child, video):
    # On unplug wf-recorder can finish muxing but keep waiting for a
    # Wayland callback. Preserve the output even if termination was noisy.
    for sig, timeout in ((signal.SIGINT, 3), (signal.SIGTERM, 5)):
        if child.poll() is not None:
            break
        child.send_signal(sig)
        try:
            child.wait(timeout=timeout)
            break
        except sp.TimeoutExpired:
            if not still_writing(child, video):
                child.kill()
                child.wait(timeout=3)
                break
    if child.poll() is None:
        # Do not interrupt a slow encoder writing the trailer.
        child.wait(timeout=30)
    return child.returncode == 0 or finalized(video)


def record(options, control, events):
    region = options.region
    if not options.fullscreen and region is None:
        selection = sp.run(["slurp"], stdout=sp.PIPE, text=True)
        if selection.returncode:
            return 0
        region = selection.stdout.strip()
    video = destination()
    command = ["wf-recorder", "--pixel-format", "yuv420p", "-f", video, "-t"]
    if region is not None:
        command.extend(["--geometry", region])
    if options.sound:
        sink = sp.check_output(["pactl", "get-default-sink"], text=True, timeout=3).strip()
        if not sink or "\n" in sink:
            raise ValueError("No audio output selected")
        command.append(f"--audio={sink}.monitor")
    # Subscribe just before taking the snapshot. A selection may have
    # taken minutes and can itself span a previous hotplug.
    events.connect(str(instance_dir() / ".socket2.sock"))
    screens = json.loads(sp.check_output(["hyprctl", "-j", "monitors"], timeout=3))
    output = find_output(screens, region)
    command.extend(["-o", output])
    child = sp.Popen(command, stdin=sp.DEVNULL, start_new_session=True)
    try:
        notify("Starting recording", video.name)
        wait_for_stop(child, control, events, output)
    except KeyboardInterrupt:
        pass
    finally:
        ok = finish(child, video)
    if not ok or not video.is_file() or not video.stat().st_size:
        raise ValueError("Check the output and recording directory")
    notify("Recording saved", video.name)
    return 0


def instance_dir():
    return Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"]


def main():
    parser = argparse.ArgumentParser()
    capture = parser.add_mutually_exclusive_group()
    capture.add_argument("--fullscreen", action="store_true")
    capture.add_argument("--region")
    capture.add_argument("--stop", action="store_true")
    parser.add_argument("--sound", action="store_true")
    options = parser.parse_args()
    fifo = instance_dir() / "flash-impulse-recorder"
    with contextlib.suppress(FileExistsError):
        os.mkfifo(fifo, 0o600)
    fd = os.open(fifo, os.O_NOFOLLOW | os.O_NONBLOCK | os.O_RDWR)
    with os.fdopen(fd, "rb", buffering=0) as control:
        if not stat.S_ISFIFO(os.fstat(fd).st_mode):
            raise ValueError("Invalid recording control pipe")
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            os.write(fd, b"x")
            return 0
        # The selector asks once before it creates a window on each output.
        if options.stop:
            return 1
        with socket.socket(socket.AF_UNIX) as events:
            try:
                return record(options, control, events)
            finally:
                # Drop the selection border on an error, hotplug or a stop
                # from a different shortcut. Keep the instance lock until
                # the old selection has been dismissed.
                if options.region is not None:
                    with contextlib.suppress(OSError, sp.TimeoutExpired):
                        sp.run(["qs", "-c", "flash-impulse", "ipc", "call",
                                "region", "recordingFinished"], timeout=2,
                               stdout=sp.DEVNULL, stderr=sp.DEVNULL)


if __name__ == "__main__":
    os.umask(0o077)
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, sp.SubprocessError) as error:
        print(error, file=sys.stderr)
        notify("Recording failed", str(error))
        sys.exit(2)
