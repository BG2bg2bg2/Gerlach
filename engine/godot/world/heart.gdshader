shader_type spatial;
render_mode unshaded, fog_disabled;
// The burning heart of the Earth: dark crust that drifts over molten light.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 at;

void vertex() {
	at = normalize(VERTEX);
}

void fragment() {
	vec3 w = pow(abs(at), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 drift = vec2(TIME * 0.010, TIME * 0.006);
	float a = texture(noise_tex, at.zy * 0.55 + drift).r * w.x + texture(noise_tex, at.xz * 0.55 + drift).r * w.y + texture(noise_tex, at.xy * 0.55 + drift).r * w.z;
	float b = texture(noise_tex, at.zy * 1.7 - drift * 2.0).g * w.x + texture(noise_tex, at.xz * 1.7 - drift * 2.0).g * w.y + texture(noise_tex, at.xy * 1.7 - drift * 2.0).g * w.z;
	float crust = smoothstep(0.46, 0.62, a * 0.65 + b * 0.35);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.0);
	vec3 hot = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.86, 0.55), smoothstep(0.50, 0.34, a));
	ALBEDO = mix(hot * 3.2, vec3(0.55, 0.10, 0.02), crust * 0.85) + vec3(1.0, 0.35, 0.08) * rim * 1.4;
}
