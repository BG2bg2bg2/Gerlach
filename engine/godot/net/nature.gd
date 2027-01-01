class_name Nature
extends Node
## Where trees and rocks are, and which have been chopped down or mined. See spec/nature.md.

signal shaken(id: int)
signal fell(id: int, way: Vector3)
signal grew(id: int)

const CUT_REACH: float = 1.5       # extra room the server allows for network delay

var session: Session
var rules: Dictionary
var cut: Dictionary = {}           # id -> true (server: when it was cut, in ms)
var _damage: Dictionary = {}       # id -> damage so far
var _known: Dictionary = {}        # id -> what thing() worked out
var _rooted: Dictionary = {}       # id -> is there still ground under it
var _grid: SphereGrid
var _forest: ZN_FastNoiseLite
var _start: Vector3
var _timer: float = 0.0


func setup() -> void:
	rules = WorldPack.read("nature")
	_grid = SphereGrid.new(PlanetWorld.ROUND_RADIUS, float(rules.cell))
	_forest = ZN_FastNoiseLite.new()
	_forest.seed = session.world.world_seed + 77
	_forest.period = 170.0
	_forest.fractal_octaves = 2
	_start = session.world.find_spawn()


# --- Cells ---

func cells_near(pos: Vector3, distance: float) -> Array:
	return _grid.near(pos, distance) if session.world.kind == "round" and not session.world.in_lair(pos) else []


## The middle of a cell at sea level. Much quicker than working out what stands there.
func cell_middle(id: int) -> Vector3:
	return _grid.inside(id, 0.5, 0.5) * PlanetWorld.ROUND_RADIUS


## True if we already worked out that this cell is empty.
func known_empty(id: int) -> bool:
	return _known.has(id) and _known[id].is_empty()


# --- What grows in a cell ---

## {} or {pos, up, kind, size, turn, wide, height, rock, depth}. The same on every computer.
func thing(id: int) -> Dictionary:
	if not _known.has(id):
		if _known.size() > 30000:
			_known.clear()
		_known[id] = _work_out(id)
	return _known[id]


func _work_out(id: int) -> Dictionary:
	var world: PlanetWorld = session.world
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world.world_seed, id])
	# Keep clear of the cell's edges, so that a trunk is never in two cells.
	var up: Vector3 = _grid.inside(id, rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8))
	var forest: float = _forest.get_noise_3dv(up * PlanetWorld.ROUND_RADIUS)
	var is_tree: bool = rng.randf() < 0.34 + forest * 0.9
	var luck: float = rng.randf()
	var high: float = world.natural_height(up)
	if high < float(rules.lowest):
		return {}
	var pos: Vector3 = up * (PlanetWorld.ROUND_RADIUS + high)
	if pos.distance_to(_start) < float(rules.clear_start):
		return {}
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	for way: Vector3 in [side, up.cross(side)]:
		if absf(world.natural_height(pos + way * 2.0) - high) > 1.7:
			return {}
	if not is_tree:
		return _rock_or_nothing(pos, up, high, luck, rng)
	var warm: float = world.temperature(pos + up)
	if warm < -14.0:
		return {}
	var kind: String = "fern" if warm + rng.randf_range(-3.0, 3.0) - high * 0.25 > 20.0 else "conifer"
	var plan: Dictionary = rules.kinds[kind]
	var size: float = rng.randf_range(0.75, 1.3)
	return {"pos": pos, "up": up, "kind": kind, "size": size, "turn": rng.randf() * TAU,
		"wide": float(plan.trunk) * size, "height": float(plan.height) * size, "rock": false, "depth": 0}


