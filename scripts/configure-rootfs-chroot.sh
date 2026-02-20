#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/armclaw-env.sh"

ROOT="${1:-}"
ARCH="${2:-arm64}"

if [ -z "$ROOT" ]; then
    die "Usage: $0 <ROOT_MOUNT> <ARCH>"
fi

if [ ! -d "$ROOT" ]; then
    die "Root mount point does not exist: $ROOT"
fi

BIND_MOUNTS=("/dev" "/dev/pts" "/sys" "/proc" "/run")

setup_bind_mounts() {
    for mount in "${BIND_MOUNTS[@]}"; do
        if [ ! -d "${ROOT}${mount}" ]; then
            mkdir -p "${ROOT}${mount}"
        fi
        mount --bind "$mount" "${ROOT}${mount}" 2>/dev/null || true
    done
    log_info "Bind mounts setup complete"
}

cleanup_bind_mounts() {
    for mount in "${BIND_MOUNTS[@]}"; do
        umount "${ROOT}${mount}" 2>/dev/null || true
    done
    log_info "Bind mounts cleaned up"
}

copy_qemu_binary() {
    local qemu_bin=""
    case "$ARCH" in
        arm64|aarch64)
            qemu_bin="/usr/bin/qemu-aarch64-static"
            ;;
        armhf|arm|armv7)
            qemu_bin="/usr/bin/qemu-arm-static"
            ;;
        *)
            die "Unsupported architecture: $ARCH"
            ;;
    esac
    
    if [ ! -f "$qemu_bin" ]; then
        die "QEMU binary not found: $qemu_bin"
    fi
    
    cp "$qemu_bin" "${ROOT}/usr/bin/"
    log_info "Copied QEMU binary: $qemu_bin"
}

remove_qemu_binary() {
    case "$ARCH" in
        arm64|aarch64)
            rm -f "${ROOT}/usr/bin/qemu-aarch64-static"
            ;;
        armhf|arm|armv7)
            rm -f "${ROOT}/usr/bin/qemu-arm-static"
            ;;
    esac
    log_info "Removed QEMU binary from rootfs"
}

copy_postinstall_scripts() {
    mkdir -p "${ROOT}/postinstall"
    cp "${SCRIPT_DIR}/postinstall/"*.sh "${ROOT}/postinstall/"
    chmod +x "${ROOT}/postinstall/"*.sh
    log_info "Copied postinstall scripts"
}

copy_alarm_config() {
    mkdir -p "${ROOT}/armclaw"
    cp "${ARMCLAW_ROOT}/config/alarm/pacman.conf" "${ROOT}/armclaw/" 2>/dev/null || true
    cp "${ARMCLAW_ROOT}/config/alarm/mirrorlist" "${ROOT}/armclaw/" 2>/dev/null || true
    log_info "Copied ALARM config"
}

run_postinstall() {
    local scripts=(
        "00-base.sh"
        "10-networking.sh"
        "20-ssh-users.sh"
        "30-firstboot.sh"
    )
    
    for script in "${scripts[@]}"; do
        if [ -f "${ROOT}/postinstall/${script}" ]; then
            log_info "Running postinstall: ${script}"
            chroot "$ROOT" /bin/bash "/postinstall/${script}" || {
                die "Postinstall script failed: ${script}"
            }
        fi
    done
}

main() {
    trap cleanup_bind_mounts EXIT ERR
    
    setup_bind_mounts
    copy_qemu_binary
    copy_postinstall_scripts
    copy_alarm_config
    run_postinstall
    remove_qemu_binary
    cleanup_bind_mounts
    
    log_info "Rootfs configuration complete"
}

main
