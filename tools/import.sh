#!/bin/bash
# Copies all content into the engine project and lets the engine read it. The others call this: test, play and build.
cd "$(dirname "$0")/.."; . tools/engine.sh; P=engine/godot; LOG=$(mktemp)
bash tools/prepare.sh || exit 1
limit 120 "$G" --headless --path $P -s dev/unpack_models.gd >"$LOG" 2>&1; new=$(grep -c '^Unpacked' "$LOG")
# New pictures go in first. Models that were read without them have to be read again.
if [ "$new" -gt 0 ]; then rm -f $P/.godot/imported/*.glb-*; limit 900 "$G" --headless --path $P --import >/dev/null 2>&1; rm -f $P/.godot/imported/*.glb-*; fi
limit 900 "$G" --headless --path $P --import >"$LOG" 2>&1 || true
grep -E 'SCRIPT ERROR|Parse Error|ERROR:' "$LOG" || true; rm -f "$LOG"
