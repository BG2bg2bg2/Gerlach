class_name Creatures
extends Node
## All creatures. The server thinks for them (spec/creatures.md); everyone else gets the results.
## They walk on the terrain values instead of physics, so they work far away from the host too.

signal appeared(id: int)
signal left(id: int)
signal hit(id: int)
signal boss_fell(id: int)

enum { IDLE, ROAM, ALERT, CHASE, WINDUP, REST, FLEE, FLINCH, DEAD, CLAW, TAIL, STOMP, BRACE, CHARGE, WORN_OUT, ASLEEP }   # from CLAW to WORN_OUT only bosses

const TICK: float = 0.05
const BODY: float = 0.9            # height of the middle of the body
const RADIUS: float = 0.75         # how close to the middle counts as a hit
const LAG_ROOM: float = 2.0        # extra reach the server allows for network delay
const ACTIVE_RANGE: float = 130.0

class Beast:
	var id: int
	var kind: String
	var pos: Vector3
	var dir: Vector3
	var state: int = IDLE
	var time: float = 1.0          # seconds left in this state
	var health: float
	var home: Vector3
	var goal: Vector3
	var target: int = 0            # peer id
	var unseen: float = 0.0
	var fled: bool = false
	var fall: float = 0.0
	var side: float = 1.0
	var flinched_at: int = -100000
	var look_in: float = 0.0
	var clock: float = 0.0
	var size: float = 1.0          # young ones are smaller
	# Plant-eaters, see herd_mind.gd
	var herd: int = 0
	var whip_in: float = 0.0       # seconds until the tail can hit again
	# Hunters of other animals
	var prey: int = 0              # the creature it is after
	var full_s: float = 0.0        # seconds until it is hungry again
	var hunt_s: float = 0.0
	# Taming, see tames.gd
	var torpor: float = 0.0
	var fed: int = 0
	var trust: int = 0
	var fed_at: int = 0            # when it eats again, in ms
	var owner: int = 0             # peer id, 0 for wild ones
	var tame: int = 0              # its number in the list of its owner
	var foe: int = 0               # the creature a tame fights
	var tag: String = ""
	var saddle: bool = false
	var around: float = 0.0        # the side on which a tame goes around an obstacle, 0 if nothing is in its way
	var around_from: Vector3       # where it met the obstacle
	var heading: Vector3
	var mark: Vector3              # the last place where it had clearly come closer to its owner
	var mark_s: float = 0.0        # seconds since then
	# Abilities of tames, see abilities.gd
	var circle: Vector3            # the middle of the circle a taunting tame runs in, ZERO if it does not
	var tired: float = 0.0         # seconds it has been running from its hunters; below 0 it catches its breath
	var held_s: float = 0.0        # seconds it is still held by a claw
	var held_pace: float = 0.0     # how fast it can act meanwhile
	var misses: int = 0            # attacks of a boss that hit nobody
	var misses_seen: int = 0       # how many of those a flanker has answered
	var answered: int = 0          # bites for the last miss
	var spare: float = 40.0        # how much damage all tames together may still do to this boss right now
	# Bosses
	var stage: int = 1
	var doing: String = ""         # the last attack
	var rest: Dictionary = {}      # attack -> seconds until it may be used again
	var struck: Dictionary = {}    # players hit by this charge
	var clock_awake: float = 0.0
	var shown: bool = false        # its entrance was played, see scenes.gd
	# On every computer
	var max_health: float

var session: Session
var kinds: Dictionary
var weapons: Dictionary
var beasts: Dictionary = {}        # id -> Beast
var enabled: bool = true
var frozen: bool = false           # paused, only when playing alone
var bites: int = 0                 # counters for tests
var _next: int = 1
var _send_timer: float = 0.0
var _spawn_timer: float = 6.0
var _last_attack: Dictionary = {}  # peer id -> time in ms
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _start: Vector3
var boss: BossMind
var herds: HerdMind
var boss_back_s: float = 0.0       # server: seconds until a beaten boss returns
var boss_beaten: int = 0           # how often this world has beaten it


func setup() -> void:
	kinds = WorldPack.read("creatures")
	weapons = WorldPack.read("weapons")
	_start = session.world.find_spawn()
	boss = BossMind.new(self)
	herds = HerdMind.new(self)


