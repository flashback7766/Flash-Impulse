"""Read one local attachment without splitting a text character or blocking on a FIFO."""

import base64
import codecs
import json
import os
import stat
import subprocess
import sys

TEXT_BYTES = 100_000
INLINE_BYTES = 32 * 1024 * 1024


def read_attachment(path):
    # Check the open descriptor, since the user can change the file while picking it.
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOCTTY), "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode):
            return {"error": "regular"}
        start = stream.read(TEXT_BYTES + 1)
        if not start:
            return {"error": "empty"}
        mime = subprocess.check_output(
            ["file", "-b", "--mime-type", "-"], input=start, timeout=5
        ).decode("ascii").strip()
        if mime.startswith(("image/", "audio/", "video/")) or mime == "application/pdf":
            if info.st_size > INLINE_BYTES:
                return {"error": "size"}
            data = start + stream.read(INLINE_BYTES + 1 - len(start))
            if len(data) > INLINE_BYTES:
                return {"error": "size"}
            return {"mime": mime, "data": base64.b64encode(data).decode("ascii")}
        if b"\0" in start:
            return {"error": "binary"}
        cut = len(start) > TEXT_BYTES
        try:
            text = codecs.getincrementaldecoder("utf-8-sig")().decode(
                start[:TEXT_BYTES], final=not cut
            )
        except UnicodeDecodeError:
            return {"error": "binary"}
        return {"mime": mime, "text": text, "truncated": cut}


if __name__ == "__main__":
    try:
        result = read_attachment(sys.argv[1])
    except (OSError, ValueError, subprocess.SubprocessError):
        result = {"error": "read"}
    print(json.dumps(result, separators=(",", ":")))
