#!/bin/sh
set -eu

export PATH="$HOME/.blood/bin:/opt/homebrew/opt/lld/bin:/opt/homebrew/opt/llvm/bin:$PATH"
mkdir -p assets

echo "==> Building blood-fleet-ui.wasm (freestanding wasm32-unknown-unknown)"
blood build blood_fleet_ui.root -o assets/blood-fleet-ui.wasm --emit cdylib --target wasm32-unknown-unknown --opt z

echo "==> Building blood-fleet native binary"
blood build blood_fleet.main -o ./blood-fleet

ls -lh ./blood-fleet assets/blood-fleet-ui.wasm assets/blood-dom.min.js
