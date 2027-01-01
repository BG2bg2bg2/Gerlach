#!/bin/bash
# Films a creature in the landscape on this machine, without a graphics card. usage: film.sh OUTPUT_FOLDER [WIDTHxHEIGHT] [--tall]
# Leaves the pictures and events.txt in the folder; film_cut.py makes the video with sound.
cd "$(dirname "$0")/.." && D=$(realpath -m "$1"); S=${2:-960x540}; shift 2; mkdir -p "$D"
timeout 12000 ~/games/tools/render/run.sh $S ~/games/tools/godot.linuxbsd.editor.x86_64 --path engine/godot --audio-driver Dummy --resolution $S --fixed-fps 24 -- --look --only=none --film --preset=high --shot="$D" "$@" 2>&1 | grep -E "ERROR|FILM|LOOK|herd of|  [0-9.]* s:" | cut -c1-200 | head -60
ls "$D" | grep -c jpg || true
