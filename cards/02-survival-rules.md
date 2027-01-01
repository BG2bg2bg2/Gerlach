TASK: Write a Godot 4.7 typed GDScript file with the survival rules below. Pure rules, no nodes.
FILE TO WRITE: core/survival_rules.gd

RULES TEXT:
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

CODE RULES:
- First lines: `class_name SurvivalRules` then `extends RefCounted`
- cfg is a Dictionary holding the numbers above by name (values may be int or float).
- static func fresh(cfg: Dictionary) -> Dictionary
- static func tick(stats: Dictionary, input: Dictionary, dt: float, cfg: Dictionary) -> Dictionary
  Return a changed copy (stats.duplicate()). Never change the dictionary passed in.
- static func causes(stats: Dictionary, cfg: Dictionary) -> PackedStringArray
  The harms active right now, in this order: "hunger", "thirst", "drowning", "cold", "heat". Same conditions as step 6.
- static func eat(stats: Dictionary, food: Dictionary) -> Dictionary
  Changed copy. food looks like {"food": 12, "water": 6}. Only touch keys that exist in both. Clamp 0 to 100.
- static func fall_damage(speed: float, cfg: Dictionary) -> float
  0.0 at or below fall_safe_speed.
- Read every Dictionary value as `var x: float = float(d["key"])`. Never use := on a value read from a Dictionary.
- In step 6 compare food, water and breath with <= 0.0.

MUST NOT: print, use nodes, autoloads or signals.
OUTPUT: the full file only.
