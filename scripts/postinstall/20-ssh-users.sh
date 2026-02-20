#!/bin/bash
set -euo pipefail

echo "Running 20-ssh-users.sh postinstall"

echo "root:alarm" | chpasswd

if ! id alarm &>/dev/null; then
    useradd -m -G wheel -s /bin/bash alarm
fi

echo "alarm:alarm" | chpasswd

mkdir -p /etc/sudoers.d
echo "%wheel ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel

systemctl enable sshd

echo "20-ssh-users.sh complete"
