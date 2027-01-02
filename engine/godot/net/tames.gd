class_name Tames
extends Node
## Taming, and the animals that belong to players. The server decides. Rules: spec/taming.md, numbers: "tame" in creatures.json.
## A tame is a line in its owner's own list, which is saved with the player. The animal in the world is only its body,
## so nothing that happens to the body can ever lose a tame (James, 1 January 2027).

signal changed                       # my list changed
signal news(text: String)            # something to tell this player
signal owned(id: int)                # a creature got an owner or a saddle

## Every creature can be tamed, also one whose numbers say nothing about it.
const DEFAULTS: Dictionary = {"torpor": 120, "sleep_s": 120, "diet": "both", "food": 6, "trust": 8, "trust_every_s": 6, "damage": 18, "reach": 2.2, "stay": 4.0}
const HAND_BONUS: float = 0.25       # an animal that was won over awake is this much stronger
const AGAINST_BOSS: float = 0.35      # tames help in a boss fight, but do not win it alone
const KEEP_NEAR: float = 60.0        # further away than this, a tame is brought along
const PATIENCE_S: float = 3.0        # a tame that comes no closer for this long is brought along too
const PATIENCE_NEAR_S: float = 5.0   # the same while it is less than NOT_FAR away, where it mostly finds the way itself
const NOT_FAR: float = 22.0
const FASTEST: float = 9.8           # a little faster than a running player

var session: Session
var mine: Array = []                 # my tames: {id, kind, size, saddle, bonus, out}
var abilities: Abilities = Abilities.new(self)
var _returning: Dictionary = {}      # peer id -> seconds until their tames step out again after loading


func rules(kind: String) -> Dictionary:
	return DEFAULTS.merged(session.creatures.kinds.get(kind, {}).get("tame", {}), true)


## Young ones need less of everything.
func need(b: Creatures.Beast, what: String) -> int:
	return maxi(1, ceili(float(rules(b.kind)[what]) * (0.5 if b.size < 1.0 else 1.0)))


func eats(kind: String, item: String) -> bool:
	var sort: String = str(session.life.items.get(item, {}).get("diet", ""))
	return sort != "" and str(rules(kind).diet) in [sort, "both"]


## The food this player would give: what is in the hand, or else anything that fits.
func food_for(kind: String, in_hand: String, own: Dictionary) -> String:
	for item: String in [in_hand] + own.keys():
		if int(own.get(item, 0)) > 0 and eats(kind, item):
			return item
	return ""


func food_name(kind: String) -> String:
	return {"meat": "meat", "plants": "berries", "both": "meat or berries"}[str(rules(kind).diet)]


# --- The two ways to tame ---

## Server: a tranquilizer hit this one.
func drug(b: Creatures.Beast, amount: float) -> void:
	if b.state == Creatures.DEAD or b.owner != 0:
		return
	var most: float = need(b, "torpor")
	b.torpor = minf(b.torpor + amount, most)
	if b.torpor >= most and b.state != Creatures.ASLEEP:
		b.target = 0
		b.prey = 0
		session.creatures._set_state(b, Creatures.ASLEEP, 0.0)
	_tell(b)


func feed(peer: int, id: int) -> void:
	var c: Creatures = session.creatures
	var life: Life = session.life
	var b: Creatures.Beast = c.beasts.get(id)
	if b == null or b.owner != 0 or b.state == Creatures.DEAD or session.poses[peer].origin.distance_to(b.pos) > reach_of(b.kind):
		return
	var own: Dictionary = life.players[peer].items
	var held: String = life.held_by(peer)
	var asleep: bool = b.state == Creatures.ASLEEP
	var food: String = food_for(b.kind, held, own)
	if food == "" or (not asleep and food != held):
		session._tell_refused.rpc_id(peer, "no_food")
		return
	var now: int = Time.get_ticks_msec()
	if now < b.fed_at:
		if not asleep:
			session._tell_refused.rpc_id(peer, "not_hungry")
		return
	own[food] = int(own[food]) - 1
	if own[food] <= 0:
		own.erase(food)
	life._send_items(peer)
	if asleep:
		b.fed_at = now + 350
		b.fed += 1
		if b.fed >= need(b, "food"):
			give(b, peer, 0.0)
			return
	else:
		b.fed_at = now + int(float(rules(b.kind).trust_every_s) * 1000.0)
		b.trust += 1
		if b.trust >= need(b, "trust"):
			give(b, peer, HAND_BONUS)
			return
		_calm(b, peer)
	_tell(b)


