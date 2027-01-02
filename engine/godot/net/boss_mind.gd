class_name BossMind
extends RefCounted
## How a boss thinks and fights. Only the server uses this. Rules and numbers: spec/boss.md and creatures.json.
## Every attack is announced by a pose that lasts "windup" seconds, and every attack has an answer:
##   bite    in front           step back or aside
##   claw    wide, in front     step back
##   tail    behind and beside  stay in front, or keep away
##   charge  from far away      step aside: a boss that misses is worn out for a while and takes more damage
##   stomp   all around         jump, or keep away

const LOOK_EVERY: float = 0.2
const AGAINST_TAMES: float = 2.0

var herd: Creatures


func _init(p_herd: Creatures) -> void:
	herd = p_herd


static func stage(b: Creatures.Beast, rules: Dictionary) -> int:
	var left: float = b.health / b.max_health
	var limits: Array = rules.stages
	var now: int = 1
	for limit: float in limits:
		now += int(left <= limit)
	return now


## Players who can be fought: alive, in the lair, and close enough to the arena.
func _fighters(b: Creatures.Beast, rules: Dictionary) -> Array:
	return herd._living().filter(func(id: int) -> bool:
		var at: Vector3 = herd.session.poses[id].origin
		return herd.session.world.in_lair(at) and Lair.from_middle(at) < float(rules.arena) and at.distance_to(b.pos) < 200.0)


func think(b: Creatures.Beast, rules: Dictionary, dt: float) -> void:
	b.time -= dt
	if b.state == Creatures.DEAD:
		herd._stay_on_ground(b, dt)
		if b.time <= 0.0:
			herd._leave.rpc(b.id)
		return
	if not herd._stay_on_ground(b, dt):
		return
	if herd.session.scenes.holds(b):
		b.state = Creatures.IDLE
		return
	var others: Array = _fighters(b, rules)
	for name: String in b.rest:
		b.rest[name] = float(b.rest[name]) - dt
	b.look_in -= dt
	b.spare = minf(40.0, b.spare + Abilities.TEAM_PER_S * b.max_health / float(rules.health) * dt)
	if others.is_empty():
		_go_home(b, rules, dt)
		return
	b.unseen = 0.0
	if b.target == 0 or not others.has(b.target) or b.look_in <= 0.0:
		b.look_in = 4.0
		b.target = _closest(b, others)
	var at: Vector3 = herd.session.poses[b.target].origin
	# A tame can draw its attention away from the players.
	var lure: Creatures.Beast = herd.session.tames.abilities.lure(b) if b.state not in [Creatures.IDLE, Creatures.ROAM] else null
	b.prey = lure.id if lure != null else 0
	if lure != null:
		at = lure.pos
	match b.state:
		Creatures.IDLE, Creatures.ROAM:
			# It lies in the water until someone comes close, or has looked around for a while.
			b.clock_awake += dt
			if b.pos.distance_to(at) < float(rules.sight) or b.clock_awake > float(rules.patience_s) or b.health < b.max_health:
				# Its entrance comes first. Afterwards it wakes the usual way.
				if herd.session.scenes.start("boss_entrance", b):
					return
				b.clock_awake = 0.0
				_fit_to(b, rules, others.size())
				herd._set_state(b, Creatures.ALERT, float(rules.roar_s))
		Creatures.ALERT:
			herd._turn(b, at - b.pos, float(rules.turn) * 1.3, dt)
			if b.time <= 0.0:
				herd._set_state(b, Creatures.CHASE, 0.0)
		Creatures.CHASE:
			_hunt(b, at, rules, others, dt)
		Creatures.WINDUP, Creatures.CLAW, Creatures.TAIL, Creatures.STOMP, Creatures.BRACE:
			var plan: Dictionary = rules.attacks[b.doing]
			# It can still turn a little while winding up, so walking in circles alone is not enough.
			if b.time > float(plan.windup) * _haste(b, rules) * 0.35:
				herd._turn(b, (at - b.pos) * (-1.0 if b.doing == "tail" else 1.0), float(rules.turn) * float(plan.get("turn", 0.4)), dt)
			if b.time <= 0.0:
				if b.doing == "charge":
					b.struck.clear()
					b.goal = b.dir
					herd._set_state(b, Creatures.CHARGE, float(plan.seconds))
				else:
					# A miss takes longer to recover from, so dodging is rewarded.
					var missed: bool = _strike(b, plan, others) == 0
					b.misses += int(missed)
					b.answered = 0
					herd._set_state(b, Creatures.REST, float(plan.rest) * _haste(b, rules) * (float(rules.miss_rest) if missed else 1.0))
		Creatures.CHARGE:
			_charge(b, rules, others, dt)
		Creatures.REST:
			herd._turn(b, at - b.pos, float(rules.turn) * 0.6, dt)
			if b.time <= 0.0:
				_next(b, rules)
		Creatures.WORN_OUT:
			if b.time <= 0.0:
				_next(b, rules)


