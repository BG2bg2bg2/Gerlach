class_name PlanetWorld
extends Node3D
## A diggable world made from a seed, either flat (an island) or round.

signal dug(center: Vector3, radius: float)

const ROUND_RADIUS: float = 5000.0
const TERRAIN_VERSION: int = 2   # raise when the planet recipe changes, because old digs would no longer fit
const FILLABLE: Array[int] = [1, 2, 3]

var kind: String = "flat"
var world_seed: int = 1
var terrain: VoxelLodTerrain
var tool: VoxelTool
var applied: int = 0
var _fresh: Array = []               # [time in ms, center, radius] of the latest digs
var climate: Dictionary = {}
var grounds: Dictionary = {}         # name -> rules, from data/ground.json
var ground_names: Array[String] = []  # by index
var material: ShaderMaterial
var ores: Dictionary = {}            # name -> where its deposits are, from data/ores.json
var _ore_noise: Dictionary = {}
var water_mesh: MeshInstance3D
var lair: Lair                       # the hollow center, or null in a time period without a boss
var lair_water: MeshInstance3D
var _hills: ZN_FastNoiseLite
var _lands: ZN_FastNoiseLite


func setup(p_kind: String, p_seed: int) -> void:
	kind = p_kind
	world_seed = p_seed
	_hills = _noise(1, 260.0 if kind == "round" else 340.0, 4)
	_lands = _noise(2, 2400.0, 3)
	climate = WorldPack.read("climate")
	grounds = WorldPack.read("ground")
	ores = WorldPack.read("ores")
	for ore: String in ores:
		_ore_noise[ore] = _noise(int(ores[ore].noise), float(ores[ore].size), 2)
	ground_names.resize(grounds.size())
	for ground: String in grounds:
		ground_names[int(grounds[ground].index)] = ground
	if kind == "round" and WorldPack.boss() != "":
		lair = Lair.new()
		lair.setup(self)
	terrain = VoxelLodTerrain.new()
	var format: VoxelFormat = VoxelFormat.new()
	format.indices_depth = VoxelBuffer.DEPTH_8_BIT
	terrain.format = format
	terrain.name = "Terrain"
	terrain.streaming_system = VoxelLodTerrain.STREAMING_SYSTEM_CLIPBOX
	terrain.full_load_mode_enabled = true
	terrain.threaded_update_enabled = true
	terrain.mesh_block_size = 32
	terrain.lod_count = 6
	terrain.collision_lod_count = 2
	terrain.view_distance = 768
	var mesher: VoxelMesherTransvoxel = VoxelMesherTransvoxel.new()
	mesher.texturing_mode = VoxelMesherTransvoxel.TEXTURES_SINGLE_S4
	mesher.textures_ignore_air_voxels = true
	terrain.mesher = mesher
	terrain.generator = _make_generator()
	if kind == "round":
		terrain.lod_count = 8
		terrain.voxel_bounds = AABB(Vector3.ONE * -8192.0, Vector3.ONE * 16384.0)
	else:
		terrain.voxel_bounds = AABB(Vector3(-2048, -256, -2048), Vector3(4096, 512, 4096))
	material = Looks.ground(ROUND_RADIUS if kind == "round" else 0.0)
	terrain.material = material
	add_child(terrain)
	tool = terrain.get_voxel_tool()
	tool.channel = VoxelBuffer.CHANNEL_SDF
	_add_water()


func up_at(pos: Vector3) -> Vector3:
	if kind == "round" and pos.length_squared() > 1.0:
		return pos.normalized()
	return Vector3.UP


## Finds the surface by walking down through the terrain values.
func surface_near(pos: Vector3) -> Vector3:
	var up: Vector3 = up_at(pos)
	if in_lair(pos):
		return lair.on_land(up)
	var top: Vector3 = up * (ROUND_RADIUS + 140.0) if kind == "round" else Vector3(pos.x, 150.0, pos.z)
	for i: int in 300:
		var p: Vector3 = top - up * float(i)
		if tool.get_voxel_f(Vector3i(p.round())) < 0.0:
			return p + up
	return top


## A dry beach to start on, the same one for everyone with this seed.
func find_spawn(near: Vector3 = Vector3(0, 1, 0.1)) -> Vector3:
	if kind != "round":
		return surface_near(Vector3(0, 0, 30))
	var up: Vector3 = near.normalized()
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var ahead: Vector3 = up.cross(side)
	for i: int in 900:
		var reach: float = 45.0 * sqrt(float(i))
		var at: Vector3 = surface_near(up * ROUND_RADIUS + (side * cos(i * 2.4) + ahead * sin(i * 2.4)) * reach)
		var height: float = at.length() - ROUND_RADIUS
		if height > 2.5 and height < 7.0 and tool.get_voxel_f(Vector3i((at - at.normalized() * 6.0).round())) < 0.0:
			return at
	return surface_near(near)


