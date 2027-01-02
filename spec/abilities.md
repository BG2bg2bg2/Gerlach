# Abilities of tames (any engine)

James, 1 January 2027: every tame has one thing that no other animal does. He chose each one himself. Numbers marked (proposed) are the assistant's.

Numbers: `ability` in `worlds/ID/data/creatures.json`: `{"id", "name", "text", ...}`. A creature without one simply has none. Code: `net/abilities.gd`. Only tames have abilities; wild animals behave as before.

| Animal | `id` | What it does |
|---|---|---|
| Deinonychus | `flank` | Stays behind a boss, bites after each missed attack, then falls back |
| Tenontosaurus | `taunt` | All opponents attack it first. It runs in circles just ahead of them, and its tail wears them down |
| Suchomimus | `hold` | Pins an enemy with its thumb claw for a few seconds. Bosses are only slowed |
| Borealopelta | `reflect` | Half of the damage it receives goes back to the attacker |
| Sauroposeidon | `camp` | A walking home: rest beside it, and come back to life there |
| Ouranosaurus | `climate` | Near it nobody gets too hot or too cold |

**Who an enemy attacks**
1. A Borealopelta closer than `near` (5 m, proposed).
2. Otherwise a Tenontosaurus closer than `far` (35 m, proposed).
3. Otherwise whoever it would have chosen anyway.

This counts for animals that are hunting a player or a tame already, and for an awake boss. Peaceful animals stay peaceful. Only tames whose owner is alive count.

**Taunt**: while something is after it, it runs in a circle of `circle` metres, at most `run` m/s (8.2, proposed: faster than Deinonychus 7.8 and Suchomimus 7.6, slower than a running player 9.0), and keeps `gap` metres between its body and the closest pursuer. Every `every` seconds the tail hits all pursuers within `reach`. After `runs` seconds it catches its breath for `rests` seconds at `slow` times the speed of its hunters, and then they get it. Wild herds do not change.

**Flank**: waits `wait` metres behind the boss, out of reach of its tail. An attack that hits nobody gives the flankers a bite each, at most `most` for one miss. It counts for `bite` of its damage (half, proposed), not for a third like other hits of tames. Against other animals it fights as before.

**Hold**: every `every` seconds, for `seconds`. A pinned animal can neither move nor bite. A boss thinks and moves at `boss_slow` of its speed for that time.

**Reflect**: `share` of the damage that was really received. It still takes the full hit itself. Reflected damage is never reflected again. Darts and players do no damage to tames, so there is nothing to reflect.

**Boss fights**: all other hits of tames together can take at most 5 health per second from a boss (`TEAM_PER_S`, more when it has more health for more players), however many tames there are. Without this, six tames beat Suchomimus in 37 seconds while their owner only watched.

**Camp**: who stands still within `near` metres heals `heal` per second. When its owner dies, this animal stays where it is, and the owner wakes beside it. If it has fallen, is in the inventory, or stands at the center of the Earth, the owner wakes on the beach as always. Crafting works everywhere already.

**Climate**: within `near` metres of it the air is never colder than `low` or warmer than `high`, for everybody, and a body that is too cold or too hot recovers at `speed` degrees per second.

Test: `tests/abilities_test.gd`. The boss fight without these tames must stay exactly as James approved it: `tests/boss_test.gd`.
