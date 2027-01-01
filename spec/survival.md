# Survival rules (any engine)

Numbers live in `data/survival.json`. The server runs these rules; players only see the results.

Stats: `health`, `stamina`, `food`, `water`, `breath` (all 0 to 100), `warmth` (how warm the body is, in Celsius) and `rest` (seconds since running or swimming).
Conditions: `running`, `swimming`, `head_under` (true/false) and `env_temp` (Celsius).

One tick of `dt` seconds, in this order:
1. `warmth` moves toward `env_temp` by at most `warmth_speed * dt`.
2. Food use is `food_per_s`, water use is `water_per_s`. Running multiplies both by `run_drain`. Warmth below `cold` multiplies food use by `cold_food`. Warmth above `hot` multiplies water use by `hot_water`.
3. Food and water go down by their use times `dt`, never below 0.
4. Running costs `run_stamina` per second. Otherwise swimming costs `swim_stamina` per second. Either one sets `rest` to 0; otherwise `rest` grows by `dt`, and once `rest` is at least `rest_delay`, stamina grows by `stamina_regen * dt`. Stays 0 to 100.
5. Breath drops by `breath_loss * dt` when `head_under`, otherwise grows by `breath_gain * dt`. Stays 0 to 100.
6. Harm per second is the sum of: `hunger_harm` if food is 0, `thirst_harm` if water is 0, `drown_harm` if breath is 0, `cold_harm` if warmth is at or below `freezing`, `heat_harm` if warmth is at or above `burning`.
7. With any harm, health drops by harm times `dt`. With none, and food and water both at least `heal_min`, health grows by `heal * dt`. Stays 0 to 100.

Other rules:
- Landing faster than `fall_safe_speed` costs (speed - `fall_safe_speed`) * `fall_harm` health.
- Eating adds the item's values to the matching stats, never above 100.
- A new player has 100 in everything, `warmth` = `start_warmth`, `rest` = 0.

Test cases: `survival_cases.json`

## Air temperature (`data/climate.json`)
`equator` minus `pole_drop` times (closeness to a pole, 0 to 1, squared) minus `height_drop` per metre above the sea. In water, `water_drop` colder. More than `underground_depth` below the natural ground it is always `underground`.

## Water
The sea fills places where the natural ground is below sea level, down to 6 m under the sea floor. Holes dug on land stay dry, however deep.

## Death
At 0 health the player dies. **They keep everything they carry, always** (James, 31 December 2026). They wake up on the starting beach with full stats, also when they left the game while dead. Nothing is dropped, and nobody else can take anything. Things that were thrown and lie on the ground stay where they are.
