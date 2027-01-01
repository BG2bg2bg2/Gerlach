class_name FirstHour
extends Node
## Times the opening: runs like a player who knows the recipes, from waking up to a hatchet, a stone pick and a spear.
## It walks for real (no jumping to places), so the seconds are a lower limit for a person. Raptors are on.
var m: Node
var a: Autoplay
var t0: int
var log: Array = []

func mark(what: String) -> void:
	log.append([what, (Time.get_ticks_msec() - t0) / 1000.0])
	print("  %6.1f s  %s" % [(Time.get_ticks_msec() - t0) / 1000.0, what])

func inv(item: String) -> int:
	return int(m.session.life.inventory.get(item, 0))

## Walks (runs) toward a point until within `near` metres, steering and jumping over bumps. False if stuck.
func walk_to(at: Vector3, near: float, limit: float = 60.0) -> bool:
	var p: Player = m.player
	var began: int = Time.get_ticks_msec()
	var last: Vector3 = p.global_position
	var still: float = 0.0
	var side: float = 0.0
	while Time.get_ticks_msec() - began < limit * 1000.0:
		if p.dead:
			await _revive()
			return false
		var up: Vector3 = p.up_now()
		var to: Vector3 = at - p.global_position
		var flat: Vector3 = to - up * to.dot(up)
		if flat.length() < near:
			a._keys()
			return true
		var look: Vector3 = flat.normalized()
		if side != 0.0:
			look = look.rotated(up, side)
		p.global_basis = Basis.looking_at(look, up)
		p.pitch = 0.0
		a._keys({"dir": Vector2(0, -1), "fast": true, "jump": still > 0.4})
		await get_tree().physics_frame
		var moved: float = p.global_position.distance_to(last)
		last = p.global_position
		still = still + get_physics_process_delta_time() if moved < 0.02 else maxf(0.0, still - 0.05)
		if still > 1.5:
			side = [0.9, -0.9][randi() % 2]
		elif still == 0.0 and side != 0.0 and randf() < 0.02:
			side = 0.0
	a._keys()
	return false

var deaths: int = 0
func _revive() -> void:
	deaths += 1
	mark("DIED (%s)" % m.hud.death_text.text)
	await get_tree().create_timer(1.0).timeout
	m.session.life.ask("wake")
	await a._until(func() -> bool: return not m.player.dead and m.player.settled, 30.0)

func gather(kind: String, want_item: String, want: int) -> void:
	var life: Life = m.session.life
	var skip: Dictionary = {}
	while inv(want_item) < want:
		var best: int = -1
		var d: float = INF
		for i: int in life.pickups.size():
			if life.pickups[i].item == kind and not life.taken.has(i) and not skip.has(i):
				var dd: float = life.pickups[i].pos.distance_to(m.player.global_position)
				if dd < d:
					d = dd
					best = i
		if best < 0:
			mark("no more %s" % kind)
			return
		if await walk_to(life.pickups[best].pos, 2.5):
			var before: int = inv(want_item)
			life.ask("pickup", best)
			await get_tree().create_timer(0.35).timeout  # pressing E
			if inv(want_item) == before:
				var up: Vector3 = m.player.up_now()
				var gap: Vector3 = life.pickups[best].pos - m.player.global_position
				mark("COULD NOT pick up %s: %.1f m away, %.1f m up or down" % [kind, gap.length(), gap.dot(up)])
				skip[best] = true
				continue
			mark("picked up %s (%.0f m away), now %d %s" % [kind, d, inv(want_item), want_item])
		else:
			skip[best] = true

func craft(item: String) -> void:
	await get_tree().create_timer(1.5).timeout  # open Tab, click, close
	m.session.life.ask("craft", 0, item)
	await get_tree().create_timer(0.3).timeout
	mark("crafted %s: %s" % [item, "yes" if inv(item) > 0 else "NO"])

var need_wood: int = 5
func chop() -> void:
	var nature: Nature = m.session.nature
	var p: Player = m.player
	var tries: int = 0
	while inv("wood") < need_wood and tries < 8:
		tries += 1
		var near: Array = nature.cells_near(p.global_position, 200.0).filter(func(id: int) -> bool: return nature.standing(id) and not nature.thing(id).rock)
		near.sort_custom(func(x: int, y: int) -> bool: return nature.thing(x).pos.distance_to(p.global_position) < nature.thing(y).pos.distance_to(p.global_position))
		if near.is_empty():
			mark("no tree")
			return
		var id: int = near[0]
		var t: Dictionary = nature.thing(id)
		var d: float = t.pos.distance_to(p.global_position)
		if not await walk_to(t.pos, float(t.wide) + 1.6):
			continue
		p.hands.select(p.hands.bar.find("hatchet"))
		var began: int = Time.get_ticks_msec()
		while not nature.cut.has(id) and Time.get_ticks_msec() - began < 20000:
			a._look_at(t.pos + t.up * 1.3)
			a._keys({"hold": DigRules.DIG})
			await get_tree().physics_frame
		a._keys()
		await get_tree().create_timer(0.3).timeout
		mark("chopped a %s %.0f m away in %.1f s, wood %d" % [t.kind, d, (Time.get_ticks_msec() - began) / 1000.0, inv("wood")])

func run() -> void:
	var p: Player = m.player
	await a._until(func() -> bool: return p.settled, 40.0)
	await get_tree().create_timer(2.0).timeout
	t0 = Time.get_ticks_msec()
	mark("awake on the beach")
	var plans: Dictionary = m.session.life.recipes
	var want: Dictionary = {}
	for made: String in ["hatchet", "stone_pick", "spear"]:
		for n: String in plans[made].needs:
			want[n] = int(want.get(n, 0)) + int(plans[made].needs[n])
	mark("needs in total: %s" % want)
	need_wood = int(want.get("wood", 0))
	await gather("berry", "fiber", int(want.fiber))
	await gather("stone", "stone", int(want.stone))
	await craft("hatchet")
	await chop()
	await craft("stone_pick")
	await craft("spear")
	var done: bool = inv("stone_pick") > 0 and inv("spear") > 0 and inv("hatchet") > 0
	print("FIRSTHOUR " + JSON.stringify({"seed": int(m.args.get("seed", "7")), "done": done, "seconds": (Time.get_ticks_msec() - t0) / 1000.0, "deaths": deaths, "health": m.session.life.stats.get("health", 0), "food": m.session.life.stats.get("food", 0), "water": m.session.life.stats.get("water", 0), "steps": log}))
	get_tree().quit()
