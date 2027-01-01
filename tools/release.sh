#!/bin/bash
# Publishes a stable version. EVERY PLAYER GETS IT AUTOMATICALLY, so only run this when James says so.
# usage: release.sh NAME "What is new" ["And this" ...]      for example: release.sh 1.1 "New sounds"
# try first without publishing:  DRY=1 release.sh ...
# NAME is what people see (version_name). The build number (version) is what installed games compare, so it must go up every time.
set -e
cd "$(dirname "$0")/.."; export PATH=$HOME/.local/bin:$PATH
REPO=BG2bg2bg2/Gerlach; BRANCH="James's-world"; NAME=$1; shift || true
[[ "$NAME" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ && -n "$1" ]] || { sed -n 2,5p "$0"; exit 1; }
say() { echo; echo "== $*"; }
[ -z "$(git status --porcelain)" ] || { echo "Save (commit) your changes first."; exit 1; }
if [ "$DRY" != 1 ]; then git fetch -q origin "$BRANCH"; [ "$(git rev-parse HEAD)" = "$(git rev-parse FETCH_HEAD)" ] || { echo "This is not the newest $BRANCH. Only what is on GitHub can be released."; exit 1; }; fi
N=$(grep -oE '^config/version="[0-9]+"' engine/godot/project.godot | grep -oE '[0-9]+'); V=$(sed -n 's/^config\/version_name="\(.*\)"/\1/p' engine/godot/project.godot)
[ "$V" = "$NAME" ] || { echo "The game says version $V, not $NAME. Change version_name, and raise version, in engine/godot/project.godot first, through a pull request."; exit 1; }
TERRAIN=$(grep -oE 'TERRAIN_VERSION: int = [0-9]+' engine/godot/world/planet_world.gd | grep -oE '[0-9]+$')
if [ "$DRY" != 1 ]; then
  if gh release view "dino-v$N" -R $REPO >/dev/null 2>&1; then echo "Build $N is out already. Raise config/version in engine/godot/project.godot."; exit 1; fi
  NOW=$(curl -fsL "https://github.com/$REPO/releases/download/dino-stable/stable.json" 2>/dev/null || echo '{}')
  python3 - "$N" "$TERRAIN" "$NOW" <<'PY'
import json, sys
n, t, now = int(sys.argv[1]), int(sys.argv[2]), json.loads(sys.argv[3])
if now.get('version', 0) >= n: sys.exit('Players already have build %d. Raise config/version.' % now['version'])
if now.get('terrain', t) != t: print('CAREFUL: new ground. Players are asked first, because their saved worlds will not open in this version.')
PY
fi
say "Checks"; bash tools/check.sh
say "Building"; rm -f build/DinoSpaceGame.exe; bash tools/build_windows.sh; bash tools/package.sh; ZIP="build/DinoSpaceGame-v$N.zip"; SUM=$(sha256sum "$ZIP" | cut -d' ' -f1)
printf 'What is new:\n\n' > build/notes.md; printf -- '- %s\n' "$@" >> build/notes.md; printf '\n**To play:** download `DinoSpaceGame-v%s.zip` below, unzip it and start DinoSpaceGame.exe. Players who have the game already get this version by themselves.\n' "$N" >> build/notes.md
python3 - "$N" "$TERRAIN" "$SUM" "$REPO" "$NAME" "$@" > build/stable.json <<'PY'
import json, sys
n, t, s, r, name = sys.argv[1:6]; print(json.dumps({'version': int(n), 'name': name, 'terrain': int(t), 'zip': 'https://github.com/%s/releases/download/dino-v%s/DinoSpaceGame-v%s.zip' % (r, n, n), 'sha256': s, 'news': sys.argv[6:]}, indent=1))
PY
cat build/stable.json
if [ "$DRY" = 1 ]; then say "Only a rehearsal, nothing was published"; exit 0; fi
say "Publishing version $NAME (build $N)"
gh release create "dino-v$N" "$ZIP" -R $REPO --target "$(git rev-parse HEAD)" --title "Dino Space Game $NAME" --notes-file build/notes.md
curl -fsL -o build/back.zip "https://github.com/$REPO/releases/download/dino-v$N/DinoSpaceGame-v$N.zip"; [ "$(sha256sum build/back.zip | cut -d' ' -f1)" = "$SUM" ] || { echo "The download is not the same as what was built. Players were NOT told about it."; exit 1; }; rm -f build/back.zip
# The fixed address: always the newest stable version. Telling the players comes last.
gh release view dino-stable -R $REPO >/dev/null 2>&1 || gh release create dino-stable -R $REPO --prerelease --target "$(git rev-parse HEAD)" --title "Dino Space Game: always the newest stable version" --notes "Download **DinoSpaceGame.zip**, unzip it, and start DinoSpaceGame.exe. The game keeps itself up to date after that."
cp "$ZIP" build/DinoSpaceGame.zip; gh release upload dino-stable build/DinoSpaceGame.zip build/stable.json -R $REPO --clobber
say "Version $NAME is out. Players get it the next time they start the game."
