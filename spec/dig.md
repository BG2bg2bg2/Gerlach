# Dig rules (any engine)

A dig is a small instruction. Every computer applies the same instructions in the same order.

| Field | Meaning |
|---|---|
| kind | 0 = dig, 1 = fill |
| x, y, z | center, whole numbers in 1/16 m |
| r | radius, whole number in 1/16 m |
| ground | type left behind when filling, see `ground.md` |

The tool and ground decide the reach, the largest radius and the time per dig (`ground.md`).

The server accepts a dig only if:
1. kind is 0 or 1 -> otherwise `bad_kind`
2. r is 8 (0.5 m) up to the tool's largest radius -> otherwise `bad_radius`
3. the center is within the tool's reach plus 2 m of the player's eyes -> otherwise `too_far`
4. at least 88% of the time per dig has passed since that player's last accepted dig -> otherwise `too_fast`
5. a fill does not touch any player: distance from center to the player's middle is at least radius + 1.1 m -> otherwise `blocked`
6. the tool can dig that ground -> otherwise `too_hard`
7. a fill is paid for with matching items -> otherwise `no_material`

The button must be held for the whole time per dig; letting go starts over.
Checks run in this order and the first failure is returned. Accepted digs get the next number, starting at 1.

Checks 1 to 5 have test cases, using a reach of 10 m, a largest radius of 64 and 1700 ms: `dig_cases.json`. `ok` means accepted.
