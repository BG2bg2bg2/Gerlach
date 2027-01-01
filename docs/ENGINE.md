# Engine

*Last updated: 31 December 2026. The only shared plan that is tied to a specific engine. Notes that matter to one world only are in `worlds/ID/ENGINE.md`.*

## What we use

| | |
|---|---|
| Engine | Godot 4.7.2 (James's decision after the first playtest) |
| Diggable terrain | Voxel Tools 1.7, in the build with the add-on compiled in |
| Language | Typed GDScript |

**Everyone needs exactly this build.** The normal Godot from the website does not work, because it has no Voxel Tools. `setup.bat` downloads the right one into `.engine/` and checks that it is genuine. Do not update the engine on your own: that is a shared change for both of us.

## Folders

```
worlds/ID/       one time period: plans, content and models. One owner each
  world.json     name, order, years, boss, owner, status
  data/          only what differs from the shared data/
  art/models/    3D models of this world (.glb)
data/            shared content: items, recipes, plants, ores, survival numbers
spec/            shared rules, with test cases that any engine must pass
art/             shared models and textures
engine/godot/    the game
  core/          rules without graphics. world_pack.gd loads a world's content
  net/           what the server decides: digging, life, creatures, drops
  world/ player/ ui/   what you see and control
  tests/ dev/    automatic checks, automatic players and photos
tools/           scripts. hooks/ holds the safety guards
release/         text files that go into the zip for players
concept/         sketches, scale cards, raw 3D models
```

`engine/godot/shared/` and most of `engine/godot/art/` are **copies**, made by `tools/prepare.sh` and `tools/import.sh`. Never edit them, they are thrown away. The pictures of the 3D models are unpacked from the `.glb` files by `dev/unpack_models.gd`; without that step, models have no colors on a fresh computer. `tests/check_models.gd` watches over it.

## How a world loads its content

`WorldPack.read("items")` takes the shared `data/items.json` and puts `worlds/ID/data/items.json` on top:

- a new name is added,
- an existing entry is changed, but only the values that are written down,
- `null` removes it.

So a world's file holds only the differences. Which world a saved game belongs to is stored in the save (`pack`), and the host tells everyone who joins. To add a third world: `tools/new_world.sh ID "Name"`.

## Everyday commands

| Windows | Linux or Git Bash | What |
|---|---|---|
| `setup.bat` | `tools/setup.sh` | Once per computer |
| `play.bat` | `tools/play.sh` | Play from this folder. `--pack=late_triassic` picks the world for tests |
| `test.bat` | `tools/test.sh` | Quick checks |
| | `tools/check.sh` | Everything GitHub checks, and a game between several players |
| | `tools/build_windows.sh`, `tools/package.sh` | The .exe and the zip (first `tools/setup.sh build`) |
| | `tools/release.sh` | A new version for all players. Only when James says so, see `TEAMWORK.md` |

**Only on James's server for now:** photos without a graphics card (`tools/look.sh`, `view.sh`), and everything that paints pictures or makes 3D models. Brett can ask James's side for these, or we find a way later.

## Numbers that must be raised by hand

| Number | Raise it when | What happens |
|---|---|---|
| `VERSION` in `net/session.gd` | computers send each other something new | Old and new versions cannot play together |
| `TERRAIN_VERSION` in `world/planet_world.gd` | the shape of the ground changes | **Old saved worlds cannot be opened.** Both must agree first |
| `config/version` in `project.godot` | a new version for players | Installed games compare this build number and update themselves. People see `version_name`, such as 1.0 |

## Automatic updates

`core/updater.gd` runs only in the finished .exe. At the start it reads `stable.json` from the GitHub release `dino-stable`. When the version there is higher, it downloads the zip, compares its SHA-256, and puts the new .exe next to the old one. They are swapped when the game closes, because Windows lets a running program be renamed but not replaced. When `terrain` is different, it asks first, because saved worlds would stop working. Test: `tools/update_test.sh`.

## Speed

| Graphics chip | Settings | Flat world | Round world |
|---|---|---|---|
| RX 7900 XTX | 1080p, high | 1,415 FPS (slowest 1%: 254) | 1,316 FPS (slowest 1%: 117) |
| Ryzen 7700X built-in graphics | 720p, low | 121 FPS (slowest 1%: 70) | 174 FPS (slowest 1%: 98), before the final rock shading |

Later versions, measured the same way:

| Version | RX 7900 XTX, 1080p, high | 7700X built-in graphics, 720p, low |
|---|---|---|
| 3, planet 10 km across | 1,330 FPS | 92 FPS |
| 5, ground types and caves | 698 FPS | 112 FPS |
| 6, raptors | 704 FPS | 116 FPS |
| 8, trees and rocks | 742 FPS | 100 FPS |
| 12, new graphics | James saw 120 FPS | not measured |
| 17, feathers | **not measured** | **not measured** |

- The 7700X chip stands in for a weak computer. **A test on a real 5600G is still missing.** Target: `DESIGN.md`, section 11.
- One raptor needs about 0.4 ms of processor time, 20 times a second.

## Good to know before you change something

- **Digging:** the server numbers each dig and sends it to everyone, and every computer applies them in the same order. That keeps worlds equal.
- **Fresh ground** can be visible before it is solid. `Player._hold_on_ground` keeps players on the real surface until it is.
- **Tight holes:** the physics engine sometimes squeezes a body through thin walls. `Player._check_buried` puts it back at once.
- **Creatures** walk on the terrain values, not with the physics engine, so they also work far from the host.
- **Ground types:** beyond about 25 m the shader guesses the type from height and steepness, because distant ground is stored too coarsely.
- **Size:** Godot suggests staying within about 4 km of the center. Our surface is at 5 km and nothing shakes in tests, but much bigger planets will need care.
- **Low graphics** cannot use features that need the graphics card for general computing, so terrain is made by the processor.
- **The language** is GDScript, because Voxel Tools describes C# support as difficult.
- **Bigger number format ("double" builds):** no export templates, so we avoid needing it.

## Graphics
- `world/sky.gdshader`, `world/water.gdshader`, `world/terrain.gdshader` and `world/grass.gdshader`, set up in `world/looks.gd`. Low graphics use a `SIMPLE` version of the sea and ground.
- `world/grass_views.gd` grows grass around each player on their own computer, 1.5 ms of work per frame at most. Digging removes it.
- **Photos without a graphics card:** `tools/look.sh FOLDER PRESET [--only=1_sea,2_land]` takes the same views every time, on a private virtual screen (`~/games/tools/render/run.sh`). `--keys` also works there.
- **Trees, rocks and plants (version 13):** made in code by `world/nature_models.gd` with `world/shape_maker.gd`, 3 variants each, plus a simple version beyond `model_distance`. Materials: `plant.gdshader` and `rock.gdshader`. Photos of every model: `tools/look.sh FOLDER medium --only=models`.
- **Checking pictures:** `tools/ask_picture.py "QUESTION" PICTURE...` uses the model on the server, not James's PC.


## Building
- `core/build_rules.gd` is the grid and the support rules, without graphics. `net/building.gd` is what the server decides and what is saved. `world/building_views.gd` draws each base as one mesh and gives every part a solid body on physics layer 4, which the player collides with. `player/builder.gd` is the preview, the mouse and Q.
- Parts are boxes from `BuildRules.boxes`, with wood, stone and thatch pictures painted in code.
- Tests: `tools/build_test.sh` builds a house in the real game with only the mouse and Q, lives in it and restarts; `tools/net_build_test.sh` builds between three players.
- Measured without a graphics card: drawing the 16-part test house again takes about 1 ms; a full base of 300 parts takes 50 to 90 ms each time a part changes, and adds less than 1 ms per frame.

## Characters and creatures
- **From a picture to the game (version 15):** `tools/characters/from_picture.py PICTURE OUT.glb SEED FACES DETAIL [left|right]` makes a textured model with TRELLIS.2 on the ComfyUI server (90 s for a body, 5 to 9 minutes for a head). `assemble.py` (with `raptor_parts.py`) attaches the detailed head, cuts the raptor's mouth free, fits the joints and saves `art/models/*.glb`. `install.sh` puts them into the engine. Raw models: `concept/models3d/`. Python: `~/games/tools/venv3d/bin/python`.
- Joint places were read from slices through each model and are listed at the top of `assemble.py` and `raptor_parts.py`. A new model needs new places.
- Models made from a picture can have a hand fused to a pocket. `free_arms.py` cuts it loose along the shortest line and closes both sides. After every new model run `check_stuck.py`, and `godot --headless --path engine/godot -s dev/stretch_check.gd -- man` (and `woman`): it plays every movement and fails if skin near the arm stretches more than 4 cm.
- **Feathers:** `make_feathers.py paint` paints single feathers and puts them on `art/feathers/sheet.png`. `feathers.py` places them on the model as separate cards: body coat, wings, tail rows and fan, crest. The colors are in `COLORS`. They are a second surface whose colors sit in the points; `bone_rig.gd` switches those on. `check_coat.py --map` shows bare spots.
- `raptor_eyes.py` adds the eyeballs and lids, because models from pictures often have closed eyes.
- `world/follower.gd` moves creatures and other players smoothly between the 20 updates per second. `dev/head_check.gd` measures how much a raptor's head shakes. Run it after every change to movement or to the walk.
- Bump pictures from ComfyUI need the tangent side flipped, or every dent is lit like a bump. `assemble.py` does this.
- The older models sculpted in code are in `tools/characters/option_b_*.py` and `sculpt.py`.
- `world/bone_rig.gd` loads a model and turns its joints. `player/body_rig.gd` and `world/raptor_rig.gd` hold the movements. Both feel the ground under each foot.
- Joints have no turn of their own, so zero is the pose the model was made in.
- Pictures: `tools/characters/view.sh art/models/man.glb OUT.png front,face` or `view.sh man:walk,woman:crouch OUT.png three`. In the landscape: `tools/look.sh FOLDER high --only=cast`.
- `tools/prepare.sh` copies the models into the engine project. Their textures must stay VRAM compressed (`compress/mode=2` in the `.import` files).

## If we ever switch engines

We keep the design in engine-neutral files so that we could. Checklist for any engine: digs smoothly, hits the 5600G target, keeps digging equal between players, runs a server without graphics, loads our JSON, glTF, PNG and sound files, builds from the command line, may be sold at a cost we accept, and feels good to James and Brett.

### Alternatives

| Option | Good | Bad |
|---|---|---|
| Unity | Mature, large asset store | Closed source; check current license terms first |
| Unreal | Best-looking | Likely too heavy for a 5600G; many files are not plain text |
| Our own engine | Total control | We must build rendering, physics, tools, sound and networking before the game itself |

If we ever make our own, the sensible way is to combine existing open-source libraries, and only after a playable version has shown exactly what we need.

### What survives a switch

| Keeps | Must be redone |
|---|---|
| Design, roadmap and story | Engine scripts and scenes |
| JSON content and balance numbers | Menus and on-screen displays |
| Rule specs and test cases | Terrain, physics and networking connections |
| Original models, images and sound | Materials, lighting and effects |
| Save format | Code that reads and writes it |
