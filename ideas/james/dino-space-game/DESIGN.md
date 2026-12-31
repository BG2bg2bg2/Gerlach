# Game Design Document

Working title: **Dino Space Game** (placeholder; needs an original name before any public release)

**In one sentence:** wake up nearly naked on a prehistoric beach, work your way up to a spaceship, then explore endless worlds, each with its own era, dinosaurs and boss.

Items marked **(proposed)** are Claude's suggestions that James has not explicitly confirmed. Everything else is James's decision.

## 1. The core loop

1. Explore, gather and survive.
2. Craft better tools, build a base, tame dinosaurs.
3. Find clues to a boss lair, prepare, and beat the boss.
4. Unlock new technology, ships and customization.
5. Reach somewhere new, and repeat with bigger tools.

## 2. World

- Terrain can be dug: holes, tunnels and caves.
- Planets are generated from a seed number, so the universe is effectively endless.
- Each planet is a different prehistoric era (Jurassic, Cretaceous, ice age and so on), with its own creatures, a unique attribute and a boss.
- Space is mostly peaceful. Marked danger zones hold hostile ships or giant space creatures that guard better rewards.

## 3. Starting planet

It has extra bosses, so players can earn everything needed for a first spaceship.

| Boss | Unlocks (proposed) |
|---|---|
| 1st | Metal tools and stronger bases |
| 2nd | Engines and the first vehicle |
| 3rd | Electricity and advanced materials |
| Final | Spaceship parts |

## 4. Survival: balanced

- Hunger, thirst and temperature matter but are not constant chores.
- Items drop on death and can be recovered.
- (proposed) Relaxed and hardcore as optional world settings, added late.

## 5. Combat: simple, like ARK

- Swing, shoot, move. Weapons, armor and tames matter most. No combos.
- (proposed) Weapons: spears and bows, then crossbows and guns, then energy weapons, plus ship weapons.
- (proposed) First and third person, switchable.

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
- (proposed placeholder) An ancient alien race collected life from Earth's eras and gave each era a planet. Bosses are the guardians they left, which is why beating them unlocks alien technology. The player may be the newest thing they collected.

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
- Budget is $0 for now. James has about 10 hours a week.
- Only use art, sound, code and AI models whose licenses allow selling. Record every one in `docs/LICENSES.md`.
- All names, creatures, ships and designs are original. Real dinosaur species are fine; other games' designs are not.

## 13. Technology principles

This document does not depend on any engine. The current engine choice, versions and engine-specific risks live only in `ENGINE.md`.

- **The design comes first.** If an engine cannot do something here, we question the engine before we cut the feature.
- **Content is data.** Items, recipes, creatures, parts, technology, eras and bosses are JSON files that any engine can read.
- **Rules are written down with examples.** Each system gets a short spec and a set of test cases (given this, expect that). Any engine's version must pass the same cases.
- **One rulebook for solo and multiplayer.** The server side decides what happens, and solo play runs a private server for one player.
- **Worlds are saved as a seed plus changes**, in a documented format of our own.
- **Original art stays in common formats:** glTF for models, PNG for images, and WAV or OGG for sound.

### Known risks in any engine

| Risk | Plan |
|---|---|
| Diggable planets may be too heavy for a 5600G | Measure in Part 1 before building on top. |
| Digging must match for every player | Send each dig as a small instruction that every computer applies. Prove it in Part 1. |
| Round planets complicate walking, building and creature movement | Compare round with flat-landscape planets in Part 1, then James picks. |
| Things shake far from the center of a huge world | Give each planet its own coordinate space, with space as a separate area. |
| Good dinosaur models and animations are hard to make for $0 | Use simple stand-ins until the game is fun. Decide on assets in Part 13. |
