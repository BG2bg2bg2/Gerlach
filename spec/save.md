# Save format 1 (any engine)

A world is a folder with two files. Planets are never stored, only the seed and what players changed.

**`digs.bin`**, little-endian 32-bit integers: the letters `DIGS`, format number, how many digs, then six numbers for each dig in order: kind, x, y, z, radius (see `dig.md`) and ground type (see `ground.md`, only used when filling).

**`world.json`**
- `pack`: which time period (a folder in `worlds/`). Missing in worlds from before version 18: those are `early_cretaceous`
- `format`, `name`, `kind`, `seed`, `terrain` (version of the planet recipe; a different recipe would move the ground under old digs), `saved_at`, `played_s`, `digs` (must match `digs.bin`)
- `players`: by player key: `name`, `stats`, `items`, `alive`, `pos` (x, y, z), `low` (crouching), `flat` (lying down)
- `bags`: only in worlds from version 1.0 and before, when players dropped a bag on death. When such a world is opened, the items go back to the player with `owner_key`
- `taken`: `number`, `back_in_s`
- `nature`: `id`, `back_in_s` of felled trees and mined rocks (`nature.md`)
- `drops`: `item`, `pos`, `dir` of things lying around (`throwing.md`)
- `bases`: what players built (`building.md`): `id`, `at` (12 numbers: where the first floor lies, then the three directions of the base, x, up and z) and `pieces`: `id`, `kind`, `x`, `y`, `z`, `side`, `g` (touches the ground). Missing in worlds from before building; parts this version does not know are left out

**Player key:** each computer keeps a random secret. The host stores only a short hash of it, so nobody can pretend to be someone else by using their name.

**Writing safely:** write new files next to the old ones, keep the old ones as `.bak`, then swap. If a file is broken, use the `.bak`.
