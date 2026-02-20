#!/bin/bash
set -euo pipefail

echo "Running 30-firstboot.sh postinstall"

mkdir -p /etc/systemd/system

cat > /etc/systemd/system/armclaw-firstboot.service << 'EOF'
[Unit]
Description=Armclaw First Boot - Expand Root Filesystem
DefaultDependencies=no
After=local-fs-pre.target
Before=local-fs.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/armclaw-firstboot.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

cat > /usr/local/bin/armclaw-firstboot.sh << 'EOF'
#!/bin/bash
set -euo pipefail

ROOT_DEV=$(findmnt / -o SOURCE -n)
ROOT_PART=$(echo "$ROOT_DEV" | sed 's|/dev/||' | sed 's|p||')
ROOT_DISK="/dev/${ROOT_PART%p*}"
PART_NUM="${ROOT_PART##*p}"

if [ -b "$ROOT_DISK" ] && [ -n "$PART_NUM" ]; then
    growpart "$ROOT_DISK" "$PART_NUM" 2>/dev/null || true
    resize2fs "$ROOT_DEV" 2>/dev/null || true
fi

systemctl disable armclaw-firstboot.service
rm -f /etc/systemd/system/armclaw-firstboot.service
rm -f /usr/local/bin/armclaw-firstboot.sh
EOF

chmod +x /usr/local/bin/armclaw-firstboot.sh
systemctl enable armclaw-firstboot.service

echo "30-firstboot.sh complete"