## How close you have to be to feed one.
func reach_of(kind: String) -> float:
	return Life.REACH + float(session.creatures.kinds[kind].get("body_size", 0.0))


## Someone who was just fed by hand thinks about it for a moment.
func _calm(b: Creatures.Beast, peer: int) -> void:
	var c: Creatures = session.creatures
	b.prey = 0
	if b.herd != 0:
		if c.herds.all.has(b.herd):
			c.herds.all[b.herd].run_s = 0.0
			c.herds.all[b.herd].calm_s = 8.0
		c._set_state(b, Creatures.IDLE, 5.0)
	else:
		b.target = peer
		c._set_state(b, Creatures.REST, 2.0)


## Server: this animal belongs to a player from now on.
func give(b: Creatures.Beast, peer: int, bonus: float) -> void:
	var c: Creatures = session.creatures
	var kind: Dictionary = c.kinds[b.kind]
	var all: Array = session.life.players[peer].tames
	var line: Dictionary = {"id": _free_id(all), "kind": b.kind, "size": b.size, "saddle": false, "bonus": bonus, "out": true}
	all.append(line)
	if kind.has("attacks"):
		# Winning over a boss counts as beating it.
		c.boss_beaten += 1
		c.boss_back_s = float(kind.returns_s)
	b.tame = line.id
	b.herd = 0
	b.target = 0
	b.prey = 0
	b.foe = 0
	b.torpor = 0.0
	c._set_state(b, Creatures.IDLE, 1.0)
	_is_owned.rpc(b.id, peer, _tag(peer, b.kind), false, _health(line))
	_send(peer)
	_say.rpc_id(peer, "%s is yours now!%s" % [kind.name, "  It trusts you: 25% stronger." if bonus > 0.0 else ""])


func _free_id(all: Array) -> int:
	var id: int = 1
	for t: Dictionary in all:
		id = maxi(id, int(t.id) + 1)
	return id


func _health(line: Dictionary) -> float:
	var kind: Dictionary = session.creatures.kinds[line.kind]
	return float(kind.get("tame", {}).get("health", kind.health)) * (float(kind.herd.young_health) if float(line.size) < 1.0 and kind.has("herd") else 1.0) * (1.0 + float(line.bonus))


func _tag(peer: int, kind: String) -> String:
	return "%s's %s" % [session.life.players[peer].name, session.creatures.kinds[kind].name]


# --- Calling them out and back ---

func line_of(peer: int, tame: int) -> Dictionary:
	if session.life.players.has(peer):
		for t: Dictionary in session.life.players[peer].tames:
			if int(t.id) == tame:
				return t
	return {}


## The living body of a tame, or null while it is in the inventory.
func body_of(peer: int, tame: int) -> Creatures.Beast:
	for b: Creatures.Beast in session.creatures.beasts.values():
		if b.owner == peer and b.tame == tame and b.state != Creatures.DEAD:
			return b
	return null


func bodies(peer: int) -> Array:
	return session.creatures.beasts.values().filter(func(b: Creatures.Beast) -> bool: return b.owner == peer and b.state != Creatures.DEAD)


## Server. Returns "ok" or why not.
func summon(peer: int, tame: int) -> String:
	var line: Dictionary = line_of(peer, tame)
	if line.is_empty() or not session.poses.has(peer) or not session.creatures.kinds.has(line.kind):
		return "missing_tame"
	if body_of(peer, tame) != null:
		return "ok"
	var spot: Vector3 = spot_near(peer, line.kind)
	if not spot.is_finite():
		return "no_ground"
	var id: int = session.creatures.spawn(line.kind, spot, float(line.size), {"peer": peer, "tag": _tag(peer, line.kind), "saddle": bool(line.saddle), "health": _health(line)})
	session.creatures.beasts[id].tame = tame
	line.out = true
	return "ok"


func call_back(peer: int, tame: int) -> void:
	var b: Creatures.Beast = body_of(peer, tame)
	if b != null:
		session.creatures._leave.rpc(b.id)
	var line: Dictionary = line_of(peer, tame)
	if not line.is_empty():
		line.out = false


