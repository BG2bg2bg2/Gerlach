#!/bin/bash
# Copies the content into the engine project and runs the automatic checks.
set -e
cd "$(dirname "$0")/.."; . tools/engine.sh; P=engine/godot
bash tools/import.sh
limit 120 "$G" --headless --path $P -s tests/check_models.gd 2>&1 | grep MODEL; [ "${PIPESTATUS[0]}" = 0 ] || { echo "RESULT: the 3D models are not complete"; exit 1; }
OUT=$(mktemp); limit 120 "$G" --headless --path $P -s tests/run_tests.gd >"$OUT" 2>&1 && good=0 || good=1
cat "$OUT"; if grep -qE 'SCRIPT ERROR|Parse Error' "$OUT"; then echo "RESULT: the code has errors, see above"; good=1; fi
rm -f "$OUT"; exit $good
