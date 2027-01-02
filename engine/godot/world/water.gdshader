shader_type spatial;
//SIMPLE
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
// The sea: clear and turquoise at the shore, deep teal further out, with foam and small moving waves.
uniform sampler2D wave_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float round_radius = 0.0;
uniform float murk = 0.0;  // 1 in scenes: dark water that hides what is in it
varying vec3 wpos;

vec3 paint(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 waves(vec3 p, vec3 w, float size, vec2 move) {
	vec3 b = vec3(0.0);
	vec3 dx = dFdx(p) * size;
	vec3 dy = dFdy(p) * size;
	p = p * size;
	if (w.x > 0.02) { vec2 a = textureGrad(wave_tex, p.zy + move, dx.zy, dy.zy).gb - 0.5; b += vec3(0.0, a.y, a.x) * w.x; }
	if (w.y > 0.02) { vec2 a = textureGrad(wave_tex, p.xz + move, dx.xz, dy.xz).gb - 0.5; b += vec3(a.x, 0.0, a.y) * w.y; }
	if (w.z > 0.02) { vec2 a = textureGrad(wave_tex, p.xy + move, dx.xy, dy.xy).gb - 0.5; b += vec3(a.x, a.y, 0.0) * w.z; }
	return b;
}

void fragment() {
	vec3 up = round_radius > 0.0 ? normalize(wpos) : vec3(0.0, 1.0, 0.0);
	vec3 w = pow(abs(up), vec3(4.0));
	w /= w.x + w.y + w.z;
	float away = length(VERTEX);
	vec3 bump = waves(wpos, w, 0.071, vec2(TIME * 0.016, TIME * 0.010)) * 0.8;
#ifndef SIMPLE
	bump += waves(wpos, w, 0.0193, vec2(-TIME * 0.009, TIME * 0.011)) * 1.3;
	bump += waves(wpos, w, 0.29, vec2(TIME * 0.04, -TIME * 0.027)) * 0.4 * smoothstep(60.0, 5.0, away);
#endif
	bump -= up * dot(bump, up);
	vec3 n = normalize(up + bump * mix(0.42, 0.12, smoothstep(20.0, 500.0, away)));
	vec3 shallow = paint(vec3(0.16, 0.76, 0.70));
	vec3 deep = paint(vec3(0.02, 0.30, 0.42));
	shallow = mix(shallow, deep * 0.6, murk);
	deep *= 1.0 - 0.6 * murk;
	if (!FRONT_FACING) {
		// Seen from below
		ALBEDO = mix(deep, shallow, 0.6);
		ALPHA = 0.55;
		ROUGHNESS = 0.3;
		NORMAL = normalize((VIEW_MATRIX * vec4(-n, 0.0)).xyz);
	} else {
#ifdef SIMPLE
		float thick = 3.5;
		float foam = 0.0;
#else
		float raw = texture(depth_tex, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
		float ray = max(-behind.z / behind.w + VERTEX.z, 0.0) * away / max(-VERTEX.z, 0.01);
		vec3 upview = (VIEW_MATRIX * vec4(up, 0.0)).xyz;
		float steep = max(abs(dot(VIEW, upview)), 0.03);
		float thick = ray * mix(steep, 1.0, 0.35);
		float deepness = ray * steep;
		float swell = sin(TIME * 0.8 + dot(bump, vec3(9.0))) * 0.5 + 0.5;
		float lace = texture(wave_tex, vec2(dot(wpos, vec3(0.13, 0.05, 0.11)), dot(wpos, vec3(-0.06, 0.12, 0.09))) + bump.xy * 0.12).a;
		float line = 1.0 - smoothstep(0.02, 0.06 + 0.22 * swell * lace + 0.10 * lace, deepness);
		float foam = clamp(line * 0.85 + (1.0 - smoothstep(0.15, 1.1, deepness)) * smoothstep(0.30, 0.75, lace) * 0.75, 0.0, 1.0) * smoothstep(160.0, 60.0, away);
#endif
		float tint = 1.0 - exp(-thick * 0.22);
		ALBEDO = mix(mix(shallow, deep, tint), vec3(0.93, 0.96, 0.94), foam);
		ALPHA = clamp(mix(1.0 - exp(-thick * 0.62), 1.0, foam * 0.85) + pow(1.0 - max(dot(VIEW, normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz)), 0.0), 5.0) * 0.5, 0.0, 0.97);
		ALPHA = mix(ALPHA, 0.985, murk * smoothstep(0.0, 0.5, thick));
		ROUGHNESS = mix(mix(0.07, 0.22, smoothstep(50.0, 900.0, away)), 0.8, foam);
		SPECULAR = 0.5;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
