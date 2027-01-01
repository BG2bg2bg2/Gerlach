class_name NatureModels
extends RefCounted
## Trees, rocks and plants, all made in code. Each kind has a few variants, and a simple version for far away.
## In plant colors, alpha is how much a point sways in the wind.
## Rocks keep the stone in the color, the metal color in UV.x, UV.y and UV2.x, and how much metal in UV2.y.

const VARIANTS: int = 3
const PLANTS: Array[String] = ["conifer", "fern", "bush", "small_fern", "broadleaf", "flower"]
const CONIFER_TOP: float = 10.6
const FERN_TOP: float = 4.7
const ROCKS: Dictionary = {   # stone color, metal color, radius
	"boulder": ["8b8682", "", 1.5], "metal_rock": ["77696a", "d98250", 1.6], "pebble": ["9a938c", "", 0.2],
	"copper_marker": ["7d746c", "e08a48", 0.5], "silica_marker": ["8f9292", "cfe4ea", 0.5],
	"iron_marker": ["6f6260", "b5482f", 0.5], "gold_marker": ["7a7060", "f2bf3a", 0.5],
}

static var _meshes: Dictionary = {}
static var _plant: ShaderMaterial
static var _low_plant: ShaderMaterial
static var _rock: ShaderMaterial


static func clear() -> void:
	_meshes.clear()
	_plant = null
	_low_plant = null
	_rock = null


## near is the full model, otherwise the simple one.
static func mesh(kind: String, variant: int, near: bool) -> ArrayMesh:
	var key: String = "%s %d %s" % [kind, variant, near]
	if not _meshes.has(key):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash([kind, variant])
		var m: ShapeMaker = ShapeMaker.new()
		match kind:
			"conifer":
				_conifer(m, rng, near)
			"fern":
				_tree_fern(m, rng, near)
			"bush":
				_bush(m, rng)
			"small_fern":
				_small_fern(m, rng)
			"broadleaf":
				_broadleaf(m, rng)
			"flower":
				_flower(m, rng)
			_:
				_stone(m, rng, kind, near)
		_meshes[key] = m.commit()
	return _meshes[key]


static func material(kind: String) -> ShaderMaterial:
	if not PLANTS.has(kind):
		if _rock == null:
			_rock = ShaderMaterial.new()
			_rock.shader = load("res://world/rock.gdshader")
			_rock.set_shader_parameter("rock_tex", Looks.texture("rock"))
			_rock.set_shader_parameter("noise_tex", Looks.texture("noise"))
		return _rock
	if _plant == null:
		_plant = _make_plant(0.0)
	return _plant


## For small plants that shrink away at this distance.
static func low_material(reach: float) -> ShaderMaterial:
	if _low_plant == null:
		_low_plant = _make_plant(reach)
	_low_plant.set_shader_parameter("reach", reach)
	return _low_plant


