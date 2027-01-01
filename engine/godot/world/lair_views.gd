class_name LairViews
extends Node3D
## Everything you see of the way to the center of the Earth and of the hollow there: the standing stones at the cave,
## both gates, the crystals, the burning heart above the island, and the light. Only for looks.

const TEAL: Color = Color(0.25, 0.95, 0.90)
const EMBER: Color = Color(1.0, 0.42, 0.12)
const HEART_UP: float = 74.0        # how high the heart hangs above the island
const CLUSTERS: int = 150
const BRIGHT: float = 8.0          # the light of the heart

var world: PlanetWorld
var inside: float = 0.0             # 0 outside, 1 when the camera is in the lair
var heart: MeshInstance3D
var _deep: Node3D                   # shown only when someone is down there
var _light: OmniLight3D
var _rings: Array[MeshInstance3D] = []
var _clock: float = 0.0


func setup(p_world: PlanetWorld) -> void:
	world = p_world
	if world.lair == null:
		return
	var l: Lair = world.lair
	_deep = Node3D.new()
	add_child(_deep)
	_deep.hide()
	_make_heart(l)
	_make_crystals(l)
	# The gates stand a few steps behind the place where people arrive.
	var out: Vector3 = (l.arrival - Lair.UP * l.arrival.length()).normalized()
	_make_gate(_deep, l.on_land(l.arrival + out * 3.4), -out)
	# Cool light from across the water, so that dark shapes stand out.
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_color = Color(0.45, 0.85, 1.0)
	rim.light_energy = 1.3
	rim.light_specular = 0.6
	rim.basis = Basis.looking_at(Vector3(0.55, -0.42, 0.75).normalized(), Vector3.UP)
	_deep.add_child(rim)
	# And a soft warm one from the other side and from low down, for the flanks.
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_color = Color(1.0, 0.74, 0.55)
	fill.light_energy = 0.9
	fill.light_specular = 0.2
	fill.basis = Basis.looking_at(Vector3(-0.60, -0.10, -0.78).normalized(), Vector3.UP)
	_deep.add_child(fill)
	if l.has_way_in():
		var back: Vector3 = (l.gate - l.foot).slide(l.gate.normalized()).normalized()
		_make_gate(self, l.gate + back * 3.4, -back)
		_make_mouth(l)
		var glow: OmniLight3D = _lamp(TEAL, 1.6, 16.0)
		add_child(glow)
		glow.position = l.gate + l.gate.normalized() * 2.6


func use_detail(detail: int) -> void:
	if _light != null:
		_light.shadow_enabled = detail >= 1


