shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Tufts of grass that sway in the wind and take the color of the ground below them.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float reach = 30.0;
varying vec3 tint;
varying float tall;

vec3 paint(vec3 c) { return pow(c, vec3(2.2)); }

vec4 patches_at(vec3 p, vec3 w, float size) {
	return textureLod(noise_tex, p.zy * size, 0.0) * w.x + textureLod(noise_tex, p.xz * size, 0.0) * w.y + textureLod(noise_tex, p.xy * size, 0.0) * w.z;
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 w = pow(abs(up), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 big = patches_at(root, w, 0.0037);
	vec4 mid = patches_at(root, w, 0.031);
	// The same colors as the grass in terrain.gdshader
	vec3 c = mix(paint(vec3(0.33, 0.47, 0.22)), paint(vec3(0.68, 0.68, 0.31)), smoothstep(0.30, 0.70, big.r + (mid.g - 0.5) * 0.5));
	c = mix(c, paint(vec3(0.22, 0.50, 0.42)), smoothstep(0.54, 0.72, big.g) * 0.75);
	c = mix(c, paint(vec3(0.74, 0.40, 0.30)), smoothstep(0.66, 0.80, big.b + (mid.r - 0.5) * 0.3) * 0.45);
	tall = COLOR.r;
	tint = c * (0.8 + 0.5 * COLOR.g);
	float away = distance(root, CAMERA_POSITION_WORLD);
	VERTEX *= 1.0 - smoothstep(reach * 0.65, reach, away);
	float gust = patches_at(root + up.zxy * TIME * 5.0, w, 0.013).r;
	VERTEX.xz += (vec2(sin(TIME * 2.1 + root.x + root.z), cos(TIME * 1.7 + root.x * 0.7 + root.y)) * 0.05 + (gust - 0.35) * 0.4) * tall * tall * VERTEX.y;
	NORMAL = normalize(vec3(NORMAL.x * 0.35, 1.0, NORMAL.z * 0.35));
}

void fragment() {
	ALBEDO = tint * mix(0.45, 1.45, tall);
	ROUGHNESS = 0.9;
	BACKLIGHT = tint * 0.45 * tall;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
