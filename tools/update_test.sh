#!/bin/bash
# Checks the automatic updates with a pretend download page on this computer.
cd "$(dirname "$0")/.."; . tools/engine.sh; PY=python3; python3 -c 1 2>/dev/null || PY=python; T=$(mktemp -d); mkdir -p $T/web $T/game; bad=0
head -c 200000 /dev/urandom > $T/new.exe; mkdir $T/DinoSpaceGame; cp $T/new.exe $T/DinoSpaceGame/DinoSpaceGame.exe; (cd $T && $PY -m zipfile -c web/good.zip DinoSpaceGame)
head -c 5000 $T/web/good.zip > $T/web/half.zip; SUM=$(sha256sum $T/web/good.zip | cut -d' ' -f1); P=24811
info() { echo "{\"version\": $1, \"terrain\": $2, \"zip\": \"http://127.0.0.1:$P/$3\", \"sha256\": \"$SUM\"}" > $T/web/stable.json; }
(cd $T/web && exec $PY -m http.server $P --bind 127.0.0.1 >/dev/null 2>&1) & WEB=$!; sleep 1; TERRAIN=$(grep -oE 'TERRAIN_VERSION: int = [0-9]+' engine/godot/world/planet_world.gd | grep -oE '[0-9]+$')
try() { echo old > $T/game/Game.exe; rm -f $T/game/Game.exe.*; limit 60 "$G" --headless --path engine/godot -s tests/update_test.gd -- "http://127.0.0.1:$P/${3:-stable.json}" "$T/game/Game.exe" $2 > $T/out 2>&1; }
want() { if [ "$2" = "$3" ]; then echo "  ok   $1"; else echo "  FAIL $1"; grep -E 'NEWS|READY|PLACED|ERROR' $T/out; bad=1; fi; }
same() { cmp -s $T/game/Game.exe $T/new.exe && echo new || echo old; }
info 99 $TERRAIN good.zip; try x; want "a new version is installed" "$(same)" new; want "the old one is kept until the next start" "$(cat $T/game/Game.exe.old 2>/dev/null)" old
info 1 $TERRAIN good.zip; try x; want "an older version is ignored" "$(same)" old
info 99 $TERRAIN half.zip; try x; want "a damaged download is not installed" "$(same) $(ls $T/game | wc -l)" "old 1"
info 99 999 good.zip; try x; want "new ground is not installed without asking" "$(same)" old; want "but the player is told" "$(grep -c 'will NOT open' $T/out)" 1
try x yes; want "new ground is installed after saying yes" "$(same)" new
try x "" nothing.json; want "no download page: nothing happens" "$(same)" old
# The real thing: a program that is running right now replaces itself.
cp "$G" $T/game/Run.exe; info 99 $TERRAIN good.zip; limit 90 $T/game/Run.exe --headless --path engine/godot -s tests/update_test.gd -- "http://127.0.0.1:$P/stable.json" "$T/game/Run.exe" > $T/out 2>&1
want "a running program replaces itself" "$(cmp -s $T/game/Run.exe $T/new.exe && echo new || echo old) $([ -f $T/game/Run.exe.old ] && echo kept)" "new kept"
kill $WEB; sleep 1; rm -rf $T; [ $bad = 0 ] && echo "UPDATE ALL GOOD" || echo "UPDATE PROBLEMS"; exit $bad
