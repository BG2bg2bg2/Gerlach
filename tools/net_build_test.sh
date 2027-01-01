#!/bin/bash
# Building between a host, a guest who builds, and a player who joins late: everyone sees the same base.
cd "$(dirname "$0")/.."
. tools/engine.sh; T=$(mktemp -d); P=${1:-24610}
run() { limit 90 "$G" --headless --path engine/godot -s tests/net_build.gd -- "$@" port=$P 2>&1 | grep -vE '^Godot|^$'; }
run role=host > $T/1 & sleep 2; run role=guest > $T/2 & sleep 14; run role=late > $T/3 & wait
cat $T/1 $T/2 $T/3
same=$(grep -h '^BASES' $T/[123] | awk '{print $3}' | sort -u | wc -l)
if [ "$(cat $T/[123] | grep -c '^DONE .* 0$')" = 3 ] && [ "$same" = 1 ] && ! grep -q 'SCRIPT ERROR' $T/[123]; then echo "PASS all three see the same base, built and taken down by the rules"; rm -rf $T; else echo "FAIL"; rm -rf $T; exit 1; fi
