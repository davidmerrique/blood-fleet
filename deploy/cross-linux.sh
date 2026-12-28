#!/bin/sh
# macOS arm64 to Linux x86-64. Blood emits objects through Clang. Zig supplies
# a glibc 2.36 sysroot and the linker without installing Linux libraries globally.
set -eu
cd "$(dirname "$0")/.."
export PATH="$HOME/.blood/bin:/opt/homebrew/opt/llvm/bin:/opt/homebrew/opt/lld/bin:$PATH"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
uv pip install --target "$stage/zig" ziglang==0.14.1
cat > "$stage/clang" <<'DRIVER'
#!/bin/bash
for arg in "$@"; do
  case "$arg" in -c|--version) exec clang "$@";; esac
done
args=()
for arg in "$@"; do
  case "$arg" in
    --|--ld-path=*|-Wl,--icf=*|-Wl,-z,nopack-relative-relocs|-Wl,--push-state|-Wl,--pop-state|-Wl,--no-dependent-libraries|-march=*|--target=*|-fuse-ld=*) ;;
    *) args+=("$arg");;
  esac
done
exec "$(dirname "$0")/zig/ziglang/zig" cc -target x86_64-linux-gnu.2.36 "${args[@]}"
DRIVER
chmod 700 "$stage/clang"
blood pkg fetch
mkdir -p assets
blood build blood_fleet_ui.root --frozen -o assets/blood-fleet-ui.wasm --emit cdylib --target wasm32-unknown-unknown --opt z
BLOOD_CC="$stage/clang" blood build blood_fleet.main --frozen --target x86_64-unknown-linux-gnu -o "$stage/blood-fleet"
sh deploy/package.sh "$stage/blood-fleet"
