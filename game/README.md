# Dino Space Game: the beach slice

The first playable piece of the game: one island, one beach, two kinds of dinosaur. The working title still needs an original name.

## Play

Double-click **Play Dino Space Game.bat**. If the engine is missing, it tells you what to get and where to put it.
You need Godot 4.7.2 with Voxel Tools 1.7 built in. The normal Godot download does not work, because it cannot dig.

You wake up with empty hands. The list in the top right corner leads you through the first steps.

## Keys

| Key | What it does |
|---|---|
| W A S D | Walk |
| Mouse | Look |
| Space | Jump, swim up |
| Shift | Run |
| Ctrl or C | Crouch, dive |
| Left mouse | Hit, gather, dig, place |
| Right mouse | Put ground back (costs 3 sand, dirt or stone) |
| E | Pick up, drink, cook, sleep, cut meat |
| F | Eat your best food |
| Q | Turn what you are placing |
| V | First or third person |
| 1 to 5 | Hands, pick, spear, campfire, bed |
| Tab | Bag and crafting |
| Esc | Pause, mouse speed, graphics, save and quit |

## The four things you can make

| | Needs | What it is for |
|---|---|---|
| Stone Pick | 2 wood, 2 stone, 3 fiber | Digs rock, gets three times as much from trees and boulders |
| Wooden Spear | 3 wood, 1 stone, 2 fiber | Outreaches a Deinonychus. Three hits stop one |
| Campfire | 5 wood, 6 stone | Cooks, warms you at night, keeps hunters away |
| Leaf Bed | 4 wood, 14 fiber | You wake up here if you die, and can sleep through the night |

## What works

- Walk, run, jump, crouch, swim and dive, in first or third person
- Dig and fill the ground anywhere. Only the land you changed is saved
- Gather, craft, place, cook, eat, drink, sleep
- Health, stamina, food, water and cold nights. A day lasts 20 minutes
- Deinonychus hunt you. Protoceratops graze and run away
- When you die, everything stays in a pack where you fell, and an arrow points to it
- The game saves by itself and when you quit

## What is not there yet

- No sound or music
- No taming, bosses, metal tools, clothes, caves, other planets or playing together
- Hide and raw ore can be collected but have no use yet
- Campfires and beds cannot be picked up again
- Holes dug below sea level fill with water, and you can drink the sea
- There is one save. To start a new island, quit and delete the `world` folder in `%APPDATA%\Godot\app_userdata\Dino Space Game`

## For builders

| Folder | What is in it |
|---|---|
| `data/` | Items, recipes, creatures, plants and goals as plain JSON |
| `spec/` | Rules written as examples. Any engine's version must pass them |
| `engine/` | Everything tied to Godot. `engine/rules/` is kept as plain as possible |
| `tests/` | Rule tests, a full automatic playthrough, screenshots and a speed test |
| `docs/` | Licenses |

Run all tests: `"Play Dino Space Game.bat" test`. The playthrough uses its own save folder, never yours.

With the engine on the command line, where `godot` is the engine above:

```
godot --headless --path . --script res://tests/rules_test.gd
godot --headless --path . -- --playtest
godot --path . -- --shots <full folder path>
godot --path . -- --bench --level=0        (0 Low, 1 Medium, 2 High)
```
