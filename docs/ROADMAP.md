# Roadmap of the game itself: 15 parts

*Last updated: 31 December 2026. This is the shared work: the engine and the rules that every world uses. Each world has its own list in `worlds/ID/ROADMAP.md`.*

**Newest version for playing: 2.1** (build 21). What is new in each version is in `worlds/early_cretaceous/PROGRESS.md`.

## Now and next

| | What | Who |
|---|---|---|
| Done | On GitHub, two worlds side by side, automatic updates (version 1.0) | James's side |
| Next | First sounds (Part 4b) | James's side |
| Next | The game can show more animals than Deinonychus (Part 7) | Shared: world 2 needs it |
| Now | Snap-together building (Part 6): first version, waiting for James to try it | James's side |

**Rules**
- Two people may work on different parts, but never on the same one. Assign yourself to the GitHub issue first.
- A part is finished only when every "Done when" box is ticked, and it ends with something you can play or see.
- Every part from 2 onward also needs: a two-player test, a save and reload test, and a frame rate check.
- New ideas become GitHub issues with the label "idea", not extra work in the current part.
- Shared work must keep **every** world running. `tools/check.sh` starts them all.

**Who does what:** `[C]` Claude, `[L]` local models, `[A]` ComfyUI art and audio, `[J]` James's side. Tasks without an owner are free for either of us.

Left over from Part 1: a test on a real 5600G or similar.

---

## Part 1. Setup, risk tests and engine decision
**Goal:** prove the scary parts work, and that we like the engine, before building on it.
- [x] `[C]` Set up the project, version history and automatic tests
- [x] `[C]` Define the data formats, save format and shared test cases, independent of any engine
- [x] `[C]` Test A: a diggable landscape with an on-screen frame rate
- [x] `[C]` Test B: the same on a small round planet
- [x] `[C]` Test C: two copies of the game see each other's digging
- [x] `[L]` Settings file for low, medium and high graphics
- [ ] `[J]` Try A and B, and run them on a 5600G or the closest computer available

**Done when**
- [x] Digging works on James's PC
- [x] Frame rates are written down for both tests
- [x] Two copies stay in sync after 100 digs
- [x] James has chosen round or flat-landscape planets
- [x] **Engine decision:** the candidate in `ENGINE.md` is scored against its checklist, and James says keep it or try another

## Part 2. Movement, camera and survival basics
- [x] `[C]` Walk, run, jump, crouch and swim
- [x] `[C]` First and third person camera switch
- [x] `[L]` Health, stamina, hunger, thirst and temperature
- [x] `[L]` Simple on-screen bars
- [x] `[C]` Death and respawning. Players keep everything

**Done when**
- [ ] Moving feels good to James in both views
- [x] You can die and respawn, and keep your items

**Who decides what:** the server decides health, hunger, items, digging and death. Each player's own computer moves them, so that movement feels instant, and it reports hard landings. Server checks against movement cheating come with Part 14 and 15.

**Placeholders to replace later:** the blocky body (Part 13), berries, wood and stones near the beach (Part 5), drinking sea water, and the flying test key.

## Part 3. Diggable terrain and caves
- [x] `[C]` Digging and filling, with range and speed set by tool
- [x] `[C]` Natural caves
- [x] `[C]` Save only what changed
- [x] `[L]` Ground types: sand, dirt, stone and ore
- [x] `[C]` Limits that protect slower computers

**Done when**
- [x] You can dig a tunnel, leave, return and find it unchanged
- [x] Nobody falls through the ground in a long test

**Limits that protect slower computers:** hole size and digging speed depend on the tool, big worlds are rebuilt in small steps, and distant ground uses simpler detail.

**Placeholders to replace later:** the test drill in the starting kit.

### Checkpoint: build the first playable beach slice, then decide together what to change

## Part 4. Procedural planets and biomes
- [ ] `[C]` Seed-based planet generator
- [ ] `[L]` Biome data: beach, jungle, plains, mountain and snow
- [x] `[C]` Trees and rocks across the whole planet (more plants to come)
- [ ] `[L]` Day, night and weather
- [ ] `[A]` Ground textures

**Done when**
- [ ] The same seed always gives the same planet
- [ ] Five different seeds look clearly different to James

## Part 4b. First look-and-feel pass (started 2026-12-30)
**Goal:** stop looking like a prototype, before there is too much to redo. Part 13 stays for the final polish.
- [x] `[A]` Three sample looks (`concept/looks/`) for the world and the characters
- [x] `[J]` Pick one: **B, vivid sci-fi**
- [x] `[C]` Lighting, sky, water, fog and ground materials in that style, and 3D grass (version 12)
- [x] `[A]` Four versions of a man and woman, and four raptors (`concept/characters/`)
- [x] `[J]` Pick one of each: **starfarers (4) and the alien raptor (3)**. No customizable bodies: players choose the man or the woman
- [x] `[C]` New player character with proper walking, swimming and working animations
- [x] `[C]` Better raptor model and animations, as the example for later dinosaurs
- [x] `[C]` Better trees, rocks, bushes and grass (version 13)
- [x] `[C]` A sound system with a volume slider, and the sounds of the boss fight (`data/sounds.json`, `tools/sound/make_sounds.py`)
- [x] `[C]` Settings in both menus: windowed, windowed fullscreen, fullscreen, resolution, graphics and sound
- [x] `[C]` First sounds outside: footsteps, chopping, mining, digging, water, wind and sea (`world/outdoor_sounds.gd`). Calls of animals belong to each world

**Done when**
- [ ] James and Brett like how a screenshot looks
- [ ] The frame rate targets still hold

