# Snap-together building (any engine)

Players build bases from big parts that click onto a grid. The part list is `data/parts.json`; a world may change it in `worlds/ID/data/parts.json`.

## The grid

- A **base** starts with its first floor. That floor lies flat on the planet (at a right angle to "down") and faces the way the player looked, turned 45 degrees for each press of **Q**. Every other part of that base lines up with it.
- One cell is **3 m** across, one level is **3 m** high, and there are **4 levels** (0 to 3). A base reaches at most **12 cells** from its first floor in each direction, and holds at most **300 parts**. A world holds at most 5,000 parts and 200 bases.
- Parts take a **place**: floors and roofs take a cell (`x`, level `y`, `z`, `side` -1). Walls and doorways take an edge: `side` 0 is the edge toward -z of cell `x`, `z`; `side` 1 is the edge toward -x. Two parts never share a place.
- A new base must keep 7 m away from the parts of another base. Nearer than that, build onto the other base.

## What holds a part up

- A floor on level 0 **touches the ground** when solid ground is within 1.6 m under one of its corners or its middle. It reaches down to the ground, so slopes leave no gap.
- A wall or doorway stands on a floor in either of its two cells (not on a roof), or on the wall right under it.
- A floor or roof rests on any wall under one of its four edges.
- A floor or roof can also hang on a neighbouring floor or roof of the same level. Each such step away from solid support counts 1. A part holds while its steps stay within its **span**: 2 for wood and thatch, 3 for stone. Resting on something costs no step, but a part is never better held than what it rests on.
- A part is only built if it holds. A part is only taken down if everything else still holds afterwards (`holds_up`).

## Building and taking down

- With the **building plan** in hand: **left click** builds, **right click** picks the next part, **Q** picks the next place near the crosshair (or turns a first floor). The last part in the list is *Take down*.
- A see-through preview shows where the part goes: green when it fits, red when it does not, with the reason.
- Only places next to existing parts are offered. They are sorted by how close they are to the line of sight.
- The server checks: the player is alive and holds the plan, the part's middle is within 9 m, the place is free and held up, nobody stands inside it, the ground or a tree is not in the way, and the player has the materials. Then it takes the materials.
- **Taking a part down gives back everything it cost.**
- Digs that would cut into a part are refused (`in_building`).

Refusals: `no_room`, `no_support`, `holds_up`, `too_many`, `too_big`, `first_floor`, `near_base`, `in_ground`, `tree`, `blocked`, `too_far`, `missing`.

Test cases: `building_cases.json`. Each case lists pieces already built (`g` true for a floor that touches the ground) and either a part to `place` (with `grounded`) or a piece number to `remove`.
