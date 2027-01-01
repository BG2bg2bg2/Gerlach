#!/bin/bash
# Five minutes of raptor life at five places on the planet.
cd "$(dirname "$0")/.."
. tools/engine.sh
limit 550 "$G" --headless --path engine/godot -s tests/herd.gd 2>&1
