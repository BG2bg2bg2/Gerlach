#!/bin/bash
# Films a creature in the landscape on this machine, without a graphics card. usage: film.sh OUTPUT.mp4 [preset]
cd "$(dirname "$0")/.." && O=$(realpath -m "$1"); P=${2:-high}; D=$(mktemp -d)
timeout 3000 ~/games/tools/render/run.sh 960x540 ~/games/tools/godot.linuxbsd.editor.x86_64 --path engine/godot --audio-driver Dummy --resolution 960x540 --fixed-fps 24 -- --look --only=none --film --preset=$P --shot="$D" 2>&1 | grep -E "ERROR|FILM|LOOK" | cut -c1-200 | head -12
ls "$D"/f*.jpg >/dev/null 2>&1 && ffmpeg -loglevel error -y -framerate 24 -i "$D/f%04d.jpg" -c:v libx264 -crf 19 -pix_fmt yuv420p -movflags +faststart "$O" && ls -la "$O"; [ -n "$KEEP" ] && echo "$D" || rm -rf "$D"
