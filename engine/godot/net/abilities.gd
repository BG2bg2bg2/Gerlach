class_name Abilities
extends RefCounted
## The one special thing each tame can do. Only the server uses this. Rules: spec/abilities.md, numbers: "ability" in creatures.json.

const BEHIND: Array[float] = [0.0, 0.45, -0.45, 0.9, -0.9]   # places for several flankers, as angles behind the boss

const TEAM_PER_S: float = 5.0        # all tames together wear down a boss no faster than this, however many there are

var kites: int = 0                   # counters for tests
var pins: int = 0
var reflected: float = 0.0
var flank_bites: int = 0
var _t: Tames
var _c: Creatures


func _init(tames: Tames) -> void:
	_t = tames


func _ready_to_work() -> bool:
	_c = _t.session.creatures
	return _c != null


func of(kind: String) -> Dictionary:
	return _t.session.creatures.kinds.get(kind, {}).get("ability", {})


func has(b: Creatures.Beast, id: String) -> bool:
	return b != null and b.owner != 0 and b.state != Creatures.DEAD and str(of(b.kind).get("id", "")) == id


# --- Who an enemy attacks ---

## The tame this enemy has to attack, or null if it may choose for itself.
func lure(enemy: Creatures.Beast) -> Creatures.Beast:
	if not _ready_to_work():
		return null
	var best: float = INF
	var found: Creatures.Beast = null
	for b: Creatures.Beast in _c.beasts.values():
		if b.owner == 0 or b.state == Creatures.DEAD or not _t.session.life.is_alive(b.owner):
			continue
		var my: Dictionary = of(b.kind)
		var away: float = b.pos.distance_to(enemy.pos)
		# Right beside an armored one comes first, so its score is always the better one.
		var score: float = INF
		if my.get("id", "") == "reflect" and away < float(my.near) + (float(_c.kinds[enemy.kind].get("body_size", 0.0))):
			score = away - 1000.0
		elif my.get("id", "") == "taunt" and away < float(my.far):
			score = away
		if score < best:
			best = score
			found = b
	return found


## Everything that is after this tame right now.
func hunters(b: Creatures.Beast) -> Array:
	return _c.beasts.values().filter(func(o: Creatures.Beast) -> bool:
		return o.owner == 0 and o.prey == b.id and o.held_s <= 0.0 and o.state not in [Creatures.DEAD, Creatures.ASLEEP, Creatures.FLEE, Creatures.IDLE, Creatures.ROAM] and o.pos.distance_to(b.pos) < 60.0)


## The free space between this tame and the closest piece of the other's body.
func gap(b: Creatures.Beast, other: Creatures.Beast) -> float:
	var best: float = INF
	for part: Array in _c.part_places(other):
		best = minf(best, _c.middle(b).distance_to(part[0]) - float(part[1]))
	return best


# --- Taunt and kite: Tenontosaurus ---

## True while it is busy running from its hunters.
func kite(b: Creatures.Beast, kind: Dictionary, dt: float) -> bool:
	if not has(b, "taunt") or not _ready_to_work():
		return false
	var all: Array = hunters(b)
	if all.is_empty():
		b.circle = Vector3.ZERO
		return false
	var my: Dictionary = of(b.kind)
	kites += 1
	var up: Vector3 = _t.session.world.up_at(b.pos)
	var master: Vector3 = _t.session.poses[b.owner].origin
	var close: float = INF
	var fastest: float = 0.0
	for o: Creatures.Beast in all:
		close = minf(close, gap(b, o))
		fastest = maxf(fastest, float(_c.kinds[o.kind].run))
	# The circle starts where the hunt starts, and moves along when its owner goes away.
	if b.circle == Vector3.ZERO or b.circle.distance_to(master) > 34.0 or b.circle.distance_to(b.pos) > float(my.circle) * 2.5:
		b.circle = b.pos + (b.dir.cross(up)).normalized() * b.side * float(my.circle)
	var out: Vector3 = b.pos - b.circle
	out -= up * out.dot(up)
	if out.length() < 0.5:
		out = b.dir
	# Along the circle, and back to it when it is too far in or out.
	var along: Vector3 = up.cross(out).normalized() * b.side
	var back: float = clampf((float(my.circle) - out.length()) / 5.0, -1.0, 1.0)
	var way: Vector3 = (along + out.normalized() * back).normalized()
	var lowest: float = _t._lowest(master)
	var speed: float = clampf(fastest + (float(my.gap) - close) * 3.0, float(kind.walk) * 2.0, float(my.run))
	# It cannot run for ever. While it catches its breath, the hunters catch up.
	b.tired += dt
	if b.tired > float(my.runs):
		b.tired = -float(my.rests)
	if b.tired < 0.0:
		speed = minf(speed, fastest * float(my.slow))
	if close > float(my.gap) * 4.0:
		speed = minf(speed, float(kind.walk) * 2.0)  # Nobody is near yet, so it lets them come.
	b.whip_in -= dt
	if b.state == Creatures.WINDUP:
		if b.time <= 0.0:
			_whip(b, all, my)
			_c._set_state(b, Creatures.CHASE)
	elif b.whip_in <= 0.0 and close < float(my.reach):
		b.whip_in = float(my.every)
		_c._set_state(b, Creatures.WINDUP, float(kind.tail.windup))
	else:
		_c._set_state(b, Creatures.CHASE)
	for angle: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var turned: Vector3 = way.rotated(up, angle)
		if _t._is_free(b, turned, 3, lowest):
			_t._go(b, turned, speed, float(my.turn), dt, lowest)
			return true
	# A wall or water on this side: the circle goes on the other way around.
	b.side = -b.side
	b.circle = Vector3.ZERO
	_t._go(b, -way, speed, float(my.turn) * 1.5, dt, lowest)
	return true


