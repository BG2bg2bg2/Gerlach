class_name Looks
extends RefCounted
## The sky, sea and ground materials, in a simple and a full version.

const TEXTURES: Array[String] = ["grass", "sand", "rock", "noise", "water"]


## Some shaders have a cheaper version for weak computers, switched on by one line.
static func shader(path: String, simple: bool) -> Shader:
	var full: Shader = load(path)
	if not simple:
		return full
	var cheap: Shader = Shader.new()
	cheap.code = full.code.replace("//SIMPLE", "#define SIMPLE")
	return cheap


static func texture(name: String) -> Texture2D:
	return load("res://art/%s.png" % name)


static func sky(sun_way: Vector3, planet_way: Vector3) -> Sky:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://world/sky.gdshader")
	mat.set_shader_parameter("noise_tex", texture("noise"))
	mat.set_shader_parameter("sun_way", sun_way)
	mat.set_shader_parameter("planet_way", planet_way)
	var sky_now: Sky = Sky.new()
	sky_now.sky_material = mat
	sky_now.radiance_size = Sky.RADIANCE_SIZE_128
	return sky_now


static func ground(round_radius: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader("res://world/terrain.gdshader", false)
	mat.set_shader_parameter("round_radius", round_radius)
	for name: String in ["grass", "sand", "rock", "noise"]:
		mat.set_shader_parameter(name + "_tex", texture(name))
	mat.set_shader_parameter("wave_tex", texture("water"))
	return mat


static func sea(round_radius: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader("res://world/water.gdshader", false)
	mat.set_shader_parameter("round_radius", round_radius)
	mat.set_shader_parameter("wave_tex", texture("water"))
	return mat
