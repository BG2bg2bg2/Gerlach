#!/bin/bash
# Zips the Windows build with its instructions and licenses: build/DinoSpaceGame-vNN.zip
set -e
cd "$(dirname "$0")/.."
V=$(grep -oE '^config/version="[0-9]+"' engine/godot/project.godot | grep -oE '[0-9]+')
rm -rf build/pack/DinoSpaceGame; mkdir -p build/pack/DinoSpaceGame; cp release/*.txt build/DinoSpaceGame.exe build/pack/DinoSpaceGame/
rm -f "build/DinoSpaceGame-v$V.zip"; (cd build/pack && python3 -m zipfile -c "../DinoSpaceGame-v$V.zip" DinoSpaceGame)
ls -la "build/DinoSpaceGame-v$V.zip"
