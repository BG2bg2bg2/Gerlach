class_name NatureViews
extends Node3D
## Shows the trees and rocks around the player, a few new ones per frame, solid when close by.

const TRUNKS_WITHIN: float = 45.0
const NEW_PER_FRAME: int = 10

var nature: Nature
var player: Player
var distance: float = 160.0
var shown: Dictionary = {}         # tree id -> Node3D
var _solid: Dictionary = {}        # tree id -> StaticBody3D
var _queue: Array = []
var _timer: float = 0.0
var _falling: Array = []           # [node, axis, seconds]
var _crumbling: Array = []         # [node, seconds]
var _shaking: Dictionary = {}      # tree id -> seconds left
var _close: float = 50.0           # full models up to here, simple ones further away


func setup(p_nature: Nature, p_player: Player) -> void:
	nature = p_nature
	player = p_player
	nature.fell.connect(_on_fell)
	nature.grew.connect(func(id: int) -> void: _queue.append(id))
	nature.shaken.connect(func(id: int) -> void: _shaking[id] = 0.35)
	# Make every model now, not in the middle of play.
	for kind: String in nature.rules.kinds:
		for variant: int in NatureModels.VARIANTS:
			for near: bool in [true, false]:
				NatureModels.mesh(kind, variant, near)


func _exit_tree() -> void:
	NatureModels.clear()
	MeshMerge.clear()


func _process(delta: float) -> void:
	if nature == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		_look_around()
	for i: int in mini(NEW_PER_FRAME, _queue.size()):
		_show(_queue.pop_back())
	for i: int in range(_falling.size() - 1, -1, -1):
		var f: Array = _falling[i]
		f[2] += delta
		var t: float = f[2]
		if t > 2.6:
			f[0].queue_free()
			_falling.remove_at(i)
			continue
		f[0].global_basis = Basis(f[1], minf(t * t * 0.95, 1.5)) * f[3]
	for i: int in range(_crumbling.size() - 1, -1, -1):
		var c: Array = _crumbling[i]
		c[1] += delta
		c[0].scale = Vector3(1.0 + c[1], maxf(0.02, 1.0 - c[1] * 2.6), 1.0 + c[1])
		if c[1] > 0.38:
			c[0].queue_free()
			_crumbling.remove_at(i)
	for id: int in _shaking.keys():
		_shaking[id] -= delta
		if shown.has(id):
			var left: float = maxf(0.0, _shaking[id])
			shown[id].get_child(0).rotation.x = sin(left * 60.0) * left * 0.06
		if _shaking[id] <= 0.0:
			_shaking.erase(id)


func _look_around() -> void:
	var here: Vector3 = player.global_position
	var wanted: Array = nature.cells_near(here, distance)
	for id: int in shown.keys():
		var away: float = nature.thing(id).pos.distance_to(here)
		if away > distance + 25.0 or not nature.standing(id):
			_remove(id)
		elif away < TRUNKS_WITHIN and not _solid.has(id):
			_make_solid(id)
		elif away > TRUNKS_WITHIN + 10.0 and _solid.has(id):
			_solid[id].queue_free()
			_solid.erase(id)
	_queue = wanted.filter(func(id: int) -> bool: return not shown.has(id) and not nature.cut.has(id) and not nature.known_empty(id))
	# The closest come first; the end of the list is taken first.
	var away: Dictionary = {}
	for id: int in _queue:
		away[id] = nature.cell_middle(id).distance_squared_to(here)
	_queue.sort_custom(func(a: int, b: int) -> bool: return away[a] > away[b])


func _show(id: int) -> void:
	if shown.has(id) or not nature.standing(id):
		return
	var t: Dictionary = nature.thing(id)
	var holder: Node3D = Node3D.new()
	var model: Node3D = Node3D.new()
	model.scale = Vector3.ONE * float(t.size)
	holder.add_child(model)
	for near: bool in [true, false]:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = NatureModels.mesh(t.kind, posmod(hash(id), NatureModels.VARIANTS), near)
		m.material_override = NatureModels.material(t.kind)
		_set_range(m, near)
		model.add_child(m)
	add_child(holder)
	holder.global_transform = Transform3D(PlanetWorld.turn_to(Vector3.UP, t.up) * Basis(Vector3.UP, t.turn), t.pos)
	shown[id] = holder
	if t.pos.distance_to(player.global_position) < TRUNKS_WITHIN:
		_make_solid(id)


func _make_solid(id: int) -> void:
	var t: Dictionary = nature.thing(id)
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	if t.rock:
		var ball: SphereShape3D = SphereShape3D.new()
		ball.radius = float(t.wide) * 0.95
		shape.shape = ball
		shape.position.y = float(t.wide) * 0.4
		body.add_child(shape)
		shown[id].add_child(body)
		_solid[id] = body
		return
	var tube: CylinderShape3D = CylinderShape3D.new()
	tube.radius = t.wide
	tube.height = float(t.height) * 0.8 + 1.0
	shape.shape = tube
	shape.position.y = tube.height * 0.5 - 1.0
	body.add_child(shape)
	shown[id].add_child(body)
	_solid[id] = body


func _remove(id: int) -> void:
	shown[id].queue_free()
	shown.erase(id)
	_solid.erase(id)


func _on_fell(id: int, way: Vector3) -> void:
	if not shown.has(id):
		return
	var node: Node3D = shown[id]
	shown.erase(id)
	if _solid.has(id):
		node.remove_child(_solid[id])
		_solid[id].queue_free()
		_solid.erase(id)
	if nature.thing(id).rock and way.length() >= 0.5:
		_crumbling.append([node, 0.0])
		return
	if way.length() < 0.5:
		node.queue_free()
		return
	_falling.append([node, nature.thing(id).up.cross(way).normalized(), 0.0, node.global_basis])


func _set_range(m: MeshInstance3D, near: bool) -> void:
	m.visibility_range_begin = 0.0 if near else _close
	m.visibility_range_end = _close if near else 0.0


## How far trees and rocks are shown, and up to where they get their full model.
func use(p_distance: float, p_close: float) -> void:
	distance = p_distance
	_close = p_close
	for holder: Node3D in shown.values():
		var model: Node = holder.get_child(0)
		_set_range(model.get_child(0), true)
		_set_range(model.get_child(1), false)
