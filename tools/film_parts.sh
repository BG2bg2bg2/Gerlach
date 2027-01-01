#!/bin/bash
# Draws a film of the raptor pack in many processes at once, each a part of it.
# usage: [ONLY="0 1 2"] film_parts.sh OUTPUT_FOLDER WIDTHxHEIGHT PICTURES PARTS [more options]
# Draws the parts that are missing (or only those in ONLY), all at the same time, and puts the film together once all are there.
# Every process works out the whole film from the start, so the parts fit together.
# Measured on the 32-core server at 1280x720: 4.2 s per picture with 8 processes, 5.7 s with 16, after 1 to 3 minutes of getting ready.
# Each process needs over 250 MB of memory. Background jobs of the agent may use 4 GB together, so 16 at once only work in the foreground.
cd "$(dirname "$0")/.." && D=$(realpath -m "$1"); S=$2; N=$3; P=$4; shift 4; mkdir -p "$D"; export D S N P; export MORE="$*"
part() { A=$((N * $1 / P)); B=$((N * ($1 + 1) / P)); [ "$(ls "$D/part$1" 2>/dev/null | grep -c jpg)" = $((B - A)) ] || bash tools/film.sh "$D/part$1" "$S" --raptors --from=$A --to=$B $MORE > "$D/part$1.log" 2>&1; }
export -f part
echo "${ONLY:-$(seq -s' ' 0 $((P - 1)))}" | tr ' ' '\n' | xargs -P 16 -I{} bash -c 'part {}'
HAVE=$(ls "$D"/part*/f*.jpg | wc -l); echo "$HAVE of $N pictures, $(grep -l ERROR "$D"/part*.log | wc -l) parts with errors"
[ "$HAVE" = "$N" ] || exit 1
ln -f "$D"/part*/f*.jpg "$D"; cp "$D/part0/events.txt" "$D"
for i in $(seq 1 $((P - 1))); do cmp "$D/part0/events.txt" "$D/part$i/events.txt"; done
