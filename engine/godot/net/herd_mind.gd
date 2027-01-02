class_name HerdMind
extends RefCounted
## How plant-eaters live together. Only the server uses this. Rules and numbers: spec/creatures.md and creatures.json.
## They graze around a shared middle, look up when someone comes near, and run away together.
## Whoever gets too close behind a grown one is hit by its tail (James, 1 January 2027: run with the herd, but whip).

class Herd:
	var kind: String
	var middle: Vector3            # the herd grazes around this place
	var goal: Vector3
	var move_in: float = 40.0      # seconds until it goes to another place
	var danger: Vector3            # where it runs away from
	var run_s: float = 0.0         # seconds it still runs
	var calm_s: float = 0.0        # seconds it does not mind someone who keeps his distance

var all: Dictionary = {}           # herd number -> Herd
var whips: int = 0                 # counter for tests
var _c: Creatures
var _next: int = 1


func _init(p_creatures: Creatures) -> void:
	_c = p_creatures


func members(number: int) -> Array:
	return _c.beasts.values().filter(func(b: Creatures.Beast) -> bool: return b.herd == number and b.state != Creatures.DEAD)


## The clock of the herds themselves. The animals think on their own, see think().
func tick(dt: float) -> void:
	for number: int in all.keys():
		var h: Herd = all[number]
		var them: Array = members(number)
		if them.is_empty():
			all.erase(number)
			continue
		h.run_s = maxf(0.0, h.run_s - dt)
		h.calm_s = maxf(0.0, h.calm_s - dt)
		if h.run_s > 0.0:
			# Where they are when they stop is their new place.
			h.middle = _average(them)
			h.move_in = 40.0
			continue
		h.move_in -= dt
		if h.move_in <= 0.0:
			h.move_in = _c._rng.randf_range(35.0, 80.0)
			var rules: Dictionary = _c.kinds[them[0].kind]
			for i: int in 6:
				var up: Vector3 = _c.session.world.up_at(h.middle)
				var spot: Vector3 = _c.session.world.surface_near(h.middle + _side(up).rotated(up, _c._rng.randf() * TAU) * _c._rng.randf_range(12.0, float(rules.roam)))
				if _c.session.world.natural_height(spot) > 2.0 and spot.distance_to(_c._start) > float(rules.safe_start):
					h.middle = spot
					break


func _average(them: Array) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for b: Creatures.Beast in them:
		sum += b.pos
	return sum / them.size()


func _side(up: Vector3) -> Vector3:
	return up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()


# --- Appearing ---

## A new herd for a player who has none near.
func populate(kind: String, rules: Dictionary, living: Array) -> void:
	for id: int in living:
		var near: Vector3 = _c.session.poses[id].origin
		# Each kind counts for itself, or the first one would keep all others away.
		var same: Array = all.values().filter(func(h: Herd) -> bool: return h.kind == kind)
		if same.size() >= int(rules.most_herds) or same.any(func(h: Herd) -> bool: return h.middle.distance_to(near) < float(rules.spawn_far) + 60.0):
			continue
		var spot: Vector3 = _c._spawn_spot(near, rules)
		if spot != Vector3.INF:
			call_herd(kind, spot)


func call_herd(kind: String, at: Vector3) -> int:
	var rules: Dictionary = _c.kinds[kind]
	var h: Herd = Herd.new()
	h.kind = kind
	h.middle = at
	var number: int = _next
	_next += 1
	all[number] = h
	var up: Vector3 = _c.session.world.up_at(at)
	var grown: int = _c._rng.randi_range(int(rules.herd.grown[0]), int(rules.herd.grown[1]))
	var young: int = _c._rng.randi_range(int(rules.herd.young[0]), int(rules.herd.young[1]))
	for i: int in grown + young:
		for go: int in 12:
			var away: float = 0.0 if i == 0 and go == 0 else _c._rng.randf_range(4.0, float(rules.herd.spread))
			var ground: Vector3 = _c.session.world.ground_under(_c.session.world.surface_near(at + _side(up).rotated(up, _c._rng.randf() * TAU) * away), 2.0, 4.0)
			if not ground.is_finite() or not _c._room_at(ground) or _c.beasts.values().any(func(o: Creatures.Beast) -> bool: return o.pos.distance_to(ground) < float(rules.apart)):
				continue
			var is_young: bool = i >= grown
			var b: Creatures.Beast = _c.beasts[_c.spawn(kind, ground, _c._rng.randf_range(float(rules.herd.young_size[0]), float(rules.herd.young_size[1])) if is_young else 1.0)]
			b.herd = number
			b.time = _c._rng.randf_range(1.0, 9.0)
			break
	return number