## A new stage starts with a roar, which gives everybody a moment.
func _next(b: Creatures.Beast, rules: Dictionary) -> void:
	var now: int = stage(b, rules)
	if now > b.stage:
		b.stage = now
		herd._set_state(b, Creatures.ALERT, float(rules.roar_s))
	else:
		herd._set_state(b, Creatures.CHASE, 0.0)


func _haste(b: Creatures.Beast, rules: Dictionary) -> float:
	return pow(float(rules.haste), b.stage - 1)


func _closest(b: Creatures.Beast, others: Array) -> int:
	var best: float = INF
	var found: int = 0
	for id: int in others:
		var away: float = b.pos.distance_to(herd.session.poses[id].origin)
		if away < best:
			best = away
			found = id
	return found


## More health for more players, once, when the fight starts.
func _fit_to(b: Creatures.Beast, rules: Dictionary, players: int) -> void:
	if b.health >= b.max_health:
		var most: float = float(rules.health) * (1.0 + float(rules.health_per_friend) * (players - 1))
		herd._grew.rpc(b.id, most)


func _go_home(b: Creatures.Beast, rules: Dictionary, dt: float) -> void:
	b.target = 0
	b.prey = 0
	b.clock_awake = 0.0
	b.unseen += dt
	if b.unseen > float(rules.forget_s) and (b.health < b.max_health or b.stage > 1):
		b.stage = 1
		herd._grew.rpc(b.id, float(rules.health))
	if b.pos.distance_to(b.home) > 4.0:
		if b.state != Creatures.ROAM:
			herd._set_state(b, Creatures.ROAM, 0.0)
		if not herd._walk(b, b.home - b.pos, float(rules.walk), float(rules.turn), dt, 6.0) and b.unseen > 60.0:
			b.pos = b.home
	elif b.state != Creatures.IDLE:
		herd._set_state(b, Creatures.IDLE, 0.0)


# --- Choosing an attack ---

## Where a player is, seen from the boss: {far, ahead (1 in front, -1 behind), up}
func _seen(b: Creatures.Beast, at: Vector3) -> Dictionary:
	var up: Vector3 = herd.session.world.up_at(b.pos)
	var to: Vector3 = at - b.pos
	var flat: Vector3 = to - up * to.dot(up)
	return {"far": flat.length(), "ahead": flat.normalized().dot(b.dir) if flat.length() > 0.1 else 1.0, "up": to.dot(up)}


func _hunt(b: Creatures.Beast, at: Vector3, rules: Dictionary, others: Array, dt: float) -> void:
	if stage(b, rules) > b.stage:
		_next(b, rules)
		return
	var s: Dictionary = _seen(b, at)
	var can: Array[String] = []
	for name: String in rules.attacks:
		var plan: Dictionary = rules.attacks[name]
		if b.stage < int(plan.get("from_stage", 1)) or float(b.rest.get(name, 0.0)) > 0.0:
			continue
		if s.far < float(plan.get("near", 0.0)) or s.far > float(plan.reach) * 0.92:
			continue
		if s.ahead < float(plan.get("ahead", -1.0)) or s.ahead > float(plan.get("not_ahead", 1.0)) + 0.001:
			continue
		if name == "charge" and not _clear_run(b, s.far):
			continue
		can.append(name)
	if not can.is_empty():
		# Not the same one twice in a row when there is a choice.
		if can.size() > 1:
			can.erase(b.doing)
		_begin(b, can[herd._rng.randi() % can.size()], rules)
		return
	var fast: float = float(rules.run) if s.far > 9.0 else float(rules.walk) * 1.5
	herd._walk(b, at - b.pos, fast * _slow(b, rules), float(rules.turn), dt, 6.0)
	if s.far < 5.0 or s.ahead < 0.3:
		herd._turn(b, at - b.pos, float(rules.turn) * 0.5, dt)


func _begin(b: Creatures.Beast, name: String, rules: Dictionary) -> void:
	var plan: Dictionary = rules.attacks[name]
	b.doing = name
	b.rest[name] = float(plan.every)
	var pose: int = {"bite": Creatures.WINDUP, "claw": Creatures.CLAW, "tail": Creatures.TAIL, "stomp": Creatures.STOMP, "charge": Creatures.BRACE}[name]
	herd._set_state(b, pose, float(plan.windup) * _haste(b, rules))


