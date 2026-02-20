# Path A: Kernel-Only Build (Future)

This document contains preliminary notes for implementing a kernel-only build path as an alternative to the current Style 1 approach.

## Overview

Path A would bypass Armbian's full image build and instead:
1. Build kernel debs directly
2. Create custom partition layout
3. Mount and format partitions
4. Extract ALARM rootfs
5. Install kernel debs manually

## Why Consider Path A

**Pros:**
- Faster builds (no Debian debootstrap)
- More control over partition layout
- Smaller base image

**Cons:**
- Must maintain per-SoC partition logic
- More complex error handling
- Risk of boot configuration errors

## Per-SoC Partition Requirements

### Rockchip (rk356x, rk3588)

```
Partition layout:
- 16MB: idbloader (U-Boot SPL)
- 16MB: idbloader backup
- 16MB: U-Boot TPL
- 1MB: ATF (some boards)
- 128MB: Boot (FAT32)
- Rest: Root (ext4)
```

### Allwinner (H616, H6, etc.)

```
Partition layout:
- 8MB: Boot (FAT32)
- 8MB: Script and DTB
- Rest: Root (ext4)
```

### Amlogic (g12, sm1, etc.)

```
Partition layout:
- 1MB: bootloader
- 64MB: boot (FAT32)
- Rest: Root (ext4)
```

### Broadcom (RPi)

```
Partition layout:
- 1MB: reserved
- 512KB: config
- 64MB: boot (FAT32)
- Rest: Root (ext4)
```

## Implementation Notes

### Partition Creation

```bash
parted -s "$IMG" mklabel gpt
parted -s "$IMG" mkpart boot fat32 16MiB 144MiB
parted -s "$IMG" mkpart root ext4 144MiB 100%
parted -s "$IMG" set 1 boot on
```

### Loop Device Setup

```bash
LOOP=$(losetup --show -f "$IMG")
kpartx -av "$LOOP"
```

### Filesystem Creation

```bash
mkfs.fat -F32 "${LOOP}p1"
mkfs.ext4 -F "${LOOP}p2"
```

### Mounting

```bash
mount "${LOOP}p2" /mnt/root
mkdir -p /mnt/root/boot
mount "${LOOP}p1" /mnt/root/boot
```

### Kernel Installation

```bash
# Extract kernel debs to temporary location
dpkg-deb -x linux-image-*.deb /tmp/kernel
dpkg-deb -x linux-dtb-*.deb /tmp/dtb

# Copy to boot partition
cp /tmp/kernel/boot/vmlinuz-* /mnt/root/boot/
cp -r /tmp/dtbboot/*.dtb /mnt/root/boot/
```

### Boot Configuration

Generate extlinux.conf or boot.scr based on SoC type.

## Decision Criteria

Path A should only be implemented if:
1. Build times become unacceptable
2. Armbian's image format changes significantly
3. A maintainer volunteers to own the partition logic

The current Style 1 approach is recommended for production use.
