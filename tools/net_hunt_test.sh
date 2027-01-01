#!/bin/bash
# A host and a guest on the other side of the planet, with a raptor hunting the guest.
cd "$(dirname "$0")/.."
. tools/engine.sh; T=$(mktemp -d); P=${1:-24610}
run() { limit 100 "$G" --headless --path engine/godot -s tests/net_hunt.gd -- "$@" port=$P 2>&1 | grep -vE '^Godot|^$'; }
run role=host > $T/1 & sleep 2; run role=guest > $T/2 & wait
cat $T/1 $T/2 | cut -c1-250 | sed -n 1,60p
if [ "$(cat $T/[12] | grep -c '^DONE .* 0$')" = 2 ] && ! grep -q ERROR $T/[12]; then echo "PASS both players see the same hunt"; rm -rf $T; else echo "FAIL"; rm -rf $T; exit 1; fi
