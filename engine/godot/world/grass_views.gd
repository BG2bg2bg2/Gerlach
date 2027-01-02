class_name GrassViews
extends Node3D
## Real grass around the player. Only for looks: every computer grows its own, and digging removes it.

const CELL: float = 6.0
const STEPS: int = 3               # each cell is measured on a grid of this many squares
const BUDGET_US: int = 1500        # work per frame
const LOWEST: float = 3.3          # below this is beach
const PLANTS: Array[String] = ["small_fern", "broadleaf", "flower"]

var world: PlanetWorld
var player: Player
var building: Building             # no grass under floors
var distance: float = 30.0         # 0 turns grass off
var density: float = 1.5           # tufts per square metre
var shown: Dictionary = {}         # cell -> Node3D, or null if nothing grows there
var _grid: SphereGrid
var _queue: Array = []
var _timer: float = 0.0
var _tuft: ArrayMesh
var _material: ShaderMaterial


func setup(p_world: PlanetWorld, p_player: Player) -> void:
	world = p_world
	player = p_player
	_grid = SphereGrid.new(PlanetWorld.ROUND_RADIUS, CELL)
	_material = ShaderMaterial.new()
	_material.shader = load("res://world/grass.gdshader")
	_material.set_shader_parameter("noise_tex", Looks.texture("noise"))
	_tuft = _make_tuft()
	world.dug.connect(_on_dug)


## Grass grows again around a base after a floor is added or taken away.
func watch(p_building: Building) -> void:
	building = p_building
	building.changed.connect(func(base: int) -> void:
		if building.bases.has(base):
			var reach: float = 0.0
			for c: Vector2i in building.bases[base].get("floors", {}):
				reach = maxf(reach, Vector2(c).length() * BuildRules.CELL)
			_on_dug(building.bases[base].at.origin, reach + BuildRules.CELL)
		else:
			for id: int in shown.keys():
				_remove(id))


func use(p_distance: float, p_density: float) -> void:
	distance = p_distance
	density = p_density
	_material.set_shader_parameter("reach", distance)
	NatureModels.low_material(distance)
	for id: int in shown.keys():
		_remove(id)
	_timer = 0.0


func _process(delta: float) -> void:
	if world == null or world.kind != "round" or distance <= 0.0:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.3
		_look_around()
	var began: int = Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - began < BUDGET_US:
		_grow(_queue.pop_back())


func _look_around() -> void:
	var here: Vector3 = player.camera.global_position
	# None deep down or high up.
	var wanted: Array = []
	if absf(world.altitude(here) - world.natural_height(here)) < distance:
		wanted = _grid.near(here, distance + CELL)
	var keep: Dictionary = {}
	for id: int in wanted:
		keep[id] = true
	for id: int in shown.keys():
		if not keep.has(id):
			_remove(id)
	_queue = wanted.filter(func(id: int) -> bool: return not shown.has(id))
	var away: Dictionary = {}
	for id: int in _queue:
		away[id] = _grid.inside(id, 0.5, 0.5).distance_squared_to(here.normalized())
	_queue.sort_custom(func(a: int, b: int) -> bool: return away[a] > away[b])


func _remove(id: int) -> void:
	if shown[id] != null:
		shown[id].queue_free()
	shown.erase(id)


func _on_dug(center: Vector3, radius: float) -> void:
	for id: int in _grid.near(center, radius + CELL):
		if shown.has(id):
			_remove(id)
	_timer = minf(_timer, 0.05)


