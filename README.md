# Dino Space Game (Brett's world)

<p align="center">
  <a href="docs/FILM.md"><img src="docs/pictures/tenontosaurus.gif" width="640" alt="A Tenontosaurus grazes, walks on four legs, runs on two and whips its tail"></a><br>
  <b>New in version 2.1: Tenontosaurus.</b> Filmed in the game world. <a href="docs/FILM.md">Watch the full film</a>
</p>

Wake up nearly naked on a prehistoric beach, grow strong, follow a cave to the center of the Earth and beat the boss there. Then a spaceship throws you through time, to a new age with new dinosaurs, and it starts again. *(Working title, early test version. The cave and the first boss are in the game since version 2.0. The time jump is planned, not built yet.)*

![Man, woman and Deinonychus](docs/pictures/cast.png)

> **This is Brett's branch.** It holds James's game plus Brett's work on World 2, the sci-fi world. Players get their versions from [James's-world](https://github.com/BG2bg2bg2/Gerlach/tree/James%27s-world).

## Play it

**[Download the game for Windows](https://github.com/BG2bg2bg2/Gerlach/releases/download/dino-stable/DinoSpaceGame.zip)**, unzip it, and start **DinoSpaceGame.exe**. It keeps itself up to date. Help with each step: **[How to install](docs/INSTALL.md)**.

## Build it with us

1. Install [Git for Windows](https://git-scm.com/download/win) (all standard choices are fine) and [GitHub Desktop](https://desktop.github.com).
2. In GitHub Desktop: **File > Clone repository**, pick **Gerlach**, and switch to the branch **James's-world**.
3. In the new folder, double-click **`setup.bat`**. It downloads the right engine and prepares the game.
4. Double-click **`play.bat`**. `test.bat` checks that nothing is broken.

On Linux: `tools/setup.sh`, `tools/play.sh` and `tools/test.sh`. **Then read [How we work together](docs/TEAMWORK.md).**

## What is where

| Folder | What | Who |
|---|---|---|
| `worlds/early_cretaceous/` | World 1, the time of Deinonychus | James |
| `worlds/late_triassic/` | World 2, the sci-fi world (the folder keeps its first name for now) | Brett |
| `data/`, `spec/` | Items, recipes and rules that all worlds share | Both, ask first |
| `engine/`, `art/`, `tools/` | The game itself | Both, ask first |
| `docs/` | Plans for the whole game | Both, ask first |
| `game/` | Brett's first beach test, a separate small game. Kept for its ideas | Brett |
| [`IDEAS_BOARD.md`](IDEAS_BOARD.md) | Every idea side by side: used, later, parked or dropped | Both |
| `concept/` | Sketches, scale cards and raw models | Both |
| `ideas/`, `structures/`, `Items/`, `ULTIMATE_GAME.md`, `SAFETY_CHECK.md` | Our shared ideas, explained on the [main page](https://github.com/BG2bg2bg2/Gerlach/tree/main) | See there |

Each world has the same five files: `DESIGN.md`, `ROADMAP.md`, `ENGINE.md`, `DINOSAURS.md` and `PROGRESS.md`.

## The plans

[Design](docs/DESIGN.md) | [Roadmap](docs/ROADMAP.md) | [Engine](docs/ENGINE.md) | [Licenses](docs/LICENSES.md) | [Rules for AI helpers](AGENTS.md) | [Bugs, ideas and tasks](https://github.com/BG2bg2bg2/Gerlach/issues)

## May I use this?

You may download and play the game. The code, models, pictures and plans belong to James and Brett, and no license is given to copy them into other projects or to sell them. Parts made by others keep their own licenses: see `docs/LICENSES.md` and `release/LICENSES.txt`.
