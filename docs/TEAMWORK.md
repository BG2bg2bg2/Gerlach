# How we work together

**The one big idea:** each of us has a branch that always works, and nobody changes the other one's branch directly.

| Branch | What | Who |
|---|---|---|
| `James's-world` | This game. It always works, and the versions for players are made from it | James |
| `Brett's-world` | Brett's work | Brett |
| `main` | Our shared ideas page. Finished things only | Both |

Daily work happens on a small copy of your branch, and goes in when the checks are green.

## Who owns what

| | James | Brett |
|---|---|---|
| Free to change any time | `worlds/early_cretaceous/` | `worlds/late_triassic/` |
| **Tell the other first** | everything else ("shared") | everything else ("shared") |

If you both stay in your own world folder, you cannot get in each other's way. Trouble only starts in the shared parts, so shared changes are small, separate and announced.

## Every time you work (GitHub Desktop)

1. **Get the newest version.** Choose the branch `James's-world` (Brett: `Brett's-world`), click **Fetch origin**, then **Pull**.
2. **Make a branch.** *Branch > New branch*. Name it like `james/suchomimus-model` or `brett/first-plants`.
3. **Work and play.** Use `play.bat`.
4. **Save steps.** Write one line about what you did and click **Commit**. Often is good.
5. **Send it.** Run `test.bat`, then click **Push origin**.
6. **Ask to add it.** Click **Create Pull Request**. **Check the line at the top:** *base* must be your own branch, `James's-world` or `Brett's-world`. GitHub suggests `main`, and that is wrong here.
7. **Wait for the green check** (a few minutes). Red means something broke: fix it on the same branch and push again.
8. **Merge.** Click **Squash and merge**, then **Delete branch**.

**Finish small things.** A branch should live a few days, not weeks. The longer it lives, the harder it is to add.

## Who must look before it is merged?

| What changed | Who approves |
|---|---|
| Only your own world | Nobody. Green check is enough |
| Something shared | The other one looks at it and plays it for a few minutes |
| The ground, saved worlds or multiplayer | Both, and the pull request says **which old saved worlds stop working** |

GitHub writes at the top of the check which areas a pull request touches. **Never merge on red.** Brett owns the repository, so he can also make GitHub enforce that: *Settings > Branches > Add branch ruleset*, for `James's-world`: require a pull request, and require the check "Does everything still work?".

## Getting the other's work into yours

**Brett, to build world 2:** in GitHub Desktop choose `Brett's-world`, then *Branch > Merge into current branch* and pick `James's-world`. Now you have the whole game. Do this again once a week, so that you never fall far behind. When something of yours is ready for the game, make a pull request from `Brett's-world` into `James's-world`.

**While a small branch is open:** *Branch > Update from ...* before you make the pull request.

**If it says "conflict":** you both changed the same lines. Do not guess.
- Game rules or code: ask the other one, or let your AI helper explain both versions first.
- Pictures and 3D models cannot be mixed. Pick one, and keep the other under a new name.
- To step back: *Abort merge*. Nothing is lost.

## Bugs, ideas and tasks

They live in **one place: the Issues tab.** Not in chat, not in a file.

- Give it one of the labels `bug`, `idea`, `task` or `question`.
- Labels say where it belongs: `world 1`, `world 2`, `shared`, and how bad: `breaks the game`, `annoying`, `small`.
- **Starting on something?** Open the issue and click **Assign yourself**, so the other one knows. At most two at a time. To see who does what, look at the faces in the Issues list.
- Write `Fixes #12` in a pull request, and issue 12 closes by itself.
- Each world's `PROGRESS.md` tells the story in plain words: finished, working on, next. Only its owner edits it.

## New versions for players

**Only when James says so.** Every new stable version reaches all players automatically, so nothing goes out by accident.

1. In `engine/godot/project.godot`, set `version_name` to the new name (see below) and **raise `version` by one**. Write the news in `release/READ-ME-FIRST.txt`.
2. When that is in `James's-world`: `tools/release.sh 1.1 "What is new" "And this"`. It runs all checks, builds the game, puts it under [Releases](../../../releases), downloads it again to compare, and tells the players last.
3. Try it first without publishing: `DRY=1 tools/release.sh 1.1 "..."`.

**Names:** 2.0 for a big step such as a boss or a new world, 1.1 for new things, 1.0.1 for repairs only. James decides. `version` is the hidden build number that installed games compare: 1.0 is build 18.

If a version turns out bad, fix it and release the next number. Players never go back to a lower number.

**Never delete the releases that start with `dino-`.** Installed games look there for updates. Renaming the GitHub project is fine, but never make a new project with the old name.

## If something goes wrong

- **The game's branch is broken:** open the last pull request and click **Revert**. That undoes it cleanly. Then fix it in peace.
- **I changed the wrong things:** in GitHub Desktop, right-click the file and **Discard changes**.
- **I worked on `James's-world` or `main` by accident:** the guard stops you from sending it. *Branch > New branch*, and choose to bring your changes along.
- **Never** use "force push".

## Names for new things

Both worlds end up in the same game, so new creatures, items and models need names nobody else uses. Use the real name of the animal: `herrerasaurus`, not `boss` or `raptor2`. The checks look for doubles.
