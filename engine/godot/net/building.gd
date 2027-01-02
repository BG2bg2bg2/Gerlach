class_name Building
extends Node
## Everything players have built. The server checks each part and tells everyone. See spec/building.md.
## A base: {at: Transform3D (where its first floor lies, up is away from the planet), pieces: {id: piece}}
## A piece: {kind, x, y, z, side, g}, as in BuildRules.

signal changed(base: int)

const REACH: float = 9.0           # from the player's middle to the middle of the part
const NEAR_BASE: float = 7.0       # a new base must keep this far from the parts of another one
const MOST_BASES: int = 200
const MOST_PIECES: int = 5000      # in one world, to protect slower computers

var session: Session
var parts: Dictionary = {}
var bases: Dictionary = {}         # base number -> {at, pieces}
var _next_base: int = 1
var _next_piece: int = 1


func setup() -> void:
	parts = WorldPack.read("parts")


## Is this point on the ground under a floor of the lowest level? Grass does not grow there.
func covers(pos: Vector3) -> bool:
	for b: Dictionary in bases.values():
		var local: Vector3 = b.at.affine_inverse() * pos
		if local.y < -BuildRules.SKIRT - 0.5 or local.y > 0.6 or local.length() > BuildRules.CELL * (BuildRules.CELLS + 1):
			continue
		if b.get("floors", {}).has(Vector2i(roundi(local.x / BuildRules.CELL), roundi(local.z / BuildRules.CELL))):
			return true
	return false


func _note_floors(base: int) -> void:
	var floors: Dictionary = {}
	for p: Dictionary in bases[base].pieces.values():
		if int(p.y) == 0 and int(p.side) < 0:
			floors[Vector2i(int(p.x), int(p.z))] = true
	bases[base]["floors"] = floors


func piece_count() -> int:
	var n: int = 0
	for b: Dictionary in bases.values():
		n += b.pieces.size()
	return n


## The transform of a part in the world.
func world_place(at: Transform3D, p: Dictionary) -> Transform3D:
	return at * BuildRules.place_of(p)


## The base whose parts are closest to this point, within a distance. 0 if none.
func base_near(pos: Vector3, within: float) -> int:
	var best: int = 0
	var best_d: float = within
	for b: int in bases:
		var at: Transform3D = bases[b].at
		for p: Dictionary in bases[b].pieces.values():
			var d: float = (at * BuildRules.middle(p)).distance_to(pos)
			if d < best_d:
				best_d = d
				best = b
	return best


## Would this part fit here? The same check runs on the player's computer for the preview and on the server.
## base 0 with at starts a new base. own: the builder's items. bodies: where players stand.
func check(base: int, at: Transform3D, p: Dictionary, own: Dictionary, bodies: Array) -> String:
	if not parts.has(str(p.get("kind", ""))):
		return "unknown"
	var part: Dictionary = parts[p.kind]
	var pieces: Dictionary = {}
	if base != 0:
		if not bases.has(base):
			return "unknown"
		at = bases[base].at
		pieces = bases[base].pieces
	else:
		if part.slot != "floor" or int(p.x) != 0 or int(p.y) != 0 or int(p.z) != 0:
			return "first_floor"
		if bases.size() >= MOST_BASES:
			return "too_many"
		if not at.is_finite() or at.basis.y.dot(session.world.up_at(at.origin)) < 0.99 or not at.basis.is_conformal():
			return "unknown"
		for b: int in bases:
			for q: Dictionary in bases[b].pieces.values():
				if (bases[b].at * BuildRules.middle(q)).distance_to(at.origin) < NEAR_BASE:
					return "near_base"
	if piece_count() >= MOST_PIECES:
		return "too_many"
	var place: Transform3D = world_place(at, p)
	for body: Vector3 in bodies:
		if _inside(place, part.shape, body, at.basis.y):
			return "blocked"
	var problem: String = _ground_problem(at, p, part)
	if problem != "":
		return problem
	var said: String = BuildRules.check_place(pieces, parts, p, grounded(at, p))
	if said != "ok":
		return said
	if not BuildRules.can_pay(own, part):
		return "missing"
	return "ok"


