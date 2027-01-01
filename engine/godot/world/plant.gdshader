shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Trees and plants: bark on trunks, light shining through leaves, wind, and small color differences between plants.
uniform sampler2D bark_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float reach = 0.0; // small plants shrink away at this distance; 0 for trees
varying float leaf;
varying vec3 tint;

vec3 paint(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	leaf = UV2.x;
	float luck = fract(sin(dot(floor(root), vec3(12.99, 78.23, 37.72))) * 43758.5);
	vec4 area = textureLod(noise_tex, root.xz * 0.006 + root.y * 0.004, 0.0);
	vec3 c = paint(COLOR.rgb);
	// Leaves lean towards teal, gold or coral, depending on the plant and the place
	vec3 toned = c * mix(vec3(0.80, 0.98, 1.25), vec3(1.25, 1.04, 0.72), smoothstep(0.25, 0.75, area.r * 0.6 + luck * 0.4));
	toned = mix(toned, toned.grb * vec3(1.35, 0.72, 0.85), smoothstep(0.90, 0.97, luck) * 0.65);
	tint = mix(c * (0.85 + 0.3 * luck), toned * (0.86 + 0.28 * fract(luck * 7.0)), leaf);
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 + root.x * 0.05 + root.z * 0.04);
	float t = TIME * 1.6 + dot(VERTEX, vec3(0.7, 0.35, 0.6)) + luck * 6.0;
	vec3 sway = vec3(sin(t), 0.35 * sin(t * 1.7 + 1.0), cos(t * 0.83)) * (0.03 + 0.08 * gust);
	VERTEX += sway * COLOR.a * (reach > 0.0 ? 0.5 : 1.0);
	if (reach > 0.0) VERTEX *= 1.0 - smoothstep(reach * 0.7, reach, distance(root, CAMERA_POSITION_WORLD));
}

void fragment() {
	// The engine flips the normal on the back of a leaf. Undo that: both sides should be lit like the whole crown.
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (leaf > 0.5) {
		ALBEDO = tint;
		ROUGHNESS = 0.62;
		SPECULAR = 0.25;
		BACKLIGHT = tint * 0.55;
	} else {
		vec4 bark = texture(bark_tex, UV * vec2(1.0, 0.55));
		ALBEDO = tint * (0.22 + 1.55 * bark.r);
		ROUGHNESS = 0.95;
		SPECULAR = 0.15;
		// Turn the slope of the bark into a bumpy surface
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		vec3 a = cross(py, NORMAL);
		vec3 b = cross(NORMAL, px);
		vec3 across = a * ux.x + b * uy.x;
		vec3 along = a * ux.y + b * uy.y;
		float size = inversesqrt(max(max(dot(across, across), dot(along, along)), 1e-12));
		NORMAL = normalize(NORMAL + (across * (bark.g - 0.5) + along * (bark.b - 0.5)) * size * 2.0);
	}
}
