#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
# First run on a clean checkout: build the script class cache and import assets.
"$GODOT_BIN" --headless --path "$ROOT" --import >/dev/null
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/run_tests.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/ui_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/battle_ui_smoke.gd