static func _make_plant(reach: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://world/plant.gdshader")
	mat.set_shader_parameter("bark_tex", Looks.texture("bark"))
	mat.set_shader_parameter("noise_tex", Looks.texture("noise"))
	mat.set_shader_parameter("reach", reach)
	return mat


static func _tint(html: String, sway: float) -> Color:
	var c: Color = Color(html)
	c.a = sway
	return c


# --- Trees ---

static func _conifer_at(lean: Vector3, h: float) -> Vector3:
	return Vector3(0, h, 0) + lean * pow(maxf(h, 0.0) / CONIFER_TOP, 2.0)


static func _conifer(m: ShapeMaker, rng: RandomNumberGenerator, near: bool) -> void:
	var lean: Vector3 = Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
	var path: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var rings: int = 9 if near else 3
	for i: int in rings:
		var t: float = float(i) / (rings - 1)
		path.append(_conifer_at(lean, lerpf(-1.0, CONIFER_TOP - 0.2, t)))
		radii.append(lerpf(0.36, 0.03, pow(t, 0.8)) + (0.16 if i == 0 else 0.0))
	m.tube(path, radii, 10 if near else 4, _tint("65503f", 0.0), _tint("7d6450", 0.25), 2.0)
	if not near:
		# A dark core, so that the flat branches look full from the side
		var first: int = m.points.size()
		m.tube(PackedVector3Array([_conifer_at(lean, 1.5), _conifer_at(lean, 2.1), _conifer_at(lean, 6.0), _conifer_at(lean, CONIFER_TOP)]), PackedFloat32Array([0.3, 1.55, 0.95, 0.02]), 7, _tint("33603f", 0.2), _tint("7a9a4c", 0.6), 1.0)
		for i: int in range(first, m.points.size()):
			m.uv2s[i] = Vector2(1, 0)
	var levels: int = 15 if near else 11
	for i: int in levels:
		var t: float = float(i) / (levels - 1)
		var h: float = lerpf(1.9, CONIFER_TOP - 0.5, pow(t, 0.92))
		var reach: float = (lerpf(2.75, 0.35, pow(t, 0.85)) + rng.randf_range(-0.25, 0.25)) * (0.75 if i == 0 else 1.0)
		var count: int = 7 if t < 0.6 else 5
		for k: int in count:
			var turn: float = k * TAU / count + i * 2.4 + rng.randf_range(-0.2, 0.2)
			_branch(m, _conifer_at(lean, h), Vector3(cos(turn), 0, sin(turn)), reach * rng.randf_range(0.85, 1.1), t, near, rng)
	var low: Vector3 = _conifer_at(lean, CONIFER_TOP - 0.7)
	var top: Vector3 = _conifer_at(lean, CONIFER_TOP + 0.25)
	m.leaf(low, top, Vector3.RIGHT, 0.22, Vector3.BACK, _tint("3c5a36", 0.5), _tint("93a552", 0.6))
	m.leaf(low, top, Vector3.BACK, 0.22, Vector3.RIGHT, _tint("3c5a36", 0.5), _tint("93a552", 0.6))


## A drooping branch: a flat spray of needle bunches on both sides.
static func _branch(m: ShapeMaker, from: Vector3, way: Vector3, reach: float, t: float, near: bool, rng: RandomNumberGenerator) -> void:
	var rise: float = lerpf(0.10, 0.45, t)
	var droop: float = lerpf(0.52, 0.30, t)
	var at: Callable = func(s: float) -> Vector3: return from + way * reach * s + Vector3.UP * reach * (rise * s - droop * s * s)
	var side: Vector3 = Vector3(-way.z, 0, way.x)
	var normal: Vector3 = (Vector3.UP * 0.8 + way * 0.6).normalized()
	var dark: Color = _tint("28503a", 0.15 + t * 0.3)
	var light: Color = _tint("8dab52", 0.45 + t * 0.3)
	if not near:
		m.leaf(at.call(0.0), at.call(1.08), side, reach * 1.45, (normal + Vector3.UP * 0.5).normalized(), dark.lerp(light, 0.35), light)
		return
	var steps: int = 7
	for k: int in steps:
		var s: float = 0.14 + 0.80 * k / (steps - 1)
		var base: Vector3 = at.call(s)
		var long: float = reach * 0.46 * (1.0 - s * 0.62) + 0.14
		var shade: float = clampf(s * 0.9 + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
		for way_out: float in [-1.0, 1.0]:
			var out: Vector3 = (side * way_out * 0.82 + way * 0.72).normalized()
			var tip: Vector3 = base + out * long - Vector3.UP * long * rng.randf_range(0.18, 0.42)
			var across: Vector3 = (way * 0.8 - side * way_out * 0.6).normalized()
			m.leaf(base, tip, across, reach * 0.17 + 0.07, (normal + side * way_out * 0.35).normalized(), dark.lerp(light, shade * 0.35), dark.lerp(light, 0.35 + shade * 0.65))
	m.leaf(at.call(0.72), at.call(1.06), side, reach * 0.18 + 0.05, normal, dark.lerp(light, 0.5), light)


static func _tree_fern(m: ShapeMaker, rng: RandomNumberGenerator, near: bool) -> void:
	var lean: Vector3 = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	var path: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var rings: int = 20 if near else 3
	for i: int in rings:
		var t: float = float(i) / (rings - 1)
		path.append(Vector3(0, lerpf(-0.8, FERN_TOP, t), 0) + lean * sin(t * PI * 0.5))
		# Rings of old leaf scars
		radii.append(lerpf(0.31, 0.19, t) + (0.03 if near and i % 2 == 0 else 0.0) + (0.12 if i == 0 else 0.0))
	m.tube(path, radii, 12 if near else 5, _tint("6b523d", 0.0), _tint("957856", 0.12), 2.0)
	var crown: Vector3 = path[rings - 1]
	if near:
		# Dry old leaves hanging against the trunk
		for i: int in 9:
			var turn: float = i * TAU / 9.0 + 0.3
			var way: Vector3 = Vector3(cos(turn), 0, sin(turn))
			m.leaf(crown + way * 0.12 - Vector3.UP * 0.1, crown + way * rng.randf_range(0.35, 0.6) - Vector3.UP * rng.randf_range(0.9, 1.5), Vector3(-way.z, 0, way.x), 0.2, way, _tint("5b452c", 0.1), _tint("9a7a48", 0.4))
	var outer: int = 13 if near else 8
	for i: int in outer:
		_frond(m, crown, i * TAU / outer + rng.randf_range(-0.12, 0.12), rng.randf_range(2.6, 3.2), 0.62, 1.12, 0.0, near, rng)
	if near:
		for i: int in 8:
			_frond(m, crown, i * TAU / 8.0 + 0.4, rng.randf_range(1.9, 2.4), 1.15, 1.05, 0.5, near, rng)


## A long arching leaf with many small leaflets, like a feather.
static func _frond(m: ShapeMaker, from: Vector3, turn: float, reach: float, rise: float, droop: float, young: float, near: bool, rng: RandomNumberGenerator) -> void:
	var way: Vector3 = Vector3(cos(turn), 0, sin(turn))
	var side: Vector3 = Vector3(-way.z, 0, way.x)
	var at: Callable = func(s: float) -> Vector3: return from + way * reach * (s - 0.18 * s * s) + Vector3.UP * reach * (rise * s - droop * s * s)
	var dark: Color = _tint("2c5a36", 0.1).lerp(_tint("4f8038", 0.1), young)
	var light: Color = _tint("8fae48", 0.9).lerp(_tint("b9cc5a", 0.9), young)
	if not near:
		m.leaf(at.call(0.0), at.call(0.62), side, reach * 0.46, (Vector3.UP + way * 0.4).normalized(), dark.lerp(light, 0.2), dark.lerp(light, 0.7))
		m.leaf(at.call(0.42), at.call(1.0), side, reach * 0.40, (Vector3.UP + way * 0.9).normalized(), dark.lerp(light, 0.5), light)
		return
	var stem: PackedVector3Array = PackedVector3Array()
	var thick: PackedFloat32Array = PackedFloat32Array()
	for k: int in 7:
		stem.append(at.call(k / 6.0))
		thick.append(lerpf(0.028, 0.006, k / 6.0))
	m.tube(stem, thick, 3, _tint("6b6a35", 0.05), _tint("93a548", 0.9), 1.0)
	var pairs: int = 17
	for k: int in pairs:
		var s: float = 0.10 + 0.89 * k / (pairs - 1)
		var base: Vector3 = at.call(s)
		var before: Vector3 = at.call(s - 0.02)
		var after: Vector3 = at.call(s + 0.02)
		var ahead: Vector3 = (after - before).normalized()
		var normal: Vector3 = ahead.cross(side)
		if normal.y < 0.0:
			normal = -normal
		var long: float = reach * 0.25 * pow(sin(PI * (0.14 + 0.80 * s)), 0.8) + 0.03
		for way_out: float in [-1.0, 1.0]:
			var out: Vector3 = (side * way_out + ahead * 0.55).normalized()
			var tip: Vector3 = base + out * long - Vector3.UP * long * rng.randf_range(0.10, 0.34)
			var c1: Color = dark.lerp(light, s * 0.45)
			var c2: Color = dark.lerp(light, 0.35 + s * 0.6)
			c1.a = s * s * 0.8
			c2.a = s * s * 0.8 + 0.15
			m.leaf(base, tip, ahead, reach * 0.050 + 0.02, (normal + side * way_out * 0.3 + Vector3.UP * 0.3).normalized(), c1, c2)


# --- Low plants ---

static func _bush(m: ShapeMaker, rng: RandomNumberGenerator) -> void:
	for i: int in 8:
		var a: float = i * 2.4
		m.tube(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(cos(a) * 0.22, 0.28, sin(a) * 0.22), Vector3(cos(a) * 0.42, 0.42, sin(a) * 0.42)]), PackedFloat32Array([0.022, 0.015, 0.006]), 4, _tint("4a3726", 0.0), _tint("64703a", 0.3), 1.0)
	for i: int in 150:
		# Spread evenly over a dome
		var h: float = 1.0 - (i + 0.5) / 150.0 * 1.05
		var a: float = i * 2.39996
		var wide: float = sqrt(maxf(0.0, 1.0 - h * h))
		var out: Vector3 = Vector3(cos(a) * wide, h, sin(a) * wide)
		var base: Vector3 = Vector3(out.x * 0.44, 0.24 + out.y * 0.34, out.z * 0.44) * rng.randf_range(0.72, 1.05)
		var grow: Vector3 = (out + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 0.7), rng.randf_range(-0.6, 0.6))).normalized()
		var side: Vector3 = grow.cross(out + Vector3(0.01, 0.02, 0.03)).normalized()
		var shade: float = clampf(0.25 + h * 0.5 + rng.randf_range(-0.2, 0.25), 0.0, 1.0)
		m.leaf(base, base + grow * rng.randf_range(0.17, 0.27), side, 0.10, (out + Vector3.UP * 0.4).normalized(), _tint("234a2e", 0.15).lerp(_tint("5b8238", 0.2), shade), _tint("3f7036", 0.35).lerp(_tint("a3b957", 0.4), shade))


