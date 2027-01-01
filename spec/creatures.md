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

**Movement:** follows the real ground, so dug pits and walls count. It climbs up to 1.3 m per metre, hops onto ledges up to `hop` high while chasing or fleeing, and never enters deep water. It drops at most 1.2 m when roaming and 3 m when chasing.

**Population:** up to `near_player` of a kind around each player, appearing `spawn_near` to `spawn_far` away on dry open land and out of sight if possible, never within `safe_start` of the starting beach. They leave when every player is further than `leave_beyond`. At most `most` at once. Creatures are not saved; a loaded world fills up again.
