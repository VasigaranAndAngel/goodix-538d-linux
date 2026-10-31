#!/bin/sh
# Install the read-only resume presence check, udev rule, and systemd unit.
# Run from the repository root as root:
#     sudo packaging/install-system-files.sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "run as root (sudo $0)" >&2
    exit 1
fi

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=$(dirname "$HERE")
DEST=/usr/local/lib/goodix-538d

install -d -m 0755 "$DEST"
install -m 0755 "$REPO/packaging/goodix-538d-resume.sh" "$DEST/goodix-538d-resume.sh"

install -d -m 0755 /etc/systemd/system
install -m 0644 "$REPO/packaging/goodix-538d-resume.service" \
    /etc/systemd/system/goodix-538d-resume.service
install -d -m 0755 /etc/udev/rules.d
install -m 0644 "$REPO/packaging/99-fingerprint-goodix.rules" \
    /etc/udev/rules.d/99-fingerprint-goodix.rules

systemctl daemon-reload
systemctl enable --now goodix-538d-resume.service
udevadm control --reload-rules
udevadm trigger --subsystem-match=usb --attr-match=idVendor=27c6 || true

echo "installed:"
echo "  $DEST/goodix-538d-resume.sh"
echo "  /etc/systemd/system/goodix-538d-resume.service"
echo "  /etc/udev/rules.d/99-fingerprint-goodix.rules"
