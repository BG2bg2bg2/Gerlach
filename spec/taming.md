# Taming (any engine)

James, 1 January 2027: every creature can be tamed, bosses too, in one very easy and one very hard way. A tame can never be lost.

Numbers: `tame` in `worlds/ID/data/creatures.json`. A creature without them uses the defaults in `Tames.DEFAULTS`, so there is no creature that cannot be tamed.

**Easy: put it to sleep**
1. Every tranquilizer that hits adds its `torpor` from `data/weapons.json` (times the power of the throw). A dart that hits is used up; one that misses can be picked up.
2. At `torpor` the animal falls asleep for `sleep_s` seconds. More darts make it sleep longer.
3. Feed it `food` times: `diet` is `meat`, `plants` or `both`. What it has eaten still counts when it wakes up and is put to sleep again.

**Hard: win its trust** (the assistant's proposal, James asked for a very hard way without saying which)
1. Hold its food in your hand, come close while it is awake, and feed it `trust` times, at most once every `trust_every_s`. It goes on hunting you or running away in between.
2. Any wound takes all trust away.
3. Such a tame has 25% more health and damage.

Young animals need half of everything. Taming a boss counts as beating it, so it returns later.

**Tames**
- A tame is a line in its owner's saved data: `id`, `kind`, `size`, `saddle`, `bonus`, `out`. The animal in the world is only its body.
- It can be summoned to any place with ground beside the player and called back at any time. It comes back healthy.
- When the body dies, the tame is in the inventory again at once. When the owner dies, all go back to the inventory.
- After loading a world, those that were out step out again beside their owner.
- They follow, and attack what hunts their owner or what their owner strikes. They never touch an animal with torpor, so they do not spoil a taming.
- Following: a tame that meets an obstacle picks a side and walks along its edge until the way is free. While its owner is above ground, cave mouths and deep holes count as obstacles, so it does not walk into them; it follows an owner who goes into a cave.
- It is brought along when it is more than 60 m away, or when it came no closer for 3 seconds (5 seconds within 22 m). It then appears behind its owner's back, 11 m away or more and out of view, and walks up. Only if there is no such place does it appear right beside its owner.
- Against a boss their damage counts for about a third, and its hits count double on them, so they help but do not win the fight alone.
- Players cannot hurt them. Wild animals and bosses can.

Test: `tests/tame_test.gd`, and `tools/net_tame_test.sh` for two players.
