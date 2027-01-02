class_name BossEffects
extends Node3D
## Dust, shock waves and shaking ground around a boss. Every computer works this out from what the boss does; nothing is sent.

var shake: float = 0.0              # how much the camera should shake now, 0 to 1
var creatures: Creatures
var _states: Dictionary = {}        # id -> last state
var _waves: Array = []              # [node, seconds, radius]


func setup(p_creatures: Creatures) -> void:
	creatures = p_creatures


## A rig asks for this when a heavy foot comes down.
func step(at: Vector3, strength: float) -> void:
	_shake_from(at, strength * 0.16, 30.0)
	if strength > 0.6:
		_dust(at, 8, 1.6)


func _shake_from(at: Vector3, strength: float, far: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye != null:
		shake = minf(1.0, maxf(shake, strength * clampf(1.0 - eye.global_position.distance_to(at) / far, 0.0, 1.0)))


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * (0.5 + shake * 2.5))
	if creatures == null:
		return
	for id: int in _states.keys():
		if not creatures.beasts.has(id):
			_states.erase(id)
	for b: Creatures.Beast in creatures.beasts.values():
		if not creatures.kinds[b.kind].has("attacks"):
			continue
		var was: int = int(_states.get(b.id, b.state))
		_states[b.id] = b.state
		var up: Vector3 = creatures.session.world.up_at(b.pos)
		if was == Creatures.STOMP and b.state == Creatures.REST:
			_wave(b.pos + up * 0.25, up, float(creatures.kinds[b.kind].attacks.stomp.reach))
			_dust(b.pos, 46, 6.0)
			_shake_from(b.pos, 1.0, 45.0)
		elif was == Creatures.WINDUP and b.state == Creatures.REST:
			_dust(b.pos + b.dir * 5.0, 10, 1.5)
			_shake_from(b.pos + b.dir * 5.0, 0.25, 20.0)
		elif was == Creatures.CHARGE and b.state == Creatures.WORN_OUT:
			_dust(b.pos + b.dir * 3.0, 34, 4.0)
			_shake_from(b.pos, 0.55, 40.0)
		elif was != Creatures.DEAD and b.state == Creatures.DEAD:
			_dust(b.pos, 50, 5.0)
			_shake_from(b.pos, 0.8, 60.0)
		if b.state == Creatures.ALERT:
			_shake_from(b.pos, 0.22, 70.0)
	for i: int in range(_waves.size() - 1, -1, -1):
		var w: Array = _waves[i]
		w[1] += delta
		var t: float = w[1] / 0.55
		if t >= 1.0:
			w[0].queue_free()
			_waves.remove_at(i)
			continue
		var wide: float = lerpf(1.5, w[2], 1.0 - (1.0 - t) * (1.0 - t))
		w[0].scale = Vector3(wide, 1.0 + (1.0 - t) * 1.5, wide)
		w[0].material_override.albedo_color.a = 0.75 * (1.0 - t)


func _wave(at: Vector3, up: Vector3, far: float) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	ring.mesh = torus
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.62, 0.30, 0.75)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.14)
	m.emission_energy_multiplier = 1.6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_transform = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at)
	_waves.append([ring, 0.0, far])


func _dust(at: Vector3, count: int, wide: float) -> CPUParticles3D:
	var up: Vector3 = creatures.session.world.up_at(at)
	var wet: bool = creatures.session.world.is_water(at + up * 0.5)
	var p: CPUParticles3D = CPUParticles3D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = 1.3
	p.explosiveness = 0.95
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = wide * 0.5
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -9.0 if wet else -2.2, 0)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = (7.0 if wet else 3.5) + wide * 0.4
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.9
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.9, 0.9) if not wet else Vector2(0.35, 0.35)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.93, 0.95, 0.5) if wet else Color(0.42, 0.34, 0.31, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _puff()
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_transform = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at + up * 0.2)
	if wet:
		p.global_position += up * maxf(0.0, -creatures.session.world.sea_height(at))
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
	return p


static var _soft: GradientTexture2D


static func _puff() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(0.5, 0.0)
		_soft.gradient = Gradient.new()
		_soft.gradient.set_color(0, Color(1, 1, 1, 1))
		_soft.gradient.set_color(1, Color(1, 1, 1, 0))
	return _soft