## A place in deep water, used by tests.
func find_sea(near: Vector3 = Vector3(0, 1, 0.1)) -> Vector3:
	var up: Vector3 = near.normalized()
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var ahead: Vector3 = up.cross(side)
	for i: int in 4000:
		var at: Vector3 = (up * ROUND_RADIUS + (side * cos(i * 2.4) + ahead * sin(i * 2.4)) * 30.0 * sqrt(float(i))).normalized() * ROUND_RADIUS
		if natural_height(at) < -14.0:
			return at
	return Vector3.ZERO


## Height above the sea.
func altitude(pos: Vector3) -> float:
	return pos.length() - ROUND_RADIUS if kind == "round" else pos.y


func in_lair(pos: Vector3) -> bool:
	return lair != null and lair.inside(pos)


## Height above the closest sea: the one outside, or the one in the hollow center.
func sea_height(pos: Vector3) -> float:
	return pos.length() - Lair.SEA if in_lair(pos) else altitude(pos)


## Height of the ground here before anyone dug, ignoring caves.
func natural_height(pos: Vector3) -> float:
	if kind == "round":
		var p: Vector3 = pos.normalized() * ROUND_RADIUS
		return _hills.get_noise_3dv(p) * 34.0 + _lands.get_noise_3dv(p) * 48.0 + 6.0
	return _hills.get_noise_2d(pos.x, pos.z) * 42.0 + 14.0 - (pos.x * pos.x + pos.z * pos.z) * 0.00004


## The deposit at this depth below the natural surface, or "". Ignores caves and digging.
func ore_at(pos: Vector3, depth: float) -> String:
	var found: String = ""
	for ore: String in ores:
		if depth >= float(ores[ore].from) and _ore_noise[ore].get_noise_3dv(pos) > float(ores[ore].rarity):
			found = ore
	return found


func is_water(pos: Vector3) -> bool:
	if in_lair(pos):
		return pos.length() < Lair.SEA and pos.length() > Lair.SEA + lair.height(pos) - 6.0
	var high: float = altitude(pos)
	if high >= 0.0 or high < -200.0:
		return false
	var ground: float = natural_height(pos)
	return ground < 0.0 and high > ground - 6.0


## Where something dropped here would come to rest: on the ground, or floating on the sea.
func resting_place(pos: Vector3) -> Vector3:
	var up: Vector3 = up_at(pos)
	if is_water(pos):
		return pos - up * (sea_height(pos) + 0.2)
	for i: int in 2000:
		var p: Vector3 = pos - up * i * 0.1
		if is_water(p):
			return p
		if tool.get_voxel_f_interpolated(p) < 0.0:
			return p + up * 0.1
	return pos


## The first open-to-solid surface below pos + above, looking down to pos - below.
## Vector3.INF if it starts inside the ground or there is no ground in reach.
func ground_under(pos: Vector3, above: float, below: float) -> Vector3:
	var up: Vector3 = up_at(pos)
	var last: float = tool.get_voxel_f_interpolated(pos + up * above)
	if last <= 0.0:
		return Vector3.INF
	var high: float = above
	while high > -below:
		var next: float = maxf(high - 0.4, -below)
		var open: float = tool.get_voxel_f_interpolated(pos + up * next)
		if open <= 0.0:
			return pos + up * lerpf(high, next, last / (last - open))
		last = open
		high = next
	return Vector3.INF


## True if nothing solid is between two points.
func clear_line(from: Vector3, to: Vector3) -> bool:
	var steps: int = ceili(from.distance_to(to) / 0.7)
	for i: int in range(1, steps):
		if tool.get_voxel_f_interpolated(from.lerp(to, float(i) / steps)) < -0.05:
			return false
	return true


func near_water(pos: Vector3) -> bool:
	if sea_height(pos) > 2.2:
		return false
	var up: Vector3 = up_at(pos)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	for i: int in 8:
		var beside: Vector3 = pos + side.rotated(up, i * PI / 4.0) * 2.0
		if (lair.height(beside) if in_lair(pos) else natural_height(beside)) < 0.0:
			return true
	return is_water(pos)


