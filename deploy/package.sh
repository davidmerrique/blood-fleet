#!/bin/sh
# Assemble a Linux x86-64 release from the native CI build or a cross-built ELF.
set -eu
cd "$(dirname "$0")/.."
binary=${1:-./blood-fleet}
file "$binary" | grep -Eq 'ELF 64-bit.*x86-64' || { echo 'Expected a Linux x86-64 ELF' >&2; exit 1; }
test -s assets/blood-fleet-ui.wasm
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/assets" "$stage/deploy" dist
cp "$binary" "$stage/blood-fleet"
cp assets/login.js assets/blood-dom.min.js assets/blood-fleet-ui.wasm "$stage/assets/"
cp deploy/*.service deploy/trial.yml "$stage/deploy/"
mkdir "$stage/deploy/observe" "$stage/deploy/manage" "$stage/deploy/public"
cp deploy/public/*.service deploy/public/*.timer deploy/public/*.sh "$stage/deploy/public/"
cp deploy/manage/*.service deploy/manage/*.timer deploy/manage/*.sh "$stage/deploy/manage/"
cp deploy/observe/*.service deploy/observe/*.yml "$stage/deploy/observe/"
sed -n 's/^priv const BUILD_VERSION: str = "\(v[0-9.]*\)".*/\1/p' self_update.blood > "$stage/VERSION"
test -s "$stage/VERSION"
cp README.md LICENSE THIRD-PARTY-NOTICES.md "$stage/"
(cd "$stage" && shasum -a 256 VERSION LICENSE THIRD-PARTY-NOTICES.md blood-fleet assets/* deploy/*.service deploy/*.yml deploy/observe/* deploy/manage/* deploy/public/* > SHA256SUMS)
COPYFILE_DISABLE=1 tar czf dist/blood-fleet-linux-x86_64.tar.gz -C "$stage" VERSION blood-fleet assets deploy README.md LICENSE THIRD-PARTY-NOTICES.md SHA256SUMS
(cd dist && shasum -a 256 blood-fleet-linux-x86_64.tar.gz > blood-fleet-linux-x86_64.tar.gz.sha256)
