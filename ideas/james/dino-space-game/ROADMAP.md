# Roadmap: 15 parts

**Rules**
- Work on one part at a time. A part is finished only when every "Done when" box is ticked.
- Every part ends with something James can play or see.
- Every part from 2 onward also needs: a two-player test, a save and reload test, and a frame rate check.
- New ideas go in the "Later" list at the bottom, not into the current part.

**Who does what:** `[C]` Claude, `[L]` local models, `[A]` ComfyUI art and audio, `[J]` James's side

**First playable = Parts 1 to 3, plus a small slice of 5 and 7:** one beach where you can walk, dig, gather, craft a spear and face one dinosaur. We build that slice right after Part 3, and stop to ask: is it fun?

---

## Part 1. Setup, risk tests and engine decision
**Goal:** prove the scary parts work, and that we like the engine, before building on it.
- [ ] `[C]` Set up the project, version history and automatic tests
- [ ] `[C]` Define the data formats, save format and shared test cases, independent of any engine
- [ ] `[C]` Test A: a diggable landscape with an on-screen frame rate
- [ ] `[C]` Test B: the same on a small round planet
- [ ] `[C]` Test C: two copies of the game see each other's digging
- [ ] `[L]` Settings file for low, medium and high graphics
- [ ] `[J]` Try A and B, and run them on a 5600G or the closest computer available

**Done when**
- [ ] Digging works on James's PC
- [ ] Frame rates are written down for both tests
- [ ] Two copies stay in sync after 100 digs
- [ ] James has chosen round or flat-landscape planets
- [ ] **Engine decision:** the candidate in `ENGINE.md` is scored against its checklist, and James says keep it or try another

## Part 2. Movement, camera and survival basics
- [ ] `[C]` Walk, run, jump, crouch and swim, with the server in charge
- [ ] `[C]` First and third person camera switch
- [ ] `[L]` Health, stamina, hunger, thirst and temperature
- [ ] `[L]` Simple on-screen bars
- [ ] `[C]` Death, dropped items and respawning

**Done when**
- [ ] Moving feels good to James in both views
- [ ] You can die, respawn and recover your items

## Part 3. Diggable terrain and caves
- [ ] `[C]` Digging and filling, with range and speed set by tool
- [ ] `[C]` Natural caves
- [ ] `[C]` Save only what changed
- [ ] `[L]` Ground types: sand, dirt, stone and ore
- [ ] `[C]` Limits that protect slower computers

**Done when**
- [ ] You can dig a tunnel, leave, return and find it unchanged
- [ ] Nobody falls through the ground in a long test

### Checkpoint: build the first playable beach slice, then decide together what to change

## Part 4. Procedural planets and biomes
- [ ] `[C]` Seed-based planet generator
- [ ] `[L]` Biome data: beach, jungle, plains, mountain and snow
- [ ] `[C]` Plants and rocks that thin out with distance
- [ ] `[L]` Day, night and weather
- [ ] `[A]` Ground textures

**Done when**
- [ ] The same seed always gives the same planet
- [ ] Five different seeds look clearly different to James

## Part 5. Gathering, crafting and primitive tools
- [ ] `[C]` Inventory rules, with the server in charge
- [ ] `[L]` Item and recipe lists
- [ ] `[L]` Inventory and crafting screens
- [ ] `[L]` Gathering from trees, rocks and plants
- [ ] `[A]` Item icons

**Done when**
- [ ] You can go from empty hands to a full set of stone tools
- [ ] Items cannot be duplicated in a two-player test

## Part 6. Snap-together base building
- [ ] `[C]` Shared part system for bases, vehicles and ships
- [ ] `[C]` See-through preview, with Q to cycle snap options
- [ ] `[L]` Part lists for wood, stone and metal
- [ ] `[L]` Doors, storage, beds and crafting stations
- [ ] `[C]` Support rules and part limits

**Done when**
- [ ] James can build a small house using only the mouse and Q
- [ ] The house survives a save and reload

## Part 7. Dinosaurs
Built in three steps, each playable:
- [ ] `[C]` 7a. Hunt: wandering, fleeing, attacking and simple combat
- [ ] `[C]` 7b. Tame and ride: knock out, feed, protect, saddle and orders
- [ ] `[C]` 7c. Breed: eggs, babies and the +1 rule
- [ ] `[L]` Species data for the first six creatures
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
- [ ] `[C]` Boss framework: attacks, stages, weakness and group scaling
- [ ] `[C]` Clues and key items that lead to lairs
- [ ] `[C]` Starting planet bosses, one at a time
- [ ] `[L]` Rewards, unlocks and lore fragments
- [ ] `[A]` Boss concept art

**Done when**
- [ ] Every starting planet boss can be beaten solo and by two players
- [ ] Beating them all gives everything a first spaceship needs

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
- [ ] `[L]` Era data: creatures, climate, plants and unique attribute
- [ ] `[C]` A boss for each era, built from the boss framework
- [ ] `[C]` Danger zones, after peaceful space works
- [ ] `[C]` Advanced block building (tier B)

**Done when**
- [ ] Three eras are complete, each with its own creatures, attribute and boss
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
Good ideas that are not in the current part go here.
