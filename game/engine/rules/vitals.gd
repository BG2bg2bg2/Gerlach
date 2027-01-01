class_name Vitals extends RefCounted
## Health, stamina, food and water. They matter, but are not a constant chore.

const FOOD_SECONDS := 1500.0
const WATER_SECONDS := 1080.0
const COLD := 8.0 ## degrees; colder than this hurts without a fire

var health := 100.0
var stamina := 100.0
var food := 100.0
var water := 100.0
var winded := false
var cold := false

func tick(dt: float, air: float, fire: bool, running: bool) -> void:
	if dead():
		return
	food = maxf(food - 100.0 / FOOD_SECONDS * dt, 0.0)
	water = maxf(water - 100.0 / WATER_SECONDS * dt, 0.0)
	stamina = clampf(stamina + (-13.0 if running else 20.0) * dt, 0.0, 100.0)
	if stamina <= 0.0:
		winded = true
	elif stamina > 25.0:
		winded = false
	cold = air < COLD and not fire
	var change := 0.0
	if cold:
		change -= 0.4
	if food <= 0.0:
		change -= 0.8
	if water <= 0.0:
		change -= 0.8
	if change == 0.0 and food > 25.0 and water > 25.0:
		change = 0.5
	health = clampf(health + change * dt, 0.0, 100.0)

## A night in bed: you wake up healed, hungrier and thirstier, but sleep never kills.
func sleep(seconds: float) -> void:
	food = maxf(food - 100.0 / FOOD_SECONDS * seconds, minf(food, 5.0))
	water = maxf(water - 100.0 / WATER_SECONDS * seconds, minf(water, 5.0))
	stamina = 100.0
	health = minf(health + 0.5 * seconds, 100.0)

func eat(item: Dictionary) -> void:
	food = minf(food + item.get("food", 0.0), 100.0)
	water = minf(water + item.get("water", 0.0), 100.0)
	health = clampf(health + item.get("heal", 0.0) - item.get("hurt", 0.0), 0.0, 100.0)

func hurt(n: float) -> void:
	health = maxf(health - n, 0.0)

func dead() -> bool:
	return health <= 0.0

func save() -> Dictionary:
	return {"health": health, "stamina": stamina, "food": food, "water": water}

func restore(d: Dictionary) -> void:
	for k: String in save():
		set(k, float(d.get(k, 100.0)))