## All of them go back into the inventory, for example when their owner dies. A camp stays where it is then.
func call_back_all(peer: int, but_camp: bool = false) -> void:
	if not session.life.players.has(peer) or session.life.players[peer].tames.is_empty():
		return
	var camp: Creatures.Beast = abilities.camp_of(peer) if but_camp else null
	for t: Dictionary in session.life.players[peer].tames:
		if camp == null or int(t.id) != camp.tame:
			call_back(peer, int(t.id))
	_send(peer)


## Their owner leaves the game. They remember that they were out, and step out again next time.
func pack_up(peer: int) -> void:
	_returning.erase(peer)
	for b: Creatures.Beast in session.creatures.beasts.values():
		if b.owner == peer:
			session.creatures._leave.rpc(b.id)


## Server: a player enters with the tames they had.
func introduce(peer: int, saved: Array) -> void:
	var all: Array = []
	for t: Dictionary in saved:
		all.append({"id": int(t.id), "kind": str(t.kind), "size": float(t.get("size", 1.0)), "saddle": bool(t.get("saddle", false)), "bonus": float(t.get("bonus", 0.0)), "out": bool(t.get("out", false))})
	session.life.players[peer].tames = all
	if all.any(func(t: Dictionary) -> bool: return t.out):
		_returning[peer] = 2.0
	_send(peer)


## Ground beside a player. In a narrow cave that is the place where the player stands.
func spot_near(peer: int, kind: String) -> Vector3:
	var c: Creatures = session.creatures
	var world: PlanetWorld = session.world
	var at: Vector3 = session.poses[peer].origin
	var up: Vector3 = world.up_at(at)
	var feet: Vector3 = world.ground_under(at, 1.0, 400.0)
	if not feet.is_finite():
		feet = world.surface_near(at)
	var wide: float = float(c.kinds[kind].get("apart", 2.0))
	var wade: float = float(c.kinds[kind].get("wade", 0.7))
	var side: Vector3 = session.poses[peer].basis.z
	side = (side - up * side.dot(up)).normalized()
	if side.length() < 0.5:
		side = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var lowest: float = _lowest(feet)
	for ring: float in [2.5, 5.0, 8.0, 12.0, 18.0, 30.0, 50.0]:
		# Behind the player first, then further round.
		for i: int in 9:
			var angle: float = ceili(i / 2.0) * 0.7 * (1.0 if i % 2 == 0 else -1.0)
			var ground: Vector3 = world.ground_under(feet + up * 1.0 + side.rotated(up, angle) * (ring + wide * 0.5), 4.0, 12.0)
			if ground.is_finite() and c._room_at(ground, wade) and _depth(ground) >= lowest and not c.beasts.values().any(func(o: Creatures.Beast) -> bool: return o.pos.distance_to(ground) < wide * 0.8):
				return ground
	return feet if not world.is_water(feet + up * wade) else Vector3.INF


# --- Requests, from Life ---

func request(peer: int, what: String, number: int) -> void:
	var life: Life = session.life
	match what:
		"feed":
			feed(peer, number)
			return
		"summon":
			var said: String = summon(peer, number)
			if said != "ok":
				session._tell_refused.rpc_id(peer, said)
		"call_back":
			call_back(peer, number)
		"summon_all":
			for t: Dictionary in life.players[peer].tames:
				var answer: String = summon(peer, int(t.id))
				if answer != "ok":
					session._tell_refused.rpc_id(peer, answer)
					break
		"call_back_all":
			call_back_all(peer)
			return
		"saddle":
			var line: Dictionary = line_of(peer, number)
			var own: Dictionary = life.players[peer].items
			if line.is_empty() or bool(line.saddle) or not session.creatures.kinds.get(line.kind, {}).has("saddle"):
				return
			if int(own.get("saddle", 0)) < 1:
				session._tell_refused.rpc_id(peer, "no_saddle")
				return
			own["saddle"] = int(own["saddle"]) - 1
			if own["saddle"] <= 0:
				own.erase("saddle")
			line.saddle = true
			life._send_items(peer)
			var b: Creatures.Beast = body_of(peer, number)
			if b != null:
				_is_owned.rpc(b.id, peer, b.tag, true, b.max_health)
	_send(peer)


