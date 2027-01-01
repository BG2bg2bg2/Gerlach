shader_type spatial;
//SIMPLE
// The ground: grass, sand, dirt, rock and ore by type close by, and by height and steepness far away.
uniform sampler2D grass_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D wave_tex : repeat_enable, filter_linear_mipmap;
uniform float round_radius = 0.0;
uniform float deep_view = 0.0; // 1 when the camera is well below the natural ground
varying vec3 wpos;
varying vec3 wnormal;
varying vec4 types;
varying vec4 weights;

vec4 unpack(float v) {
	uint i = floatBitsToUint(v);
	return vec4(float(i & 255u), float((i >> 8u) & 255u), float((i >> 16u) & 255u), float((i >> 24u) & 255u));
}

vec3 paint(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	types = unpack(CUSTOM1.x);
	weights = unpack(CUSTOM1.y) / 255.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// A texture laid over the ground from three sides. Returns height and second pattern, and adds the slope to bump.
vec2 cover(sampler2D t, vec3 p, vec3 w, vec3 dx, vec3 dy, float size, float strength, inout vec3 bump) {
	vec2 v = vec2(0.0);
	if (w.x > 0.03) { vec4 a = textureGrad(t, p.zy * size, dx.zy * size, dy.zy * size); v += a.ra * w.x; bump += vec3(0.0, a.b - 0.5, a.g - 0.5) * w.x * strength; }
	if (w.y > 0.03) { vec4 a = textureGrad(t, p.xz * size, dx.xz * size, dy.xz * size); v += a.ra * w.y; bump += vec3(a.g - 0.5, 0.0, a.b - 0.5) * w.y * strength; }
	if (w.z > 0.03) { vec4 a = textureGrad(t, p.xy * size, dx.xy * size, dy.xy * size); v += a.ra * w.z; bump += vec3(a.g - 0.5, a.b - 0.5, 0.0) * w.z * strength; }
	return v;
}

vec4 patches_at(vec3 p, vec3 w, float size) {
	return texture(noise_tex, p.zy * size) * w.x + texture(noise_tex, p.xz * size) * w.y + texture(noise_tex, p.xy * size) * w.z;
}

void fragment() {
	vec3 up = round_radius > 0.0 ? normalize(wpos) : vec3(0.0, 1.0, 0.0);
	float height = round_radius > 0.0 ? length(wpos) - round_radius : wpos.y;
	// The hollow center has its own sea, and rock with fire in it. See world/lair.gd
	bool lair = round_radius > 0.0 && height < -4000.0;
	if (lair) height += round_radius - 260.0;
	vec3 n = normalize(wnormal);
	float slope = dot(n, up);
	float away = length(VERTEX);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 dx = dFdx(wpos);
	vec3 dy = dFdy(wpos);
	vec4 big = patches_at(wpos, w, 0.0037);
	vec4 mid = patches_at(wpos, w, 0.031);
	float flat_ground = smoothstep(0.58, 0.80, slope + (mid.g - 0.5) * 0.18);
	float beach = 1.0 - smoothstep(1.9, 3.6, height + (mid.r - 0.5) * 4.0);

	// How much of each kind of ground is here: x grass, y sand, z dirt, w rock.
	vec4 far = vec4(flat_ground * (1.0 - beach), flat_ground * beach, 0.0, 1.0 - flat_ground);
	far = mix(far, vec4(0.0, 0.0, 0.0, 1.0), deep_view);
	if (lair) far = vec4(0.0, beach * flat_ground * smoothstep(1.4, 0.8, height), 0.0, 1.0);
	vec4 near = vec4(0.0);
	vec4 ore = vec4(0.0); // copper, iron, silica, gold
	float sum = 0.0001;
	for (int i = 0; i < 4; i++) {
		float k = weights[i];
		int t = int(types[i] + 0.5);
		sum += k;
		if (t == 0) near += vec4(flat_ground * (1.0 - beach), flat_ground * beach, 1.0 - flat_ground, 0.0) * k;
		else if (t == 1) near.y += k;
		else if (t == 2) near.z += k;
		else near.w += k;
		if (t >= 4 && t < 8) ore[t - 4] += k;
	}
	float distant = smoothstep(20.0, 29.0, away);
	vec4 mixed = mix(near / sum, far, distant);
	ore *= (1.0 - distant) / sum;

	vec3 bump = vec3(0.0);
	vec3 col = vec3(0.0);
	float rough = 0.0;
	float shine = 0.0;
	float total = 0.0001;
	float close = 1.0 - smoothstep(25.0, 90.0, away);
	if (mixed.x > 0.02) {
		vec2 g = cover(grass_tex, wpos, w, dx, dy, 0.42, 0.9, bump);
#ifndef SIMPLE
		g = mix(vec2(0.37, 0.5), g, 0.35 + 0.65 * close) + (cover(grass_tex, wpos, w, dx, dy, 0.057, 0.35, bump) - vec2(0.37, 0.5)) * 0.7;
#endif
		vec3 c = mix(paint(vec3(0.33, 0.47, 0.22)), paint(vec3(0.68, 0.68, 0.31)), smoothstep(0.30, 0.70, big.r + (mid.g - 0.5) * 0.5));
		c = mix(c, paint(vec3(0.22, 0.50, 0.42)), smoothstep(0.54, 0.72, big.g) * 0.75);
		c = mix(c, paint(vec3(0.74, 0.40, 0.30)), smoothstep(0.66, 0.80, big.b + (mid.r - 0.5) * 0.3) * 0.45);
		c *= 0.42 + 1.5 * g.x;
		float k = mixed.x;
		col += c * k; rough += 0.88 * k; total += k;
	}
	if (mixed.y > 0.02) {
		vec2 s = cover(sand_tex, wpos, w, dx, dy, 0.21, 0.55 * close, bump);
		vec3 c = mix(paint(vec3(0.80, 0.68, 0.52)), paint(vec3(0.93, 0.83, 0.66)), smoothstep(0.2, 0.8, mid.r));
		c *= 0.80 + 0.5 * s.x;
		float wet = 1.0 - smoothstep(0.35, 1.15, height + (mid.b - 0.5) * 0.9);
		c *= mix(1.0, 0.48, wet);
		float k = mixed.y;
		col += c * k; rough += mix(0.93, 0.48, wet) * k; total += k;
	}
	if (mixed.z > 0.02) {
		vec2 d = cover(rock_tex, wpos, w, dx, dy, 0.33, 0.55, bump);
		vec3 c = mix(paint(vec3(0.42, 0.29, 0.21)), paint(vec3(0.60, 0.43, 0.31)), mid.r) * (0.5 + 0.8 * d.x);
		float k = mixed.z;
		col += c * k; rough += 0.95 * k; total += k;
	}
	if (mixed.w > 0.02) {
		vec2 r = cover(rock_tex, wpos, w, dx, dy, 0.13, 1.3, bump);
#ifndef SIMPLE
		r = mix(r, cover(rock_tex, wpos, w, dx, dy, 0.031, 0.8, bump), 0.45);
#endif
		float layers = 0.5 + 0.5 * sin(height * 1.7 + big.g * 26.0 + mid.r * 5.0);
		vec3 c = mix(paint(vec3(0.44, 0.38, 0.40)), paint(vec3(0.68, 0.57, 0.51)), smoothstep(0.25, 0.75, layers * 0.55 + mid.g * 0.45));
		c = mix(c, paint(vec3(0.74, 0.50, 0.42)), smoothstep(0.75, 1.0, layers) * 0.45);
		if (lair) {
			c = mix(paint(vec3(0.24, 0.23, 0.29)), paint(vec3(0.42, 0.37, 0.42)), smoothstep(0.25, 0.75, layers * 0.5 + mid.g * 0.5));
			float vein = 1.0 - smoothstep(0.0, 0.020 + 0.022 * big.b, abs(patches_at(wpos, w, 0.011).r - 0.5));
			vein *= smoothstep(0.40, 0.62, big.g + (mid.r - 0.5) * 0.5) * smoothstep(0.25, 0.55, 1.0 - r.x);
			EMISSION = vec3(1.0, 0.24, 0.03) * vein * (1.3 + 0.35 * sin(TIME * 0.9 + big.r * 20.0)) * mixed.w;
		}
		c *= 0.35 + 1.05 * r.x;
		float some = ore.x + ore.y + ore.z + ore.w;
		if (some > 0.01) {
			vec3 metal = (paint(vec3(0.93, 0.55, 0.30)) * ore.x + paint(vec3(0.66, 0.26, 0.20)) * ore.y + paint(vec3(0.72, 0.80, 0.84)) * ore.z + paint(vec3(1.0, 0.78, 0.25)) * ore.w) / some;
			float specks = smoothstep(0.46, 0.60, cover(rock_tex, wpos + 3.7, w, dx, dy, 0.55, 0.3, bump).y) * smoothstep(0.1, 0.6, some);
			c = mix(c, metal, specks);
			shine = specks * 0.45;
		}
		float k = mixed.w;
		col += c * k; rough += mix(0.86, 0.38, shine) * k; total += k;
	}
	col /= total;
	rough /= total;
#ifndef SIMPLE
	// Light dancing on the sea floor
	if (height < 0.0 && deep_view < 0.5) {
		float a = patches_at(wpos + vec3(TIME * 0.35), w, 0.05).b;
		vec3 wp = wpos * 0.16 + a * 0.35;
		float glint = texture(wave_tex, wp.xz * w.y + wp.zy * w.x + wp.xy * w.z).a;
		col *= 1.0 + 1.3 * smoothstep(0.35, 0.9, glint) * smoothstep(0.0, -0.8, height) * smoothstep(-14.0, -3.0, height);
	}
#endif
	bump -= n * dot(bump, n);
	ALBEDO = clamp(col, 0.0, 0.95);
	ROUGHNESS = rough;
	METALLIC = shine * 0.6;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump), 0.0)).xyz);
}