func send_all_to(id: int) -> void:
	for b: Beast in beasts.values():
		_appear.rpc_id(id, b.id, b.kind, b.pos, b.dir, b.state, b.health, b.max_health, b.size, b.owner, b.tag, b.saddle)
		if b.torpor > 0.0 or b.fed > 0 or b.trust > 0:
			session.tames._progress.rpc_id(id, b.id, b.state, b.torpor, b.fed, b.trust)


func middle(b: Beast) -> Vector3:
	return b.pos + session.world.up_at(b.pos) * (BODY * b.size * float(kinds[b.kind].get("middle", 1.0)) if b.state != DEAD else 0.35)


# --- Server clock ---

func _process(delta: float) -> void:
	if session == null or not session.synced or not enabled or frozen or not session._online() or not multiplayer.is_server():
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_populate()
	_call_boss(delta)
	herds.tick(delta)
	# Each creature has its own clock, so that they do not all think in the same frame.
	for b: Beast in beasts.values():
		b.clock = minf(b.clock + delta, TICK * 3.0)
		while b.clock >= TICK:
			b.clock -= TICK
			_think(b, TICK)
	_send_timer += delta
	if _send_timer >= 0.066:
		_send_timer = 0.0
		_send_moves()


## Players a creature can hunt. Flying is a test mode, so nobody hunts a flying player.
func _living(with_flying: bool = false) -> Array:
	var out: Array = []
	for id: int in session.poses:
		if session.life.is_alive(id) and (with_flying or not int(session.flags.get(id, 0)) & Player.FLAG_FLYING):
			out.append(id)
	return out


func _nearest_player(at: Vector3) -> float:
	var best: float = INF
	for id: int in session.poses:
		best = minf(best, at.distance_to(session.poses[id].origin))
	return best


func _populate() -> void:
	var living: Array = _living(true)
	for kind: String in kinds:
		var rules: Dictionary = kinds[kind]
		if rules.has("attacks"):
			continue  # A boss has its own place.
		_spawn_timer = float(rules.spawn_every_s)
		for b: Beast in beasts.values():
			if b.owner == 0 and b.kind == kind and _nearest_player(b.pos) > float(rules.leave_beyond):
				_leave.rpc(b.id)
		if rules.has("herd"):
			herds.populate(kind, rules, living)
			continue
		for id: int in living:
			var around: int = 0
			var total: int = 0
			for b: Beast in beasts.values():
				if b.owner == 0 and b.kind == kind and b.state != DEAD:
					total += 1
					around += int(b.pos.distance_to(session.poses[id].origin) < float(rules.spawn_far) + 30.0)
			if around < int(rules.near_player) and total < int(rules.most):
				var spot: Vector3 = _spawn_spot(session.poses[id].origin, rules)
				if spot != Vector3.INF:
					spawn(kind, spot)


## The boss is there as long as someone is in the lair.
func _call_boss(delta: float) -> void:
	boss_back_s = maxf(0.0, boss_back_s - delta)
	var lair: Lair = session.world.lair
	if lair == null or not kinds.has(WorldPack.boss()):
		return
	var here: bool = session.poses.values().any(func(p: Transform3D) -> bool: return session.world.in_lair(p.origin))
	var there: Beast = the_boss()
	if there == null and here and boss_back_s <= 0.0:
		var id: int = spawn(WorldPack.boss(), lair.nest)
		beasts[id].dir = (lair.arrival - lair.nest).normalized()
	elif there != null and not here and there.state != DEAD and there.health >= there.max_health:
		_leave.rpc(there.id)


func the_boss() -> Beast:
	for b: Beast in beasts.values():
		if b.owner == 0 and kinds[b.kind].has("attacks"):
			return b
	return null


## The round pieces a body is made of: [[place, radius]]. Small creatures are one piece and a head.
func part_places(b: Beast) -> Array:
	var up: Vector3 = session.world.up_at(b.pos)
	if not kinds[b.kind].has("parts"):
		return [[middle(b), RADIUS], [b.pos + up * 1.55 + b.dir * 0.85, 0.42]]
	return kinds[b.kind].parts.map(func(p: Array) -> Array: return [b.pos + (b.dir * float(p[0]) + up * float(p[1])) * b.size, float(p[2]) * b.size])


