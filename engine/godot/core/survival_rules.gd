class_name SurvivalRules
extends RefCounted
## Pure survival rules. No nodes, no signals, no autoloads.
##
## Stats dictionary keys: health, stamina, food, water, breath (0..100),
## warmth (Celsius) and rest (seconds since running or swimming).
##
## Input dictionary keys: running (bool), swimming (bool),
## head_under (bool), env_temp (float, Celsius).
##
## Config dictionary keys: warmth_speed, food_per_s, water_per_s, run_drain,
## cold, cold_food, hot, hot_water, run_stamina, swim_stamina, rest_delay,
## stamina_regen, breath_loss, breath_gain, hunger_harm, thirst_harm,
## drown_harm, freezing, cold_harm, burning, heat_harm, heal_min, heal,
## fall_safe_speed, fall_harm, start_warmth.


## A brand new player: 100 in everything, warmth = start_warmth, rest = 0.
static func fresh(cfg: Dictionary) -> Dictionary:
	var start_warmth: float = float(cfg["start_warmth"])
	var stats: Dictionary = {}
	stats["health"] = 100.0
	stats["stamina"] = 100.0
	stats["food"] = 100.0
	stats["water"] = 100.0
	stats["breath"] = 100.0
	stats["warmth"] = start_warmth
	stats["rest"] = 0.0
	return stats


## Advances the simulation by dt seconds and returns a changed copy.
## The dictionary passed in is never modified.
static func tick(stats: Dictionary, input: Dictionary, dt: float, cfg: Dictionary) -> Dictionary:
	var out: Dictionary = stats.duplicate()

	var env_temp: float = float(input["env_temp"])
	var running: bool = bool(input["running"])
	var swimming: bool = bool(input["swimming"])
	var head_under: bool = bool(input["head_under"])

	# 1. Warmth moves toward the environment temperature.
	var warmth: float = float(out["warmth"])
	var warmth_speed: float = float(cfg["warmth_speed"])
	var step: float = warmth_speed * dt
	if env_temp > warmth:
		warmth = minf(warmth + step, env_temp)
	elif env_temp < warmth:
		warmth = maxf(warmth - step, env_temp)
	out["warmth"] = warmth

	# 2. Food and water use for this tick.
	var food_use: float = float(cfg["food_per_s"])
	var water_use: float = float(cfg["water_per_s"])
	if running:
		var run_drain: float = float(cfg["run_drain"])
		food_use *= run_drain
		water_use *= run_drain
	if warmth < float(cfg["cold"]):
		food_use *= float(cfg["cold_food"])
	if warmth > float(cfg["hot"]):
		water_use *= float(cfg["hot_water"])

	# 3. Spend food and water, never below zero.
	var food: float = float(out["food"])
	var water: float = float(out["water"])
	food = maxf(food - food_use * dt, 0.0)
	water = maxf(water - water_use * dt, 0.0)
	out["food"] = food
	out["water"] = water

	# 4. Stamina cost, rest timer and regeneration.
	var stamina: float = float(out["stamina"])
	var rest: float = float(out["rest"])
	if running:
		stamina -= float(cfg["run_stamina"]) * dt
		rest = 0.0
	elif swimming:
		stamina -= float(cfg["swim_stamina"]) * dt
		rest = 0.0
	else:
		rest += dt
		if rest >= float(cfg["rest_delay"]):
			stamina += float(cfg["stamina_regen"]) * dt
	stamina = clampf(stamina, 0.0, 100.0)
	out["stamina"] = stamina
	out["rest"] = rest

	# 5. Breath.
	var breath: float = float(out["breath"])
	if head_under:
		breath -= float(cfg["breath_loss"]) * dt
	else:
		breath += float(cfg["breath_gain"]) * dt
	breath = clampf(breath, 0.0, 100.0)
	out["breath"] = breath

	# 6. Harm per second from every active condition.
	var harm: float = 0.0
	var any_harm: bool = false
	if food <= 0.0:
		harm += float(cfg["hunger_harm"])
		any_harm = true
	if water <= 0.0:
		harm += float(cfg["thirst_harm"])
		any_harm = true
	if breath <= 0.0:
		harm += float(cfg["drown_harm"])
		any_harm = true
	if warmth <= float(cfg["freezing"]):
		harm += float(cfg["cold_harm"])
		any_harm = true
	if warmth >= float(cfg["burning"]):
		harm += float(cfg["heat_harm"])
		any_harm = true

	# 7. Health.
	var health: float = float(out["health"])
	if any_harm:
		health -= harm * dt
	elif food >= float(cfg["heal_min"]) and water >= float(cfg["heal_min"]):
		health += float(cfg["heal"]) * dt
	out["health"] = clampf(health, 0.0, 100.0)

	return out


## The harms active right now, in order: hunger, thirst, drowning, cold, heat.
static func causes(stats: Dictionary, cfg: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var food: float = float(stats["food"])
	var water: float = float(stats["water"])
	var breath: float = float(stats["breath"])
	var warmth: float = float(stats["warmth"])
	if food <= 0.0:
		out.append("hunger")
	if water <= 0.0:
		out.append("thirst")
	if breath <= 0.0:
		out.append("drowning")
	if warmth <= float(cfg["freezing"]):
		out.append("cold")
	if warmth >= float(cfg["burning"]):
		out.append("heat")
	return out


## Adds the item's values to the matching stats, clamped to 0..100.
## Only keys present in both dictionaries are touched.
static func eat(stats: Dictionary, food: Dictionary) -> Dictionary:
	var out: Dictionary = stats.duplicate()
	for key: String in food.keys():
		if not out.has(key):
			continue
		var value: float = float(food[key])
		var current: float = float(out[key])
		out[key] = clampf(current + value, 0.0, 100.0)
	return out


## Health lost from a landing at the given speed.
static func fall_damage(speed: float, cfg: Dictionary) -> float:
	var safe: float = float(cfg["fall_safe_speed"])
	if speed <= safe:
		return 0.0
	return (speed - safe) * float(cfg["fall_harm"])

