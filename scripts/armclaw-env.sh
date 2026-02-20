#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARMCLAW_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

export ARMBIAN_DIR="${ARMBIAN_DIR:-/opt/armbian/build}"
export ALARM_CACHE_DIR="${ALARM_CACHE_DIR:-/cache/armclaw/rootfs}"
export ARMBIAN_DEB_CACHE="${ARMBIAN_DEB_CACHE:-/cache/armclaw/armbian-debs}"
export WORK_DIR="${WORK_DIR:-/armclaw/work}"
export OUTPUT_DIR="${OUTPUT_DIR:-/armclaw/output}"
export MANIFESTS_DIR="${MANIFESTS_DIR:-/armclaw/manifests}"

export GITHUB_API="${GITHUB_API:-https://api.github.com}"
export GITHUB_OWNER="${GITHUB_OWNER:-PetrouilFan}"
export GITHUB_REPO="${GITHUB_REPO:-armclaw}"

export ALARM_BASE_URL="http://os.archlinuxarm.org/os"
export ALARM_AARCH64_TARBALL="ArchLinuxARM-aarch64-latest.tar.gz"
export ALARM_ARMV7_TARBALL="ArchLinuxARM-armv7-latest.tar.gz"
export ALARM_RPI_AARCH64_TARBALL="ArchLinuxARM-rpi-aarch64-latest.tar.gz"

source "${SCRIPT_DIR}/util/logging.sh"

sanity_checks() {
    if [ ! -d "$ARMBIAN_DIR" ]; then
        die "ARMBIAN_DIR does not exist: $ARMBIAN_DIR"
    fi
    
    if ! command -v bsdtar &>/dev/null; then
        die "bsdtar is required but not installed"
    fi
    
    if ! command -v qemu-aarch64-static &>/dev/null; then
        die "qemu-aarch64-static is required but not installed"
    fi
    
    if [ ! -f /proc/sys/fs/binfmt_misc/status ]; then
        if ! mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc 2>/dev/null; then
            die "binfmt_misc not available and cannot be mounted"
        fi
    fi
    
    if [ ! -f /proc/sys/fs/binfmt_misc/status ] || [ "$(cat /proc/sys/fs/binfmt_misc/status)" != "enabled" ]; then
        die "binfmt_misc is not enabled"
    fi
    
    mkdir -p "$ALARM_CACHE_DIR" "$ARMBIAN_DEB_CACHE" "$WORK_DIR" "$OUTPUT_DIR" "$MANIFESTS_DIR"
    
    log_info "Sanity checks passed"
}

ARMCLAW_FORCE="${ARMCLAW_FORCE:-0}"
ARMCLAW_INCLUDE_TVBOX="${ARMCLAW_INCLUDE_TVBOX:-0}"

sanity_checks