func _spawn_spot(near: Vector3, rules: Dictionary) -> Vector3:
	var world: PlanetWorld = session.world
	var up: Vector3 = world.up_at(near)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	for i: int in 14:
		var away: float = _rng.randf_range(float(rules.spawn_near), float(rules.spawn_far))
		var guess: Vector3 = near + side.rotated(up, _rng.randf() * TAU) * away
		if world.natural_height(guess) < 1.5:
			continue
		var at: Vector3 = world.surface_near(guess)
		var ground: Vector3 = world.ground_under(at, 2.0, 4.0)
		if ground == Vector3.INF or ground.distance_to(_start) < float(rules.safe_start) or _nearest_player(ground) < float(rules.spawn_near) * 0.8:
			continue
		if absf(world.altitude(ground) - world.natural_height(ground)) < 3.0 and _room_at(ground):
			# Try to appear out of sight first.
			if i > 9 or not world.clear_line(ground + up * 1.2, near + up * 0.7):
				return ground
	return Vector3.INF


## "owner" is for tames: {peer, tag, saddle, health}
func spawn(kind: String, at: Vector3, size: float = 1.0, owner: Dictionary = {}) -> int:
	if not at.is_finite():
		push_error("A creature needs a real place to appear")
		return 0
	var up: Vector3 = session.world.up_at(at)
	var ahead: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized().rotated(up, _rng.randf() * TAU)
	var health: float = float(owner.get("health", float(kinds[kind].health) * (float(kinds[kind].herd.young_health) if size < 1.0 else 1.0)))
	_appear.rpc(_next, kind, at, ahead, IDLE, health, health, size, int(owner.get("peer", 0)), str(owner.get("tag", "")), bool(owner.get("saddle", false)))
	var b: Beast = beasts[_next]
	b.home = at
	b.clock = _rng.randf() * TICK
	b.side = 1.0 if _rng.randf() < 0.5 else -1.0
	_next += 1
	return b.id


# --- Thinking ---

func _set_state(b: Beast, state: int, seconds: float = 0.0) -> void:
	b.state = state
	b.time = seconds


func _think(b: Beast, dt: float) -> void:
	var rules: Dictionary = kinds[b.kind]
	if session.tames.think(b, rules, dt):
		return
	var pace: float = session.tames.abilities.pace(b, dt)
	if pace == 0.0 and b.state != DEAD:
		_stay_on_ground(b, dt)
		return
	dt *= pace if b.state != DEAD else 1.0
	if rules.has("attacks"):
		boss.think(b, rules, dt)
		return
	if rules.has("herd"):
		herds.think(b, rules, dt)
		return
	b.time -= dt
	if b.state == DEAD:
		_stay_on_ground(b, dt)
		if b.time <= 0.0:
			_leave.rpc(b.id)
		return
	if _nearest_player(b.pos) > ACTIVE_RANGE:
		return
	if not _stay_on_ground(b, dt):
		return
	b.look_in -= dt
	b.full_s -= dt
	if b.state != FLEE and (b.target != 0 or _after_tame(b)):
		# Some tames draw everybody's attention.
		var lure: Beast = session.tames.abilities.lure(b)
		if lure != null:
			b.target = 0
			if b.prey != lure.id:
				b.prey = lure.id
				if b.state in [IDLE, ROAM, ALERT]:
					_set_state(b, CHASE)
			b.hunt_s = float(rules.prey_patience_s)
	if b.prey != 0:
		_hunt_prey(b, rules, dt)
		return
	var pose: Variant = session.poses.get(b.target) if b.target != 0 else null
	if b.target != 0 and (pose == null or not _living().has(b.target)):
		b.target = 0
		if b.state in [ALERT, CHASE, WINDUP, REST]:
			_set_state(b, IDLE, 2.0)
	match b.state:
		IDLE, ROAM:
			b.health = minf(b.health + float(rules.heal) * dt, b.max_health)
			if b.look_in <= 0.0:
				b.look_in = 0.25
				_look_around(b, rules)
				if b.state != ALERT and b.full_s <= 0.0 and rules.has("prey_sight"):
					_find_prey(b, rules)
				if b.state not in [IDLE, ROAM]:
					return
			if b.state == IDLE and b.time <= 0.0:
				b.goal = _roam_goal(b, rules)
				_set_state(b, ROAM, _rng.randf_range(4.0, 10.0))
			elif b.state == ROAM:
				var stuck: bool = not _walk(b, b.goal - b.pos, float(rules.walk), float(rules.turn), dt, 1.2)
				if stuck or b.time <= 0.0 or b.pos.distance_to(b.goal) < 1.5:
					_set_state(b, IDLE, _rng.randf_range(1.0, 5.0))
		ALERT:
			_turn(b, pose.origin - b.pos, float(rules.turn) * 1.5, dt)
			if b.time <= 0.0:
				_set_state(b, CHASE)
				b.unseen = 0.0
		CHASE:
			_chase(b, pose, rules, dt)
		WINDUP:
			_turn(b, pose.origin - b.pos, float(rules.turn), dt)
			if b.time <= 0.0:
				if _mouth_distance(b, pose) <= float(rules.bite_reach) + 0.5:
					bites += 1
					session.life.hurt_player(b.target, float(rules.bite_damage), b.kind)
				_set_state(b, REST, float(rules.bite_rest_s))
		REST:
			# Step back and sideways a little, so a fight has a rhythm to it.
			var away: Vector3 = b.pos - pose.origin
			var up: Vector3 = session.world.up_at(b.pos)
			if away.length() < 3.2:
				_step(b, (away.normalized() + up.cross(away).normalized() * b.side).normalized(), float(rules.walk) * 1.3, dt, 1.2)
			_turn(b, -away, float(rules.turn), dt)
			if b.time <= 0.0:
				_set_state(b, CHASE)
		FLINCH:
			if b.time <= 0.0:
				_set_state(b, CHASE if b.target != 0 else IDLE, 1.0)
		FLEE:
			var from: Vector3 = b.pos - pose.origin if pose != null else b.dir
			_walk(b, from, float(rules.run) * float(rules.limp), float(rules.turn), dt, 3.0)
			if b.time <= 0.0:
				b.target = 0
				b.home = b.pos
				_set_state(b, IDLE, 4.0)


