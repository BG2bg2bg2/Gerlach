class_name HealthBar
extends MeshInstance3D
## A small bar that floats above a creature and always faces the camera: its health, or how sleepy it is.
## The sleep bar hangs right under the health bar.

const CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float health = 1.0;
uniform bool sleepy = false;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 edge = min(UV, 1.0 - UV) * vec2(8.0, 1.0);
	bool rim = min(edge.x, edge.y) < 0.14;
	vec3 fill = mix(vec3(0.85, 0.16, 0.12), vec3(0.35, 0.75, 0.25), smoothstep(0.2, 0.7, health));
	fill = sleepy ? vec3(0.66, 0.42, 0.95) : fill;
	fill = pow(fill, vec3(2.2)); // these colors are meant for the screen, not for lighting
	ALBEDO = rim ? vec3(0.02) : (UV.x < health ? fill : vec3(0.012, 0.01, 0.01));
	ALPHA = rim ? 0.75 : 0.95;
}
"""

static var _shader: Shader


func _init(sleepy: bool = false) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.2, 0.15)
	if sleepy:
		quad.center_offset.y = -0.17
	mesh = quad
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("sleepy", sleepy)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 60.0
	hide()


func show_health(left: float) -> void:
	material_override.set_shader_parameter("health", left)
