# Technical notes for world 2

*How the game works is in `docs/ENGINE.md`. Only things that are special to this world belong here.*

- `world.json`: name, order, time and boss. `status` stays `in progress` until it can be played through.
- `data/`: only what is different from the shared `data/`. An empty folder means "everything as shared".
  - `creatures.json`: this world's animals. Copy the shape from `worlds/early_cretaceous/data/creatures.json`.
  - `nature.json`, `items.json`, `recipes.json`, `climate.json` and so on: write only the lines you want to add or change. `null` removes a shared entry.
- `art/models/`: 3D models of this world (`.glb`). They are copied into the game by themselves.
- Start straight into this world for testing: `tools/play.sh --pack=late_triassic`, or make a new world in the menu.
