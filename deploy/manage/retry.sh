#!/bin/sh
# Local Git, synthetic Docker commands. Only run inside an isolated hosted runner.
set -eu
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
sudo mkdir -p /mnt/shared
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
git init -q -b main "$d/origin"
git -C "$d/origin" -c user.name=test -c user.email=test@example.com commit --allow-empty -qm base
git clone -q "$d/origin" "$d/site"
mkdir -p "$d/origin/stacks/proof" "$d/bin"
echo 'services: {app: {image: alpine}}' > "$d/origin/stacks/proof/compose.yaml"
git -C "$d/origin" add .
git -C "$d/origin" -c user.name=test -c user.email=test@example.com commit -qm proof
printf '#!/bin/sh\nexit 0\n' > "$d/bin/findmnt"
printf '#!/bin/sh\n[ "$2" != up ] || test -f "$FIXTURE/ready"\n' > "$d/bin/docker"
chmod +x "$d/bin/"*
export PATH="$d/bin:$PATH" FIXTURE="$d" BLOOD_FLEET_MODE=manage
run_sync() { ./blood-fleet coordinate sync --repo "$d/site" --db "$d/state.db" --apply; }
if run_sync; then exit 1; fi
test -s "$d/state.db.pending"
test "$(git -C "$d/site" rev-parse HEAD)" = "$(git -C "$d/origin" rev-parse HEAD)"
touch "$d/ready" "$d/site/dirty"
if run_sync; then exit 1; fi
rm "$d/site/dirty"
run_sync
test ! -f "$d/state.db.pending"
./blood-fleet history --db "$d/state.db" | grep 'converged.*proof'
