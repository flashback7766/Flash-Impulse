#!/usr/bin/env bash
# 0 = data, 1 = no entry, 2 = locked or unavailable.
exec "$(dirname "$0")/lookup.sh"
