# Armbian Integration

This document describes how Armclaw integrates with the Armbian build system.

## Integration Strategy

Armclaw uses Armbian as a **kernel/bootloader/DTB provider** only. The Debian userland that Armbian builds is completely replaced with Arch Linux ARM.

## Armbian Build Options Used

Armclaw invokes Armbian's compile.sh with these options:

```bash
./compile.sh \
  BOARD="${BOARD}" \
  BRANCH="${BRANCH}" \
  RELEASE=bookworm \
  BUILD_MINIMAL=yes \
  BUILD_DESKTOP=no \
  KERNEL_CONFIGURE=no \
  COMPRESS_OUTPUTIMAGE=no \
  ARTIFACT_IGNORE_CACHE=no
```

### Key Options

- `BUILD_MINIMAL=yes`: Produces smallest possible image
- `BUILD_DESKTOP=no`: No desktop environment
- `COMPRESS_OUTPUTIMAGE=no`: Keep raw .img for manipulation
- `KERNEL_CONFIGURE=no`: Skip kernel configuration (use defaults)

## What Armclaw Preserves

After building the Armbian image and swapping rootfs, these components are preserved from Armbian:

### Boot Partition

- Kernel images (`vmlinuz-*`)
- Device tree blobs (`*.dtb`)
- Boot scripts (`boot.scr`, `boot.cmd`)
- U-Boot binaries (SPL, U-Boot proper)
- extlinux.conf (or config.txt for RPi)

### Partition Layout

- SPL offset (for boards with legacy boot)
- Reserved sectors
- U-Boot placement
- Partition UUIDs
- Filesystem type (typically ext4)

## What Armclaw Replaces

### Root Partition

- All Debian packages
- Debian-specific configurations
- Armbian's overlay filesystem

### /boot Contents (non-RPi)

Armbian's /boot is backed up before rootfs swap, then:
1. Wiped after ALARM extraction
2. Restored from backup

This preserves:
- Kernel and initrd
- DTB files
- Boot scripts

## Board Configuration Files

Armbian board files are located at `${ARMBIAN_DIR}/config/boards/`:

```
├── rock64.conf          # Official support
├── rpi4b.conf          # Official support
├── odroidc2.conf       # Official support
├── something.csc       # Community support
├── something.wip       # Work in progress
├── something.eos       # End of support
└── something.tvb       # TV box
```

### Parsed Fields

Armclaw extracts these fields from board files:

```bash
BOARDFAMILY=rockchip64    # SoC family
BOARD_NAME="Rock 64"      # Human-readable name
ARCH=arm64                # Architecture
KERNEL_BRANCH=current    # Kernel branch
```

## Kernel Branches

Armbian supports multiple kernel branches:

- `current`: Latest stable kernel (recommended)
- `edge`: Cutting-edge kernel
- `legacy`: Older stable kernel for older boards

Default is `current`.

## Output Location

Armbian outputs images to:
```
${ARMBIAN_DIR}/output/images/
```

Armclaw copies the .img to its working directory before manipulation.

## Caching Kernel Builds

Phase 1 can be skipped if debs are cached:

```bash
DEB_CACHE="${ARMBIAN_DEB_CACHE}/${BOARD}/${BRANCH}"
if [ -d "${DEB_CACHE}" ] && [ "$(find "${DEB_CACHE}" -name '*.deb' | wc -l)" -gt 0 ]; then
    cp -r "${DEB_CACHE}/." "${ARMBIAN_DIR}/output/debs/"
fi
```

This dramatically speeds up subsequent builds.

## Troubleshooting Armbian Builds

### Missing Dependencies

Ensure Armbian's prepare scripts have been run:
```bash
cd /opt/armbian/build
./compile.sh prepare
```

### Board Not Found

Verify the board exists in Armbian:
```bash
ls ${ARMBIAN_DIR}/config/boards/*.conf
```

### Build Failures

Check Armbian's build logs in `${ARMBIAN_DIR}/output/logs/`

## Version Compatibility

This integration is designed for Armbian's modern CLI:
- `compile.sh kernel` - Kernel-only build
- `compile.sh` - Full image build

The legacy `KERNEL_ONLY=yes` variable is deprecated.

## Future Enhancements

### Style 2: Kernel-Only Build

A future enhancement may implement kernel-only builds:
- Build kernel debs manually
- Create custom partition layout
- Mount and format partitions directly

This would remove the "swap rootfs" step but require maintaining partition logic per SoC family.

See `docs/path-a-notes.md` for preliminary notes.
