# Game Design Document

*Last updated: 31 December 2026. This is the plan for the whole game. What belongs to one time period is in `worlds/ID/DESIGN.md`.*

Working title: **Dino Space Game** (placeholder; needs an original name before any public release)

**In one sentence:** wake up nearly naked on a prehistoric beach, grow strong, beat the boss at the center of the Earth, and let a spaceship throw you through time to the next age of dinosaurs.

Items marked **(proposed)** are Claude's suggestions that James has not explicitly confirmed. Everything else is James's decision.

## 1. The core loop

1. Explore, gather and survive.
2. Craft better tools, build a base, tame dinosaurs.
3. Find the cave to the center of the Earth, prepare, and go down.
4. Beat the boss. The spaceship takes you through time.
5. Start again among new dinosaurs, with a new boss.

### The journey through time (James, 31 December 2026)

1. Every time period has its own dinosaurs, all from that period, and one boss at the **center of the Earth**.
2. Players search the world for the cave, follow it down to the center and fight the boss there.
3. When the boss dies, everyone gets into a spaceship. It blasts up into space and flies around the world so fast that it travels through time.
4. The game goes on in the new time period: new dinosaurs, a new boss at the center. Players work their way up until they are strong enough, and it repeats.

### The worlds

| Order | World | Time | Boss | Owner | Folder |
|---|---|---|---|---|---|
| 1 | Time of Deinonychus | 115-108 million years ago | Suchomimus | James | `worlds/early_cretaceous/` |
| 2 | The first dinosaurs | 233-227 million years ago | not chosen yet | Brett | `worlds/late_triassic/` |
| 3 and on | (proposed) Early Jurassic, Late Jurassic, middle Cretaceous, the last dinosaurs with T. rex | | | | |

The first jump goes back to the first dinosaurs that lived on land. After that, each jump goes forward.

**(proposed), not confirmed by James:**
- At the center is a huge hollow cave with a small inner world to stand on, so that down still points to the middle. A burning heart lights it. *(Built, see `spec/lair.md`.)*
- The way down goes through layers, each hotter and more dangerous, with resting places. Very hard rock stops players from digging straight to the boss.