func _whip(b: Creatures.Beast, all: Array, my: Dictionary) -> void:
	for o: Creatures.Beast in all:
		if gap(b, o) <= float(my.reach) + 0.5:
			_c.hurt_beast(o, strength(b, o), 0, b.pos, 0.0, b)


## What a hit of this tame does to this one. Against a boss they all draw from one supply that refills slowly,
## so that a crowd helps its owner but does not win the fight alone. "full" is for a flanker that earned its bite.
func strength(b: Creatures.Beast, foe: Creatures.Beast, full: bool = false) -> float:
	_ready_to_work()
	var hit: float = float(_t.rules(b.kind).damage) * (1.0 + float(_t.line_of(b.owner, b.tame).get("bonus", 0.0)))
	if full or not _c.kinds[foe.kind].has("attacks"):
		return hit
	hit = minf(hit * Tames.AGAINST_BOSS, foe.spare)
	foe.spare -= hit
	return hit


# --- Boss flanker: Deinonychus ---

## True if it took care of this foe. Other animals are fought the usual way.
func flank(b: Creatures.Beast, foe: Creatures.Beast, kind: Dictionary, my_rules: Dictionary, dt: float) -> bool:
	if not has(b, "flank") or not _ready_to_work() or not _c.kinds[foe.kind].has("attacks"):
		return false
	var my: Dictionary = of(b.kind)
	var master: Vector3 = _t.session.poses[b.owner].origin
	var run: float = maxf(float(kind.run), float(my.run))
	if b.misses_seen > foe.misses:
		b.misses_seen = foe.misses
	if b.misses_seen < foe.misses and foe.answered < int(my.most) and foe.state in [Creatures.REST, Creatures.WORN_OUT]:
		# The boss missed: one quick bite.
		if b.state == Creatures.WINDUP:
			_c._turn(b, foe.pos - b.pos, 6.0, dt)
			if b.time <= 0.0:
				if gap(b, foe) <= float(my_rules.reach) + 1.0:
					flank_bites += 1
					foe.answered += 1
					_c.hurt_beast(foe, strength(b, foe, true) * float(my.bite), 0, b.pos, 0.0, b)
				b.misses_seen = foe.misses
				_c._set_state(b, Creatures.REST, 0.25)
		elif gap(b, foe) <= float(my_rules.reach):
			_c._set_state(b, Creatures.WINDUP, float(my.windup))
		else:
			_c._set_state(b, Creatures.CHASE)
			_t._follow(b, foe.pos, float(my.dash), maxf(6.0, float(kind.turn)), dt)
		return true
	if foe.state not in [Creatures.REST, Creatures.WORN_OUT]:
		b.misses_seen = foe.misses  # Too late for that one.
	# Back to its place behind the boss.
	var up: Vector3 = _t.session.world.up_at(foe.pos)
	var spot: Vector3 = foe.pos - foe.dir.rotated(up, BEHIND[b.tame % BEHIND.size()]) * float(my.wait)
	var ground: Vector3 = _t.session.world.ground_under(spot, 4.0, 8.0)
	if ground.is_finite():
		spot = ground
	if b.pos.distance_to(spot) > 1.6:
		_c._set_state(b, Creatures.CHASE)
		# Around the boss, not through it.
		var side: Vector3 = b.pos - foe.pos
		if side.normalized().dot(-foe.dir) < 0.3 and side.length() < float(my.wait) + 3.0:
			var turn_way: float = 1.0 if side.cross(-foe.dir).dot(up) > 0.0 else -1.0
			spot = foe.pos + side.normalized().rotated(up, 0.7 * turn_way) * (float(my.wait) + 1.0)
		if _t._is_stuck(b, spot, b.pos.distance_to(spot), dt) and b.pos.distance_to(master) > 8.0:
			b.mark_s = 0.0
			if _t._bring(b, master, INF):
				return true
		_t._follow(b, spot, run, maxf(4.0, float(kind.turn)), dt)
	else:
		b.mark_s = 0.0
		b.around = 0.0
		_c._turn(b, foe.pos - b.pos, 4.0, dt)
		if b.state != Creatures.ALERT:
			_c._set_state(b, Creatures.ALERT)
	return true