func _rock_or_nothing(pos: Vector3, up: Vector3, high: float, luck: float, rng: RandomNumberGenerator) -> Dictionary:
	var more: float = 2.0 if high > 14.0 else 1.0
	var metal: float = float(rules.metal_rocks) * more
	var kind: String = "metal_rock" if luck < metal else ("boulder" if luck < metal + float(rules.boulders) * more else "")
	var depth: int = 0
	var size: float = rng.randf_range(0.75, 1.4)
	if kind == "":
		if rng.randf() > float(rules.markers):
			return {}
		# The shallowest deposit straight below.
		for d: int in range(6, 72, 3):
			var ore: String = session.world.ore_at(pos - up * d, d)
			if ore != "" and session.world.ore_at(pos - up * (d + 3), d + 3) == ore:
				kind = ore + "_marker"
				depth = d
				break
		if kind == "":
			return {}
		size = rng.randf_range(0.8, 1.2)
	var wide: float = float(rules.kinds[kind].radius) * size
	return {"pos": pos, "up": up, "kind": kind, "size": size, "turn": rng.randf() * TAU, "wide": wide, "height": wide * 1.5, "rock": true, "depth": depth}


## What it gives in total.
func gives(t: Dictionary) -> Dictionary:
	var all: Dictionary = {}
	var plan: Dictionary = rules.kinds[t.kind].gives
	for item: String in plan:
		all[item] = roundi(float(plan[item]) * float(t.size))
	return all


## Name and advice for the player, for example "Boulder   You need a pick or a hatchet".
func describe(id: int, weapon: Dictionary) -> String:
	var t: Dictionary = thing(id)
	var plan: Dictionary = rules.kinds[t.kind]
	if not weapon.has(plan.by):
		return "%s   You need a %s" % [plan.name, "hatchet to chop it" if plan.by == "chop" else "pick or a hatchet to mine it"]
	if int(t.depth) > 0:
		return "%s   There is more about %d m below" % [plan.name, int(t.depth)]
	return "%s   %d%% left" % [plan.name, ceili(health_left(id) * 100.0)]


## Is something standing in this cell right now?
func standing(id: int) -> bool:
	if cut.has(id) or thing(id).is_empty():
		return false
	if not _rooted.has(id):
		_rooted[id] = _has_ground(id)
	return _rooted[id]


func _has_ground(id: int) -> bool:
	var t: Dictionary = thing(id)
	var tool: VoxelTool = session.world.tool
	return tool.get_voxel_f_interpolated(t.pos - t.up * 0.9) < 0.0 and tool.get_voxel_f_interpolated(t.pos + t.up * 1.3) > 0.0


func forget_ground() -> void:
	_rooted.clear()


## 1 for untouched, 0 for about to fall.
func health_left(id: int) -> float:
	return 1.0 - float(_damage.get(id, 0.0)) / float(rules.kinds[thing(id).kind].health)


## Would something this wide touch a trunk or rock here?
func blocked(pos: Vector3, radius: float) -> bool:
	if session.world.kind != "round":
		return false
	var id: int = _grid.cell_of(pos)
	if not standing(id):
		return false
	var t: Dictionary = thing(id)
	var to: Vector3 = pos - t.pos
	var high: float = to.dot(t.up)
	if t.rock:
		return (to - t.up * float(t.wide) * 0.4).length() < float(t.wide) + radius
	return high > -1.0 and high < float(t.height) * 0.8 and (to - t.up * high).length() < float(t.wide) + radius


## The tree or rock a player would hit when looking along this line, or -1.
func aimed_at(from: Vector3, ahead: Vector3, reach: float) -> int:
	if session.world.kind != "round":
		return -1
	for i: int in ceili(reach / 0.15):
		var at: Vector3 = from + ahead * i * 0.15
		if blocked(at, 0.08):
			return _grid.cell_of(at)
	return -1


## Everyone: the ground changed here, so things may have lost their footing.
func on_dig(center: Vector3, radius: float) -> void:
	if session.world.kind != "round":
		return
	var near: Dictionary = {}
	for way: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		near[_grid.cell_of(center + way * (radius + 1.5))] = true
	for id: int in near:
		var stood: bool = bool(_rooted.get(id, false)) and not cut.has(id)
		_rooted.erase(id)
		if stood and not standing(id) and multiplayer.is_server():
			_felled.rpc(id, session.world.up_at(center).cross(Vector3.RIGHT).normalized())