static func _small_fern(m: ShapeMaker, rng: RandomNumberGenerator) -> void:
	for i: int in 9:
		var turn: float = i * TAU / 9.0 + rng.randf_range(-0.2, 0.2)
		var way: Vector3 = Vector3(cos(turn), 0, sin(turn))
		var side: Vector3 = Vector3(-way.z, 0, way.x)
		var reach: float = rng.randf_range(0.5, 0.75)
		for k: int in 9:
			var s: float = 0.12 + k * 0.105
			var base: Vector3 = way * reach * s + Vector3.UP * reach * (1.25 * s - 1.05 * s * s)
			var long: float = reach * 0.30 * sin(PI * (0.16 + 0.78 * s))
			for out: float in [-1.0, 1.0]:
				m.leaf(base, base + (side * out + way * 0.6).normalized() * long - Vector3.UP * long * 0.25, way, 0.055, (Vector3.UP + way * 0.3).normalized(), _tint("2f6a48", s * 0.4), _tint("86b456", s * 0.6 + 0.1))


static func _broadleaf(m: ShapeMaker, rng: RandomNumberGenerator) -> void:
	for i: int in 9:
		var turn: float = i * 2.4
		var way: Vector3 = Vector3(cos(turn), 0, sin(turn))
		var side: Vector3 = Vector3(-way.z, 0, way.x)
		var reach: float = rng.randf_range(0.35, 0.65)
		var middle: Vector3 = way * reach * 0.5 + Vector3.UP * reach * rng.randf_range(0.7, 1.0)
		var tip: Vector3 = way * reach * 1.15 + Vector3.UP * reach * rng.randf_range(0.25, 0.6)
		m.leaf(Vector3.ZERO, middle.lerp(tip, 0.25), side, reach * 0.34, (Vector3.UP + way * 0.2).normalized(), _tint("1d4f48", 0.0), _tint("3d8a72", 0.3))
		m.leaf(middle.lerp(Vector3.ZERO, 0.3), tip, side, reach * 0.42, (Vector3.UP + way * 0.7).normalized(), _tint("2a6a5c", 0.2), _tint("79b98a", 0.6))