func temperature(pos: Vector3) -> float:
	if in_lair(pos):
		return float(climate.lair)
	var high: float = altitude(pos)
	if high < natural_height(pos) - float(climate.underground_depth):
		return float(climate.underground) if not is_water(pos) else float(climate.equator) - float(climate.water_drop)
	var pole: float = absf(pos.normalized().x) if kind == "round" else 0.0
	var t: float = float(climate.equator) - float(climate.pole_drop) * pole * pole - float(climate.height_drop) * maxf(high, 0.0)
	return t - float(climate.water_drop) if is_water(pos) else t


## The shortest turn from one direction to another, safe even for exact opposites.
static func turn_to(from: Vector3, to: Vector3) -> Basis:
	if from.dot(to) < -0.9999:
		var axis: Vector3 = from.cross(Vector3.RIGHT if absf(from.x) < 0.9 else Vector3.BACK).normalized()
		return Basis(axis, PI)
	return Basis(Quaternion(from, to))


## Ground type index of one voxel.
func ground_at(cell: Vector3i) -> int:
	tool.channel = VoxelBuffer.CHANNEL_INDICES
	var index: int = tool.get_voxel(cell)
	tool.channel = VoxelBuffer.CHANNEL_SDF
	return clampi(index, 0, ground_names.size() - 1)


## Name of the ground a tool touches here, or "" for air.
func ground_near(pos: Vector3) -> String:
	var best: float = 1000.0
	var found: String = ""
	var base: Vector3i = Vector3i(pos.floor())
	for x: int in 2:
		for y: int in 2:
			for z: int in 2:
				var cell: Vector3i = base + Vector3i(x, y, z)
				var away: float = pos.distance_squared_to(Vector3(cell))
				if away < best and tool.get_voxel_f(cell) < 0.0:
					best = away
					found = ground_names[ground_at(cell)]
	return found


## What a dig would remove: {"counts": ground name -> points, "total": points checked}.
func count_ground(op: PackedInt32Array) -> Dictionary:
	var middle: Vector3 = DigRules.center(op)
	var r: float = DigRules.radius(op)
	var counts: Dictionary = {}
	var total: int = 0
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			for z: int in range(-2, 3):
				var away: Vector3 = Vector3(x, y, z) * 0.42
				if away.length() > 1.0:
					continue
				var cell: Vector3i = Vector3i((middle + away * r).round())
				if middle.distance_to(Vector3(cell)) > maxf(r - 0.25, 0.5):
					continue  # Only points that this dig really clears.
				total += 1
				if tool.get_voxel_f(cell) < 0.0:
					var ground: String = ground_names[ground_at(cell)]
					counts[ground] = int(counts.get(ground, 0)) + 1
	return {"counts": counts, "total": total}


## Gives the air inside a fill its new ground type, before the fill makes it solid.
func _paint_fill(op: PackedInt32Array) -> void:
	var middle: Vector3 = DigRules.center(op)
	var r: float = DigRules.radius(op) + 1.5
	var from: Vector3i = Vector3i((middle - Vector3.ONE * r).floor())
	var size: int = ceili(r * 2.0) + 2
	var cells: VoxelBuffer = VoxelBuffer.new()
	cells.create(size, size, size)
	cells.set_channel_depth(VoxelBuffer.CHANNEL_INDICES, VoxelBuffer.DEPTH_8_BIT)
	tool.copy(from, cells, VoxelBuffer.CHANNEL_SDF_BIT | VoxelBuffer.CHANNEL_INDICES_BIT, false)
	for x: int in size:
		for y: int in size:
			for z: int in size:
				if cells.get_voxel_f(x, y, z, VoxelBuffer.CHANNEL_SDF) >= 0.0 and middle.distance_to(Vector3(from + Vector3i(x, y, z))) <= r:
					cells.set_voxel(op[5], x, y, z, VoxelBuffer.CHANNEL_INDICES)
	tool.paste(from, cells, VoxelBuffer.CHANNEL_INDICES_BIT)


func apply_op(op: PackedInt32Array) -> void:
	if op[0] == DigRules.FILL:
		_paint_fill(op)
	tool.mode = VoxelTool.MODE_REMOVE if op[0] == DigRules.DIG else VoxelTool.MODE_ADD
	tool.do_sphere(DigRules.center(op), DigRules.radius(op))
	applied += 1
	_fresh.append([Time.get_ticks_msec(), DigRules.center(op), DigRules.radius(op)])
	if _fresh.size() > 16:
		_fresh.pop_front()
	dug.emit(DigRules.center(op), DigRules.radius(op))


