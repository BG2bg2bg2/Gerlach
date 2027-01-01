#!/bin/bash
# Copies the shared content, all time periods and the art into the engine project. Never edit the copies in engine/godot/shared.
set -e
cd "$(dirname "$0")/.."; P=engine/godot
rm -rf $P/shared; mkdir -p $P/shared/worlds $P/art/models $P/art/sounds
cp -r data spec $P/shared/
for d in worlds/*/; do
  id=$(basename "$d"); [ -f "$d/world.json" ] || continue
  mkdir -p "$P/shared/worlds/$id"; cp "$d/world.json" "$P/shared/worlds/$id/"; if [ -d "$d/data" ]; then cp -r "$d/data" "$P/shared/worlds/$id/"; fi
  if ls "$d"art/sounds/*.ogg >/dev/null 2>&1; then cp -u "$d"art/sounds/*.ogg $P/art/sounds/; fi
  if ls "$d"art/models/*.glb >/dev/null 2>&1; then cp -u "$d"art/models/*.glb $P/art/models/; fi
done
cp -u art/sounds/*.ogg $P/art/sounds/; cp art/textures/*.png $P/art/; cp -u art/models/*.glb $P/art/models/
