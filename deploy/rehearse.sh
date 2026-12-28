#!/bin/sh
# A disposable project on a hosted runner only. Never uses an existing stack.
set -eu
test "${GITHUB_ACTIONS:-}" = true
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
dir=$(mktemp -d)
stack="$dir/stacks-worker-a/proof"
mkdir -p "$stack"
export COMPOSE_PROJECT_NAME="bloodfleetproof${GITHUB_RUN_ID}x${GITHUB_RUN_ATTEMPT}"
proof() { docker compose -f "$stack/compose.yaml" "$@"; }
control() { ./blood-fleet "$@" --repo "$dir" --host worker-a --stack proof --db "$dir/proof.db" --apply; }
cat > "$stack/compose.yaml" <<'YAML'
services:
  app:
    image: alpine:3.21
    command: [sleep, "3600"]
    healthcheck:
      test: [CMD-SHELL, "grep -q ^3.21 /etc/alpine-release"]
      interval: 1s
      timeout: 2s
      retries: 3
YAML
trap 'proof down --timeout 1; rm -rf "$dir"' EXIT
proof up -d --wait
previous=$(docker inspect -f '{{.Image}}' "$(proof ps -q app)")
if BLOOD_FLEET_MODE=observe control stop app; then exit 1; fi
BLOOD_FLEET_MODE=operate control stop app
BLOOD_FLEET_MODE=operate control start app
BLOOD_FLEET_MODE=operate control restart app
if BLOOD_FLEET_MODE=operate control update; then exit 1; fi
sed -i 's/image: alpine:3.21/image: alpine:3.22/' "$stack/compose.yaml"
if BLOOD_FLEET_MODE=manage control update >"$dir/result"; then exit 1; fi
cat "$dir/result"
grep -q ROLLBACK "$dir/result"
test "$(docker inspect -f '{{.Image}}' "$(proof ps -q app)")" = "$previous"
BLOOD_FLEET_MODE=manage control rollback
test "$(docker inspect -f '{{.State.Health.Status}}' "$(proof ps -q app)")" = healthy
