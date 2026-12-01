#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
# First run on a clean checkout: build the script class cache and import assets.
"$GODOT_BIN" --headless --path "$ROOT" --import >/dev/null
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/run_tests.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/minghe_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/ui_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/battle_ui_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/settings_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/gallery_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/trial_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/handtrap_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/spell_parity_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/monster_effects_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/remaining_effects_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/home_smoke.gd
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/main_smoke.gd