# --- Thinking, for the animals that sleep or have an owner ---

func _process(delta: float) -> void:
	if session == null or not session.synced or not session._online() or not multiplayer.is_server() or session.creatures.frozen:
		return
	for peer: int in _returning.keys():
		if not session.poses.has(peer) or not session.life.is_alive(peer):
			continue
		_returning[peer] -= delta
		if _returning[peer] <= 0.0:
			_returning.erase(peer)
			for t: Dictionary in session.life.players[peer].tames:
				if t.out:
					t.out = summon(peer, int(t.id)) == "ok"
			_send(peer)


## The drug wears off. Every computer counts this down by itself; the server only tells about changes.
func wear_off(b: Creatures.Beast, dt: float) -> void:
	b.torpor = maxf(0.0, b.torpor - need(b, "torpor") / float(rules(b.kind).sleep_s) * dt)


## Seconds until a sleeping one wakes up.
func sleep_left(b: Creatures.Beast) -> float:
	return b.torpor / need(b, "torpor") * float(rules(b.kind).sleep_s)


## True if this animal needs no other thoughts.
func think(b: Creatures.Beast, kind: Dictionary, dt: float) -> bool:
	if b.owner != 0:
		_serve(b, kind, dt)
		return true
	if b.torpor > 0.0:
		wear_off(b, dt)
	if b.state != Creatures.ASLEEP:
		return false
	session.creatures._stay_on_ground(b, dt)
	if b.torpor <= 0.0:
		session.creatures._set_state(b, Creatures.CHASE if kind.has("attacks") else Creatures.IDLE, 1.0)
		_tell(b)
	return true


func _serve(b: Creatures.Beast, kind: Dictionary, dt: float) -> void:
	var c: Creatures = session.creatures
	b.time -= dt
	if b.state == Creatures.DEAD:
		c._stay_on_ground(b, dt)
		if b.time <= 0.0:
			c._leave.rpc(b.id)
		return
	if b.mark_s > 0.0:
		b.mark_s += dt
	if not c._stay_on_ground(b, dt):
		return
	if not session.poses.has(b.owner):
		return
	if not session.life.is_alive(b.owner):
		if b.state != Creatures.IDLE:
			c._set_state(b, Creatures.IDLE)  # A camp waits for its owner.
		return
	var my: Dictionary = rules(b.kind)
	var master: Vector3 = session.poses[b.owner].origin
	var far: float = b.pos.distance_to(master)
	b.health = minf(b.max_health, b.health + maxf(2.0, b.max_health * 0.01) * dt)
	if far <= KEEP_NEAR and abilities.kite(b, kind, dt):
		return
	b.look_in -= dt
	if b.look_in <= 0.0:
		b.look_in = 0.3
		if far > KEEP_NEAR:
			if _bring(b, master, far - 10.0):
				return
		if not _can_fight(b, c.beasts.get(b.foe), master):
			b.foe = _find_foe(b, master)
	var foe: Creatures.Beast = c.beasts.get(b.foe)
	if foe != null and foe.state != Creatures.DEAD:
		_fight(b, foe, kind, my, dt)
		return
	b.foe = 0
	# Stay near, but not in the way. The others keep their distance from each other by themselves.
	var stay: float = float(my.stay) + 0.35 * (b.tame % 12)
	if far > stay + 3.0 or (b.state in [Creatures.ROAM, Creatures.CHASE] and far > stay):
		var hurry: bool = far > stay + 6.0
		c._set_state(b, Creatures.CHASE if hurry else Creatures.ROAM)
		var speed: float = clampf(far - stay + 2.5, float(kind.walk), maxf(FASTEST, float(kind.run)))
		if hurry and _is_stuck(b, master, far, dt):
			b.mark_s = PATIENCE_S - 1.0  # If there is no good place now, try again in a second.
			if _bring(b, master, far - 3.0):
				return
		if not hurry:
			b.mark_s = 0.0
		_follow(b, master, speed, maxf(3.0, float(kind.turn)), dt)
	else:
		b.mark_s = 0.0
		b.around = 0.0
		if b.state != Creatures.IDLE:
			c._set_state(b, Creatures.IDLE)


# --- Keeping up with the owner ---

