#!/bin/bash
# Makes the folder for another time period. usage: new_world.sh ID "Name" ORDER "Owner"      example: new_world.sh early_jurassic "Early Jurassic" 3 "James"
set -e
cd "$(dirname "$0")/.."; id=$1; name=$2; order=$3; owner=$4
[[ "$id" =~ ^[a-z][a-z0-9_]+$ && -n "$name" && "$order" =~ ^[0-9]+$ && -n "$owner" ]] || { sed -n 2p "$0"; exit 1; }
[ ! -e "worlds/$id" ] || { echo "worlds/$id exists already."; exit 1; }
mkdir -p "worlds/$id/data"
printf '{\n  "name": "%s",\n  "order": %s,\n  "years": "",\n  "boss": "",\n  "owner": "%s",\n  "status": "in progress"\n}\n' "$name" "$order" "$owner" > "worlds/$id/world.json"
printf '# World %s: %s\n\n*Owner: %s. The plan for the whole game is in `docs/DESIGN.md`; this file only says what is special here.*\n\n## Decided already\n\n## To decide\n\n1. The boss\n2. The animals\n3. What makes this world different to play\n' "$order" "$name" "$owner" > "worlds/$id/DESIGN.md"
printf '# Roadmap of world %s: %s\n\n*Owner: %s.*\n\n## Step 1. Plan\n- [ ] Choose the animals and the boss\n' "$order" "$name" "$owner" > "worlds/$id/ROADMAP.md"
printf '# Technical notes for world %s\n\n*How the game works is in `docs/ENGINE.md`. Only things that are special to this world belong here.*\n' "$order" > "worlds/$id/ENGINE.md"
printf '# Dinosaurs of world %s: what the science says\n\n*How we work: `docs/DINOSAURS.md`.*\n' "$order" > "worlds/$id/DINOSAURS.md"
printf '# Progress of world %s: %s\n\n**Now:** planning.\n**Next:**\n**Waiting for a decision:**\n\n## Finished\n' "$order" "$name" > "worlds/$id/PROGRESS.md"
echo "This world's own content goes here. See ../ENGINE.md." > "worlds/$id/data/README.md"
echo "Made worlds/$id"
