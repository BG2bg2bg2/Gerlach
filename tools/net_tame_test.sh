#!/bin/bash
# A guest tames, saddles and summons an animal in the world of a host.
cd "$(dirname "$0")/.."
. tools/engine.sh; T=$(mktemp -d); P=${1:-24660}
run() { limit 120 "$G" --headless --path engine/godot -s tests/net_tame.gd -- "$@" port=$P 2>&1 | grep -vE '^Godot|^$'; }
run role=host > $T/1 & sleep 2; run role=guest > $T/2 & wait
for f in 2 1; do grep -vE "GDScript|^ +(\[|at:)" $T/$f | uniq | cut -c1-250 | sed -n 1,24p; done
if [ "$(cat $T/[12] | grep -c '^DONE .* 0$')" = 2 ] && ! grep -q ERROR $T/[12]; then echo "PASS both players see the same tames"; rm -rf $T; else echo "FAIL"; rm -rf $T; exit 1; fi