func _chase(b: Beast, pose: Transform3D, rules: Dictionary, dt: float) -> void:
	var away: float = b.pos.distance_to(pose.origin)
	if b.look_in <= 0.0:
		b.look_in = 0.25
		b.unseen = maxf(0.0, b.unseen - 0.1) if _sees(b, pose) else b.unseen + 0.25
	if away > float(rules.give_up) or b.unseen > float(rules.lose_sight_s):
		b.target = 0
		b.home = b.pos
		_set_state(b, IDLE, 3.0)
		return
	if _mouth_distance(b, pose) <= float(rules.bite_reach):
		_set_state(b, WINDUP, float(rules.bite_windup_s))
		return
	if not _walk(b, pose.origin - b.pos, float(rules.run), float(rules.turn), dt, 3.0):
		# Cannot get closer: watch from the edge, and lose interest after a while.
		b.unseen += dt * 0.6


# --- Hunting other animals ---

func _after_tame(b: Beast) -> bool:
	return b.prey != 0 and beasts.has(b.prey) and beasts[b.prey].owner != 0



## Deinonychus goes for young plant-eaters, never for grown ones: that is what the fossils suggest.
func _find_prey(b: Beast, rules: Dictionary) -> void:
	var best: float = float(rules.prey_sight)
	for o: Beast in beasts.values():
		if o.herd != 0 and o.size < 1.0 and o.state != DEAD and o.pos.distance_to(b.pos) < best and o.pos.distance_to(_start) > float(rules.safe_start):
			best = o.pos.distance_to(b.pos)
			b.prey = o.id
	if b.prey != 0:
		b.hunt_s = float(rules.prey_patience_s)
		_set_state(b, CHASE)


func _stop_hunt(b: Beast, hungry_in: float, rest: float) -> void:
	b.prey = 0
	b.full_s = hungry_in
	b.home = b.pos
	_set_state(b, IDLE, rest)


