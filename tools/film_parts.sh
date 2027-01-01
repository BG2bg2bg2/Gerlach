#!/bin/bash
# Draws a film of the raptor pack in many processes at once, each a part of it. usage: film_parts.sh OUTPUT_FOLDER WIDTHxHEIGHT PICTURES PROCESSES [more options]
# Every process works out the whole film from the start, so the parts fit together.
# Measured on the 32-core server at 1280x720: 4.2 s per picture with 8 processes, 5.7 s with 16, after 1 to 3 minutes of getting ready.
cd "$(dirname "$0")/.." && D=$(realpath -m "$1"); S=$2; N=$3; P=$4; shift 4; mkdir -p "$D"; export D S N P; export MORE="$*"
part() { A=$((N * $1 / P)); B=$((N * ($1 + 1) / P)); bash tools/film.sh "$D/part$1" "$S" --raptors --from=$A --to=$B $MORE > "$D/part$1.log" 2>&1; }
export -f part
seq 0 $((P - 1)) | xargs -P "$P" -I{} bash -c 'part {}'
# A part that failed is drawn again, once.
for i in $(seq 0 $((P - 1))); do [ "$(ls "$D/part$i" | grep -c jpg)" = $((N * (i + 1) / P - N * i / P)) ] || part $i; done
mv "$D"/part*/f*.jpg "$D"; cp "$D/part0/events.txt" "$D"; cmp_bad=0; for i in $(seq 1 $((P - 1))); do cmp -s "$D/part0/events.txt" "$D/part$i/events.txt" || cmp_bad=$((cmp_bad + 1)); done
echo "$(ls "$D" | grep -c 'f.*jpg') of $N pictures, $cmp_bad parts with other events, $(grep -l ERROR "$D"/part*.log | wc -l) parts with errors"
