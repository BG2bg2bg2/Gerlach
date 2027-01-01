# Trees and rocks (any engine)

Numbers: `data/nature.json`. They are never stored, only worked out from the world's seed, like the ground.

- The planet is divided into cells of about `cell` metres (a grid on each side of a cube, pushed out into a ball). Each cell holds one thing or nothing, decided by the seed, the cell number and a forest pattern.
- Nothing below `lowest` metres above the sea, on steep ground, over caves, or within `clear_start` of the starting beach. Conifers prefer cool and high places, tree ferns warm and low ones.
- Cells without a tree have a chance for a **boulder**, or a rarer **metal rock**. Both are twice as common on high ground.
- **Marker rocks:** if there is a deposit under an otherwise empty cell, there is a chance (`markers`) of a small rock in that ore's color. Aiming at it tells how deep the deposit is.
- **Working on it:** each hit with an item that has the kind's `by` number (`chop` or `mine`, see `data/weapons.json`) takes that much from its `health`. Hatchets chop and mine slowly, picks only mine but faster.
- Trees give all their wood to the player who fells them. Rocks give a share with every hit. Amounts are the kind's `gives` times its size, rounded.
- Things grow back after `regrow_s`, but not while someone is within 15 m. The time left is saved.
- They also disappear, without giving anything, when the ground under them is dug away.
- Creatures and players cannot walk through them.

# Deposits

Numbers: `data/ores.json`. A deposit is a blob in the rock where a slow noise with pattern size `size` is above `rarity`, starting `from` metres below the natural surface. Where two overlap, the later one in the file wins. Ground types and tools: `ground.md`.