**Still open:**
- What players keep when they jump: (A, Claude's pick) what fits in the ship, and the old base can be visited later; (B) only what they learned; (C) everything.
- How the journey fits with free space travel, other planets and the themed worlds.
- Whether a boss may be an animal that is not a dinosaur.

## 2. World

- **Dinosaurs look the way the latest science says they did** (James's rule), and they sound that way too. Evidence and sources: `DINOSAURS.md` in each world's folder. How we do it: `docs/DINOSAURS.md`.
- Terrain can be dug: holes, tunnels and caves.
- **Planet size:** the starting planet is about 10 km across, 10 times wider than the first test planet, as James asked.
- **Digging speed:** about 2 seconds per dig by hand in soil (James's choice). (proposed) Better tools dig faster and harder ground takes longer: `spec/ground.md`.
- (proposed) Ground types: soil, sand, dirt, stone, copper ore and iron ore. Digging gives the material, and filling uses it up.
- Worlds save by themselves every 30 seconds and when leaving. They live on the host's computer: `spec/save.md`.
- **Planets are round.** Down is always toward the planet's center, so walking, building, creatures and vehicles must all work at any angle.
- Planets are generated from a seed number, so the universe is effectively endless.
- The first plan gave each prehistoric era its own planet. The journey through time now takes players from era to era. Whether other planets also get dinosaurs is open.
- Some planets are themed worlds inspired by favorite stories. See "Themed worlds" below.
- Space is mostly peaceful. Marked danger zones hold hostile ships or giant space creatures that guard better rewards.

### Themed worlds

**The dinosaur world is built first. These are added later.** James wants some worlds based on favorite stories. Each has its own creatures, look, unique attribute, boss and rewards, like any other planet.

| Inspiration | Original version for the public game (proposed) |
|---|---|
| Fablehaven | A hidden sanctuary where magical creatures live under strict rules |
| J.R.R. Tolkien | An ancient land of old kingdoms, deep mines and a rising shadow |
| Tron | A glowing digital world with light-speed vehicles and arena games |
| Star Wars | A worn-down space frontier with smugglers, an empire and mystic warriors |
| Eragon | Dragon bonding and spells that cost the caster energy |
| Harry Potter | A hidden school of magic in an enchanted castle |
| Book of Genesis | A garden, a great flood and an ark, and a tower, treated respectfully |
| Robots only | A machine world with no living creatures |

- **(proposed) Rule for the public game:** use the feeling and broad ideas, never protected names, characters, places, creature designs, logos, music or text. Genesis itself is old enough to use directly, but many modern translations are protected, so check the translation.
- **(proposed)** Each themed world is a separate content pack, so it can be added, changed or removed without touching the rest of the game.
- **(proposed)** Spells are one shared magic system used by all the magical worlds.
- **(proposed)** Story link: the alien collectors saved humanity's stories as well as Earth's eras, and built worlds from them.

## 3. What every world has

- Its own dinosaurs, plants and mood, all from its own time.
- One boss at the center of the Earth. Smaller bosses on the way are welcome; world 1 has them.
- A way to become strong enough for the boss without needing anything from another world, so that each world can be played and tested alone.
- The shared rules for survival, combat, building, taming and breeding. A world may change numbers, not rules.

## 4. Survival: balanced

- Hunger, thirst and temperature matter but are not constant chores.
- **You always keep all your items when you die** (James, 31 December 2026; before that they dropped in a bag). Dying costs time and the way back, never your things. Balance the game around this: danger has to come from strong enemies and long ways, not from losing items.
- (proposed) Food lasts about 40 minutes and water about 30 when not running. Exact rules: `spec/survival.md`.
- (proposed) The planet is warm in the middle, freezing at two poles, and mild underground.
- (proposed) Relaxed and hardcore as optional world settings, added late.

## 5. Combat: simple, like ARK

- Swing, shoot, move. Weapons, armor and tames matter most. No combos.
- A hotbar of 8 slots, and an inventory with crafting. Players choose what they hold with the number keys: `spec/crafting.md`.
- Spears can be thrown: hold the right button, let go: `spec/throwing.md`.
- **Starting kit:** everyone starts with a resource scanner and the drill. The scanner reaches 200 m, and holding R opens a wheel to choose which ore to look for. See `spec/scanner.md`.
- Players can lie down (X) as well as crouch, and zoom from first to third person with the wheel.
- Health bars float above creatures.
- **Gathering:** wood comes only from chopping trees with a craftable hatchet. Large boulders and metal (iron) rocks are mined with a pick or hatchet. Copper (common), silica, iron and gold (rare) are in deposits to dig down to: `spec/nature.md`. (proposed) Small colored rocks on the surface show where deposits are.
- Deinonychus is the first dinosaur (James's choice): `spec/creatures.md`. (proposed) Its claws make a better spear.
- (proposed) Weapons: spears and bows, then crossbows and guns, then energy weapons, plus ship weapons.
- First and third person, switchable.

## 6. Bosses

- Each lives in a lair found through clues or key items. The player chooses when to fight and can bring tames.
- (proposed) Each has its own special attacks and a weakness to prepare for.

## 7. Dinosaurs

- Hunt them, tame and ride them, and breed them.
- Taming works like ARK: knock out, feed, protect while it tames. Better food means faster and stronger.
- (proposed) Small or gentle creatures can be hand-fed instead. Taming, hatching and growth speeds are world settings. Tames travel in a ship's creature bay.

### Breeding rule

**Every generation gets a guaranteed +1 weight, +1 health, +1 stamina and +1 damage.** There are no random or useless mutations. A 4th-generation dinosaur has +4 in all four.

- (proposed) +1 is worth 5% of the species' normal stat.
- (proposed) A baby's generation is its more advanced parent's generation plus one.
- (proposed) Optional generation limit per world.

## 8. Building

| Tier | How it works | When |
|---|---|---|
| A. Snap parts | Big pieces click together | From the start |
| C. Reward ships | Complete ships and vehicles | Bosses and achievements |
| B. Advanced blocks | Small pieces, deep customization | Late-game technology |

- A see-through preview shows where a piece goes. **Q cycles the snap options. There are no other rotation keys.**
- (proposed) Green means it fits; red means it does not, with the reason shown.
- (proposed) Power and fuel connect automatically. Optional mirror mode. Size cap per ship.
- (proposed) All three tiers share one part system, built in the order A, C, B.

## 9. Story: a mystery to discover

- Told through ruins, old recordings and boss lairs. No long cutscenes or forced quests.
- (proposed placeholder, to be rewritten for the journey through time) An ancient alien race left a guardian at the center of the Earth in every age. Whoever beats it gets their ship. The player may be the newest thing they collected.

## 10. Players

- Fun alone and together. Built for 2-8 friends first, without blocking larger community servers later.
- Tribes come late. PvP comes last.
- (proposed) PvP is a setting per world.

## 11. Look and performance

- Colorful and stylized, in the spirit of No Man's Sky, and much lighter to run than ARK.
- Style is chosen from sample images, not text descriptions.

| | Ryzen 5600G, integrated graphics | Gaming PC (proposed) |
|---|---|---|
| Goal | Playable; does not need to look good. Proposed: 720p, 30 FPS | 1080p or higher, 60 FPS |

## 12. Goal and rules

- Made for ourselves first. Sold eventually, but only once it is really nice.
- Budget is $0 for now. James has about 10 hours a week, and Brett may work on the second world.
- Only use art, sound, code and AI models whose licenses allow selling. Record every one in `docs/LICENSES.md`.
- All names, creatures, ships and designs are original. Real dinosaur species are fine; other games' designs are not.

## 13. Technology principles

This document does not depend on any engine. The current engine choice, versions and engine-specific risks live only in `ENGINE.md`.

- **The design comes first.** If an engine cannot do something here, we question the engine before we cut the feature.
- **Content is data.** Items, recipes, creatures, parts, technology, eras and bosses are JSON files that any engine can read. Shared content is in `data/`, and each world adds its own in `worlds/ID/data/`.
- **Rules are written down with examples.** Each system gets a short spec and a set of test cases (given this, expect that). Any engine's version must pass the same cases.
- **One rulebook for solo and multiplayer.** The server side decides what happens, and solo play runs a private server for one player.
- **Worlds are saved as a seed plus changes**, in a documented format of our own.
- **Original art stays in common formats:** glTF for models, PNG for images, and WAV or OGG for sound.

### Known risks in any engine

| Risk | Plan |
|---|---|
| Diggable planets may be too heavy for a 5600G | Measure in Part 1 before building on top. |
| Digging must match for every player | Send each dig as a small instruction that every computer applies. Prove it in Part 1. |
| Round planets complicate walking, building and creature movement | James chose round after the Part 1 playtest. Test every new feature at several places around the planet, including the poles and the far side. |
| Things shake far from the center of a huge world | Give each planet its own coordinate space, with space as a separate area. |
| Good dinosaur models and animations are hard to make for $0 | Use simple stand-ins until the game is fun. Decide on assets in Part 13. |

## Look
- **Style B, vivid sci-fi** (chosen by James): natural proportions, clean detailed materials, vivid slightly alien colors. Reference pictures: `concept/looks/look_B_vivid_*.png`.
- Teal sky with a peach horizon and a large ringed planet, turquoise sea, warm sand, olive grass with teal and coral patches, warm low sun.
- Textures are original and made by `tools/make_textures.py`; the source files are in `art/textures/`.
