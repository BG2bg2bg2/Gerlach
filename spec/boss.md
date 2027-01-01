# Boss rules (any engine)

Numbers: `worlds/ID/data/creatures.json`. A creature with `attacks` is a boss. The server runs it; players see the results.

1. **Waiting.** It lies in the water until a player comes within `sight`, hits it, or has been in the arena for `patience_s`. Then it roars for `roar_s`.
2. **Health** is `health`, plus `health_per_friend` of that for every further player, set when the fight starts.
3. **Warnings.** Every attack is announced by its own pose for `windup` seconds. It can turn only a little during that time.

| Attack | Where | Answer |
|---|---|---|
| bite | in front, up to `reach` from the middle of its body | step back |
| claw | wide, in front | step back |
| tail | behind and beside it | stay in front |
| charge | from `near` to `reach` away, in a straight line | step aside |
| stomp, from stage 2 | all around | jump just before it lands |

4. **Openings.** An attack that hits nobody is followed by a longer rest (`miss_rest`). After a charge that hits nobody it is worn out for `worn_out_s` and takes `worn_out_damage` times the damage.
5. **Stages** begin at the shares of health in `stages`, with a roar. Every stage makes warnings and rests shorter: times `haste`.
6. **Water.** It wades up to `wade` deep, at `wade_slow` of its speed. Players have to swim there.
7. **Leaving.** It never follows further than `arena` from the middle of the island. When nobody is left it goes back and is fully healed after `forget_s`.
8. **Beaten.** The body stays for `body_s`. The boss returns after `returns_s`. The saved world remembers how often it was beaten.

9. **Sounds.** Every warning has its own sound: bite hisses, claw growls, tail rumbles, stomp is a rising bellow, charge scrapes the ground.

`tests/boss_test.gd` plays fights with pretend players: standing still must always lose, an average player must win sometimes, and a good one nearly always.
