shader_type sky;
// Our own sky: blue by day, warm at dusk, stars and a moon at night, soft drifting clouds.
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform vec3 moon = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform vec3 haze : source_color = vec3(0.7, 0.85, 0.95);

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

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 top = mix(vec3(0.006, 0.010, 0.035), vec3(0.055, 0.24, 0.62), day);
	vec3 c = mix(haze, top, pow(smoothstep(0.0, 0.75, up), 0.6));
	float near_sun = max(dot(d, sun), 0.0);
	c += vec3(0.9, 0.32, 0.08) * dusk * pow(near_sun, 4.0) * (1.0 - up) * 0.7;
	if (!AT_CUBEMAP_PASS) {
		c += vec3(1.0, 0.9, 0.7) * smoothstep(0.9990, 0.9994, near_sun) * 2.0 * step(-0.05, sun.y);
		c += vec3(1.0, 0.8, 0.5) * pow(near_sun, 90.0) * 0.25 * step(-0.05, sun.y);
		float m = dot(d, moon);
		c += vec3(0.75, 0.82, 0.95) * smoothstep(0.9991, 0.9994, m) * (1.0 - day);
		if (up > 0.02) {
			vec2 p = d.xz / (d.y + 0.12);
			if (day < 0.6) {
				vec2 q = d.xz / (1.0 + d.y) * 90.0;
				vec2 cell = floor(q);
				float star = step(0.965, hash(cell)) * smoothstep(0.28, 0.05, length(fract(q) - 0.5));
				c += star * (0.6 - day) * smoothstep(0.02, 0.25, up);
			}
			p = p * 1.1 + TIME * 0.006;
			float n = noise(p) * 0.55 + noise(p * 2.3 + 4.0) * 0.30 + noise(p * 5.1) * 0.15;
			float cloud = smoothstep(0.52, 0.72, n) * smoothstep(0.02, 0.3, up) * 0.8;
			c = mix(c, mix(vec3(0.03, 0.04, 0.08), vec3(0.95, 0.97, 1.0), day) + vec3(0.6, 0.2, 0.05) * dusk * 0.6, cloud);
		}
	}
	COLOR = c;
}
