# Technical notes for world 1

*How the game works is in `docs/ENGINE.md`. Only things that are special to this world belong here.*

- Creatures: `data/creatures.json`. The short name of Deinonychus is `raptor`, also in saved worlds. Do not rename it.
- Its model is `art/models/raptor.glb`, moved by `engine/godot/world/raptor_rig.gd`. It is made by `tools/characters/raptor_parts.py`, `raptor_eyes.py` and `feathers.py` from `concept/models3d/raptor.glb`.
- After changing the model or its walk: `dev/head_check.gd` (does the head shake?) and `tools/characters/check_coat.py` (bare spots between feathers?).
- Everything else, such as items, plants and ores, still comes from the shared `data/`.
