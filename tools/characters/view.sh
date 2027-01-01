#!/bin/bash
# Pictures of a model file without a graphics card. usage: view.sh MODEL.glb|man:walk,woman:run OUTPUT.png VIEWS [WIDTHxHEIGHT]   (views: see engine/godot/dev/model_view.gd)
cd "$(dirname "$0")/../.." && S=${4:-600x900}; M=$1; [ -f "$1" ] && M=$(realpath "$1")
timeout 300 ~/games/tools/render/run.sh $S ~/games/tools/godot.linuxbsd.editor.x86_64 --path engine/godot --audio-driver Dummy --resolution $S -s dev/model_view.gd -- "$M" "$2" "$3" 2>&1 | grep -vE '^Godot|^Vulkan|^$' | cut -c1-200 | head -12
