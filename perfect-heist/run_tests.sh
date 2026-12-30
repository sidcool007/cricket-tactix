#!/usr/bin/env bash
# Runs the headless test suite. Needs Godot 4.3+ (set GODOT=/path/to/godot, or have `godot` on PATH).
set -euo pipefail
cd "$(dirname "$0")"
exec "${GODOT:-godot}" --headless --path . -s res://tests/run_tests.gd
