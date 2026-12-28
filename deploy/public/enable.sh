#!/bin/sh
# Deliberately separate from the Observe installer. Run once per host after public launch.
set -eu
test "${1:-}" = --enable-public-updates
test "$(id -u)" = 0
cd "$(dirname "$0")"
command -v gh >/dev/null
gh attestation verify --help | grep -q -- '--source-ref'
test -s /etc/blood-fleet-domain
test -s /etc/blood-fleet/update-repository
test -x /opt/blood-fleet/current/blood-fleet
/opt/blood-fleet/current/blood-fleet self-update
install -m 644 blood-fleet-update.service blood-fleet-update.timer /etc/systemd/system/
touch /etc/blood-fleet/public-updates
systemctl daemon-reload
systemctl enable --now blood-fleet-update.timer
