class_name Builder
extends Node3D
## Building with the building plan in hand. Left click builds, right click picks the next part,
## Q picks the next snap place (or turns a first floor). There are no other keys for building.
## The last choice, "Take down", removes the part under the crosshair and gives back what it cost.

const TAKE_DOWN: String = "take_down"

var session: Session
var player: Player
var choice: int = 0                # which part, in the order of data/parts.json, then TAKE_DOWN
var snap: int = 0                  # which of the offered places; for a first floor, which way it faces
var target: Dictionary = {}        # what a left click would do now
var text: String = ""              # shown under the crosshair
var built: int = 0                 # for automatic tests
var _left_was: bool = false
var _right_was: bool = false
var _ghost: MeshInstance3D
var _ghost_key: String = ""
var _good: StandardMaterial3D
var _bad: StandardMaterial3D


func _ready() -> void:
	top_level = true
	_good = _see_through(Color(0.3, 1.0, 0.45, 0.42))
	_bad = _see_through(Color(1.0, 0.25, 0.2, 0.42))
	_ghost = MeshInstance3D.new()
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	_ghost.visible = false


func _see_through(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m


func choices() -> Array:
	return session.building.parts.keys() + [TAKE_DOWN]


func kind() -> String:
	var all: Array = choices()
	return str(all[posmod(choice, all.size())])


func next_part() -> void:
	choice = posmod(choice + 1, choices().size())
	snap = 0


func next_snap() -> void:
	snap += 1


func hide_all() -> void:
	_ghost.visible = false
	target = {}
	_left_was = true   # a click that was already held when the plan came out does not build


## Call every frame while the plan is held. left and right are the mouse buttons.
func use(left: bool, right: bool) -> void:
	if right and not _right_was:
		next_part()
	_right_was = right
	var from: Vector3 = player.camera.global_position
	var ahead: Vector3 = -player.camera.global_basis.z
	# In third person the camera is behind the head, so reach is measured from the head.
	from += ahead * maxf(0.0, (player.head() - from).dot(ahead))
	target = find(from, ahead)
	_show(target)
	if left and not _left_was:
		act()
	_left_was = left


## Builds or takes down whatever target shows now.
func act() -> void:
	if target.is_empty() or str(target.get("said", "")) != "ok":
		return
	if target.has("piece"):
		session.building.ask_remove(int(target.base), int(target.piece))
	else:
		session.building.ask_place(int(target.base), target.at, target.p)
	built += 1


## What a click would do when looking from a point in a direction. Also used by automatic tests.
func find(from: Vector3, ahead: Vector3) -> Dictionary:
	var b: Building = session.building
	var hit: Dictionary = _ray(from, from + ahead * Building.REACH)
	var k: String = kind()
	if k == TAKE_DOWN:
		if hit.is_empty() or not (hit.collider as Object).has_meta("piece"):
			return {"text": "Take down: aim at a part"}
		var which: Array = hit.collider.get_meta("piece")
		if not b.bases.has(which[0]) or not b.bases[which[0]].pieces.has(which[1]):
			return {}
		var pieces: Dictionary = b.bases[which[0]].pieces
		var said: String = BuildRules.check_remove(pieces, b.parts, which[1])
		var p: Dictionary = pieces[which[1]]
		return {"base": which[0], "piece": which[1], "p": p, "at": b.bases[which[0]].at, "said": said,
			"text": "Take down %s   %s" % [str(b.parts[p.kind].name).to_lower(), "Left click" if said == "ok" else Session.REFUSALS[said]]}
	var part: Dictionary = b.parts[k]
	var point: Vector3 = from + ahead * Building.REACH if hit.is_empty() else hit.position
	var base: int = 0
	var offers: Array[Dictionary] = []
	# The player may aim at empty air where a wall should go. Look along the whole line of sight
	# for the place that fits best, not only where the line ends.
	var nearby: Array = b.bases.keys().filter(func(n: int) -> bool:
		return b.bases[n].at.origin.distance_to(from) < BuildRules.CELL * BuildRules.CELLS * 1.5 + Building.REACH)
	if not nearby.is_empty():
		var best: float = 2.5
		var length: float = from.distance_to(point)
		var steps: int = ceili(length / 0.5)
		for i: int in range(2, steps + 1):
			var spot: Vector3 = from + ahead * minf(i * 0.5, length)
			for n: int in nearby:
				var at: Transform3D = b.bases[n].at
				var local: Vector3 = at.affine_inverse() * spot
				if local.length() > BuildRules.CELL * (BuildRules.CELLS + 2):
					continue
				var here: Array[Dictionary] = BuildRules.snaps(b.bases[n].pieces, b.parts, k, local)
				if here.is_empty():
					continue
				var d: float = BuildRules.middle(here[0]).distance_to(local)
				if d < best:
					best = d
					base = n
					offers = here
	var out: Dictionary = {"base": base}
	var me: Vector3 = player.global_position
	var others: Array = session.poses.values().map(func(t: Transform3D) -> Vector3: return t.origin)
	if not others.any(func(o: Vector3) -> bool: return o.distance_to(me) < 0.5):
		others.append(me)
	if base != 0:
		var at: Transform3D = b.bases[base].at
		out.p = offers[posmod(snap, offers.size())]
		out.at = at
		out.said = b.check(base, at, out.p, session.life.inventory, others)
		out.offers = offers.size()
	elif hit.is_empty():
		return {"text": "%s   Aim at the ground" % part.name}
	elif part.slot != "floor":
		out.said = "first_floor"
		out.at = Transform3D(Basis.IDENTITY, point)
	else:
		out.p = {"kind": k, "x": 0, "y": 0, "z": 0, "side": -1}
		out.at = first_floor(point, ahead)
		out.said = b.check(0, out.at, out.p, session.life.inventory, others)
		out.offers = 8
	var cost: PackedStringArray = PackedStringArray()
	for item: String in part.needs:
		cost.append("%d %s" % [int(part.needs[item]), str(session.life.items[item].name).to_lower()])
	var how: String = "Left click to build" if out.said == "ok" else Session.REFUSALS.get(out.said, BuildRules.REFUSALS.get(out.said, out.said))
	var more: String = "   Q: %s" % ("turn" if base == 0 else "next place") if int(out.get("offers", 0)) > 1 else ""
	out.text = "%s (%s)   %s%s   Right click: next part" % [part.name, ", ".join(cost), how, more]
	return out


## Where a first floor goes: flat on the planet at the point aimed at, facing the way the player looks,
## turned 45 degrees more for every press of Q, and lifted so that no corner is buried.
func first_floor(point: Vector3, ahead: Vector3) -> Transform3D:
	var world: PlanetWorld = session.world
	var up: Vector3 = world.up_at(point)
	var forward: Vector3 = (ahead - up * ahead.dot(up))
	if forward.length() < 0.01:
		forward = up.cross(Vector3.RIGHT)
	forward = forward.normalized().rotated(up, snap * PI * 0.25)
	var back: Vector3 = -forward
	var basis: Basis = Basis(up.cross(back).normalized(), up, back)
	var lift: float = 0.0
	var half: float = BuildRules.CELL * 0.45
	for c: Vector3 in [Vector3(half, 0, half), Vector3(-half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]:
		var spot: Vector3 = point + basis * c
		var ground: Vector3 = world.ground_under(spot, 1.5, 1.5)
		if ground != Vector3.INF:
			lift = maxf(lift, (ground - point).dot(up))
	return Transform3D(basis, point + up * (minf(lift, 1.2) + 0.15))


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	q.collision_mask = 1 | BuildingViews.LAYER
	return player.get_world_3d().direct_space_state.intersect_ray(q)


func _show(t: Dictionary) -> void:
	text = str(t.get("text", ""))
	if not t.has("p") or not t.has("at"):
		_ghost.visible = false
		return
	var p: Dictionary = t.p
	var part: Dictionary = session.building.parts.get(p.kind, {})
	if part.is_empty():
		_ghost.visible = false
		return
	var key: String = str(part.shape)
	if key != _ghost_key:
		_ghost_key = key
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for box: Array in BuildRules.boxes(part.shape):
			# A little bigger than the part itself, so that a part being taken down shows its red outline.
			BuildingViews.add_box(st, Transform3D.IDENTITY, box[0], box[1] + Vector3.ONE * 0.04)
		_ghost.mesh = st.commit()
	_ghost.material_override = _good if str(t.get("said", "")) == "ok" and not t.has("piece") else _bad
	_ghost.global_transform = (t.at as Transform3D) * BuildRules.place_of(p)
	_ghost.visible = true