static func _flower(m: ShapeMaker, rng: RandomNumberGenerator) -> void:
	for i: int in 6:
		var a: float = i * 2.4
		var foot: Vector3 = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.22)
		var top: Vector3 = foot * 1.7 + Vector3.UP * rng.randf_range(0.32, 0.62)
		m.tube(PackedVector3Array([foot, foot.lerp(top, 0.5) + foot * 0.2, top]), PackedFloat32Array([0.010, 0.008, 0.006]), 3, _tint("3f6a3a", 0.0), _tint("6d8a44", 0.6), 1.0)
		m.leaf(foot, foot * 2.4 + Vector3.UP * 0.16, Vector3(-sin(a), 0, cos(a)), 0.07, Vector3.UP, _tint("2f6440", 0.0), _tint("7fa650", 0.3))
		for k: int in 6:
			var b: float = k * TAU / 6.0
			var out: Vector3 = Vector3(cos(b), 0.35, sin(b)).normalized()
			m.leaf(top, top + out * 0.15, Vector3(-sin(b), 0, cos(b)), 0.11, (Vector3.UP + out * 0.4).normalized(), _tint("ffd27a", 0.7), _tint("f0705c", 0.7))


# --- Rocks ---

static func _stone(m: ShapeMaker, rng: RandomNumberGenerator, kind: String, near: bool) -> void:
	var look: Array = ROCKS[kind]
	var wide: float = look[2]
	var base: Color = _tint(str(look[0]), 0.0)
	if kind == "pebble":
		for i: int in 4:
			var a: float = i * 2.4
			_lump(m, Vector3(cos(a) * 0.1 * i, 0.05, sin(a) * 0.1 * i), wide * (1.0 - i * 0.17), _shade(base, i * 0.05), 2 if near else 1, rng, 0.75)
		return
	var heart: Vector3 = Vector3(0, wide * 0.32, 0)
	var levels: int = 2
	if near:
		levels = 4 if wide > 1.0 else 3
	var shine: Color = _tint(str(look[1]), 1.0) if look[1] != "" else base
	var veins: Array = []
	if look[1] != "":
		for group: int in (4 if wide > 1.0 else 3):
			veins.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(0.05, 1.0), rng.randf_range(-1, 1)).normalized())
	var shape: PackedVector3Array = _lump(m, heart, wide, base, levels, rng, 0.86, veins, shine)
	if look[1] == "":
		_lump(m, Vector3(wide * 0.76, wide * -0.06, wide * 0.32), wide * 0.42, _shade(base, 0.05), 3 if near else 1, rng, 0.8)
		return
	var stone_points: int = m.points.size()
	if kind == "silica_marker":
		for i: int in 12:
			var way: Vector3 = (veins[i % veins.size()] + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.1, 0.5), rng.randf_range(-0.4, 0.4))).normalized()
			var foot: Vector3 = heart + way * wide * 0.7
			var long: float = rng.randf_range(0.28, 0.55)
			var thick: float = rng.randf_range(0.05, 0.09)
			m.tube(PackedVector3Array([foot, foot + way * long * 0.75, foot + way * long]), PackedFloat32Array([thick, thick * 0.9, 0.0]), 6, _shade(shine, 0.2), shine, 1.0)
		# The crystals are all "metal"
		for i: int in range(stone_points, m.points.size()):
			m.uvs[i] = Vector2(m.colors[i].r, m.colors[i].g)
			m.uv2s[i] = Vector2(m.colors[i].b, 1.0)
		return
	# A few nuggets where the veins come out of the stone
	for middle: Vector3 in veins:
		for i: int in (4 if near else 0):
			var way: Vector3 = (middle + Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22))).normalized()
			var closest: Vector3 = shape[0]
			for p: Vector3 in shape:
				if p.normalized().dot(way) > closest.normalized().dot(way):
					closest = p
			var size: float = wide * rng.randf_range(0.06, 0.13)
			_lump(m, heart + closest * (1.0 - size / wide * 0.5), size, shine, 2 if size > 0.13 else 1, rng, 0.8, [Vector3.ZERO], _shade(shine, rng.randf() * 0.2), 0.62)


