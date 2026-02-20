# Armclaw

Armclaw is an automated build pipeline that produces bootable Arch Linux ARM (ALARM) images for every board officially supported by the Armbian project. It runs inside a Docker container on a self-hosted GitHub Actions runner.

## Overview

Armclaw replaces the Debian/Ubuntu userland provided by Armbian with a generic ALARM rootfs, while keeping the Armbian-provided kernel, bootloader, and DTB files. This approach:

- Leverages Armbian's validated partition layouts and boot configurations
- Produces native Arch Linux ARM images for 130+ ARM boards
- Automatically publishes releases to GitHub

## Prerequisites

### Hardware Requirements

- A self-hosted runner (ARM64 or x86_64) with:
  - At least 16GB RAM
  - 100GB+ free disk space
  - Privileged Docker container support

### Software Requirements

- Docker
- GitHub Actions (self-hosted runner)
- Armbian build tree at `/opt/armbian/build`

### Setting Up Armbian

```bash
# Clone Armbian build tree
git clone --depth 1 https://github.com/armbian/build.git /opt/armbian/build
cd /opt/armbian/build
./compile.sh prepare
```

## Quick Start

### 1. Clone Armclaw

```bash
git clone https://github.com/PetrouilFan/armclaw.git /opt/armclaw
cd /opt/armclaw
```

### 2. Configure Environment

```bash
cp armclaw.conf.example armclaw.conf
# Edit armclaw.conf with your settings
```

### 3. Build Docker Container

```bash
docker build -t armclaw-builder docker/
```

### 4. Run a Single Board Build

```bash
docker run --rm --privileged \
  -v /dev:/dev \
  -v $PWD:/armclaw \
  -v /cache/armclaw:/cache/armclaw \
  -v /opt/armbian/build:/opt/armbian/build \
  -e BOARD=rock64 \
  armclaw-builder \
  /armclaw/scripts/armclaw-build.sh rock64
```

## Board Discovery and Classification

### Discovering Boards

```bash
docker run --rm -v $PWD:/armclaw \
  -v /opt/armbian/build:/opt/armbian/build \
  armclaw-builder \
  /armclaw/scripts/discover-boards.sh
```

This parses Armbian's board configuration files and generates `manifests/boards.json`.

### Classifying Boards

```bash
docker run --rm -v $PWD:/armclaw \
  armclaw-builder \
  /armclaw/scripts/classify-boards.sh
```

Boards are classified into tiers:
- **tier1**: Stable, production-ready boards
- **tier2**: Default tier for boards until builds pass
- **tier3**: Work-in-progress, EOS, or TV box boards (excluded from default matrix)

## Manual Tier Overrides

Edit `config/tiers/tier-overrides.json` to manually set board tiers:

```json
{
  "overrides": {
    "rpi4b": "tier1",
    "rock64": "tier1",
    "odroidc2": "tier1"
  }
}
```

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `ARMBIAN_DIR` | `/opt/armbian/build` | Path to Armbian build tree |
| `ALARM_CACHE_DIR` | `/cache/armclaw/rootfs` | Cache for ALARM rootfs tarballs |
| `ARMBIAN_DEB_CACHE` | `/cache/armclaw/armbian-debs` | Cache for kernel debs |
| `WORK_DIR` | `/armclaw/work` | Working directory |
| `OUTPUT_DIR` | `/armclaw/output` | Output images directory |
| `MANIFESTS_DIR` | `/armclaw/manifests` | Build manifest directory |
| `GITHUB_API` | `https://api.github.com` | GitHub API endpoint |
| `GITHUB_OWNER` | `PetrouilFan` | GitHub owner |
| `GITHUB_REPO` | `armclaw` | GitHub repository |
| `ARMCLAW_FORCE` | `0` | Force build tier3 boards |
| `ARMCLAW_INCLUDE_TVBOX` | `0` | Include TV box boards |

## Setting Up GitHub Runner

1. Install GitHub Actions runner on your hardware
2. Add labels: `self-hosted,armclaw`
3. Configure the runner to use privileged Docker mode

### Runner Configuration

```yaml
# .github/workflows/build.yml reference
runs-on: [self-hosted, armclaw]
```

## Output Artifacts

Each successful build produces:

- `armclaw-<board>-<date>.img.xz` - Compressed disk image
- `armclaw-<board>-<date>.img.xz.sha256` - SHA256 checksum
- Manifest entry in `manifests/manifest.json`

## Directory Structure

```
armclaw/
├── scripts/
│   ├── armclaw-build.sh          # Main entrypoint
│   ├── armclaw-env.sh            # Environment configuration
│   ├── discover-boards.sh         # Board discovery
│   ├── classify-boards.sh        # Board classification
│   ├── build-armbian-image.sh    # Phase 1 + 2
│   ├── swap-rootfs.sh            # Rootfs replacement
│   ├── configure-rootfs-chroot.sh # Chroot configuration
│   ├── publish-release.sh        # GitHub release publishing
│   └── postinstall/              # Post-installation scripts
├── templates/                    # Configuration templates
├── config/                      # ALARM and tier configs
├── manifests/                   # Build manifests
├── docker/                      # Docker build files
└── .github/workflows/           # CI/CD workflows
```

## Troubleshooting

### binfmt_misc not enabled

```bash
# Enable binfmt_misc
mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc
update-binfmts --enable qemu-aarch64
update-binfmts --enable qemu-arm
```

### Loop device errors

Ensure the container runs with `--privileged` and has access to `/dev`.

### Build failures

Check `manifests/failed_builds.json` for error details. Common issues:
- Armbian board not supported
- Missing kernel dependencies
- Network issues downloading ALARM packages

## License

MIT License
