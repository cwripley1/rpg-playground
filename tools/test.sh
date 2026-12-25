#!/usr/bin/env bash
# Loads the project and plays through it without a screen.
set -euo pipefail
cd "$(dirname "$0")/.."
"$HOME/godot/godot" --headless --path . --import
timeout 180 "$HOME/godot/godot" --headless --path . --script tests/play_test.gd 2>&1 | tee /tmp/play_test.log
# Godot can report a script error and still exit normally, so look for those too.
if grep -q "SCRIPT ERROR" /tmp/play_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/play_test.log
# Plays the whole game from a new save to the win. --fixed-fps runs it faster than real time.
timeout 180 "$HOME/godot/godot" --headless --fixed-fps 60 --path . --script tests/route_test.gd 2>&1 | tee /tmp/route_test.log
if grep -q "SCRIPT ERROR" /tmp/route_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/route_test.log
# Two copies of the game play co-op together, like two phones on the same Wi-Fi.
tools/coop_test.sh
