#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"

BOARD="${1:-}"
BRANCH="${2:-current}"

if [ -z "$BOARD" ]; then
    die "Usage: $0 <BOARD> [BRANCH]"
fi

DEB_CACHE="${ARMBIAN_DEB_CACHE}/${BOARD}/${BRANCH}"

phase1_check_cache() {
    if [ -d "${DEB_CACHE}" ] && [ "$(find "${DEB_CACHE}" -name '*.deb' 2>/dev/null | wc -l)" -gt 0 ]; then
        log_info "Using cached kernel debs for ${BOARD}/${BRANCH}"
        mkdir -p "${ARMBIAN_DIR}/output/debs"
        cp -r "${DEB_CACHE}/." "${ARMBIAN_DIR}/output/debs/"
        return 0
    fi
    return 1
}

phase2_build_image() {
    log_info "Building Armbian image for ${BOARD}, branch ${BRANCH}"
    
    cd "${ARMBIAN_DIR}"
    
    export BOARD="$BOARD"
    export BRANCH="$BRANCH"
    export RELEASE="bookworm"
    export BUILD_MINIMAL="yes"
    export BUILD_DESKTOP="no"
    export KERNEL_CONFIGURE="no"
    export COMPRESS_OUTPUTIMAGE="no"
    export ARTIFACT_IGNORE_CACHE="no"
    
    ./compile.sh
    
    if [ $? -ne 0 ]; then
        die "Armbian compile.sh failed for ${BOARD}"
    fi
}

phase3_cache_debs() {
    log_info "Caching kernel debs for future builds"
    
    mkdir -p "${DEB_CACHE}"
    
    local debs_dir="${ARMBIAN_DIR}/output/debs"
    if [ -d "$debs_dir" ]; then
        cp -r "${debs_dir}/." "${DEB_CACHE}/"
    fi
}

locate_armbian_image() {
    local img
    img=$(find "${ARMBIAN_DIR}/output/images" -maxdepth 1 -name "*.img" -type f 2>/dev/null | head -1)
    
    if [ -z "$img" ]; then
        die "No .img file found in ${ARMBIAN_DIR}/output/images"
    fi
    
    echo "$img"
}

main() {
    if ! phase1_check_cache; then
        phase2_build_image
    fi
    
    phase3_cache_debs
    
    local armbian_img
    armbian_img=$(locate_armbian_image)
    
    log_info "Armbian image ready: ${armbian_img}"
    echo "$armbian_img"
}

main
