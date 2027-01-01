#!/bin/bash
# Starts the game from this folder. usage: play.sh [--pack=late_triassic] [other game options]
cd "$(dirname "$0")/.."; . tools/engine.sh
bash tools/import.sh
exec "$G" --path engine/godot -- "$@"
