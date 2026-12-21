"""Write a code block to a fresh file in Downloads, with no shell evaluation."""

import os
from pathlib import Path
import re
import sys


def save(directory, name, content):
    directory = Path(directory)
    if not directory.is_absolute():
        raise ValueError("Downloads must be an absolute path")
    name = name.replace("\\", "/").rsplit("/", 1)[-1]
    name = re.sub(r"[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]", "", name).strip(" .")
    name = name.encode("utf-8")[:220].decode("utf-8", "ignore") or "code.txt"
    directory.mkdir(parents=True, exist_ok=True)
    stem, suffix = os.path.splitext(name)
    for index in range(10000):
        target = directory / (name if not index else f"{stem} ({index}){suffix}")
        try:
            fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        except FileExistsError:
            continue
        try:
            with os.fdopen(fd, "wb") as output:
                output.write(content)
        except OSError:
            target.unlink(missing_ok=True)
            raise
        return target
    raise FileExistsError(name)


if __name__ == "__main__":
    try:
        print(save(sys.argv[1], sys.argv[2], sys.stdin.buffer.read()))
    except (ValueError, OSError):
        sys.exit(1)
