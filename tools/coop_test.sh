#!/usr/bin/env bash
# Runs two copies of the game on this computer and has them play co-op together,
# like two phones on the same Wi-Fi. Each copy prints its checks; this fails if any does.
set -uo pipefail
cd "$(dirname "$0")/.."
godot="$HOME/godot/godot"
log=/tmp/coop_test
rm -f "$log".*.log
# VIEW3D=1 runs both copies with the 2.5D view on (view3d/).
part() { timeout 90 "$godot" --headless --path . --script tests/coop_test.gd -- "$1" ${VIEW3D:+--view3d} >"$log.$1.log" 2>&1; }

part host & host=$!
sleep 1
part join
part badjoin
wait "$host"
cat "$log".host.log "$log".join.log "$log".badjoin.log | grep -E "^(PASS|FAIL)|SCRIPT ERROR|failed$"
for role in host join badjoin; do
  if grep -q "SCRIPT ERROR" "$log.$role.log" || ! grep -q "^$role: 0 failed" "$log.$role.log"; then
    echo "co-op $role failed; full log in $log.$role.log"
    exit 1
  fi
done
echo "co-op${VIEW3D:+ with the 2.5D view}: 0 failed"