## A floor on the lowest level touches the ground if solid ground is close under any corner or its middle.
func grounded(at: Transform3D, p: Dictionary) -> bool:
	if int(p.y) != 0 or BuildRules._slot(p) != "floor":
		return false
	var world: PlanetWorld = session.world
	var half: float = BuildRules.CELL * 0.45
	for c: Vector3 in [Vector3.ZERO, Vector3(half, 0, half), Vector3(-half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]:
		var spot: Vector3 = world_place(at, p) * (c + Vector3(0, -BuildRules.FLOOR_THICK, 0))
		if world.tool.get_voxel_f_interpolated(spot + at.basis.y * 0.3) < 0.0:
			return true
		if world.ground_under(spot, 0.3, BuildRules.SKIRT) != Vector3.INF:
			return true
	return false


func _ground_problem(at: Transform3D, p: Dictionary, part: Dictionary) -> String:
	var world: PlanetWorld = session.world
	var place: Transform3D = world_place(at, p)
	var tests: Array[Vector3] = []
	if part.slot == "wall":
		tests = [Vector3(0, BuildRules.HIGH * 0.85, 0)]   # a wall may stand partly in a slope, but not under it
	elif part.shape == "floor":
		# A floor may cut into a gentle slope, but not into a hill.
		tests = [Vector3(0, 0.6, 0)]
	else:
		tests = [Vector3(0, 0.6, 0)]
	for t: Vector3 in tests:
		var spot: Vector3 = place * t
		if world.tool.get_voxel_f_interpolated(spot) < 0.0:
			return "in_ground"
		if session.nature.blocked(spot, 0.6):
			return "tree"
	return ""


## Would a player standing at feet be inside this part?
func _inside(place: Transform3D, shape: String, feet: Vector3, up: Vector3) -> bool:
	var inv: Transform3D = place.affine_inverse()
	for h: float in [0.2, 0.9, 1.6]:
		var local: Vector3 = inv * (feet + up * h)
		for box: Array in BuildRules.boxes(shape):
			var d: Vector3 = (local - box[0]).abs() - box[1] * 0.5
			if d.x < 0.35 and d.y < 0.35 and d.z < 0.35:
				return true
	return false


## The server refuses digs that would cut into a building.
func touches_dig(center: Vector3, radius: float) -> bool:
	for b: Dictionary in bases.values():
		if b.at.origin.distance_to(center) > BuildRules.CELL * (BuildRules.CELLS + 2) + radius:
			continue
		for p: Dictionary in b.pieces.values():
			var local: Vector3 = world_place(b.at, p).affine_inverse() * center
			for box: Array in BuildRules.boxes(parts[p.kind].shape if parts.has(p.kind) else "", false):
				var d: Vector3 = ((local - box[0]).abs() - box[1] * 0.5).max(Vector3.ZERO)
				if d.length() < radius:
					return true
	return false


# --- Asking the server ---

func ask_place(base: int, at: Transform3D, p: Dictionary) -> void:
	if session.synced and session._online():
		_place.rpc_id(1, base, at, str(p.kind), int(p.x), int(p.y), int(p.z), int(p.side))


func ask_remove(base: int, piece: int) -> void:
	if session.synced and session._online():
		_remove.rpc_id(1, base, piece)


func _may_build(id: int) -> bool:
	var life: Life = session.life
	return life.is_alive(id) and session.poses.has(id) and life.items.get(life.held_by(id), {}).has("build")


func _bodies() -> Array:
	return session.poses.values().map(func(t: Transform3D) -> Vector3: return t.origin)


@rpc("any_peer", "call_local", "reliable")
func _place(base: int, at: Transform3D, kind: String, x: int, y: int, z: int, side: int) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not _may_build(id):
		return
	var p: Dictionary = {"kind": kind, "x": x, "y": y, "z": z, "side": side}
	var life: Life = session.life
	var real_at: Transform3D = bases[base].at if bases.has(base) else at
	if not real_at.is_finite() or (real_at * BuildRules.middle(p)).distance_to(session.poses[id].origin) > REACH + 1.0:
		session._tell_refused.rpc_id(id, "too_far")
		return
	var said: String = check(base, at, p, life.players[id].items, _bodies())
	if said != "ok":
		session._tell_refused.rpc_id(id, said)
		return
	if base == 0:
		base = _next_base
		_next_base += 1
	else:
		at = bases[base].at
	p["g"] = grounded(at, p)
	var mine: Dictionary = life.players[id].items
	var needs: Dictionary = parts[kind].needs
	for item: String in needs:
		mine[item] = int(mine[item]) - int(needs[item])
		if mine[item] <= 0:
			mine.erase(item)
	life._send_items(id)
	_placed.rpc(base, at, _next_piece, p)
	_next_piece += 1


@rpc("any_peer", "call_local", "reliable")
func _remove(base: int, piece: int) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not _may_build(id) or not bases.has(base) or not bases[base].pieces.has(piece):
		return
	var b: Dictionary = bases[base]
	var p: Dictionary = b.pieces[piece]
	if (b.at * BuildRules.middle(p)).distance_to(session.poses[id].origin) > REACH + 1.0:
		session._tell_refused.rpc_id(id, "too_far")
		return
	var said: String = BuildRules.check_remove(b.pieces, parts, piece)
	if said != "ok":
		session._tell_refused.rpc_id(id, said)
		return
	# Taking a part down gives back everything it cost, so nothing is lost by trying.
	var back: Dictionary = parts[p.kind].needs if parts.has(p.kind) else {}
	var mine: Dictionary = session.life.players[id].items
	for item: String in back:
		if int(mine.get(item, 0)) + int(back[item]) > int(session.life.items[item].stack):
			session._tell_refused.rpc_id(id, "full")
			return
	_gone.rpc(base, piece)
	session.life._give(id, back)


@rpc("authority", "call_local", "reliable")
func _placed(base: int, at: Transform3D, piece: int, p: Dictionary) -> void:
	if not bases.has(base):
		bases[base] = {"at": at, "pieces": {}}
	bases[base].pieces[piece] = p
	_note_floors(base)
	_next_piece = maxi(_next_piece, piece + 1)
	_next_base = maxi(_next_base, base + 1)
	changed.emit(base)


@rpc("authority", "call_local", "reliable")
func _gone(base: int, piece: int) -> void:
	if not bases.has(base):
		return
	bases[base].pieces.erase(piece)
	if bases[base].pieces.is_empty():
		bases.erase(base)
	else:
		_note_floors(base)
	changed.emit(base)


## Server: a player who joins gets every base.
func send_all_to(id: int) -> void:
	for b: int in bases:
		for n: int in bases[b].pieces:
			_placed.rpc_id(id, b, bases[b].at, n, bases[b].pieces[n])


# --- Saving, see spec/save.md ---

func to_save() -> Array:
	var out: Array = []
	for b: int in bases:
		var t: Transform3D = bases[b].at
		var list: Array = []
		for n: int in bases[b].pieces:
			var p: Dictionary = bases[b].pieces[n]
			list.append({"id": n, "kind": p.kind, "x": p.x, "y": p.y, "z": p.z, "side": p.side, "g": p.g})
		out.append({"id": b, "at": [t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z], "pieces": list})
	return out


func restore(saved: Array) -> void:
	for s: Dictionary in saved:
		var a: Array = s.get("at", [])
		if a.size() != 12:
			continue
		var at: Transform3D = Transform3D(Basis(Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]), Vector3(a[9], a[10], a[11])), Vector3(a[0], a[1], a[2]))
		var b: int = int(s.id)
		bases[b] = {"at": at, "pieces": {}}
		_next_base = maxi(_next_base, b + 1)
		for q: Dictionary in s.get("pieces", []):
			if not parts.has(str(q.kind)):
				continue  # a part this version does not know
			var n: int = int(q.id)
			bases[b].pieces[n] = {"kind": str(q.kind), "x": int(q.x), "y": int(q.y), "z": int(q.z), "side": int(q.side), "g": bool(q.g)}
			_next_piece = maxi(_next_piece, n + 1)
		if bases[b].pieces.is_empty():
			bases.erase(b)
		else:
			_note_floors(b)
			changed.emit(b)