## Raw terrain values around every dig, used to prove two computers match.
func sample(ops: Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for op: PackedInt32Array in ops:
		var c: Vector3i = Vector3i(DigRules.center(op).round())
		for x: int in range(-5, 6):
			for y: int in range(-5, 6):
				for z: int in range(-5, 6):
					out.append(tool.get_voxel(c + Vector3i(x, y, z)))
					out.append(ground_at(c + Vector3i(x, y, z)))
	return out


## True when the ground here is only being redrawn because someone just dug.
func just_dug(pos: Vector3) -> bool:
	var now: int = Time.get_ticks_msec()
	return _fresh.any(func(d: Array) -> bool: return now - int(d[0]) < 1500 and pos.distance_to(d[1]) < float(d[2]) + 8.0)


func ready_at(pos: Vector3) -> bool:
	return terrain.is_area_meshed(AABB(pos - Vector3.ONE * 3.0, Vector3.ONE * 6.0), 0)


func _noise(offset: int, period: float, octaves: int) -> ZN_FastNoiseLite:
	var n: ZN_FastNoiseLite = ZN_FastNoiseLite.new()
	n.seed = world_seed + offset
	n.period = period
	n.fractal_octaves = octaves
	return n


func _make_generator() -> VoxelGeneratorGraph:
	var gen: VoxelGeneratorGraph = VoxelGeneratorGraph.new()
	var f: VoxelGraphFunction = gen.get_main_function()
	var x: int = f.create_node(VoxelGraphFunction.NODE_INPUT_X, Vector2.ZERO)
	var y: int = f.create_node(VoxelGraphFunction.NODE_INPUT_Y, Vector2.ZERO)
	var z: int = f.create_node(VoxelGraphFunction.NODE_INPUT_Z, Vector2.ZERO)
	gen.texture_mode = VoxelGeneratorGraph.TEXTURE_MODE_SINGLE
	var cave_a: int = _noise3(f, _noise(11, 70.0, 2), [x, y, z])
	var cave_b: int = _noise3(f, _noise(12, 70.0, 2), [x, y, z])
	var halls: int = _noise3(f, _noise(13, 130.0, 2), [x, y, z])
	var n: int = -1  # the direction from the middle of the planet, and the distance to it
	var high: int  # natural height of the ground here
	var ground: int
	if kind == "round":
		n = f.create_node(VoxelGraphFunction.NODE_NORMALIZE_3D, Vector2.ZERO)
		for i: int in 3:
			f.add_connection([x, y, z][i], 0, n, i)
		var scaled: Array[int] = []
		for i: int in 3:
			scaled.append(_expr(f, "d * %.1f" % ROUND_RADIUS, {"d": [n, i]}))
		var hills: int = _noise3(f, _noise(1, 260.0, 4), scaled)
		var lands: int = _noise3(f, _noise(2, 2400.0, 3), scaled)
		high = _expr(f, "h * 34.0 + c * 48.0 + 6.0", {"h": [hills, 0], "c": [lands, 0]})
		ground = _expr(f, "len - %.1f - h" % ROUND_RADIUS, {"len": [n, 3], "h": [high, 0]})
	else:
		var hills2: int = f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_2D, Vector2.ZERO)
		f.set_node_param(hills2, 0, _noise(1, 340.0, 4))
		f.add_connection(x, 0, hills2, 0)
		f.add_connection(z, 0, hills2, 1)
		high = _expr(f, "h * 42.0 + 14.0 - (x * x + z * z) * 0.00004", {"x": [x, 0], "z": [z, 0], "h": [hills2, 0]})
		ground = _expr(f, "y - h", {"y": [y, 0], "h": [high, 0]})
	# Winding tunnels that fade out 200 m down, and bigger halls between 20 and 160 m down.
	# "seal" keeps caves from breaking through beaches and the sea floor.
	var tunnels: int = _expr(f, "5.0 - 60.0 * sqrt(a * a + b * b) - 40.0 * clamp((0.0 - g - 200.0) / 20.0, 0.0, 1.0)", {"a": [cave_a, 0], "b": [cave_b, 0], "g": [ground, 0]})
	var hall: int = _expr(f, "(n - 0.38) * 55.0 - 40.0 * clamp((22.0 + g) / 12.0, 0.0, 1.0) - 40.0 * clamp((0.0 - g - 160.0) / 20.0, 0.0, 1.0)", {"n": [halls, 0], "g": [ground, 0]})
	var seal: int = _expr(f, "40.0 * clamp((4.0 - h) / 3.0, 0.0, 1.0) * clamp((18.0 + g) / 6.0, 0.0, 1.0)", {"h": [high, 0], "g": [ground, 0]})
	var solid: int = _expr(f, "max(g, max(t, h) - s)", {"g": [ground, 0], "t": [tunnels, 0], "h": [hall, 0], "s": [seal, 0]})
	# Ground types, see spec/ground.md
	var deep: int = _expr(f, "0.0 - g", {"g": [ground, 0]})
	var dirt: int = _pick(f, 2.0, 3.0, [deep, 0], 5.0)
	var inland: int = _pick(f, 0.0, [dirt, 0], [deep, 0], 1.2)
	var beach: int = _pick(f, 1.0, 3.0, [deep, 0], 5.0)
	var plain: int = _pick(f, [beach, 0], [inland, 0], [high, 0], 3.5)
	for ore: String in ores:
		var spots: int = _noise3(f, _ore_noise[ore], [x, y, z])
		var here: int = _expr(f, "n - 5.0 * clamp(%.1f + g, 0.0, 1.0)" % float(ores[ore].from), {"n": [spots, 0], "g": [ground, 0]})
		plain = _pick(f, [plain, 0], float(grounds[ore].index), [here, 0], float(ores[ore].rarity))
	if lair != null:
		var added: Array[int] = lair.add_to(self, f, n, [x, y, z], solid, plain, ground)
		solid = added[0]
		plain = added[1]
	var out: int = f.create_node(VoxelGraphFunction.NODE_OUTPUT_SDF, Vector2.ZERO)
	f.add_connection(solid, 0, out, 0)
	var paint: int = f.create_node(VoxelGraphFunction.NODE_OUTPUT_SINGLE_TEXTURE, Vector2.ZERO)
	f.add_connection(plain, 0, paint, 0)
	var result: Dictionary = gen.compile()
	if not result.get("success", false):
		push_error("World generator failed: %s" % result)
	return gen


