#!/bin/sh
set -eu

export PATH="$HOME/.blood/bin:/opt/homebrew/opt/lld/bin:/opt/homebrew/opt/llvm/bin:$PATH"
mkdir -p assets

echo "==> Building dockd-ui.wasm (freestanding wasm32-unknown-unknown)"
blood build dockd_ui.root -o assets/dockd-ui.wasm --emit cdylib --target wasm32-unknown-unknown --opt z

echo "==> Building dockd native binary"
blood build dockd.main -o ./dockd

ls -lh ./dockd assets/dockd-ui.wasm assets/blood-dom.min.js
