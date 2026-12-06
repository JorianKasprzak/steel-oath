#!/usr/bin/env bash
# Headless combat tests. Godot 4.7.2 or newer 4.7.x.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT:-godot}"
"$GODOT_BIN" --headless --path "$ROOT" --import
"$GODOT_BIN" --headless --path "$ROOT" -s res://tests/test_runner.gd