func _hunt_prey(b: Beast, rules: Dictionary, dt: float) -> void:
	b.hunt_s -= dt
	var p: Beast = beasts.get(b.prey)
	# The starting beach stays safe, also when its prey runs there. A tame fights wherever it is.
	var at_start: bool = p != null and p.owner == 0 and minf(b.pos.distance_to(_start), p.pos.distance_to(_start)) < float(rules.safe_start)
	if p == null or p.state == DEAD or at_start or b.hunt_s <= 0.0 or b.pos.distance_to(p.pos) > float(rules.prey_sight) * 1.6:
		_stop_hunt(b, 50.0, 3.0)
		return
	# A player close by is more interesting.
	if b.look_in <= 0.0 and not (p.owner != 0 and session.tames.abilities.lure(b) == p):
		b.look_in = 0.25
		for id: int in _living():
			if b.pos.distance_to(session.poses[id].origin) < float(rules.sight_lying) * 1.6 and _sees(b, session.poses[id]):
				b.prey = 0
				b.target = id
				_set_state(b, ALERT, float(rules.alert_s))
				return
	var up: Vector3 = session.world.up_at(b.pos)
	var gap: float = (b.pos + up * 0.9 + b.dir * 0.9).distance_to(middle(p)) - 0.6 * p.size
	match b.state:
		CHASE:
			if gap <= float(rules.bite_reach):
				_set_state(b, WINDUP, float(rules.bite_windup_s))
			elif not _walk(b, p.pos - b.pos, float(rules.run), float(rules.turn), dt, 3.0):
				b.hunt_s -= dt * 4.0
		WINDUP:
			# It bites while running, or its prey would be gone.
			if gap > 0.7:
				_walk(b, p.pos - b.pos, float(rules.run), float(rules.turn), dt, 3.0)
			else:
				_turn(b, p.pos - b.pos, float(rules.turn), dt)
			if b.time <= 0.0:
				_set_state(b, REST, float(rules.bite_rest_s) * 0.6)
				if gap <= float(rules.bite_reach) + 0.6:
					hurt_beast(p, float(rules.prey_damage), 0, b.pos, 0.0, b)
					if p.state == DEAD:
						# It stays with its meal for a while.
						_stop_hunt(b, 240.0, 20.0)
		REST, FLINCH:
			if b.time <= 0.0:
				_set_state(b, CHASE)
		_:
			_set_state(b, CHASE)


## Server: a big tail hit this hunter. It loses its appetite, or tries again.
func whipped(b: Beast, damage: float, from: Vector3, by: Beast = null) -> void:
	var hunted: int = b.prey
	hurt_beast(b, damage, 0, from, 0.0, by)
	if b.state in [DEAD, ASLEEP] or b.owner != 0:
		return
	if hunted != 0 and b.health > b.max_health * 0.4 and _rng.randf() < float(kinds[b.kind].get("brave", 0.0)):
		b.prey = hunted
		_set_state(b, FLINCH, 0.9)
		return
	b.prey = 0
	b.full_s = 40.0
	b.dir = (b.pos - from).normalized()
	_set_state(b, FLEE, 4.0)


func _mouth_distance(b: Beast, pose: Transform3D) -> float:
	return (b.pos + session.world.up_at(b.pos) * 1.1 + b.dir * 0.9).distance_to(pose.origin)


func _sees(b: Beast, pose: Transform3D) -> bool:
	return session.world.clear_line(b.pos + session.world.up_at(b.pos) * 1.6, pose.origin + pose.basis.y * 0.6)


func _look_around(b: Beast, rules: Dictionary) -> void:
	var best: float = INF
	for id: int in _living():
		var pose: Transform3D = session.poses[id]
		var away: float = b.pos.distance_to(pose.origin)
		var doing: int = int(session.flags.get(id, 0))
		var far: float = float(rules.sight)
		if doing & Player.FLAG_LIE:
			far = float(rules.sight_lying)
		elif doing & Player.FLAG_CROUCH:
			far = float(rules.sight_crouched)
		if away < best and away < far and not session.world.is_water(pose.origin) and (away < 4.0 or _sees(b, pose)):
			best = away
			b.target = id
	if best < INF:
		_set_state(b, ALERT, float(rules.alert_s))


## Somewhere to walk to. More often than not it follows the smell of a player, so raptors come to you.
## They leave the starting beach alone, so there is always a safe place to craft.
func _roam_goal(b: Beast, rules: Dictionary) -> Vector3:
	for id: int in _living():
		var to: Vector3 = session.poses[id].origin - b.pos
		if to.length() < float(rules.smell) and _rng.randf() < 0.65:
			var goal: Vector3 = b.pos + to.normalized() * minf(20.0, to.length())
			if goal.distance_to(_start) > float(rules.safe_start):
				b.home = b.pos
				return goal
	var far: float = float(rules.roam)
	var up: Vector3 = session.world.up_at(b.home)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	return b.home + side.rotated(up, _rng.randf() * TAU) * _rng.randf_range(4.0, far)