func _grow(id: int) -> void:
	if shown.has(id):
		return
	shown[id] = null
	if world.natural_height(_grid.inside(id, 0.5, 0.5)) < LOWEST - 1.5:
		return
	# Measure the real ground at the corners of a few squares, and place the tufts between them.
	var spots: Array = []
	for j: int in STEPS + 1:
		for i: int in STEPS + 1:
			var up: Vector3 = _grid.inside(id, float(i) / STEPS, float(j) / STEPS)
			spots.append(world.ground_under(up * (PlanetWorld.ROUND_RADIUS + world.natural_height(up)), 1.2, 1.2))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world.world_seed, id])
	var places: Array[Transform3D] = []
	var each: int = roundi(density * CELL * CELL / (STEPS * STEPS))
	for j: int in STEPS:
		for i: int in STEPS:
			var a: Vector3 = spots[j * (STEPS + 1) + i]
			var b: Vector3 = spots[j * (STEPS + 1) + i + 1]
			var c: Vector3 = spots[(j + 1) * (STEPS + 1) + i]
			var d: Vector3 = spots[(j + 1) * (STEPS + 1) + i + 1]
			if not (a.is_finite() and b.is_finite() and c.is_finite() and d.is_finite()):
				continue
			var up: Vector3 = a.normalized()
			var slope: Vector3 = (b - a).cross(c - a).normalized()
			if absf(slope.dot(up)) < 0.82 or world.ground_names[world.ground_at(Vector3i((a - up * 0.6).round()))] != "grass":
				continue
			for k: int in each:
				var u: float = rng.randf()
				var v: float = rng.randf()
				var at: Vector3 = a.lerp(b, u).lerp(c.lerp(d, u), v)
				if world.altitude(at) < LOWEST + rng.randf_range(-0.6, 0.8):
					continue
				# Nothing dug away here, and not under a rock or a fill.
				if world.tool.get_voxel_f_interpolated(at - up * 0.35) > 0.0 or world.tool.get_voxel_f_interpolated(at + up * 0.45) < 0.0:
					continue
				if building != null and building.covers(at):
					continue
				var size: float = rng.randf_range(0.7, 1.35)
				var turned: Basis = PlanetWorld.turn_to(Vector3.UP, up) * Basis(Vector3.UP, rng.randf() * TAU)
				places.append(Transform3D(turned.scaled_local(Vector3(size, size * rng.randf_range(0.8, 1.2), size)), at - up * 0.04))
	if places.is_empty():
		return
	var view: Node3D = Node3D.new()
	add_child(view)
	view.global_position = places[0].origin
	shown[id] = view
	_plant(view, _tuft, _material, places)
	# One kind of small plant in each patch, and none in some
	var plants: Array[Transform3D] = []
	for i: int in mini(places.size(), roundi(rng.randf_range(-1.5, 4.5) * minf(density / 2.0, 1.5))):
		plants.append(places[rng.randi() % places.size()])
	if not plants.is_empty():
		_plant(view, NatureModels.mesh(PLANTS[rng.randi() % PLANTS.size()], rng.randi() % NatureModels.VARIANTS, true), NatureModels.low_material(distance), plants)


func _plant(view: Node3D, mesh: Mesh, material: Material, places: Array[Transform3D]) -> void:
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i: int in places.size():
		many.set_instance_transform(i, Transform3D(places[i].basis, places[i].origin - view.global_position))
	var part: MultiMeshInstance3D = MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(part)


## Thirteen bent blades. Red holds how high up the blade a point is, green a random shade.
static func _make_tuft() -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 13:
		var turn: float = i * 2.4
		var out: Vector3 = Vector3(cos(turn), 0, sin(turn))
		var side: Vector3 = Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		var root: Vector3 = out * rng.randf_range(0.02, 0.30)
		var tall: float = rng.randf_range(0.24, 0.62)
		var bend: float = rng.randf_range(0.08, 0.30)
		var wide: float = rng.randf_range(0.013, 0.024)
		var shade: float = rng.randf()
		var middle: Vector3 = root + Vector3.UP * tall * 0.55 + out * bend * 0.3
		var tip: Vector3 = root + Vector3.UP * tall + out * bend
		for p: Array in [[root - side * wide, 0.0], [middle - side * wide * 0.8, 0.55], [root + side * wide, 0.0],
				[root + side * wide, 0.0], [middle - side * wide * 0.8, 0.55], [middle + side * wide * 0.8, 0.55],
				[middle - side * wide * 0.8, 0.55], [tip, 1.0], [middle + side * wide * 0.8, 0.55]]:
			st.set_color(Color(p[1], shade, 0.0))
			st.set_normal(out)
			st.add_vertex(p[0])
	return st.commit()