## True if it has not come clearly closer to its owner for a while. Running after an owner who is faster is fine.
func _is_stuck(b: Creatures.Beast, master: Vector3, far: float, dt: float) -> bool:
	if b.mark_s == 0.0 or (b.around == 0.0 and (b.pos - b.mark).dot((master - b.mark).normalized()) > 4.0):
		b.mark = b.pos
		b.mark_s = dt  # From here on _serve counts, also while it falls or hops.
	return b.mark_s > (PATIENCE_NEAR_S if far < NOT_FAR else PATIENCE_S)


## Puts a tame that was left behind near its owner again, if there is a place closer than "limit".
func _bring(b: Creatures.Beast, master: Vector3, limit: float) -> bool:
	var spot: Vector3 = _spot_behind(b.owner, b.kind)
	if not spot.is_finite():
		spot = spot_near(b.owner, b.kind)
	if not spot.is_finite() or spot.distance_to(master) > limit:
		return false
	b.pos = spot
	b.dir = (master - spot).normalized()
	b.fall = 0.0
	b.foe = 0
	b.around = 0.0
	b.mark_s = 0.0
	session.creatures._set_state(b, Creatures.IDLE)
	return true


## A place behind the owner's back, further away than the camera goes, from where it can walk to the owner.
func _spot_behind(peer: int, kind: String) -> Vector3:
	var c: Creatures = session.creatures
	var world: PlanetWorld = session.world
	var pose: Transform3D = session.poses[peer]
	var up: Vector3 = world.up_at(pose.origin)
	var feet: Vector3 = world.ground_under(pose.origin, 1.0, 4.0)
	var back: Vector3 = pose.basis.z - up * pose.basis.z.dot(up)
	if not feet.is_finite() or back.length() < 0.1:
		return Vector3.INF
	back = back.normalized()
	var wide: float = float(c.kinds[kind].get("apart", 2.0))
	var wade: float = float(c.kinds[kind].get("wade", 0.7))
	var lowest: float = _lowest(pose.origin)
	for angle: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var way: Vector3 = back.rotated(up, angle) * 1.5
		var spot: Vector3 = feet
		for i: int in 11:
			spot = world.ground_under(spot + way, 1.6, 2.5)
			if not spot.is_finite() or _depth(spot) < lowest or not c._room_at(spot, wade):
				break
			if i >= 7 and not c.beasts.values().any(func(o: Creatures.Beast) -> bool: return o.pos.distance_to(spot) < wide * 0.8):
				return spot
	return Vector3.INF


## How far a tame may go below the natural ground. Cave mouths look like an easy way down, but they are traps
## while its owner walks above them. Who goes into a cave is followed.
func _lowest(master: Vector3) -> float:
	if session.world.in_lair(master):
		return -INF
	var deep: float = _depth(master)
	return -1.5 if deep > -2.5 else deep - 8.0


## Height above the natural ground, negative in caves and holes.
func _depth(at: Vector3) -> float:
	return session.world.altitude(at) - session.world.natural_height(at)


## The ground one step further, or INF if it should not go there. One that is in a hole already may always go up.
func _foothold(b: Creatures.Beast, at: Vector3, way: Vector3, lowest: float) -> Vector3:
	var ground: Vector3 = session.creatures._footing(b, at + way, 3.0)
	if ground.is_finite() and session.creatures._room_at(ground, session.creatures._wade(b)):
		if lowest == -INF or _depth(ground) >= minf(lowest, _depth(at) - 0.1):
			return ground
	return Vector3.INF


