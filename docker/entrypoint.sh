#!/bin/bash
set -euo pipefail

mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc 2>/dev/null || true

exec "$@"
