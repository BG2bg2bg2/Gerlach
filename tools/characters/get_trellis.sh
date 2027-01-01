#!/bin/bash
# Runs ON the picture server. Adds the 5 model files for TRELLIS.2. Never touches existing files.
# Undo: get_trellis.sh undo   (removes only the files this script added, listed in the log)
M=/opt/comfyui/models; LOG=$HOME/trellis_added.txt; H=https://huggingface.co
if [ "$1" = undo ]; then while read -r f; do rm -fv "$f"; done < "$LOG"; rm -f "$LOG"; exit; fi
get(){ # repo path
  local out=$M/$2 name=$(basename "$2") want size
  read -r want size < <(curl -sfL "$H/api/models/$1?blobs=true" | python3 -c "import sys,json
for f in json.load(sys.stdin)['siblings']:
    if f['rfilename']=='$2': print(f['lfs']['sha256'], f['size'])")
  [ -z "$want" ] && { echo "NO CHECKSUM $name"; return 1; }
  if [ -e "$out" ]; then echo "EXISTS, left alone: $name"; return 0; fi
  local free=$(df --output=avail -B1 "$M" | tail -1)
  [ $((free - size)) -lt 40000000000 ] && { echo "STOP: less than 40 GB would be left"; return 1; }
  curl -sfL --retry 5 -C - -o "$out.part" "$H/$1/resolve/main/$2" || { rm -f "$out.part"; echo "DOWNLOAD FAILED $name, removed"; return 1; }
  if [ "$(sha256sum "$out.part" | cut -d' ' -f1)" = "$want" ]; then mv -n "$out.part" "$out" && echo "$out" >> "$LOG" && echo "OK $name $((size/1000000)) MB"
  else rm -f "$out.part"; echo "BAD CHECKSUM $name, removed"; return 1; fi
}
T=Comfy-Org/TRELLIS.2
get $T vae/trellis_2_shape_vae_bf16.safetensors && get $T vae/trellis_2_texture_vae_bf16.safetensors && get $T clip_vision/dino_v3_vit_l.safetensors && get Comfy-Org/BiRefNet background_removal/birefnet.safetensors && get $T diffusion_models/trellis_2_int8_convrot.safetensors && echo ALL DONE
df -h / | tail -1