# --- Moving ---

## Keeps the feet on the ground, falling if someone dug it away. False while falling.
func _stay_on_ground(b: Beast, dt: float) -> bool:
	var world: PlanetWorld = session.world
	var up: Vector3 = world.up_at(b.pos)
	var ground: Vector3 = world.ground_under(b.pos, 1.0, 40.0)
	if ground == Vector3.INF:
		# Someone filled the ground in here, or there is nothing below.
		b.pos = world.surface_near(b.pos)
		return true
	var gap: float = (b.pos - ground).dot(up)
	if gap > 0.35:
		b.fall += 18.0 * dt
		b.pos -= up * minf(b.fall * dt, gap)
		return false
	b.fall = 0.0
	b.pos = ground
	b.dir = (b.dir - up * b.dir.dot(up)).normalized()
	return true


func _turn(b: Beast, toward: Vector3, speed: float, dt: float) -> float:
	var up: Vector3 = session.world.up_at(b.pos)
	var flat: Vector3 = toward - up * toward.dot(up)
	if flat.length() < 0.05:
		return 0.0
	var angle: float = b.dir.signed_angle_to(flat.normalized(), up)
	b.dir = b.dir.rotated(up, clampf(angle, -speed * dt, speed * dt)).normalized()
	return absf(angle)


func _room_at(ground: Vector3, wade: float = 0.7) -> bool:
	var world: PlanetWorld = session.world
	var up: Vector3 = world.up_at(ground)
	return world.tool.get_voxel_f_interpolated(ground + up * 0.9) > 0.12 and not world.is_water(ground + up * wade) and not session.nature.blocked(ground + up * 0.9, 0.35)


## The ground one step away. While chasing, it can also hop onto ledges.
func _footing(b: Beast, at: Vector3, drop: float) -> Vector3:
	var ground: Vector3 = session.world.ground_under(at, 1.3, drop)
	if ground == Vector3.INF and b.state in [CHASE, FLEE]:
		ground = session.world.ground_under(at, float(kinds[b.kind].hop), 0.0)
	return ground


## How deep this one dares to go into water.
func _wade(b: Beast) -> float:
	return float(kinds[b.kind].get("wade", 0.7))


func _can_go(b: Beast, way: Vector3, drop: float) -> bool:
	var ground: Vector3 = _footing(b, b.pos + way, drop)
	return ground != Vector3.INF and _room_at(ground, _wade(b))


## Walks toward something, going around obstacles. False if every way is blocked.
func _walk(b: Beast, toward: Vector3, speed: float, turn: float, dt: float, drop: float) -> bool:
	var up: Vector3 = session.world.up_at(b.pos)
	var flat: Vector3 = toward - up * toward.dot(up)
	if flat.length() < 0.2:
		return false
	flat = flat.normalized()
	# Keep a little distance from the others.
	var room: float = float(kinds[b.kind].get("apart", 2.0)) * b.size
	for other: Beast in beasts.values():
		if other != b and other.id != b.prey and other.state != DEAD and other.pos.distance_to(b.pos) < maxf(room, float(kinds[other.kind].get("apart", 2.0)) * other.size * 0.8):
			var apart: Vector3 = b.pos - other.pos
			flat = (flat + (apart - up * apart.dot(up)).normalized() * 0.7).normalized()
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var way: Vector3 = flat.rotated(up, angle * b.side)
		if _can_go(b, way, drop):
			if angle < 0.0:
				b.side = -b.side  # That side worked, so try it first next time.
			var off: float = _turn(b, way, turn, dt)
			# Slow down in sharp turns.
			return _step(b, b.dir, speed * clampf(1.4 - off, 0.15, 1.0), dt, drop) or off > 0.3
	return false


func _step(b: Beast, way: Vector3, speed: float, dt: float, drop: float) -> bool:
	var next: Vector3 = _footing(b, b.pos + way * speed * dt, drop)
	if next == Vector3.INF or not _room_at(next, _wade(b)):
		# Right against a steep bank there is no footing halfway up, so hop over it in one go.
		next = _footing(b, b.pos + way, drop) if b.state in [CHASE, FLEE] else Vector3.INF
		if next == Vector3.INF or not _room_at(next, _wade(b)):
			return false
		b.pos = next
		return true
	var up: Vector3 = session.world.up_at(b.pos)
	b.pos = next if (b.pos - next).dot(up) < 0.35 else b.pos + way * speed * dt
	return true