## Walks to its owner, or to its foe. When something is in the way it picks a side and keeps to it, along the edge, until the way is free.
func _follow(b: Creatures.Beast, master: Vector3, speed: float, turn: float, dt: float) -> void:
	var c: Creatures = session.creatures
	var up: Vector3 = session.world.up_at(b.pos)
	var flat: Vector3 = master - b.pos
	flat = flat - up * flat.dot(up)
	if flat.length() < 0.2:
		return
	flat = flat.normalized()
	var lowest: float = _lowest(master)
	if b.around != 0.0:
		var closer: bool = b.pos.distance_to(master) < b.around_from.distance_to(master) - 0.5
		if _is_free(b, flat, 4 if closer else 9, lowest):
			b.around = 0.0
	if b.around == 0.0:
		# Keep a little distance from the others.
		var wish: Vector3 = flat
		var room: float = float(c.kinds[b.kind].get("apart", 2.0)) * b.size
		for o: Creatures.Beast in c.beasts.values():
			if o != b and o.id != b.foe and o.state != Creatures.DEAD and o.pos.distance_to(b.pos) < maxf(room, float(c.kinds[o.kind].get("apart", 2.0)) * o.size * 0.8):
				var apart: Vector3 = b.pos - o.pos
				wish = (wish + (apart - up * apart.dot(up)).normalized() * 0.7).normalized()
		for angle: float in [0.0, 0.6, -0.6]:
			var way: Vector3 = wish.rotated(up, angle * b.side)
			if _foothold(b, b.pos, way, lowest).is_finite():
				if angle < 0.0:
					b.side = -b.side
				_go(b, way, speed, turn, dt, lowest)
				return
		b.around = _better_side(b, flat, up, lowest)
		b.around_from = b.pos
		b.heading = flat
	# Feel for the edge: first a little toward the obstacle, then further and further away from it.
	b.heading = (b.heading - up * b.heading.dot(up)).normalized()
	for i: int in 15:
		var way: Vector3 = b.heading.rotated(up, b.around * (-0.3 + 0.3 * i))
		if _foothold(b, b.pos, way, lowest).is_finite():
			_go(b, way, speed, turn * 1.5, dt, lowest)
			b.heading = way
			return


## Turns, and steps ahead unless that leads over an edge. Then it only turns, or hops if there is ground behind a small gap.
func _go(b: Creatures.Beast, way: Vector3, speed: float, turn: float, dt: float, lowest: float) -> void:
	var off: float = session.creatures._turn(b, way, turn, dt)
	var pace: float = speed * clampf(1.4 - off, 0.15, 1.0)
	var next: Vector3 = _foothold(b, b.pos, b.dir * pace * dt, lowest)
	if next.is_finite():
		# Off a ledge it goes straight ahead first, and then falls.
		b.pos = next if (b.pos - next).dot(session.world.up_at(b.pos)) < 0.35 else b.pos + b.dir * pace * dt
	elif off < 0.05:
		var over: Vector3 = _foothold(b, b.pos, b.dir, lowest)
		if over.is_finite():
			b.pos = over


## Can it walk this many meters straight on?
func _is_free(b: Creatures.Beast, way: Vector3, meters: int, lowest: float) -> bool:
	var at: Vector3 = b.pos
	for i: int in meters:
		at = _foothold(b, at, way, lowest)
		if not at.is_finite():
			return false
	return true


## The side with the smallest turn that leads past the obstacle: 1 or -1.
func _better_side(b: Creatures.Beast, flat: Vector3, up: Vector3, lowest: float) -> float:
	for i: int in range(1, 7):
		for side: float in [b.side, -b.side]:
			if _is_free(b, flat.rotated(up, side * i * 0.4), 4, lowest):
				return side
	return b.side


## It never touches an animal that someone is putting to sleep.
func _can_fight(b: Creatures.Beast, foe: Creatures.Beast, master: Vector3) -> bool:
	return foe != null and foe.owner == 0 and foe.torpor <= 0.0 and foe.state not in [Creatures.DEAD, Creatures.ASLEEP] and foe.pos.distance_to(master) < 40.0 and b.pos.distance_to(foe.pos) < 50.0


## Whatever hunts its owner, itself or another tame of its owner.
func _find_foe(b: Creatures.Beast, master: Vector3) -> int:
	var best: float = INF
	var found: int = 0
	for o: Creatures.Beast in session.creatures.beasts.values():
		if (o.target == b.owner or o.prey == b.id or (o.prey != 0 and session.creatures.beasts.has(o.prey) and session.creatures.beasts[o.prey].owner == b.owner)) and o.state not in [Creatures.IDLE, Creatures.ROAM, Creatures.FLEE] and _can_fight(b, o, master) and o.pos.distance_to(b.pos) < best:
			best = o.pos.distance_to(b.pos)
			found = o.id
	return found


## Their owner struck something, so they join in.
func help(peer: int, foe: Creatures.Beast) -> void:
	for b: Creatures.Beast in bodies(peer):
		if b.foe == 0 and _can_fight(b, foe, session.poses[peer].origin):
			b.foe = foe.id