# --- Chopping and mining ---

func ask_work(id: int) -> void:
	if session.synced and session._online():
		_work.rpc_id(1, id)


@rpc("any_peer", "call_local", "reliable")
func _work(id: int) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not session.life.is_alive(peer) or not session.poses.has(peer):
		return
	if id < 0 or id >= 6 * _grid.cells * _grid.cells or not standing(id):
		return
	var weapon: Dictionary = session.creatures.weapons.get(session.life.held_by(peer), {})
	var t: Dictionary = thing(id)
	var to: Vector3 = session.poses[peer].origin - t.pos
	var high: float = to.dot(t.up)
	var plan: Dictionary = rules.kinds[t.kind]
	if not weapon.has(plan.by) or (to - t.up * high).length() > float(weapon.range) + float(t.wide) + CUT_REACH or high < -4.0 or high > float(t.height) + 2.0:
		return
	if not session.creatures.may_swing(peer, weapon):
		return
	var before: float = float(_damage.get(id, 0.0))
	var after: float = minf(before + float(weapon[plan.by]), float(plan.health))
	_damage[id] = after
	if t.rock:
		# A share for every hit, adding up to exactly the total.
		var share: Dictionary = {}
		var all: Dictionary = gives(t)
		for item: String in all:
			var now: int = floori(int(all[item]) * after / float(plan.health)) - floori(int(all[item]) * before / float(plan.health))
			if now > 0:
				share[item] = now
		if not share.is_empty():
			session.life._give(peer, share)
	if after < float(plan.health):
		_shook.rpc(id, _damage[id])
		return
	_damage.erase(id)
	_felled.rpc(id, -(to - t.up * high).normalized())
	if not t.rock:
		session.life._give(peer, gives(t))


func _process(delta: float) -> void:
	if session == null or not session.synced or not session._online() or not multiplayer.is_server():
		return
	_timer += delta
	if _timer < 5.0:
		return
	_timer = 0.0
	var now: int = Time.get_ticks_msec()
	for id: int in cut.keys():
		if now - int(cut[id]) < float(rules.regrow_s) * 1000.0:
			continue
		var at: Vector3 = thing(id).pos
		if not session.poses.values().any(func(p: Transform3D) -> bool: return p.origin.distance_to(at) < 15.0):
			_regrown.rpc(id)


func to_save() -> Array:
	var now: int = Time.get_ticks_msec()
	return cut.keys().map(func(id: int) -> Dictionary: return {"id": id, "back_in_s": maxf(0.0, float(rules.regrow_s) - (now - int(cut[id])) / 1000.0)})


func restore(saved: Array) -> void:
	var now: int = Time.get_ticks_msec()
	for t: Dictionary in saved:
		if not thing(int(t.id)).is_empty():
			cut[int(t.id)] = now - int((float(rules.regrow_s) - float(t.back_in_s)) * 1000.0)


func send_all_to(id: int) -> void:
	_all_cut.rpc_id(id, PackedInt32Array(cut.keys()))


@rpc("authority", "call_remote", "reliable")
func _all_cut(ids: PackedInt32Array) -> void:
	for id: int in ids:
		if not cut.has(id):
			cut[id] = 0
			fell.emit(id, Vector3.ZERO)


@rpc("authority", "call_local", "reliable")
func _shook(id: int, damage: float) -> void:
	_damage[id] = damage
	shaken.emit(id)


@rpc("authority", "call_local", "reliable")
func _felled(id: int, way: Vector3) -> void:
	_damage.erase(id)
	cut[id] = Time.get_ticks_msec()
	fell.emit(id, way)


@rpc("authority", "call_local", "reliable")
func _regrown(id: int) -> void:
	cut.erase(id)
	grew.emit(id)
