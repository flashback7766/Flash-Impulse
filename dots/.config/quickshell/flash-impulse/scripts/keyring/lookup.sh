#!/usr/bin/env bash
# Legacy script callers expect just the object, without the UI status envelope.
exec /usr/bin/python3 -I "$(dirname "$0")/storage.py" --lookup