func _fight(b: Creatures.Beast, foe: Creatures.Beast, kind: Dictionary, my: Dictionary, dt: float) -> void:
	if abilities.flank(b, foe, kind, my, dt):
		return
	var c: Creatures = session.creatures
	b.whip_in -= dt
	var gap: float = INF
	for part: Array in c.part_places(foe):
		gap = minf(gap, (c.middle(b)).distance_to(part[0]) - float(part[1]))
	# A plant-eater strikes with its tail.
	var toward: Vector3 = (foe.pos - b.pos) * (-1.0 if kind.has("tail") else 1.0)
	match b.state:
		Creatures.WINDUP:
			c._turn(b, toward, 5.0, dt)
			if b.time <= 0.0:
				c._set_state(b, Creatures.REST, 0.8)
				if gap <= float(my.reach) + 1.0:
					c.hurt_beast(foe, abilities.strength(b, foe), 0, b.pos, 0.0, b)
		Creatures.CLAW:
			# The thumb claw holds on to its foe.
			c._turn(b, toward, 5.0, dt)
			if b.time <= 0.0:
				c._set_state(b, Creatures.REST, 0.4)
				if gap <= float(my.reach) + 1.0:
					abilities.grab(b, foe)
		Creatures.REST, Creatures.BRACE:
			if b.time <= 0.0:
				c._set_state(b, Creatures.CHASE)
		_:
			if gap <= float(my.reach):
				b.mark_s = 0.0
				b.around = 0.0
				if abilities.wants_to_grab(b, foe):
					c._set_state(b, Creatures.CLAW, float(abilities.of(b.kind).windup))
				else:
					c._set_state(b, Creatures.WINDUP, 0.45)
			else:
				c._set_state(b, Creatures.CHASE)
				var master: Vector3 = session.poses[b.owner].origin
				if _is_stuck(b, foe.pos, b.pos.distance_to(foe.pos), dt) and b.pos.distance_to(master) > 8.0:
					# It cannot reach its foe from here, so it starts again beside its owner.
					b.mark_s = 0.0
					if _bring(b, master, INF):
						return
				_follow(b, foe.pos, maxf(float(kind.run), 7.8), maxf(3.0, float(kind.turn)), dt)


## Server: something hurt a tame. Players cannot. When its body dies, the tame is back in the inventory at once.
func hurt(b: Creatures.Beast, damage: float, by: int, attacker: Creatures.Beast = null) -> void:
	if by != 0 or b.state == Creatures.DEAD:
		return
	var c: Creatures = session.creatures
	var lost: float = minf(b.health, damage)
	var left: float = b.health - lost
	c._was_hit.rpc(b.id, left)
	abilities.reflect(b, lost, attacker)
	if left > 0.0:
		return
	c._set_state(b, Creatures.DEAD, 5.0)
	c._died.rpc(b.id)
	var line: Dictionary = line_of(b.owner, b.tame)
	if not line.is_empty():
		line.out = false
		_send(b.owner)
		_say.rpc_id(b.owner, "Your %s fell. It is back in your inventory." % c.kinds[b.kind].name)


# --- News from the server ---

func _send(peer: int) -> void:
	_list.rpc_id(peer, session.life.players[peer].tames)


@rpc("authority", "call_local", "reliable")
func _list(all: Array) -> void:
	mine = all.duplicate(true)
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _say(text: String) -> void:
	news.emit(text)


func _tell(b: Creatures.Beast) -> void:
	_progress.rpc(b.id, b.state, b.torpor, b.fed, b.trust)


@rpc("authority", "call_local", "reliable")
func _progress(id: int, state: int, torpor: float, fed: int, trust: int) -> void:
	var b: Creatures.Beast = session.creatures.beasts.get(id)
	if b != null:
		b.state = state
		b.torpor = torpor
		b.fed = fed
		b.trust = trust


@rpc("authority", "call_local", "reliable")
func _is_owned(id: int, peer: int, tag: String, saddle: bool, most: float) -> void:
	var b: Creatures.Beast = session.creatures.beasts.get(id)
	if b != null:
		if b.owner == 0:
			b.health = most
		b.owner = peer
		b.tag = tag
		b.saddle = saddle
		b.max_health = most
		owned.emit(id)
