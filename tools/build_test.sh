#!/bin/bash
# Builds a small house with only the mouse and Q, lives in it, saves, and checks it again after a restart.
cd "$(dirname "$0")/.."; . tools/engine.sh; bad=0
for phase in 1 2; do
  limit 300 "$G" --headless --path engine/godot -s tests/build_test.gd -- "$@" phase=$phase 2>&1 | grep -E '^ok|^FAIL|^     |BUILD TEST|^FRAME|SCRIPT ERROR|ERROR: ' || true
  [ "${PIPESTATUS[0]}" = 0 ] || bad=1
done
exit $bad
