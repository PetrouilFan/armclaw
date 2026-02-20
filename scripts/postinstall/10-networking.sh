#!/bin/bash
set -euo pipefail

echo "Running 10-networking.sh postinstall"

systemctl enable systemd-networkd
systemctl enable systemd-resolved

mkdir -p /etc/systemd/network

cat > /etc/systemd/network/20-wired.network << 'EOF'
[Match]
Name=eth*

[Network]
DHCP=yes
IPv6AcceptRA=yes
EOF

if [ -L /etc/resolv.conf ]; then
    rm -f /etc/resolv.conf
fi
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

echo "10-networking.sh complete"
