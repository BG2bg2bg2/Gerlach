# Agent Guide for James's side

*Rules for all AI helpers are in `/AGENTS.md`. This file is only about how James's Claude hands small jobs to local models.*

How Claude and the local models work on this project without getting overloaded.

## Flow
1. Claude picks the next unticked task in `ROADMAP.md` and splits it into task cards.
2. A local model gets **one card and only the files the card names**. It returns complete file contents, and does not browse or edit the project itself.
3. Claude applies the result, runs the tests and reviews it.
4. If a card fails twice, Claude rewrites the card smaller or does the task itself.
5. Claude commits to a branch and opens a pull request (`TEAMWORK.md`), and James playtests at the end of the part.

## Task card template

```
TASK: one sentence
FILE TO WRITE: one path
CONTEXT: only the functions and data formats needed, pasted in
RULES: exact numbers, names and limits
MUST NOT: things to leave alone
TEST: the exact check that proves it works
OUTPUT: the full file only, no explanation
```

## Card limits
- One file per card, about 200 lines at most
- One idea per card
- Never include the whole design document; paste the two or three lines that matter
- No engine setup, networking, terrain or saving cards for local models

## Code rules
- Engine, version and language: see `ENGINE.md`. Claude pastes the lines that matter into each card.
- Keep game rules separate from engine code. Rules must not draw, play sound or read the keyboard.
- Every rule has engine-neutral test cases in `spec/`, stored as JSON
- The server decides; the player's computer asks and displays
- Game rules live in plain scripts that can be tested without graphics
- Items, creatures, parts, technology and eras are JSON files, not code or engine-only files
- Randomness always comes from a seed
- Never rename a saved field without an upgrade step for old saves

## Where local models run
- Prefer the server's V100S models through LiteLLM. James's gaming PC is for gaming first, so ask before using it for AI work.
- ComfyUI runs on its own machine. Check that a model's license allows commercial use before keeping its output, and record it in `LICENSES.md`.
