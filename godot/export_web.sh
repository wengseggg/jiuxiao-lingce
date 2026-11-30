#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path "$ROOT" --import
mkdir -p "$ROOT/build/web"
"$GODOT_BIN" --headless --path "$ROOT" --export-release "Web" "$ROOT/build/web/index.html"
cp "$ROOT/tools/coi-serviceworker.js" "$ROOT/build/web/coi-serviceworker.js"
cp "$ROOT/tools/coi-boot.js" "$ROOT/build/web/coi-boot.js"
python3 "$ROOT/tools/postprocess_web.py"
echo "Web build: $ROOT/build/web/index.html"
