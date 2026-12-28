#!/bin/sh
# Deliberately separate from the Observe installer. Run once per host after public launch.
set -eu
test "${1:-}" = --enable-public-updates
test "$(id -u)" = 0
cd "$(dirname "$0")"
command -v gh >/dev/null
gh attestation verify --help | grep -q -- '--source-ref'
test -s /etc/dockd-domain
test -s /etc/dockd/update-repository
test -x /opt/dockd/current/dockd
/opt/dockd/current/dockd self-update
install -m 644 dockd-update.service dockd-update.timer /etc/systemd/system/
touch /etc/dockd/public-updates
systemctl daemon-reload
systemctl enable --now dockd-update.timer