# --- Fighting ---

## The creature a player would hit when looking along this line, or 0.
func aimed_at(from: Vector3, ahead: Vector3, reach: float) -> int:
	var best: float = INF
	var found: int = 0
	for b: Beast in beasts.values():
		if b.state == DEAD or b.owner != 0:
			continue
		for part: Array in (part_places(b) if kinds[b.kind].has("parts") else [[middle(b), RADIUS]]):
			var to: Vector3 = part[0] - from
			var wide: float = part[1]
			var along: float = to.dot(ahead)
			if (along < -0.3 and to.length() > wide) or to.length() > reach + wide or to.length() - wide > best:
				continue
			if (to - ahead * maxf(along, 0.0)).length() < wide + 0.2:
				best = to.length() - wide
				found = b.id
	return found


func ask_attack(id: int) -> void:
	if session.synced and session._online():
		_attack.rpc_id(1, id)


@rpc("any_peer", "call_local", "reliable")
func _attack(id: int) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not beasts.has(id) or not session.life.is_alive(peer) or not session.poses.has(peer):
		return
	var b: Beast = beasts[id]
	var weapon: Dictionary = weapons.get(session.life.held_by(peer), weapons.hands)
	if b.state == DEAD or b.owner != 0:
		return
	var eye: Vector3 = session.poses[peer].origin + session.poses[peer].basis.y * 0.5
	var nearest: Array = [middle(b), RADIUS]
	if kinds[b.kind].has("parts"):
		for part: Array in part_places(b):
			if eye.distance_to(part[0]) - float(part[1]) < eye.distance_to(nearest[0]) - float(nearest[1]):
				nearest = part
	if eye.distance_to(nearest[0]) > float(weapon.range) + float(nearest[1]) + LAG_ROOM or not session.world.clear_line(eye, nearest[0]):
		return
	if may_swing(peer, weapon):
		hurt_beast(b, float(weapon.damage), peer)


## Server: has enough time passed since this player's last swing or throw? Counts as a swing if so.
func may_swing(peer: int, weapon: Dictionary) -> bool:
	var now: int = Time.get_ticks_msec()
	if now - int(_last_attack.get(peer, -100000)) < float(weapon.seconds) * 1000.0 * DigRules.COOLDOWN_SHARE:
		return false
	_last_attack[peer] = now
	return true


## The living creature at this place, or null.
func touching(pos: Vector3) -> Beast:
	for b: Beast in beasts.values():
		if b.state != DEAD and b.owner == 0 and b.pos.distance_to(pos) < 9.0 + float(kinds[b.kind].get("body_size", 0.0)):
			for part: Array in part_places(b):
				if pos.distance_to(part[0]) < float(part[1]):
					return b
	return null


## "from" is where the hit came from, when it was not a player. "helper" is the animal that struck, if one did.
func hurt_beast(b: Beast, damage: float, by: int, from: Vector3 = Vector3.INF, torpor: float = 0.0, helper: Beast = null) -> void:
	if session.scenes.safe(b.pos):
		return
	if b.owner != 0:
		session.tames.hurt(b, damage, by, helper)
		return
	var rules: Dictionary = kinds[b.kind]
	b.trust = 0
	var big: bool = rules.has("attacks")
	if big:
		damage *= BossMind.weakness(b, rules)
	var left_over: float = maxf(0.0, b.health - damage)
	_was_hit.rpc(b.id, left_over)
	if left_over <= 0.0:
		_set_state(b, DEAD, float(rules.body_s))
		_died.rpc(b.id)
		if b.herd != 0:
			herds.scare(b.herd, session.poses[by].origin if session.poses.has(by) else b.pos, float(rules.run_s) * 1.4)
		if big:
			boss_beaten += 1
			boss_back_s = float(rules.returns_s)
			_boss_down.rpc(b.id, boss_beaten)
		return
	if torpor > 0.0:
		session.tames.drug(b, torpor)
	elif session.poses.has(by):
		session.tames.help(by, b)
	if b.state == ASLEEP:
		return
	if big:
		return  # Nothing interrupts a boss.
	if helper != null and helper.owner != 0 and not rules.has("herd"):
		# It turns on the tame that bit it.
		if rules.has("prey_sight") and b.prey == 0 and b.state != FLEE:
			b.target = 0
			b.prey = helper.id
			b.hunt_s = float(rules.prey_patience_s)
			_set_state(b, CHASE)
		return
	if session.poses.has(by):
		from = session.poses[by].origin
	if rules.has("herd"):
		herds.hurt(b, from if from.is_finite() else b.pos + b.dir, rules)
		return
	b.prey = 0
	b.target = by
	b.unseen = 0.0
	if left_over < b.max_health * float(rules.flee_below) and not b.fled:
		b.fled = true
		_set_state(b, FLEE, float(rules.flee_s))
	elif b.state != FLEE:
		var now: int = Time.get_ticks_msec()
		if now - b.flinched_at > 2500:
			b.flinched_at = now
			_set_state(b, FLINCH, 0.35)
		elif b.state in [IDLE, ROAM, ALERT]:
			_set_state(b, CHASE)


