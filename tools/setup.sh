#!/bin/bash
# Gets this computer ready: downloads the exact engine build into .engine/, switches on the safety guard and prepares the project.
# usage: setup.sh [build]     "build" also gets the part that is needed to make a Windows .exe
set -e
cd "$(dirname "$0")/.."
URL=https://github.com/Zylann/godot_voxel/releases/download/v1.7
get() {  # name, checksum of the zip
  if [ -f ".engine/$1" ]; then echo "Already there: $1"; return; fi
  mkdir -p .engine; echo "Downloading $1 ..."
  curl -fL --retry 3 -o ".engine/$1.zip" "$URL/$1.zip"
  echo "$2  .engine/$1.zip" | sha256sum -c - >/dev/null || { echo "The download is damaged or was changed. Please run setup again."; rm -f ".engine/$1.zip"; exit 1; }
  open_zip ".engine/$1.zip"; rm -f ".engine/$1.zip"; [ -f ".engine/$1" ] || { echo "Unpacking did not work."; exit 1; }; chmod +x ".engine/$1"
}
open_zip() {
  if command -v unzip >/dev/null 2>&1; then unzip -oq "$1" -d .engine
  elif command -v python3 >/dev/null 2>&1 && python3 -c 1 2>/dev/null; then python3 -m zipfile -e "$1" .engine
  else powershell.exe -NoProfile -Command "Expand-Archive -Force '$1' .engine"; fi
}
git config core.hooksPath tools/hooks
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) get godot.windows.editor.x86_64.exe e2292adb0b671508ab220fce5bcd052b1c20674a3385d89c6b38601e6e1f956b ;;
  Linux*) get godot.linuxbsd.editor.x86_64 35c92e9f2209d1edbf6ebd57dfa52af060ec5d9ee2aade105a084e5911415dea ;;
  *) echo "This setup knows Windows and Linux only."; exit 1 ;;
esac
if [ "$1" = build ]; then get godot.windows.template_release.x86_64.exe 86fe371ed80948ccb4b4ac78a0e62e2917bc257890bdaa62b4f6e7aa402f0775; fi
echo "Preparing the project. The first time takes a few minutes ..."
bash tools/test.sh
echo
echo "Ready. Start the game with play.bat (Windows) or tools/play.sh."