func _slow(b: Creatures.Beast, rules: Dictionary) -> float:
	return float(rules.wade_slow) if herd.session.world.is_water(b.pos + herd.session.world.up_at(b.pos) * 0.8) else 1.0


func _clear_run(b: Creatures.Beast, far: float) -> bool:
	for i: int in range(1, ceili(far / 3.0)):
		if not herd._can_go(b, b.dir * minf(i * 3.0, far), 6.0):
			return false
	return true


# --- Hitting ---

func _strike(b: Creatures.Beast, plan: Dictionary, others: Array) -> int:
	var hits: int = 0
	for id: int in others:
		var at: Vector3 = herd.session.poses[id].origin
		var s: Dictionary = _seen(b, at)
		if s.far > float(plan.reach) + 0.4 or s.ahead < float(plan.get("ahead", -1.0)) - 0.05 or s.ahead > float(plan.get("not_ahead", 1.0)) + 0.05:
			continue
		if absf(s.up) > 7.0:
			continue
		if bool(plan.get("jump", false)) and _in_the_air(at):
			continue
		_hit(b, id, float(plan.damage))
		hits += 1
	for t: Creatures.Beast in _tames_near(b):
		var seen: Dictionary = _seen(b, t.pos)
		if seen.far <= float(plan.reach) + 0.4 and seen.ahead >= float(plan.get("ahead", -1.0)) - 0.05 and seen.ahead <= float(plan.get("not_ahead", 1.0)) + 0.05:
			hits += int(t.id == b.prey)  # It hit the one it was after.
			herd.hurt_beast(t, float(plan.damage) * AGAINST_TAMES, 0, b.pos, 0.0, b)
	return hits


func _tames_near(b: Creatures.Beast) -> Array:
	return herd.beasts.values().filter(func(t: Creatures.Beast) -> bool: return t.owner != 0 and t.state != Creatures.DEAD and t.pos.distance_to(b.pos) < 14.0)


func _in_the_air(at: Vector3) -> bool:
	var ground: Vector3 = herd.session.world.ground_under(at, 0.0, 6.0)
	return not ground.is_finite() or at.distance_to(ground) > 0.9 + 0.45


func _hit(b: Creatures.Beast, id: int, damage: float) -> void:
	herd.bites += 1
	herd.session.life.hurt_player(id, damage, b.kind)


func _charge(b: Creatures.Beast, rules: Dictionary, others: Array, dt: float) -> void:
	var plan: Dictionary = rules.attacks.charge
	# A straight line: it cannot turn any more.
	var up: Vector3 = herd.session.world.up_at(b.pos)
	b.dir = (b.goal - up * b.goal.dot(up)).normalized()
	b.goal = b.dir
	var moved: bool = herd._step(b, b.dir, float(plan.speed) * _slow(b, rules), dt, 6.0)
	for id: int in others:
		if b.struck.has(id):
			continue
		var at: Vector3 = herd.session.poses[id].origin
		for part: Array in herd.part_places(b):
			if at.distance_to(part[0]) < float(part[1]) + 0.75 or at.distance_to(part[0] - up * 1.6) < float(part[1]) + 0.55:
				b.struck[id] = true
				_hit(b, id, float(plan.damage))
				break
	for t: Creatures.Beast in _tames_near(b):
		if not b.struck.has(-t.id) and t.pos.distance_to(b.pos + b.dir * 2.0) < 3.0:
			b.struck[-t.id] = true
			herd.hurt_beast(t, float(plan.damage) * AGAINST_TAMES, 0, b.pos, 0.0, b)
	if b.time > 0.0 and moved and Lair.from_middle(b.pos + b.dir * 4.0) < float(rules.arena):
		return
	# Whoever steps aside is rewarded.
	if not b.struck.keys().any(func(id: int) -> bool: return id > 0 or id == -b.prey and b.prey != 0):
		b.misses += 1
		b.answered = 0
		herd._set_state(b, Creatures.WORN_OUT, float(rules.worn_out_s))
	else:
		herd._set_state(b, Creatures.REST, float(plan.rest) * _haste(b, rules))


## How much of a hit counts right now.
static func weakness(b: Creatures.Beast, rules: Dictionary) -> float:
	return float(rules.worn_out_damage) if b.state == Creatures.WORN_OUT else (0.5 if b.state in [Creatures.IDLE, Creatures.ROAM] else 1.0)
