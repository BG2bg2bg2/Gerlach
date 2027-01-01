shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A pillar of light above the cave to the center of the Earth.

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float fade = smoothstep(0.0, 0.55, UV.y * 2.0) * (0.8 + 0.2 * sin(TIME * 1.3 - UV.y * 24.0));
	float close = smoothstep(3.0, 22.0, length(VERTEX));
	ALBEDO = vec3(0.10, 0.75, 0.70) * edge * fade * close * 0.55;
}
