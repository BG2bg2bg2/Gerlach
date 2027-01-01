class_name Placed extends StaticBody3D
## Something standing in the world: a campfire, a bed, or a bag someone dropped.

var kind: String
var bag := Bag.new() ## only for dropped bags
var _light: OmniLight3D
var _t := 0.0

func setup(k: String, at: Vector3, yaw: float) -> Placed:
	kind = k
	position = at
	rotation.y = yaw
	collision_layer = 16
	collision_mask = 0
	var m := MeshInstance3D.new()
	m.mesh = Models.item("hide" if k == "pack" else k)
	add_child(m)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = {"campfire": Vector3(1.2, 0.5, 1.2), "bed": Vector3(1.1, 0.4, 2.0), "pack": Vector3(0.9, 0.6, 0.9)}[k]
	c.shape = s
	c.position.y = s.size.y * 0.5
	add_child(c)
	if k == "campfire":
		_light = OmniLight3D.new()
		_light.light_color = Color("ff9a3d")
		_light.omni_range = 11.0
		_light.position.y = 0.9
		add_child(_light)
		_flames(Color("ffb13b"), Color("e0401a"), 26, 0.75, 1.1, 0.16)
		_flames(Color(0.4, 0.4, 0.4, 0.35), Color(0.6, 0.6, 0.6, 0.0), 10, 2.6, 1.0, 0.24)
	return self

func _flames(from: Color, to: Color, n: int, life: float, rise: float, size: float) -> void:
	var p := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = size * 0.5
	ball.height = size
	ball.radial_segments = 6
	ball.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material = m
	p.mesh = ball
	p.amount = n
	p.lifetime = life
	p.position.y = 0.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0.15 if from.a > 0.5 else 1.8))
	c.max_value = 2.0
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

func _process(dt: float) -> void:
	if _light:
		_t += dt
		_light.light_energy = 2.2 + sin(_t * 11.0) * 0.25 + sin(_t * 17.3) * 0.2