# --- Thinking ---

func think(b: Creatures.Beast, rules: Dictionary, dt: float) -> void:
	b.time -= dt
	if b.state == Creatures.DEAD:
		_c._stay_on_ground(b, dt)
		if b.time <= 0.0:
			_c._leave.rpc(b.id)
		return
	if _c._nearest_player(b.pos) > Creatures.ACTIVE_RANGE:
		return
	# Somebody who stands still only feels the ground now and then; that is most of the work.
	var still: bool = b.state in [Creatures.IDLE, Creatures.ALERT] and b.look_in > dt and b.fall == 0.0
	if not still and not _c._stay_on_ground(b, dt):
		return
	if not all.has(b.herd):
		all[b.herd] = Herd.new()
		all[b.herd].middle = b.pos
		all[b.herd].kind = b.kind
	var h: Herd = all[b.herd]
	b.whip_in -= dt
	b.look_in -= dt
	if b.look_in <= 0.0:
		b.look_in = 0.2
		_watch(b, h, rules)
	if b.state == Creatures.WINDUP:
		_swing(b, rules, dt)
		return
	if b.state == Creatures.FLINCH:
		if b.time <= 0.0:
			_c._set_state(b, Creatures.FLEE, 0.0)
		return
	if h.run_s > 0.0:
		_run(b, h, rules, dt)
		return
	match b.state:
		Creatures.ALERT:
			_c._turn(b, b.goal - b.pos, float(rules.turn) * 0.5, dt)
			if b.time <= 0.0:
				_c._set_state(b, Creatures.IDLE, _c._rng.randf_range(4.0, 10.0))
		Creatures.ROAM:
			var stuck: bool = not _c._walk(b, b.goal - b.pos, float(rules.walk) * (1.15 if b.size < 1.0 else 1.0), float(rules.turn), dt, 1.2)
			if stuck or b.time <= 0.0 or b.pos.distance_to(b.goal) < 1.5:
				_c._set_state(b, Creatures.IDLE, _c._rng.randf_range(10.0, 26.0))
		Creatures.IDLE:
			b.health = minf(b.health + float(rules.heal) * dt, b.max_health)
			if b.time <= 0.0:
				var up: Vector3 = _c.session.world.up_at(h.middle)
				b.goal = h.middle + _side(up).rotated(up, _c._rng.randf() * TAU) * float(rules.herd.spread) * sqrt(_c._rng.randf())
				_c._set_state(b, Creatures.ROAM, 30.0)
		_:
			_c._set_state(b, Creatures.IDLE, _c._rng.randf_range(2.0, 6.0))


## Who is a danger: living players, and hunters that are awake. {at, far, scare}: closer than "scare" it runs.
func _dangers(b: Creatures.Beast, rules: Dictionary) -> Array:
	var out: Array = []
	for id: int in _c._living():
		var pose: Transform3D = _c.session.poses[id]
		var doing: int = int(_c.session.flags.get(id, 0))
		var scare: float = float(rules.scare_lying) if doing & Player.FLAG_LIE else (float(rules.scare_crouched) if doing & Player.FLAG_CROUCH else float(rules.scare))
		out.append({"at": pose.origin, "far": b.pos.distance_to(pose.origin), "scare": scare, "player": id})
	for o: Creatures.Beast in _c.beasts.values():
		if o.state not in [Creatures.DEAD, Creatures.ASLEEP] and o.herd == 0 and (o.owner == 0 or o.foe != 0) and not _c.kinds[o.kind].has("attacks") and b.pos.distance_to(o.pos) < 40.0:
			out.append({"at": o.pos, "far": b.pos.distance_to(o.pos), "scare": float(rules.scare_hunter), "beast": o})
	return out