## Server: what gathering this body gives, or {} if that is not possible.
func gather(id: int, from: Vector3) -> Dictionary:
	if not beasts.has(id) or beasts[id].state != DEAD or beasts[id].owner != 0 or beasts[id].pos.distance_to(from) > Life.REACH + float(kinds[beasts[id].kind].get("body_size", 0.0)):
		return {}
	var loot: Dictionary = kinds[beasts[id].kind].loot.duplicate()
	if beasts[id].size < 1.0:
		for item: String in loot:
			loot[item] = maxi(1, roundi(float(loot[item]) * float(kinds[beasts[id].kind].herd.young_loot)))
	_leave.rpc(id)
	return loot


# --- News from the server ---

func _send_moves() -> void:
	var ids: PackedInt32Array = PackedInt32Array()
	var places: PackedVector3Array = PackedVector3Array()
	var states: PackedByteArray = PackedByteArray()
	var healths: PackedByteArray = PackedByteArray()
	for b: Beast in beasts.values():
		if _nearest_player(b.pos) < ACTIVE_RANGE + 10.0:
			ids.append(b.id)
			places.append(b.pos)
			places.append(b.dir)
			states.append(b.state)
			healths.append(ceili(b.health / b.max_health * 255.0))
	if not ids.is_empty():
		_moves.rpc(ids, places, states, healths)


@rpc("authority", "call_remote", "unreliable_ordered")
func _moves(ids: PackedInt32Array, places: PackedVector3Array, states: PackedByteArray, healths: PackedByteArray) -> void:
	for i: int in ids.size():
		if beasts.has(ids[i]):
			var b: Beast = beasts[ids[i]]
			b.pos = places[i * 2]
			b.dir = places[i * 2 + 1]
			if b.state != DEAD:
				b.state = states[i]
				b.health = b.max_health * healths[i] / 255.0


@rpc("authority", "call_local", "reliable")
func _appear(id: int, kind: String, pos: Vector3, dir: Vector3, state: int, health: float, most: float, size: float, owner: int = 0, tag: String = "", saddle: bool = false) -> void:
	if beasts.has(id):
		return
	var b: Beast = Beast.new()
	b.id = id
	b.kind = kind
	b.pos = pos
	b.dir = dir
	b.state = state
	b.health = health
	b.max_health = most
	b.size = size
	b.owner = owner
	b.tag = tag
	b.saddle = saddle
	beasts[id] = b
	appeared.emit(id)


@rpc("authority", "call_local", "reliable")
func _leave(id: int) -> void:
	if beasts.erase(id):
		left.emit(id)


@rpc("authority", "call_local", "reliable")
func _was_hit(id: int, health: float) -> void:
	if beasts.has(id):
		beasts[id].health = health
		hit.emit(id)


## A boss adapts to the number of players, and heals when everybody has left.
@rpc("authority", "call_local", "reliable")
func _grew(id: int, most: float) -> void:
	if beasts.has(id):
		beasts[id].max_health = most
		beasts[id].health = most


@rpc("authority", "call_local", "reliable")
func _boss_down(id: int, times: int) -> void:
	boss_beaten = times
	boss_fell.emit(id)


@rpc("authority", "call_local", "reliable")
func _died(id: int) -> void:
	if beasts.has(id):
		beasts[id].state = DEAD
