#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GUI_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="${TVB_WASM_BUILD_DIR:-$GUI_DIR/build-wasm}"
OUT_DIR="${TVB_WASM_OUT_DIR:-$GUI_DIR/web/public/wasm}"

if ! command -v emcmake >/dev/null 2>&1; then
  echo "ERROR: emcmake not found in PATH (activate emsdk first)." >&2
  exit 1
fi
if ! command -v ninja >/dev/null 2>&1; then
  echo "ERROR: ninja not found in PATH." >&2
  exit 1
fi
NODE_BIN="${NODE_BIN:-$(command -v node || true)}"
if [[ -z "$NODE_BIN" ]]; then
  echo "ERROR: node not found in PATH (needed as CMAKE_CROSSCOMPILING_EMULATOR for HDF5 codegen)." >&2
  exit 1
fi

PYTHON_BIN="${PYTHON3_BIN:-}"
if [[ -z "$PYTHON_BIN" ]]; then
  for cand in \
    "$(command -v python3 2>/dev/null || true)" \
    /opt/homebrew/bin/python3 \
    /opt/homebrew/bin/python3.* \
    /usr/local/bin/python3; do
    if [[ -n "$cand" && -x "$cand" ]] && "$cand" -c "import numpy" >/dev/null 2>&1; then
      PYTHON_BIN="$cand"
      break
    fi
  done
fi
if [[ -z "$PYTHON_BIN" ]]; then
  echo "ERROR: python3 with numpy is required for dfungen.py (set PYTHON3_BIN)." >&2
  exit 1
fi
echo "==> Using Python with numpy: $PYTHON_BIN"
export EMSDK_PYTHON="$PYTHON_BIN"
export PATH="$(dirname "$PYTHON_BIN"):$PATH"
echo "==> Using emcc: $(emcc --version | head -n 1)"

EXTRA_CMAKE_ARGS=()
LOCAL_DEPS_CACHE=""
for cand_cache in \
  "${TVB_DEPS_CACHE_DIR:-}" \
  "$GUI_DIR/build-macos/_deps"; do
  if [[ -n "$cand_cache" && -d "$cand_cache" ]]; then
    LOCAL_DEPS_CACHE="$cand_cache"
    break
  fi
done

if [[ -n "$LOCAL_DEPS_CACHE" ]]; then
  echo "==> Reusing cached FetchContent sources from: $LOCAL_DEPS_CACHE"
  [[ -d "$LOCAL_DEPS_CACHE/sqlite3_amalgamation-src" ]] && EXTRA_CMAKE_ARGS+=("-DFETCHCONTENT_SOURCE_DIR_SQLITE3_AMALGAMATION=$LOCAL_DEPS_CACHE/sqlite3_amalgamation-src")
  [[ -d "$LOCAL_DEPS_CACHE/miniz_src-src" ]] && EXTRA_CMAKE_ARGS+=("-DFETCHCONTENT_SOURCE_DIR_MINIZ_SRC=$LOCAL_DEPS_CACHE/miniz_src-src")
  [[ -d "$LOCAL_DEPS_CACHE/nlohmann_json-src" ]] && EXTRA_CMAKE_ARGS+=("-DFETCHCONTENT_SOURCE_DIR_NLOHMANN_JSON=$LOCAL_DEPS_CACHE/nlohmann_json-src")
  [[ -d "$LOCAL_DEPS_CACHE/hdf5_src-src" ]] && EXTRA_CMAKE_ARGS+=("-DFETCHCONTENT_SOURCE_DIR_HDF5_SRC=$LOCAL_DEPS_CACHE/hdf5_src-src")
fi

emcmake cmake -S "$GUI_DIR" -B "$BUILD_DIR" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DPython3_EXECUTABLE="$PYTHON_BIN" \
  -DCMAKE_CROSSCOMPILING_EMULATOR="$NODE_BIN" \
  -DTVB_BUILD_GUI=OFF \
  -DTVB_BUILD_TUI=OFF \
  -DTVB_GUI_BUILD_TESTS=OFF \
  -DTVB_CPP_MULTI_ISA=OFF \
  -DTVB_ENABLE_VULKAN_SWEEP=OFF \
  -DTVB_BUILD_WASM=ON \
  "${EXTRA_CMAKE_ARGS[@]}"

cmake --build "$BUILD_DIR" --target tvb_studio_wasm -j

mkdir -p "$OUT_DIR"
cp "$BUILD_DIR/tvb_studio_wasm.js" "$OUT_DIR/tvb_studio_wasm.js"
cp "$BUILD_DIR/tvb_studio_wasm.wasm" "$OUT_DIR/tvb_studio_wasm.wasm"

RAW_BYTES=$(wc -c < "$OUT_DIR/tvb_studio_wasm.wasm" | tr -d ' ')
GZIP_BYTES=$(gzip -c -9 "$OUT_DIR/tvb_studio_wasm.wasm" | wc -c | tr -d ' ')
JS_BYTES=$(wc -c < "$OUT_DIR/tvb_studio_wasm.js" | tr -d ' ')
echo "==> Built WebAssembly bundle in $OUT_DIR:"
echo "    tvb_studio_wasm.js   : ${JS_BYTES} bytes"
echo "    tvb_studio_wasm.wasm : ${RAW_BYTES} bytes (gzip -9: ${GZIP_BYTES} bytes)"