func _watch(b: Creatures.Beast, h: Herd, rules: Dictionary) -> void:
	var close: Dictionary = {}
	for d: Dictionary in _dangers(b, rules):
		if close.is_empty() or d.far - d.scare < close.far - close.scare:
			close = d
	if close.is_empty():
		return
	if b.size >= 1.0 and b.whip_in <= 0.0 and b.state != Creatures.WINDUP and close.far < float(rules.tail.near) and (h.run_s > 0.0 or b.health < b.max_health):
		b.goal = close.at
		b.whip_in = float(rules.tail.every)
		_c._set_state(b, Creatures.WINDUP, float(rules.tail.windup))
		return
	if close.far < close.scare and _notices(b, close.at):
		scare(b.herd, close.at, float(rules.run_s))
	elif h.run_s <= 0.0 and h.calm_s <= 0.0 and close.far < close.scare * float(rules.notice) and b.state in [Creatures.IDLE, Creatures.ROAM] and _notices(b, close.at):
		b.goal = close.at
		_c._set_state(b, Creatures.ALERT, float(rules.alert_s) * _c._rng.randf_range(0.7, 1.3))
		# After looking for a while, they go on eating.
		if _c._rng.randf() < 0.25:
			h.calm_s = float(rules.alert_s) * 2.5


func _notices(b: Creatures.Beast, at: Vector3) -> bool:
	var up: Vector3 = _c.session.world.up_at(b.pos)
	return b.pos.distance_to(at) < 3.0 or _c.session.world.clear_line(b.pos + up * 1.5 * b.size, at + up * 0.6)


## The whole herd runs away from this place.
func scare(number: int, from: Vector3, seconds: float) -> void:
	if all.has(number):
		all[number].danger = from
		all[number].run_s = maxf(all[number].run_s, seconds)
		all[number].calm_s = 0.0


func _run(b: Creatures.Beast, h: Herd, rules: Dictionary, dt: float) -> void:
	if b.state != Creatures.FLEE:
		_c._set_state(b, Creatures.FLEE, 0.0)
	# Away from the danger, but together.
	var away: Vector3 = (b.pos - h.danger).normalized()
	var to_others: Vector3 = h.middle - b.pos
	var way: Vector3 = away + to_others.normalized() * clampf(to_others.length() / 14.0 - 0.4, 0.0, 0.7)
	var speed: float = float(rules.run) * (float(rules.herd.young_speed) if b.size < 1.0 else 1.0)
	if b.health < b.max_health * float(rules.limp_below):
		speed *= float(rules.limp)
	_c._walk(b, way * 5.0, speed, float(rules.turn) * 1.6, dt, 2.5)


## It turns its tail towards whoever is too close, and then hits everybody behind and beside it.
func _swing(b: Creatures.Beast, rules: Dictionary, dt: float) -> void:
	_c._turn(b, b.pos - b.goal, float(rules.turn) * 1.8, dt)
	if b.time > 0.0:
		return
	whips += 1
	for d: Dictionary in _dangers(b, rules):
		if d.far > float(rules.tail.reach) or (d.at - b.pos).normalized().dot(b.dir) > float(rules.tail.not_ahead):
			continue
		if d.has("player"):
			_c.session.life.hurt_player(d.player, float(rules.tail.damage), b.kind)
		else:
			_c.whipped(d.beast, float(rules.tail.damage_hunters), b.pos, b)
	_c._set_state(b, Creatures.FLEE, 0.0)


## Somebody hurt this one.
func hurt(b: Creatures.Beast, from: Vector3, rules: Dictionary) -> void:
	scare(b.herd, from, float(rules.run_s) * 1.4)
	b.goal = from
	if b.state != Creatures.WINDUP:
		_c._set_state(b, Creatures.FLINCH, 0.25)
