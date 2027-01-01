#!/bin/bash
# Takes the comparison photos on this machine without a graphics card. usage: look.sh OUTPUT_FOLDER [preset] [game options]
cd "$(dirname "$0")/.." && mkdir -p "$1" && O=$(realpath "$1"); P=${2:-medium}; shift 2
timeout 580 ~/games/tools/render/run.sh 1280x720 ~/games/tools/godot.linuxbsd.editor.x86_64 --path engine/godot --audio-driver Dummy --resolution 1280x720 -- --look --preset=$P --shot="$O" "$@" 2>&1 | grep -vE '^Godot|^Vulkan|^$' | cut -c1-250 | head -40
