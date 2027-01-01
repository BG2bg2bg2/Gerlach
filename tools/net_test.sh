#!/bin/bash
# A host and two joining players (one late) dig the same spot. All checksums must match.
cd "$(dirname "$0")/.."
. tools/engine.sh
T=$(mktemp -d); bad=0
for kind in flat round; do
  run() { limit 90 "$G" --headless --path engine/godot -s tests/net_peer.gd -- "$@" 2>&1 | grep -vE '^Godot|^$'; }
  run role=host name=host kind=$kind digs=60 > $T/1 & sleep 2
  run role=join name=early digs=50 > $T/2 & sleep 4
  run role=join name=late digs=40 > $T/3 & wait
  cat $T/1 $T/2 $T/3
  n=$(grep -h '^CHECK' $T/[123] | wc -l); u=$(grep -ho 'digs=[0-9]*' $T/[123] | sort -u | wc -l); c=$(grep -ho 'checksum=.*' $T/[123] | sort -u | wc -l)
  d=$(grep -ho 'digs=[0-9]*' $T/1 | tr -dc 0-9); r=$(grep -ho 'refused=[0-9]*' $T/[123] | awk -F= '{s+=$2} END{print s}')
  if [ "$n" = 3 ] && [ "$u" = 1 ] && [ "$c" = 1 ] && [ $((d + r)) = 150 ]; then echo "PASS $kind: three players match ($d digs applied, $r correctly refused)"; else echo "FAIL $kind"; bad=1; fi
done
rm -rf $T; exit $bad
