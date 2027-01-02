#!/bin/bash
# Everything GitHub checks, on your own computer: content, rules, every time period starts, and a game between three players.
cd "$(dirname "$0")/.."; . tools/engine.sh; bad=0
bash tools/test.sh || bad=1
limit 280 "$G" --headless --path engine/godot -s tests/start_packs.gd 2>&1 | grep -E 'PACK|SCRIPT ERROR|ERROR: This' || true
[ "${PIPESTATUS[0]}" = 0 ] || bad=1
for who in tenontosaurus borealopelta sauroposeidon ouranosaurus; do
  limit 200 "$G" --headless --path engine/godot -s dev/${who}_check.gd 2>&1 | grep -E "FAIL|${who^^}|SCRIPT ERROR" || true
  [ "${PIPESTATUS[0]}" = 0 ] || bad=1
done
bash tools/net_life_test.sh | tail -2; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
for t in settings_test lair_test boss_test scene_test plant_eaters_test tame_test tame_menu_test abilities_test outdoor_test; do limit 420 "$G" --headless --path engine/godot -s tests/$t.gd 2>&1 | grep -E '^FAIL|SCRIPT ERROR|ALL GOOD|PROBLEMS' || true; [ "${PIPESTATUS[0]}" = 0 ] || bad=1; done
bash tools/net_boss_test.sh | tail -1; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
bash tools/net_tame_test.sh | tail -1; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
bash tools/net_scene_test.sh | tail -1; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
bash tools/net_build_test.sh | tail -1; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
bash tools/build_test.sh | grep -E '^FAIL|BUILD TEST|^FRAME|SCRIPT ERROR'; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
if command -v python3 >/dev/null 2>&1 && python3 -c 1 2>/dev/null; then bash tools/update_test.sh | tail -1; [ "${PIPESTATUS[0]}" = 0 ] || bad=1; fi
if [ $bad = 0 ]; then echo "ALL CHECKS PASSED"; else echo "SOMETHING IS BROKEN, see above"; fi
exit $bad
