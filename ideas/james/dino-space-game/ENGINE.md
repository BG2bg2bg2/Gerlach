# Engine

**This is the only planning document tied to a specific engine.** If we switch, we rewrite this file and the engine code, not the design.

## Current candidate: Godot (not final until the end of Part 1)

| | |
|---|---|
| Engine | Godot 4.7.2 |
| Diggable terrain | Voxel Tools 1.7, using the build with the add-on compiled in |
| Language | Typed GDScript |

Checked on 29 December 2026. Godot 4.8 is out, but the newest Voxel Tools release is built on 4.7.2, so stay there until a matching release exists.

**Why it is first in line:** it is free, its projects are mostly text that AI agents can edit, and an add-on already handles diggable terrain.

**Known problems**
- Voxel Tools has no built-in multiplayer for its long-distance terrain mode (`VoxelLodTerrain`). We would sync digging ourselves.
- Its documentation describes C# support as difficult, which is why the language is GDScript.
- The large-world ("double") builds do not come with export templates, so we would have to compile those ourselves.

## What any engine must do
Score each candidate pass or fail in Part 1.

- [ ] Dig terrain smoothly while playing
- [ ] Hit the 5600G target in `DESIGN.md`
- [ ] Keep digging in sync between players
- [ ] Run a server without graphics
- [ ] Load our JSON, glTF, PNG and sound files
- [ ] Build and test from the command line, so agents can work
- [ ] Allow selling the game at a cost we accept
- [ ] James likes how it feels

## Alternatives

| Option | Good | Bad |
|---|---|---|
| Unity | Mature, large asset store | Closed source; check current license terms first |
| Unreal | Best-looking | Likely too heavy for a 5600G; many files are not plain text |
| Our own engine | Total control | We must build rendering, physics, tools, sound and networking before the game itself |

If we ever make our own, the sensible way is to combine existing open-source libraries, and only after a playable version has shown exactly what we need.

## What survives a switch

| Keeps | Must be redone |
|---|---|
| Design, roadmap and story | Engine scripts and scenes |
| JSON content and balance numbers | Menus and on-screen displays |
| Rule specs and test cases | Terrain, physics and networking connections |
| Original models, images and sound | Materials, lighting and effects |
| Save format | Code that reads and writes it |

Switching gets more expensive with every part, so **the end of Part 1 is the cheapest time to change our minds**, and the first playable checkpoint after Part 3 is the next best.

## Folder layout

```
docs/    plans
spec/    rule descriptions and test cases (any engine)
data/    items, creatures, parts, technology, eras (any engine)
assets/  original models, images and sound (any engine)
engine/  everything tied to the current engine
```
