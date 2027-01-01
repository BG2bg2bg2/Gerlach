#!/bin/bash
# Puts the models from art/models into the engine project from scratch, with the right texture settings.
cd "$(dirname "$0")/../.." && M=engine/godot/art/models; mkdir -p $M; rm -f $M/*; tools/test.sh >/dev/null
sed -i 's#^compress/mode=0#compress/mode=2#; s#^detect_3d/compress_to=1#detect_3d/compress_to=0#' $M/*.png.import; sed -i 's#^compress/normal_map=0#compress/normal_map=1#' $M/*_normal.png.import
tools/test.sh | grep -E 'ERROR|FAIL|RESULT' | cut -c1-200 | head -5; ls $M/*.png | wc -l
