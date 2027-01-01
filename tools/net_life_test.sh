#!/bin/bash
# Items, death and bags between a host, a guest who leaves and returns, and someone who joins late.
cd "$(dirname "$0")/.."
. tools/engine.sh; T=$(mktemp -d); P=${1:-24590}
run() { limit 90 "$G" --headless --path engine/godot -s tests/net_life.gd -- "$@" port=$P 2>&1 | grep -vE '^Godot|^$'; }
run role=host > $T/1 & sleep 2; run role=guest > $T/2 & sleep 8; run role=late > $T/3 & sleep 6; run role=back > $T/4 & wait
cat $T/1 $T/2 $T/3 $T/4
if [ "$(cat $T/[1234] | grep -c '^DONE .* 0$')" = 4 ] && ! grep -q ERROR $T/[1234]; then echo "PASS items and bags match between players, also after leaving and coming back"; rm -rf $T; else echo "FAIL"; rm -rf $T; exit 1; fi