## Darker, but keeps the alpha.
static func _shade(c: Color, amount: float) -> Color:
	return Color(c.r * (1.0 - amount), c.g * (1.0 - amount), c.b * (1.0 - amount), c.a)


## 0 is plain stone, 1 the middle of a vein.
static func _ore_here(way: Vector3, veins: Array) -> float:
	var most: float = 0.0
	for vein: Vector3 in veins:
		most = maxf(most, 1.0 if vein == Vector3.ZERO else smoothstep(0.74, 0.98, way.dot(vein)))
	return most


## A worn stone: a ball cut by a few soft planes, with bumps, and metal around the veins
## (a vein of zero makes all of it metal). Returns the points around its own middle.
static func _lump(m: ShapeMaker, middle: Vector3, radius: float, color: Color, levels: int, rng: RandomNumberGenerator, tall: float, veins: Array = [], metal: Color = Color.WHITE, cut_from: float = 0.74) -> PackedVector3Array:
	var ball: Array = ShapeMaker.ball(levels)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = rng.randi() % 100000
	noise.frequency = 0.9
	noise.fractal_octaves = 3
	var cuts: Array = []
	for i: int in 7:
		cuts.append([Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(cut_from, 0.98)])
	var stretch: Vector3 = Vector3(rng.randf_range(0.95, 1.12), tall, rng.randf_range(0.88, 1.05))
	var points: PackedVector3Array = PackedVector3Array()
	for way: Vector3 in ball[0]:
		var far: float = 1.04 + noise.get_noise_3dv(way) * 0.30
		for cut: Array in cuts:
			var facing: float = way.dot(cut[0])
			if facing > 0.1:
				var plane: float = float(cut[1]) / facing
				# A soft edge where the plane cuts the ball
				var k: float = clampf(0.5 + 0.5 * (far - plane) / 0.10, 0.0, 1.0)
				far = lerpf(far, plane, k) - 0.10 * k * (1.0 - k)
		var ore: float = _ore_here(way, veins)
		# The ore bulges out in knobs
		if ore > 0.0 and radius > 0.3:
			far += ore * (0.03 + 0.07 * absf(noise.get_noise_3dv(way * 5.0)))
		points.append(way * stretch * radius * far)
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(points.size())
	var order: PackedInt32Array = ball[1]
	for i: int in range(0, order.size(), 3):
		var first: Vector3 = points[order[i]]
		var n: Vector3 = (points[order[i + 1]] - first).cross(points[order[i + 2]] - first)
		if n.dot(first) < 0.0:
			n = -n
		for k: int in 3:
			normals[order[i + k]] += n
	for i: int in range(0, order.size(), 3):
		var c: Array = []
		for k: int in 3:
			var p: Vector3 = points[order[i + k]]
			c.append([middle + p, normals[order[i + k]].normalized(), color, Vector2(metal.r, metal.g), Vector2(metal.b, _ore_here(p.normalized(), veins))])
		m.face(c[0], c[1], c[2], points[order[i]])
	return points
