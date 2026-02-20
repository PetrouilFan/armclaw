#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/logging.sh"

loopdev_attach() {
    local img="$1"
    local loop
    
    loop=$(losetup --show -f "$img") || die "Failed to attach loop device for $img"
    echo "$loop"
}

loopdev_detach() {
    local loop="$1"
    
    if [ -n "$loop" ] && [ -e "$loop" ]; then
        losetup -d "$loop" 2>/dev/null || true
    fi
}

kpartx_add() {
    local loop="$1"
    local boot_dev root_dev
    
    kpartx -av "$loop" >/dev/null 2>&1 || die "Failed to add partition mappings for $loop"
    
    boot_dev="/dev/mapper/$(basename "$loop")p1"
    root_dev="/dev/mapper/$(basename "$loop")p2"
    
    echo "$boot_dev $root_dev"
}

kpartx_remove() {
    local loop="$1"
    
    if [ -n "$loop" ] && [ -e "$loop" ]; then
        kpartx -dv "$loop" 2>/dev/null || true
    fi
}

cleanup_loop() {
    local loop="$1"
    
    kpartx_remove "$loop"
    loopdev_detach "$loop"
}
