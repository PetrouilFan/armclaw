FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    git build-essential bc bison flex \
    libssl-dev libncurses5-dev pkg-config \
    debootstrap qemu-user-static binfmt-support \
    parted kpartx dosfstools e2fsprogs \
    libarchive-tools xz-utils pv curl wget jq \
    u-boot-tools aria2 rsync cpio lsb-release \
    python3 python3-distutils sudo gnupg zip unzip \
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
    binutils-aarch64-linux-gnu binutils-arm-linux-gnueabihf \
    cloud-guest-utils \
  && rm -rf /var/lib/apt/lists/*

RUN update-binfmts --enable qemu-aarch64 || true
RUN update-binfmts --enable qemu-arm || true

WORKDIR /armclaw
ENTRYPOINT ["/armclaw/docker/entrypoint.sh"]
