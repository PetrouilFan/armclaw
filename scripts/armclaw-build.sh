#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"

BOARD="${1:-}"

if [ -z "$BOARD" ]; then
    echo "Usage: $0 <BOARD>"
    exit 1
fi

source "${SCRIPT_DIR}/util/manifest.sh"
source "${SCRIPT_DIR}/util/loopdev.sh"
source "${SCRIPT_DIR}/util/checksums.sh"

BOARDS_JSON="${MANIFESTS_DIR}/boards.json"

if [ ! -f "$BOARDS_JSON" ]; then
    die "Boards JSON not found. Run discover-boards.sh first."
fi

BOARD_INFO=$(jq -r ".[] | select(.board == \"$BOARD\")" "$BOARDS_JSON")

if [ -z "$BOARD_INFO" ] || [ "$BOARD_INFO" = "null" ]; then
    die "Board not found in boards.json: $BOARD"
fi

TIER=$(echo "$BOARD_INFO" | jq -r '.tier')
ARCH=$(echo "$BOARD_INFO" | jq -r '.arch')
ALARM_ROOTFS=$(echo "$BOARD_INFO" | jq -r '.alarm_rootfs')
KERNEL_BRANCH=$(echo "$BOARD_INFO" | jq -r '.kernel_branch')
BOARD_FAMILY=$(echo "$BOARD_INFO" | jq -r '.board_family')
BOARD_NAME=$(echo "$BOARD_INFO" | jq -r '.board_name')
STATUS=$(echo "$BOARD_INFO" | jq -r '.status')

if [ "$STATUS" = "tvbox" ] && [ "$ARMCLAW_INCLUDE_TVBOX" != "1" ]; then
    if [ "$TIER" = "tier3" ] && [ "$ARMCLAW_FORCE" != "1" ]; then
        log_info "Skipping TV box board $BOARD (set ARMCLAW_INCLUDE_TVBOX=1 to include)"
        exit 0
    fi
fi

if [ "$TIER" = "tier3" ] && [ "$ARMCLAW_FORCE" != "1" ]; then
    log_info "Skipping tier3 board $BOARD (set ARMCLAW_FORCE=1 to force)"
    exit 0
fi

log_info "Building $BOARD (tier=$TIER, arch=$ARCH, alarm_rootfs=$ALARM_ROOTFS)"

select_alarm_tarball() {
    case "$ALARM_ROOTFS" in
        rpi-aarch64)
            echo "$ALARM_RPI_AARCH64_TARBALL"
            ;;
        aarch64)
            echo "$ALARM_AARCH64_TARBALL"
            ;;
        armv7)
            echo "$ALARM_ARMV7_TARBALL"
            ;;
        *)
            die "Unknown alarm_rootfs: $ALARM_ROOTFS"
            ;;
    esac
}

download_alarm_tarball() {
    local tarball="$1"
    local tarball_path="${ALARM_CACHE_DIR}/${tarball}"
    
    if [ -f "$tarball_path" ]; then
        log_info "Using cached ALARM tarball: $tarball"
        return 0
    fi
    
    log_info "Downloading ALARM tarball: $tarball"
    
    mkdir -p "$ALARM_CACHE_DIR"
    
    local download_url="${ALARM_BASE_URL}/${tarball}"
    
    wget -O "${tarball_path}.partial" "$download_url" || {
        rm -f "${tarball_path}.partial"
        die "Failed to download $download_url"
    }
    
    mv "${tarball_path}.partial" "$tarball_path"
    log_info "Downloaded ALARM tarball: $tarball"
}

ALARM_TARBALL=$(select_alarm_tarball)
download_alarm_tarball "$ALARM_TARBALL"

LOOP_DEV=""
ROOT_MOUNT="/mnt/armclaw-root"

cleanup() {
    log_info "Cleaning up build artifacts"
    if [ -n "$LOOP_DEV" ]; then
        kpartx_remove "$LOOP_DEV" 2>/dev/null || true
        loopdev_detach "$LOOP_DEV" 2>/dev/null || true
    fi
    if [ -d "$ROOT_MOUNT" ]; then
        umount "${ROOT_MOUNT}/boot" 2>/dev/null || true
        umount "$ROOT_MOUNT" 2>/dev/null || true
    fi
}

trap cleanup EXIT ERR

log_info "Phase 1: Building Armbian image"
ARMBIAN_IMG=$("${SCRIPT_DIR}/build-armbian-image.sh" "$BOARD" "$KERNEL_BRANCH") || {
    local err_msg="Armbian compile.sh exited with code $?"
    write_failed_build "$BOARD" "$TIER" "build-armbian-image" "$err_msg"
    die "$err_msg"
}

log_info "Phase 2: Swapping rootfs with ALARM"
SWAP_RESULT=$("${SCRIPT_DIR}/swap-rootfs.sh" "$BOARD" "$ARCH" "$ARMBIAN_IMG" "$ALARM_TARBALL") || {
    local err_msg="swap-rootfs.sh failed"
    write_failed_build "$BOARD" "$TIER" "swap-rootfs" "$err_msg"
    die "$err_msg"
}

LOOP_DEV=$(echo "$SWAP_RESULT" | cut -d'|' -f1)

log_info "Phase 3: Configuring rootfs in chroot"
"${SCRIPT_DIR}/configure-rootfs-chroot.sh" "$ROOT_MOUNT" "$ARCH" || {
    local err_msg="configure-rootfs-chroot.sh failed"
    write_failed_build "$BOARD" "$TIER" "configure-rootfs-chroot" "$err_msg"
    die "$err_msg"
}

cleanup
LOOP_DEV=""

log_info "Phase 4: Compressing and checksumming"

OUTPUT_BOARD_DIR="${OUTPUT_DIR}/${BOARD}"
mkdir -p "$OUTPUT_BOARD_DIR"

final_img="${OUTPUT_BOARD_DIR}/armclaw-${BOARD}-$(date +%Y%m%d).img"
cp "$ARMBIAN_IMG" "$final_img"

log_info "Compressing image"
xz -T0 -9 "$final_img"

compressed_img="${final_img}.xz"
checksum=$(generate_checksum "$compressed_img" | cut -d' ' -f1)

log_info "Build complete: $compressed_img"

write_manifest_entry \
    "$BOARD" \
    "$BOARD_FAMILY" \
    "$ARCH" \
    "$TIER" \
    "$ALARM_ROOTFS" \
    "$KERNEL_BRANCH" \
    "${BOARD}.conf" \
    "$(basename "$compressed_img")" \
    "$checksum"

log_info "Success: $BOARD built and manifest updated"
