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
# The same play test and route with the 2.5D view on (view3d/), and the view's own checks.
timeout 180 "$HOME/godot/godot" --headless --path . --script tests/view3d_test.gd -- --view3d 2>&1 | tee /tmp/view3d_test.log
if grep -q "SCRIPT ERROR" /tmp/view3d_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/view3d_test.log
timeout 180 "$HOME/godot/godot" --headless --path . --script tests/play_test.gd -- --view3d 2>&1 | tee /tmp/play_test_3d.log
if grep -q "SCRIPT ERROR" /tmp/play_test_3d.log; then exit 1; fi
grep -q "^0 failed" /tmp/play_test_3d.log
timeout 180 "$HOME/godot/godot" --headless --fixed-fps 60 --path . --script tests/route_test.gd -- --view3d 2>&1 | tee /tmp/route_test_3d.log
if grep -q "SCRIPT ERROR" /tmp/route_test_3d.log; then exit 1; fi
grep -q "^0 failed" /tmp/route_test_3d.log
# The story (story/): the box, the opening, Kit, the statue, the pages, the gems and Corvin,
# without a view and with the shipped 2.5D view (view3d_v2/), which adds the Life Tree.
timeout 180 "$HOME/godot/godot" --headless --path . --script tests/story_test.gd 2>&1 | tee /tmp/story_test.log
if grep -q "SCRIPT ERROR" /tmp/story_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/story_test.log
timeout 180 "$HOME/godot/godot" --headless --path . --script tests/story_test.gd -- --view3d-v2 2>&1 | tee /tmp/story_test_v2.log
if grep -q "SCRIPT ERROR" /tmp/story_test_v2.log; then exit 1; fi
grep -q "^0 failed" /tmp/story_test_v2.log
# Dungeon 1: Rootstone Hollow (2D and 2.5D).
timeout 180 "$HOME/godot/godot" --headless --fixed-fps 60 --path . --script tests/dungeon_test.gd 2>&1 | tee /tmp/dungeon_test.log
if grep -q "SCRIPT ERROR" /tmp/dungeon_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/dungeon_test.log
timeout 180 "$HOME/godot/godot" --headless --fixed-fps 60 --path . --script tests/dungeon_test.gd -- --view3d-v2 2>&1 | tee /tmp/dungeon_test_v2.log
if grep -q "SCRIPT ERROR" /tmp/dungeon_test_v2.log; then exit 1; fi
grep -q "^0 failed" /tmp/dungeon_test_v2.log
# Headless agent playtesting harness (tools/game_state.gd + tools/agent_driver.gd).
timeout 180 "$HOME/godot/godot" --headless --fixed-fps 60 --path . --script tests/agent_driver_test.gd 2>&1 | tee /tmp/agent_driver_test.log
if grep -q "SCRIPT ERROR" /tmp/agent_driver_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/agent_driver_test.log
# Shield state & combat rules (game design/COMBAT.md).
timeout 180 "$HOME/godot/godot" --headless --fixed-fps 60 --path . --script tests/shield_test.gd 2>&1 | tee /tmp/shield_test.log
if grep -q "SCRIPT ERROR" /tmp/shield_test.log; then exit 1; fi
grep -q "^0 failed" /tmp/shield_test.log
# Two copies of the game play co-op together, like two phones on the same Wi-Fi.
tools/coop_test.sh
VIEW3D=1 tools/coop_test.sh
