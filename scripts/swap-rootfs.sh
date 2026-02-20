#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"
source "${SCRIPT_DIR}/util/loopdev.sh"

BOARD="${1:-}"
ARCH="${2:-arm64}"
ARMBIAN_IMG="${3:-}"
ALARM_TARBALL="${4:-}"

if [ -z "$BOARD" ] || [ -z "$ARMBIAN_IMG" ] || [ -z "$ALARM_TARBALL" ]; then
    die "Usage: $0 <BOARD> <ARCH> <ARMBIAN_IMG> <ALARM_TARBALL>"
fi

ROOT_MOUNT="/mnt/armclaw-root"
BOOT_MOUNT="${ROOT_MOUNT}/boot"
TMP_BOOT_BACKUP="/tmp/armclaw-boot-backup"

LOOP=""
PARTITIONS=""

cleanup() {
    log_info "Cleaning up loop devices and mounts"
    if [ -d "$ROOT_MOUNT" ]; then
        umount "$BOOT_MOUNT" 2>/dev/null || true
        umount "$ROOT_MOUNT" 2>/dev/null || true
    fi
    if [ -n "$LOOP" ]; then
        cleanup_loop "$LOOP"
    fi
    rm -rf "$TMP_BOOT_BACKUP" 2>/dev/null || true
}

trap cleanup EXIT ERR

swap_rootfs() {
    log_info "Attaching loop device for ${ARMBIAN_IMG}"
    LOOP=$(loopdev_attach "$ARMBIAN_IMG")
    log_info "Loop device: $LOOP"
    
    log_info "Adding partition mappings"
    PARTITIONS=$(kpartx_add "$LOOP")
    read -r BOOT_DEV ROOT_DEV <<< "$PARTITIONS"
    log_info "Boot: $BOOT_DEV, Root: $ROOT_DEV"
    
    log_info "Mounting partitions"
    mkdir -p "$ROOT_MOUNT" "$BOOT_MOUNT"
    mount "$ROOT_DEV" "$ROOT_MOUNT"
    mount "$BOOT_DEV" "$BOOT_MOUNT"
    
    log_info "Snapshotting /boot contents"
    rm -rf "$TMP_BOOT_BACKUP"
    mkdir -p "$TMP_BOOT_BACKUP"
    rsync -a "${BOOT_MOUNT}/" "$TMP_BOOT_BACKUP/"
    
    log_info "Wiping root filesystem contents (preserving /boot mount point)"
    find "$ROOT_MOUNT" -mindepth 1 -maxdepth 1 ! -name boot -exec rm -rf {} + 2>/dev/null || true
    
    log_info "Extracting ALARM rootfs: ${ALARM_TARBALL}"
    local tarball_path="${ALARM_CACHE_DIR}/${ALARM_TARBALL}"
    if [ ! -f "$tarball_path" ]; then
        die "ALARM tarball not found: $tarball_path"
    fi
    
    bsdtar -xpf "$tarball_path" -C "$ROOT_MOUNT"
    
    log_info "Wiping ALARM's /boot contents"
    rm -rf "${ROOT_MOUNT}/boot/"*
    
    log_info "Restoring Armbian boot artifacts"
    rsync -a "$TMP_BOOT_BACKUP/" "${BOOT_MOUNT}/"
    
    local boot_uuid root_uuid
    boot_uuid=$(blkid -s UUID -o value "$BOOT_DEV")
    root_uuid=$(blkid -s UUID -o value "$ROOT_DEV")
    
    log_info "Boot UUID: $boot_uuid, Root UUID: $root_uuid"
    
    write_fstab "$boot_uuid" "$root_uuid"
    write_hostname "$BOARD"
    
    log_info "Rootfs swap complete"
    
    echo "$LOOP|$ROOT_DEV|$BOOT_DEV"
}

write_fstab() {
    local boot_uuid="$1"
    local root_uuid="$2"
    
    local fstab_content="UUID=${root_uuid} / ext4 defaults,noatime,nodiratime,errors=remount-ro 0 1
UUID=${boot_uuid} /boot ext4 defaults,noatime 0 2
"
    
    echo "$fstab_content" > "${ROOT_MOUNT}/etc/fstab"
    log_info "Wrote fstab"
}

write_hostname() {
    local board="$1"
    echo "armclaw-${board}" > "${ROOT_MOUNT}/etc/hostname"
    log_info "Wrote hostname: armclaw-${board}"
}

swap_rootfs
