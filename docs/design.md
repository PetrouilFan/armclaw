# Armclaw Design Document

## Architecture Overview

Armclaw is designed as a two-phase build system that leverages Armbian's validated image creation process while substituting the Debian userland with Arch Linux ARM.

## Two-Phase Build Model

### Phase 1: Kernel Artifacts (Cachable)

The first phase builds kernel deb packages and U-Boot binaries using Armbian's `./compile.sh kernel`. This phase:

- Runs once per board per kernel branch change
- Caches artifacts under `cache/armbian-debs/<board>/`
- Does not produce a full OS image
- Does not run debootstrap

This caching strategy significantly reduces build times for subsequent builds of the same board.

### Phase 2: Image Assembly

The second phase produces a full image using Armbian's complete build process:

1. Armbian compiles a minimal Debian image with validated partition layout
2. The image is loop-mounted
3. Root partition contents are wiped (boot partition preserved)
4. ALARM rootfs tarball is extracted via `bsdtar`
5. QEMU-assisted chroot runs postinstall scripts
6. Image is unmounted, compressed, and checksumed

## Why Style 1 (Full Image)?

Armbian's partitioning logic varies significantly between SoC families:

- **SPL offsets** differ between Rockchip, Allwinner, Amlogic, etc.
- **U-Boot placement** varies (raw disk vs partition)
- **Boot methods** differ (extlinux.conf, boot.scr, config.txt)
- **DTB requirements** vary by board

By using Armbian's full image build and swapping the rootfs, Armclaw inherits a boot-validated layout without maintaining per-family partition logic.

## Component Design

### Board Discovery (`discover-boards.sh`)

Parses Armbian's board configuration files to enumerate supported boards:
- `.conf` = officially supported
- `.csc` = community-supported
- `.wip` = work-in-progress
- `.eos` = end-of-support
- `.tvb` = TV box

### Board Classification (`classify-boards.sh`)

Applies tier rules to discovered boards:
- Default tier2 for supported/community boards
- Default tier3 for wip/eos/tvbox
- Manual overrides via `tier-overrides.json`

### Rootfs Swap (`swap-rootfs.sh`)

The critical operation that replaces Debian with ALARM:
1. Attaches loop device
2. Maps partitions with kpartx
3. Mounts root and boot partitions
4. Backs up /boot contents
5. Wipes root (preserves /boot mount point)
6. Extracts ALARM tarball
7. Clears ALARM's /boot
8. Restores Armbian /boot
9. Generates fstab with UUIDs

### Chroot Configuration (`configure-rootfs-chroot.sh`)

Sets up the chroot environment:
1. Copies QEMU binary (qemu-aarch64-static or qemu-arm-static)
2. Bind mounts /dev, /dev/pts, /sys, /proc, /run
3. Copies postinstall scripts
4. Runs each postinstall script in order
5. Cleans up

### Postinstall Scripts

Run inside the chroot to configure ALARM:
- `00-base.sh`: Locale, timezone, pacman keyring, base packages
- `10-networking.sh`: systemd-networkd, systemd-resolved
- `20-ssh-users.sh`: Users, passwords, sudoers, sshd
- `30-firstboot.sh`: Rootfs expansion service

## Special Cases

### Raspberry Pi

RPi boards use a special boot configuration (config.txt, cmdline.txt) that differs from standard extlinux. Armclaw detects:
- `BOARDFAMILY=bcm2711` or `bcm2712`
- Board name starting with `rpi`

For RPi, the ALARM RPi-specific tarball is used instead of generic aarch64.

### 32-bit ARM (armhf)

Boards with `ARCH=armhf` use:
- `ArchLinuxARM-armv7-latest.tar.gz`
- `qemu-arm-static` instead of `qemu-aarch64-static`

### TV Boxes

TV box boards (`.tvb` extension) are tier3 by default and excluded from the build matrix. They can be included with `ARMCLAW_INCLUDE_TVBOX=1`.

## Caching Strategy

### ALARM Rootfs Tarballs

Cached in `ALARM_CACHE_DIR` after first download:
- `ArchLinuxARM-aarch64-latest.tar.gz`
- `ArchLinuxARM-armv7-latest.tar.gz`
- `ArchLinuxARM-rpi-aarch64-latest.tar.gz`

### Kernel Debs

Cached in `ARMBIAN_DEB_CACHE` after each build for future builds of the same board.

## Error Handling

### Build Failures

Any build failure is logged to `failed_builds.json` with:
- Board name
- Tier
- Failed stage
- Error message
- Optional log URL

### Loop Device Cleanup

All scripts that touch loop devices implement proper cleanup traps to ensure devices are detached on error.

## Security Considerations

- All scripts use `set -euo pipefail` for strict error handling
- Passwords are set during build (not stored in images)
- QEMU binaries are removed after chroot
- binfmt_misc is required for ARM chroot execution

## Performance

- Parallel builds limited to 4 concurrent (configurable)
- Kernel debs cached to skip Phase 1
- ALARM tarballs cached locally
- Image compression uses `xz -T0` for multi-threaded compression