## Part 5. Gathering, crafting and primitive tools
- [x] `[C]` Inventory rules, with the server in charge
- [ ] `[L]` Item and recipe lists
- [x] `[L]` Inventory and crafting screens (first version)
- [x] `[L]` Gathering from trees, rocks and plants
- [ ] `[A]` Item icons

**Done when**
- [ ] You can go from empty hands to a full set of stone tools
- [x] Items cannot be duplicated in a two-player test

## Part 6. Snap-together base building (first version 1 January 2027, `spec/building.md`)
- [x] `[C]` Shared part system for bases (`data/parts.json`, `core/build_rules.gd`). Vehicles and ships will use the same grid and parts
- [x] `[C]` See-through preview, with Q to cycle snap options (`player/builder.gd`)
- [ ] `[L]` Part lists for wood, stone and metal: wood, thatch and stone are in; metal waits for metal in the game
- [ ] `[L]` Doors, storage, beds and crafting stations: doorways are in, the rest is not
- [x] `[C]` Support rules and part limits

**Done when**
- [ ] James can build a small house using only the mouse and Q
- [ ] The house survives a save and reload

## Part 7. Dinosaurs
Built in three steps, each playable:
- [x] `[C]` 7a. Hunt: wandering, fleeing, attacking and simple combat (raptor)
- [ ] `[C]` 7b. Tame and ride: knock out, feed, protect, saddle and orders
- [ ] `[C]` 7c. Breed: eggs, babies and the +1 rule
- [x] `[C]` **Any animal can have its own model and way of moving:** `CreatureViews.RIGS`, chosen by `rig` in `creatures.json`
- [ ] `[L]` Species data: in each world's folder
- [ ] `[L]` Automatic tests for the breeding rule
- [ ] `[C]` Simpler behavior for distant creatures

**Done when**
- [ ] You can hunt, tame, ride and breed one species from start to finish
- [ ] A 4th-generation baby has exactly +4 weight, health, stamina and damage
- [ ] Frame rate holds with the agreed number of creatures nearby

## Part 8. Technology, from stone age to alien-like
- [ ] `[C]` Unlock system
- [ ] `[L]` Technology list with costs
- [ ] `[L]` Technology screen
- [ ] `[C]` Automatic check that nothing is impossible to reach

**Done when**
- [ ] The check confirms every item can be reached from an empty start
- [ ] James finds the first hour well paced

## Part 9. Bosses and lairs
- [x] `[C]` Boss framework: attacks, stages, weakness and group scaling (`spec/boss.md`)
- [ ] `[C]` Clues and key items that lead to lairs
- [x] `[C]` The cave to the center of the Earth, and the hollow center (`spec/lair.md`). Older worlds still open
- [ ] `[C]` The long way down: layers, dangers and resting places instead of the gate
- [ ] `[C]` The jump: ship, flight around the world, arrival in the next time period
- [ ] `[L]` Rewards, unlocks and lore fragments
- [ ] `[A]` Boss concept art

**Done when**
- [ ] One boss can be beaten solo and by two players, at the center of the Earth
- [ ] After it, everyone arrives together in the next world

## Part 10. Vehicles
- [ ] `[C]` Driving physics using the shared part system
- [ ] `[L]` Vehicle parts: wheels, engines, seats and storage
- [ ] `[C]` Automatic power and fuel
- [ ] `[C]` Digging vehicle
- [ ] `[C]` First reward vehicle

**Done when**
- [ ] James can build and drive a vehicle without instructions
- [ ] Two players can ride together smoothly

## Part 11. Spaceships and space flight
- [ ] `[C]` Simple, forgiving flight
- [ ] `[C]` Take-off, space and landing
- [ ] `[L]` Ship part lists
- [ ] `[C]` Mirror mode
- [ ] `[C]` Creature bay
- [ ] `[C]` Reward ships

**Done when**
- [ ] You can build a ship, leave, land elsewhere and return with a dinosaur aboard

## Part 12. Endless universe
- [ ] `[C]` Seed-based star systems and star map
- [x] `[C]` Content pack system: every world is a folder in `worlds/` (first version, 31 December 2026)
- [ ] How space travel fits with the journey through time: decide first
- [ ] `[C]` Danger zones, after peaceful space works
- [ ] `[C]` Advanced block building (tier B)

**Done when**
- [ ] Three worlds are complete, each with its own creatures and boss
- [ ] A small test world can be added and removed without breaking the game
- [ ] Automatic checks on 1,000 random planets find no broken ones

## Part 13. Art, sound, menus and polish
- [ ] `[A]` Sample looks, for James to choose from
- [ ] `[C]` Final dinosaur models and animations; review the $0 budget here
- [ ] `[A]` Music and sound, after license checks
- [ ] `[L]` Menus, settings, key changes and accessibility options
- [ ] `[C]` Speed work for the 5600G

**Done when**
- [ ] No stand-in art is left in the starting planet
- [ ] The game meets its 5600G target

## Part 14. Co-op and tribes
- [ ] `[C]` Easy joining for friends
- [ ] `[L]` Tribe ranks and permissions
- [ ] `[C]` Shared bases, ships and tames
- [ ] `[C]` Separate always-on server program

**Done when**
- [ ] A group plays a long session over the internet without a crash or lost progress

## Part 15. PvP
- [ ] `[C]` PvP switch per world
- [ ] `[C]` Raiding rules and offline protection
- [ ] `[C]` Anti-cheat checks on the server
- [ ] `[L]` Separate balance numbers for PvP

**Done when**
- [ ] Peaceful worlds are completely unaffected
- [ ] Two tribes complete a test war without exploits

---

## Later

New ideas go to GitHub issues with the label "idea". Kept from before:

- Themed worlds, only after the dinosaur worlds are done, each as its own folder in `worlds/` (list in `DESIGN.md`)
- Shared magic system, before the first magical world
- Dropping items on purpose, to share them with a friend