static func _frame(at: Vector3, ahead: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	var flat: Vector3 = ahead - up * ahead.dot(up)
	if flat.length() < 0.01:
		flat = up.cross(Vector3.RIGHT)
	return Transform3D(Basis.looking_at(flat.normalized(), up), at)


static func _lamp(color: Color, energy: float, far: float) -> OmniLight3D:
	var o: OmniLight3D = OmniLight3D.new()
	o.light_color = color
	o.light_energy = energy
	o.omni_range = far
	o.omni_attenuation = 1.0
	o.light_specular = 0.3
	return o


static func _stone(dark: float = 1.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = Looks.texture("rock")
	m.albedo_color = Color(0.42, 0.40, 0.46) * dark
	m.albedo_color.a = 1.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.4
	m.roughness = 0.9
	return m


static func _shine(color: Color, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## A burning ball under the roof. It lights the whole island.
func _make_heart(l: Lair) -> void:
	heart = MeshInstance3D.new()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 7.0
	ball.height = 14.0
	ball.radial_segments = 48
	ball.rings = 24
	heart.mesh = ball
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://world/heart.gdshader")
	m.set_shader_parameter("noise_tex", Looks.texture("noise"))
	heart.material_override = m
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heart.position = Lair.UP * (Lair.SEA + HEART_UP)
	_deep.add_child(heart)
	_light = _lamp(Color(1.0, 0.72, 0.48), BRIGHT, 230.0)
	_light.omni_attenuation = 0.55
	_light.shadow_enabled = true
	_light.shadow_bias = 0.15
	_light.shadow_normal_bias = 2.0
	_light.position = heart.position
	_deep.add_child(_light)


## Clusters of crystals on the land and hanging from the roof. They shine, but are no real lamps, which would be slow.
func _make_crystals(l: Lair) -> void:
	var spike: CylinderMesh = CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.24
	spike.height = 1.0
	spike.radial_segments = 5
	spike.rings = 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world.world_seed * 31 + 9
	var places: Dictionary = {TEAL: [], EMBER: []}
	for i: int in CLUSTERS:
		var hanging: bool = i % 3 == 0
		var far: float = rng.randf_range(66.0, 250.0) if not hanging else rng.randf_range(0.0, 250.0)
		var turn: float = rng.randf() * TAU
		var way: Vector3 = (Vector3.UP * cos(far / Lair.SEA) + Vector3(cos(turn), 0, sin(turn)) * sin(far / Lair.SEA)).normalized()
		if not hanging and i % 5 == 1:
			# Some on the edge of the island, as cover from a charge and to find your way.
			far = rng.randf_range(47.0, 52.0)
			way = (Vector3.UP * cos(far / Lair.SEA) + Vector3(cos(turn), 0, sin(turn)) * sin(far / Lair.SEA)).normalized()
		var at: Vector3 = l.on_land(way)
		if hanging:
			at = _roof_above(at, way)
			if not at.is_finite():
				continue
		elif l.height(way) < -1.5 or at.distance_to(l.arrival) < 9.0:
			continue
		var up: Vector3 = -way if hanging else way
		var size: float = rng.randf_range(2.2, 6.5) * (2.2 if hanging else (0.45 if far < 60.0 else 1.0))
		var color: Color = EMBER if rng.randf() < 0.3 else TEAL
		for k: int in rng.randi_range(4, 7):
			var lean: Vector3 = (up + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.30).normalized()
			var long: float = size * rng.randf_range(0.35, 1.0)
			var b: Basis = PlanetWorld.turn_to(Vector3.UP, lean) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(long * 0.75, long, long * 0.75))
			places[color].append(Transform3D(b, at + lean * (long * 0.5 - 0.3) + (lean - up * lean.dot(up)) * long * 0.12))
	for color: Color in places:
		var many: MultiMesh = MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = spike
		many.instance_count = places[color].size()
		for i: int in places[color].size():
			many.set_instance_transform(i, places[color][i])
		var m: MultiMeshInstance3D = MultiMeshInstance3D.new()
		m.multimesh = many
		var skin: StandardMaterial3D = _shine(color, 1.5)
		skin.albedo_color = color.darkened(0.45)
		skin.roughness = 0.12
		skin.rim_enabled = true
		m.material_override = skin
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_deep.add_child(m)


func _roof_above(at: Vector3, way: Vector3) -> Vector3:
	for i: int in range(30, 190):
		if world.tool.get_voxel_f_interpolated(at + way * i) < 0.0:
			return at + way * (i - 0.3)
	return Vector3.INF


## Two leaning stones with a ring of light between them.
func _make_gate(parent: Node3D, at: Vector3, ahead: Vector3) -> void:
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	root.transform = _frame(at, ahead)
	for side: float in [-1.0, 1.0]:
		var pillar: MeshInstance3D = MeshInstance3D.new()
		var box: PrismMesh = PrismMesh.new()
		box.size = Vector3(1.0, 4.4, 0.9)
		box.left_to_right = 0.5 - side * 0.35
		pillar.mesh = box
		pillar.material_override = _stone()
		pillar.position = Vector3(side * 2.15, 1.7, 0.6)
		pillar.rotation.z = -side * 0.10
		root.add_child(pillar)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.52
	torus.rings = 40
	torus.ring_segments = 10
	ring.mesh = torus
	ring.material_override = _shine(TEAL, 1.5)
	ring.position = Vector3(0, 1.75, 0.6)
	ring.rotation.x = PI * 0.5
	root.add_child(ring)
	_rings.append(ring)
	var veil: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.36
	disc.bottom_radius = 1.36
	disc.height = 0.02
	veil.mesh = disc
	var mist: StandardMaterial3D = _shine(Color(TEAL, 0.20), 0.18)
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil.material_override = mist
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(veil)


## Standing stones around the cave, and a pillar of light that can be seen from far away.
func _make_mouth(l: Lair) -> void:
	var up: Vector3 = l.mouth.normalized()
	var into: Vector3 = l.foot - l.mouth
	var frame: Transform3D = _frame(l.mouth, into)
	for i: int in 5:
		var turn: float = (i - 2) * 0.62 + PI
		var at: Vector3 = world.surface_near(frame * (Vector3(sin(turn), 0, -cos(turn)) * 8.5))
		if absf(world.altitude(at) - world.natural_height(at)) > 2.5:
			continue
		var stone: MeshInstance3D = MeshInstance3D.new()
		var shape: PrismMesh = PrismMesh.new()
		var tall: float = 4.6 - absf(i - 2.0) * 0.7
		shape.size = Vector3(1.3, tall, 1.0)
		shape.left_to_right = 0.3 + 0.1 * i
		stone.mesh = shape
		stone.material_override = _stone(0.9)
		add_child(stone)
		stone.transform = _frame(at, l.mouth - at)
		stone.translate_object_local(Vector3(0, tall * 0.5 - 0.7, 0))
		stone.visibility_range_end = 400.0
		var sign_: MeshInstance3D = MeshInstance3D.new()
		var line: BoxMesh = BoxMesh.new()
		line.size = Vector3(0.12, tall * 0.42, 0.06)
		sign_.mesh = line
		sign_.material_override = _shine(TEAL, 2.4)
		sign_.position = Vector3(0, -tall * 0.12, -0.5)
		stone.add_child(sign_)
	var beam: MeshInstance3D = MeshInstance3D.new()
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = 0.7
	tube.bottom_radius = 1.5
	tube.height = 260.0
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://world/beam.gdshader")
	beam.material_override = m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	beam.transform = _frame(l.mouth + up * 128.0, into)


func _process(delta: float) -> void:
	if world == null or world.lair == null:
		return
	_clock += delta
	var eye: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() != null else Vector3.ZERO
	var deep: bool = world.in_lair(eye)
	inside = 1.0 if deep else 0.0
	_deep.visible = deep
	world.lair_water.visible = deep
	for ring: MeshInstance3D in _rings:
		ring.scale = Vector3.ONE * (1.0 + 0.02 * sin(_clock * 2.0))
	if deep:
		_light.light_energy = BRIGHT * (1.0 + 0.06 * sin(_clock * 1.7) + 0.03 * sin(_clock * 4.3))