# --- Claw hold: Suchomimus ---

## Called when this tame is close enough to strike. True if it grabs instead.
func wants_to_grab(b: Creatures.Beast, foe: Creatures.Beast) -> bool:
	return has(b, "hold") and b.whip_in <= 0.0 and foe.held_s <= 0.0


func grab(b: Creatures.Beast, foe: Creatures.Beast) -> void:
	var my: Dictionary = of(b.kind)
	b.whip_in = float(my.every)
	foe.held_s = float(my.seconds)
	foe.held_pace = float(my.boss_slow) if _c.kinds[foe.kind].has("attacks") else 0.0
	pins += 1
	if foe.held_pace == 0.0:
		_c._set_state(foe, Creatures.FLINCH, foe.held_s)


## How fast a held one thinks and moves: 0 is pinned, 1 is free.
func pace(b: Creatures.Beast, dt: float) -> float:
	if b.held_s <= 0.0:
		return 1.0
	b.held_s -= dt
	return b.held_pace


# --- Reflect: Borealopelta ---

## This tame really lost "damage" to this attacker.
func reflect(b: Creatures.Beast, damage: float, attacker: Creatures.Beast) -> void:
	if attacker == null or attacker.owner != 0 or attacker.state == Creatures.DEAD or str(of(b.kind).get("id", "")) != "reflect" or not _ready_to_work():
		return
	var back: float = damage * float(of(b.kind).share)
	reflected += back
	_c.hurt_beast(attacker, back, 0, b.pos, 0.0, b)
	if b.state not in [Creatures.DEAD, Creatures.WINDUP]:
		_c._set_state(b, Creatures.BRACE, 0.5)


# --- Moving camp: Sauroposeidon ---

func camp_of(peer: int) -> Creatures.Beast:
	for b: Creatures.Beast in _t.bodies(peer):
		if has(b, "camp") and not _t.session.world.in_lair(b.pos):
			return b
	return null


## Where a player wakes up: beside the camp, or INF if there is none.
func wake_place(peer: int) -> Vector3:
	if not _ready_to_work():
		return Vector3.INF
	var b: Creatures.Beast = camp_of(peer)
	if b == null:
		return Vector3.INF
	var up: Vector3 = _t.session.world.up_at(b.pos)
	for far: float in [6.0, 8.0, 11.0]:
		for i: int in 8:
			var ground: Vector3 = _t.session.world.ground_under(b.pos + b.dir.rotated(up, PI * 0.5 + i * PI * 0.25) * far, 5.0, 8.0)
			if ground.is_finite() and _c._room_at(ground):
				return ground
	return Vector3.INF


## Health per second for somebody who rests here.
func rest_heal(at: Vector3, speed: float) -> float:
	if speed > 0.5 or not _ready_to_work():
		return 0.0
	for b: Creatures.Beast in _c.beasts.values():
		if has(b, "camp") and b.pos.distance_to(at) < float(of(b.kind).near):
			return float(of(b.kind).heal)
	return 0.0


# --- Climate sail: Ouranosaurus ---

## The sail that helps somebody at this place, or {}.
func sail_at(at: Vector3) -> Dictionary:
	if not _ready_to_work():
		return {}
	for b: Creatures.Beast in _c.beasts.values():
		if has(b, "climate") and b.pos.distance_to(at) < float(of(b.kind).near):
			return of(b.kind)
	return {}


## The warmth of a body near a sail after this moment.
static func warmed(warmth: float, sail: Dictionary, dt: float) -> float:
	return move_toward(warmth, clampf(warmth, float(sail.low), float(sail.high)), float(sail.speed) * dt)
