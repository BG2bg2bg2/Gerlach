shader_type spatial;
// Colours the land by height, slope and how deep someone has dug.
uniform sampler2D surface : filter_linear, repeat_enable;
uniform float world_size = 1024.0;
uniform int u_transition_mask;
varying vec3 at;

vec3 stitch(vec3 v, vec4 f) { // hides the seams between near and far land
	int d = floatBitsToInt(f.a);
	int m = u_transition_mask & (d & 63);
	float t = float(m != 0) * float((((d >> 8) & 63) & ~u_transition_mask) == 0);
	return mix(v, f.xyz, t);
}

// Whole-number hash: the usual sin() one gives different answers for the same spot and tears the noise into squares.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	VERTEX = stitch(VERTEX, CUSTOM0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = texture(surface, (at.xz + 0.5) / world_size).r;
	float n = noise(at.xz * 0.35) * 0.6 + noise(at.xz * 1.7) * 0.4;
	float fine = noise(at.xz * 6.0 + at.y * 5.0);
	// steepness of the land as it grew, so the sides of a dug hole are soil and not bare rock
	float hx = texture(surface, (at.xz + vec2(1.5, 0.5)) / world_size).r - h;
	float hz = texture(surface, (at.xz + vec2(0.5, 1.5)) / world_size).r - h;
	float flat_ = 1.0 / sqrt(1.0 + hx * hx + hz * hz);
	vec3 sand = mix(vec3(0.60, 0.44, 0.22), vec3(0.72, 0.56, 0.31), n);
	sand = mix(sand, vec3(0.36, 0.27, 0.14), smoothstep(0.7, -0.2, at.y));
	vec3 grass = mix(vec3(0.075, 0.20, 0.03), vec3(0.19, 0.33, 0.05), n);
	vec3 rock = mix(vec3(0.14, 0.14, 0.15), vec3(0.27, 0.26, 0.25), noise(vec2(at.x + at.z, at.y * 3.0) * 0.6));
	vec3 snow = vec3(0.74, 0.79, 0.86);
	vec3 dirt = mix(vec3(0.13, 0.070, 0.035), vec3(0.21, 0.115, 0.055), n);
	vec3 c = mix(sand, grass, smoothstep(2.9, 3.9, at.y + n * 0.8));
	c = mix(c, rock, smoothstep(0.80, 0.68, flat_) * smoothstep(1.0, 4.0, at.y));
	c = mix(c, rock, smoothstep(46.0, 54.0, at.y + n * 8.0));
	c = mix(c, snow, smoothstep(56.0, 60.0, at.y + n * 6.0) * smoothstep(0.55, 0.75, flat_));
	float far = length(at - CAMERA_POSITION_WORLD);
	float deep = h - at.y - far * 0.05;
	vec3 under = mix(h < 3.4 ? sand * 0.8 : dirt, rock * 0.8, smoothstep(2.8, 3.2, h - at.y));
	c = mix(c, under, smoothstep(0.35, 0.55, deep));
	ALBEDO = c * (0.9 + 0.2 * fine);
	ROUGHNESS = 0.95;
}