func _noise3(f: VoxelGraphFunction, noise: ZN_FastNoiseLite, inputs: Array) -> int:
	var id: int = f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_3D, Vector2.ZERO)
	f.set_node_param(id, 0, noise)
	for i: int in 3:
		f.add_connection(inputs[i], 0, id, i)
	return id


## below when t is under the limit, otherwise above. Each is a number or [node, output].
func _pick(f: VoxelGraphFunction, below: Variant, above: Variant, t: Array, limit: float) -> int:
	var id: int = f.create_node(VoxelGraphFunction.NODE_SELECT, Vector2.ZERO)
	var ends: Array = [below, above]
	for i: int in 2:
		if ends[i] is Array:
			f.add_connection(ends[i][0], ends[i][1], id, i)
		else:
			f.set_node_default_input(id, i, float(ends[i]))
	f.add_connection(t[0], t[1], id, 2)
	f.set_node_param(id, 0, limit)
	return id


func _expr(f: VoxelGraphFunction, text: String, inputs: Dictionary) -> int:
	var id: int = f.create_node(VoxelGraphFunction.NODE_EXPRESSION, Vector2.ZERO)
	f.set_node_param(id, 0, text)
	f.set_expression_node_inputs(id, PackedStringArray(inputs.keys()))
	var i: int = 0
	for key: String in inputs:
		f.add_connection(inputs[key][0], inputs[key][1], id, i)
		i += 1
	return id


func _add_water() -> void:
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = "Water"
	if kind == "round":
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = ROUND_RADIUS
		sphere.height = ROUND_RADIUS * 2.0
		sphere.radial_segments = 512
		sphere.rings = 256
		water.mesh = sphere
	else:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(6000, 6000)
		water.mesh = plane
	water.material_override = Looks.sea(ROUND_RADIUS if kind == "round" else 0.0)
	water_mesh = water
	if lair != null:
		lair_water = MeshInstance3D.new()
		var inner: SphereMesh = SphereMesh.new()
		inner.radius = Lair.SEA
		inner.height = Lair.SEA * 2.0
		inner.radial_segments = 256
		inner.rings = 128
		lair_water.mesh = inner
		lair_water.material_override = Looks.sea(Lair.SEA)
		lair_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lair_water.visible = false
		add_child(lair_water)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## Cheaper ground and sea for weak computers.
func use_detail(detail: int) -> void:
	material.shader = Looks.shader("res://world/terrain.gdshader", detail == 0)
	water_mesh.material_override.shader = Looks.shader("res://world/water.gdshader", detail == 0)
	if lair != null:
		lair_water.material_override.shader = water_mesh.material_override.shader
