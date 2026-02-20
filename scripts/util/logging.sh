#!/bin/bash

LOG_FILE="${LOG_FILE:-/dev/stderr}"
LOG_LEVEL="${LOG_LEVEL:-INFO}"

log_debug() {
    echo "[$(date -Iseconds)] [DEBUG] $*" >> "$LOG_FILE"
}

log_info() {
    echo "[$(date -Iseconds)] [INFO] $*" >> "$LOG_FILE"
}

log_warn() {
    echo "[$(date -Iseconds)] [WARN] $*" >&2
}

log_error() {
    echo "[$(date -Iseconds)] [ERROR] $*" >&2
}

die() {
    log_error "$*"
    exit 1
}
