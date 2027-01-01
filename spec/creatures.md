# Creature rules (any engine)

Numbers: `worlds/ID/data/creatures.json`. The server runs all creatures; players only see the results. Distances are metres.

**Behaviour**
1. **Roam:** walk around within `roam` of home, with pauses. Heals `heal` per second. About two times out of three it instead walks toward a player within `smell`, but never closer than `safe_start` to the starting beach.
2. **Alert:** a living player is noticed within `sight` (`sight_crouched` if crouching, `sight_lying` if lying down) with nothing solid in between, or within 4 m regardless. The creature stops and shows it for `alert_s`. This is the player's warning.
3. **Chase** at `run`. Give up beyond `give_up`, after `lose_sight_s` without seeing the player, or after watching someone it cannot reach for a while (swimming, on a cliff, behind a ditch).
4. **Bite** when the player is within `bite_reach` of its mouth: wind up for `bite_windup_s`, then `bite_damage` if the player is still within reach + 0.5. Then rest for `bite_rest_s`.
5. **Flee** for `flee_s` when hurt below `flee_below` of full health, once. It limps: `run` times `limp`, so a running player can catch it.
6. **Dead:** the body stays for `body_s`. The first player to gather it gets `loot`.

Being hit makes it flinch for 0.35 s and drops a bite in progress, at most once every 2.5 s. A creature that is hit always notices who did it.

**Hunting animals** (only kinds with `prey_sight`): a hunter that sees no player looks for a *young* plant-eater within `prey_sight`, never a grown one. It chases for at most `prey_patience_s`, bites while running for `prey_damage`, and rests by its meal for 20 s. A player close by is more interesting. Hit by a tail it tries again with the chance `brave` if it has more than 40% health, or else runs off for 4 s. About half of all hunts should end with a meal.

## Plant-eaters in herds (kinds with `herd`)

James, 1 January 2027: they run away together, but whip their tail at anyone who gets too close.

1. **Herd:** `grown` and `young` animals (from, to) around a shared middle, within `spread`. Young ones have `young_size`, `young_health`, `young_speed` and `young_loot` as shares of a grown one. They eat most of the time, and the whole herd moves on every 35 to 80 s.
2. **Look up:** someone closer than `notice` times the scare distance makes them raise their heads and watch for `alert_s`. Then they get used to it.
3. **Run:** closer than `scare` (`scare_crouched`, `scare_lying`, `scare_hunter` for a hunting animal), or when one is hurt, the whole herd runs away together for `run_s`. Below `limp_below` of its health an animal limps.
4. **Tail:** a grown one that is running or hurt turns its tail towards whoever is within `near`, for `windup` seconds. Then everybody within `reach` who is not in front of it (`not_ahead`) loses `damage`, hunters `damage_hunters`. At most once every `every` seconds. The answer: keep your distance, or stay in front of it.
5. **Number:** one herd near each player, `most_herds` in all, never within `safe_start` of the start.

Test: `tests/plant_eaters_test.gd`.

**Movement:** follows the real ground, so dug pits and walls count. It climbs up to 1.3 m per metre, hops onto ledges up to `hop` high while chasing or fleeing, and never enters deep water. It drops at most 1.2 m when roaming and 3 m when chasing.

**Population:** up to `near_player` of a kind around each player, appearing `spawn_near` to `spawn_far` away on dry open land and out of sight if possible, never within `safe_start` of the starting beach. They leave when every player is further than `leave_beyond`. At most `most` at once. Creatures are not saved; a loaded world fills up again.
