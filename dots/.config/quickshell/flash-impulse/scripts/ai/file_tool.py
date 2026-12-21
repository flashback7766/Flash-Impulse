"""One sidebar file operation. No shell interpolation of paths or file contents."""

import fnmatch
import itertools
import json
import os
import re
import signal
import tempfile
import stat
import sys

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import command_guard as guard

READ_CAP = 8 * 1024 * 1024


def read_text(path, grant=None):
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOCTTY | os.O_NOFOLLOW), "rb") as f:
        info = os.fstat(f.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_size > READ_CAP:
            raise ValueError("Choose a regular text file up to 8 MiB")
        if grant:
            def verify():
                current = guard.read_ticket(path, grant["kind"], grant["offset"], grant["limit"],
                                            info=os.fstat(f.fileno()))
                if grant["ticket"] != current:
                    raise ValueError("The approved file changed")
            verify()
        data = f.read(READ_CAP + 1)
        if grant:
            verify()
    if len(data) > READ_CAP or b"\0" in data:
        raise ValueError("Choose a regular text file up to 8 MiB")
    return data.decode("utf-8")


def match_files(kind, path, args, weights):
    listing = kind == "list_files"
    pattern = args["pattern"] if listing else args.get("glob") or "*"
    regex = None if listing else re.compile(args["pattern"])
    visited = hits = budget = 0
    for folder, dirs, files in os.walk(path, followlinks=False):
        visited += 1
        if visited > 20000:
            print("[search limit reached]")
            return
        if weights:
            dirs[:] = [d for d in dirs if not d.startswith(".") and not guard.HIGH_RISK.search(d)]
        for name in files:
            visited += 1
            if visited > 20000 or budget > 64 * 1024 * 1024:
                print("[search limit reached]")
                return
            target = os.path.join(folder, name)
            relative = os.path.relpath(target, path)
            if not (fnmatch.fnmatch(relative, pattern) or
                    fnmatch.fnmatch(relative, pattern.removeprefix("**/"))):
                continue
            try:
                if os.path.islink(target) or not os.path.isfile(target):
                    continue
                if weights:
                    if name.startswith("."):
                        continue
                    guard.checked_path(target, weights)
                if listing:
                    print(target)
                    hits += 1
                else:
                    budget += os.path.getsize(target)
                    for i, line in enumerate(read_text(target).splitlines(), 1):
                        if regex.search(line):
                            print(f"{target}:{i}:{line[:512]}")
                            hits += 1
                            if hits >= 200:
                                break
            except (OSError, ValueError, guard.Review):
                continue
            if hits >= 200:
                print("[first 200 matches]")
                return
    if not hits:
        print("No matches")


def execute(request):
    kind, args = request["kind"], request["args"]
    path = os.path.expanduser(args.get("path") or "~")
    auto = request.get("auto")
    grant = request.get("grant")
    if grant:
        path = grant["path"]
        if grant["kind"] not in ("read_file", "run_shell_command"):
            raise ValueError("Invalid grant")
        data = read_text(path, grant)
        if grant["kind"] == "run_shell_command":
            print(data[:8000], end="")
        else:
            start = grant["offset"]
            for i, line in enumerate(data.splitlines()[start-1:start-1+grant["limit"]], start):
                print(f"{i:6d}\t{line[:4096]}")
        return
    weights = guard.load_model() if auto else None
    if auto:
        check = guard.decide({"kind": kind, "command": path, "pattern": args.get("pattern", "")}, weights)
        if check["decision"] != "allow" or check.get("path") != request.get("path"):
            raise ValueError("The target changed after review")
        path = check["path"]
    if kind == "read_file":
        start = max(1, int(args.get("offset") or 1))
        limit = min(2000, max(1, int(args.get("limit") or 2000)))
        lines = read_text(path if auto else os.path.realpath(path)).splitlines()
        for i, line in enumerate(itertools.islice(lines, start - 1, start - 1 + limit), start):
            print(f"{i:6d}\t{line[:4096]}")
        if len(lines) < start:
            print(f"No lines in that range ({len(lines)} lines)")
        elif len(lines) >= start + limit:
            print("[more lines available]")
        return
    if kind in ("list_files", "search_files"):
        match_files(kind, os.path.realpath(path), args, weights)
        return
    if auto or not args.get("path") or kind not in ("edit_file", "write_file"):
        raise ValueError("Invalid operation")
    try:
        previous = os.lstat(path)
    except FileNotFoundError:
        previous = None
    if previous and (not stat.S_ISREG(previous.st_mode) or previous.st_nlink != 1
                     or previous.st_uid != os.geteuid()):
        raise ValueError("Choose a regular file you own, without links")
    if kind == "edit_file":
        before = read_text(path)
        old = args["old_string"]
        count = before.count(old)
        if not old or not count or (count > 1 and args.get("replace_all") is not True):
            raise ValueError("Match must exist and be unambiguous")
        content = before.replace(old, args["new_string"], count)
    else:
        content = args["content"]
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    data = content.encode("utf-8")
    if len(data) > READ_CAP:
        raise ValueError("Text exceeds 8 MiB")
    folder = os.path.dirname(path) or "."
    fd, staging = tempfile.mkstemp(prefix=".flash-impulse-", dir=folder)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            if previous:
                os.fchmod(fd, previous.st_mode & 0o777)
            stream.flush()
            os.fsync(fd)
        if previous:
            current = os.lstat(path)
            if not os.path.samestat(previous, current) or previous.st_ctime_ns != current.st_ctime_ns:
                raise ValueError("File changed while editing")
            os.replace(staging, path)
        else:
            os.link(staging, path)
    finally:
        if os.path.exists(staging):
            os.unlink(staging)
    print(f"Saved {len(data)} bytes to {path}")


if __name__ == "__main__":
    signal.alarm(12)
    try:
        execute(json.load(sys.stdin))
    except (ValueError, TypeError, OSError, KeyError, re.error) as exc:
        print(str(exc))
        sys.exit(1)
