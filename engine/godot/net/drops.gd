class_name Drops
extends Node
## Things flying through the air or lying on the ground until someone picks them up. See spec/throwing.md.

signal changed

const SPEED: float = 30.0
const FALL: float = 9.8
const STEP: float = 1.0 / 60.0
const LONGEST: float = 10.0        # seconds in the air
const MOST: int = 300

var session: Session
var lying: Dictionary = {}         # number -> {item, pos, dir}
var flying: Dictionary = {}        # number -> {item, pos, vel, by, power, time}
var _next: int = 1
var _timer: float = 0.0


func ask_throw(from: Vector3, way: Vector3, power: float) -> void:
	if session.synced and session._online():
		_throw.rpc_id(1, from, way, power)


@rpc("any_peer", "call_local", "reliable")
func _throw(from: Vector3, way: Vector3, power: float) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	var life: Life = session.life
	if not multiplayer.is_server() or not life.is_alive(peer) or not session.poses.has(peer):
		return
	var item: String = life.held_by(peer)
	var weapon: Dictionary = session.creatures.weapons.get(item, {})
	if not weapon.has("throw") or not from.is_finite() or not way.is_finite() or not is_finite(power) or way.length() < 0.5:
		return
	if from.distance_to(session.poses[peer].origin) > 3.0 or not session.creatures.may_swing(peer, weapon):
		return
	var mine: Dictionary = life.players[peer].items
	mine[item] = int(mine[item]) - 1
	if mine[item] <= 0:
		mine.erase(item)
	life._send_items(peer)
	power = clampf(power, 0.4, 1.0)
	_launched.rpc(_next, item, from, way.normalized() * SPEED * power, peer, power)
	_next += 1


func _process(delta: float) -> void:
	if session == null or not session.synced or session.creatures.frozen:
		return
	_timer = minf(_timer + delta, 0.25)
	while _timer >= STEP:
		_timer -= STEP
		for n: int in flying.keys():
			_fly(n)


func _fly(n: int) -> void:
	var f: Dictionary = flying[n]
	var world: PlanetWorld = session.world
	var up: Vector3 = world.up_at(f.pos)
	f.time += STEP
	f.vel -= up * FALL * STEP
	var way: Vector3 = f.vel * STEP
	if not multiplayer.is_server():
		f.pos += way
		if f.time > LONGEST:
			flying.erase(n)
		return
	# Small steps, so that a fast spear cannot skip through anything.
	for i: int in 3:
		f.pos += way / 3.0
		var hit: Creatures.Beast = session.creatures.touching(f.pos)
		if hit != null:
			var damage: float = float(session.creatures.weapons[f.item]["throw"]) * float(f.power)
			var torpor: float = float(session.creatures.weapons[f.item].get("torpor", 0.0)) * float(f.power)
			session.creatures.hurt_beast(hit, damage, f.by if session.poses.has(f.by) else 0, Vector3.INF, torpor)
			if torpor > 0.0:
				_used_up.rpc(n)  # a dart stays in the animal
				return
			_come_down(n, world.resting_place(f.pos), f.vel - up * f.vel.dot(up))
			return
		if world.tool.get_voxel_f_interpolated(f.pos) < 0.0 or session.nature.blocked(f.pos, 0.02):
			_come_down(n, f.pos, f.vel)
			return
	if f.time > LONGEST or world.is_water(f.pos):
		_come_down(n, world.resting_place(f.pos), f.vel - up * f.vel.dot(up))


func _come_down(n: int, pos: Vector3, way: Vector3) -> void:
	_landed.rpc(n, flying[n].item, pos, way.normalized() if way.length() > 0.01 else Vector3.RIGHT)
	if lying.size() > MOST:
		_gone.rpc(lying.keys()[0])


## Server: gives a lying thing to a player, if they can carry it.
func pick_up(n: int, peer: int, from: Vector3) -> void:
	if not lying.has(n) or lying[n].pos.distance_to(from) > Life.REACH:
		return
	var item: String = lying[n].item
	if int(session.life.players[peer].items.get(item, 0)) >= int(session.life.items[item].stack):
		session._tell_refused.rpc_id(peer, "full")
		return
	_gone.rpc(n)
	session.life._give(peer, {item: 1})


## Server: when the ground under something is dug away, it falls to the new ground.
func on_dig(center: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	for n: int in lying.keys():
		var d: Dictionary = lying[n]
		if d.pos.distance_to(center) < radius + 1.0:
			var up: Vector3 = session.world.up_at(d.pos)
			_landed.rpc(n, d.item, session.world.resting_place(d.pos + up * 0.3), d.dir)


func send_all_to(id: int) -> void:
	for n: int in lying:
		_landed.rpc_id(id, n, lying[n].item, lying[n].pos, lying[n].dir)


func to_save() -> Array:
	var all: Array = lying.values().duplicate()
	for f: Dictionary in flying.values():
		all.append({"item": f.item, "pos": session.world.resting_place(f.pos), "dir": f.vel.normalized()})
	return all.map(func(d: Dictionary) -> Dictionary: return {"item": d.item, "pos": [d.pos.x, d.pos.y, d.pos.z], "dir": [d.dir.x, d.dir.y, d.dir.z]})


func restore(saved: Array) -> void:
	for d: Dictionary in saved:
		if session.life.items.has(d.item):
			lying[_next] = {"item": d.item, "pos": Vector3(d.pos[0], d.pos[1], d.pos[2]), "dir": Vector3(d.dir[0], d.dir[1], d.dir[2])}
			_next += 1


@rpc("authority", "call_local", "reliable")
func _launched(n: int, item: String, pos: Vector3, vel: Vector3, by: int, power: float) -> void:
	flying[n] = {"item": item, "pos": pos, "vel": vel, "by": by, "power": power, "time": 0.0}


@rpc("authority", "call_local", "reliable")
func _landed(n: int, item: String, pos: Vector3, way: Vector3) -> void:
	flying.erase(n)
	lying[n] = {"item": item, "pos": pos, "dir": way}
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _used_up(n: int) -> void:
	flying.erase(n)


@rpc("authority", "call_local", "reliable")
func _gone(n: int) -> void:
	lying.erase(n)
	changed.emit()
