#!/bin/bash
# Builds one Windows .exe that needs no installation.
set -e
cd "$(dirname "$0")/.."
. tools/engine.sh
[ -n "$TEMPLATE" ] || { echo "Run tools/setup.sh build first."; exit 1; }
mkdir -p build; bash tools/import.sh
# The place of the build template differs per computer, so it is only filled in while building.
cp engine/godot/export_presets.cfg build/presets.bak; trap 'cp build/presets.bak engine/godot/export_presets.cfg' EXIT
sed -i "s#^custom_template/release=.*#custom_template/release=\"$TEMPLATE\"#" engine/godot/export_presets.cfg
"$G" --headless --path engine/godot --export-release Windows "$PWD/build/DinoSpaceGame.exe" 2>&1 | grep -iE 'error|warn' || true
ls -la build/DinoSpaceGame.exe
