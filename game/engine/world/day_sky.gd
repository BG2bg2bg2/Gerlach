class_name DaySky extends Node3D
## Sun, moon, sky, haze and the sea.

var light := DirectionalLight3D.new()
var env := Environment.new()
var sky_paint := ShaderMaterial.new()
var _since := 99.0

func setup(surface: Texture2D) -> void:
	add_child(light)
	sky_paint.shader = preload("res://engine/world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_paint
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	sea.mesh = plane
	var water := ShaderMaterial.new()
	water.shader = preload("res://engine/world/sea.gdshader")
	water.set_shader_parameter("surface", surface)
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func tick(dt: float, clock: float, diving: bool) -> void:
	var a := PI * (clock - 5.5) / 14.0 if clock >= 5.5 and clock < 19.5 else PI + PI * fposmod(clock - 19.5, 24.0) / 10.0
	var sun := Vector3(cos(a), sin(a), 0.5).normalized()
	var moon := Vector3(-cos(a), -sin(a), 0.5).normalized()
	var day := smoothstep(-0.12, 0.22, sun.y)
	var dusk := smoothstep(0.38, 0.05, absf(sun.y)) * smoothstep(-0.25, 0.0, sun.y)
	var haze := Color(0.018, 0.028, 0.07).lerp(Color(0.56, 0.74, 0.86), day).lerp(Color(0.80, 0.45, 0.28), dusk * 0.6)
	_since += dt
	if _since > 0.2: # moving the sun every frame would redraw the sky lighting every frame
		_since = 0.0
		sky_paint.set_shader_parameter("sun", sun)
		sky_paint.set_shader_parameter("moon", moon)
		sky_paint.set_shader_parameter("day", day)
		sky_paint.set_shader_parameter("dusk", dusk)
		sky_paint.set_shader_parameter("haze", haze)
		var up := sun.y > -0.02
		light.look_at_from_position(Vector3.ZERO, -(sun if up else moon))
		light.light_color = Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.62, 0.35), dusk) if up else Color(0.55, 0.68, 1.0)
		light.light_energy = 1.25 * smoothstep(-0.02, 0.2, sun.y) if up else 0.32 * smoothstep(0.02, 0.25, moon.y)
	env.ambient_light_color = Color(0.30, 0.40, 0.75).lerp(Color(0.76, 0.82, 0.90), day)
	env.ambient_light_energy = lerpf(0.40, 0.50, day)
	if diving:
		env.fog_light_color = Color(0.01, 0.05, 0.10).lerp(Color(0.05, 0.36, 0.42), day)
		env.fog_depth_begin = 0.0
		env.fog_depth_end = 32.0
		env.fog_depth_curve = 0.7
		env.fog_sky_affect = 1.0
	else:
		env.fog_light_color = haze
		env.fog_depth_begin = 60.0
		env.fog_depth_end = 1300.0
		env.fog_depth_curve = 1.1
		env.fog_sky_affect = 0.0
