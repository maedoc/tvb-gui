#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GUI_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
WEB_DIR="$GUI_DIR/web"

if [[ ! -f "$WEB_DIR/public/wasm/tvb_studio_wasm.wasm" ]]; then
  echo "==> WASM binary missing; running packaging/build_wasm.sh first..."
  "$SCRIPT_DIR/build_wasm.sh"
fi

cd "$WEB_DIR"
if [[ ! -d node_modules ]]; then
  if [[ -f package-lock.json ]]; then
    npm ci
  else
    npm install
  fi
fi

npm run build
touch "$WEB_DIR/dist/.nojekyll"
echo "==> Built Web SPA in $WEB_DIR/dist"
