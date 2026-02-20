#!/bin/bash
set -euo pipefail

echo "Running 00-base.sh postinstall"

echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf

ln -sf /usr/share/zoneinfo/UTC /etc/localtime

pacman-key --init
pacman-key --populate archlinuxarm

if [ -f /armclaw/pacman.conf ]; then
    install -m644 /armclaw/pacman.conf /etc/pacman.conf
fi

if [ -f /armclaw/mirrorlist ]; then
    install -m644 /armclaw/mirrorlist /etc/pacman.d/mirrorlist
fi

pacman -Syu --noconfirm

pacman -S --noconfirm \
    base base-devel \
    systemd \
    systemd-networkd \
    openssh sudo vim less htop \
    cloud-guest-utils

echo "00-base.sh complete"
