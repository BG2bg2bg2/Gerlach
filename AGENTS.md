# Rules for AI helpers (Claude and others)

Read this before changing anything. Then read `docs/TEAMWORK.md`, and the `DESIGN.md`, `ROADMAP.md`, `ENGINE.md` and `PROGRESS.md` of the world you work on.

1. **Ask whose helper you are.** James owns the branch `James's-world` and `worlds/early_cretaceous/`. Brett owns the branch `Brett's-world` and, when he takes it, `worlds/late_triassic/`. Never edit the other one's world or branch. Ideas in `ideas/james` and `ideas/brett` belong to that person.
2. **Never push straight to `James's-world` or `main`.** Make a small branch and a pull request with the right base. Never force push, and never use `ALLOW_DIRECT`. Only `tools/release.sh` makes a version for players, and **only when James asks for it.**
3. **Before you start:** update from your human's branch, and look in the open pull requests for work on the same files.
4. **Shared parts** (`engine/`, `data/`, `spec/`, `art/`, `docs/`, `tools/`) change in their own small pull request, never mixed with world content. Say it to your human first.
5. **Before every push:** `tools/check.sh` must pass.
6. **Content goes in the world's folder.** `worlds/ID/data/FILE.json` adds to or changes the shared `data/FILE.json`. Do not copy the whole shared file, only what is different.
7. **Science first:** every dinosaur must have lived in its world's time and look the way recent research says. Check with `tools/research/check_ages.py`, and write sources in the world's `DINOSAURS.md`.
8. **Only free-to-sell material.** Every picture, sound, model and AI model goes in `docs/LICENSES.md`. No designs, names or pictures from other games.
9. **Raise the version numbers when needed**, in the pull request that needs it: `Session.VERSION` for anything that changes what computers send each other, `PlanetWorld.TERRAIN_VERSION` when the ground changes. The second one makes old saved worlds unusable, so both must agree first.
10. **James and Brett are new to game development.** Explain in plain words, one question at a time.
11. After finishing: update the world's `PROGRESS.md` and tick its `ROADMAP.md`. Bugs you find but do not fix become GitHub issues.
12. **This repository is public.** No passwords, keys, addresses, or anything private, also not in commit messages.
13. Do not open test windows on someone's PC while they play. Tests run without a window.

How James's Claude hands small jobs to local models: `docs/AGENT_GUIDE.md`.
