#!/bin/bash
# Runs ON the picture server. Adds picture models to compare for dinosaurs. Never touches existing files, never restarts anything.
# usage: get_painters.sh hidream|qwen        add one      Undo: get_painters.sh undo hidream|qwen   (removes only files this script added)
M=/opt/comfyui/models; H=https://huggingface.co; KEEP=15000000000
if [ "$1" = undo ]; then LOG=$HOME/painter_$2.txt; while read -r f; do rm -fv "$f"; done < "$LOG"; rm -f "$LOG"; df -h / | tail -1; exit; fi
LOG=$HOME/painter_$1.txt
get(){ # repo, file in the repo, folder
  local name=$(basename "$2") want size; local out=$M/$3/$name
  read -r want size < <(curl -sfL "$H/api/models/$1?blobs=true" | python3 -c "import sys,json
for f in json.load(sys.stdin)['siblings']:
    if f['rfilename']=='$2': print(f['lfs']['sha256'], f['size'])")
  [ -z "$want" ] && { echo "NO CHECKSUM $name"; return 1; }
  if [ -e "$out" ]; then echo "EXISTS, left alone: $name"; return 0; fi
  local free=$(df --output=avail -B1 "$M" | tail -1)
  [ $((free - size)) -lt $KEEP ] && { echo "STOP: too little space would be left for $name"; return 1; }
  curl -sfL --retry 5 -C - -o "$out.part" "$H/$1/resolve/main/$2" || { rm -f "$out.part"; echo "DOWNLOAD FAILED $name, removed"; return 1; }
  if [ "$(sha256sum "$out.part" | cut -d' ' -f1)" = "$want" ]; then mv -n "$out.part" "$out" && echo "$out" >> "$LOG" && echo "OK $name $((size/1000000)) MB"
  else rm -f "$out.part"; echo "BAD CHECKSUM $name, removed"; return 1; fi
}
case $1 in
  hidream) get Comfy-Org/HiDream-O1-Image checkpoints/hidream_o1_image_fp8_scaled.safetensors checkpoints ;;
  qwen) get Comfy-Org/Qwen-Image split_files/text_encoders/qwen_2.5_vl_7b_fp8_scaled.safetensors text_encoders && get unsloth/Qwen-Image-2512-GGUF qwen-image-2512-Q4_K_M.gguf unet ;;
  *) sed -n 2,3p "$0"; exit 1 ;;
esac && echo "DONE $1"; df -h / | tail -1
