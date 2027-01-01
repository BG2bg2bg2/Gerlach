shader_type spatial;
// Loose rocks: the same stone as the ground, with moss on top, and shiny metal where the model says so.
uniform sampler2D rock_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
varying vec3 wnormal;
varying float ore;
varying vec3 ore_color;

vec3 paint(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ore = UV2.y;
	ore_color = paint(vec3(UV, UV2.x));
}

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 up = normalize(wpos);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 x = texture(rock_tex, wpos.zy * 0.30);
	vec4 y = texture(rock_tex, wpos.xz * 0.30);
	vec4 z = texture(rock_tex, wpos.xy * 0.30);
	float height = x.r * w.x + y.r * w.y + z.r * w.z;
	float specks = x.a * w.x + y.a * w.y + z.a * w.z;
	vec3 bump = vec3(0.0, x.b - 0.5, x.g - 0.5) * w.x + vec3(y.g - 0.5, 0.0, y.b - 0.5) * w.y + vec3(z.g - 0.5, z.b - 0.5, 0.0) * w.z;
	vec4 patches = texture(noise_tex, wpos.zy * 0.06) * w.x + texture(noise_tex, wpos.xz * 0.06) * w.y + texture(noise_tex, wpos.xy * 0.06) * w.z;
	float fine = texture(noise_tex, wpos.zy * 0.9).b * w.x + texture(noise_tex, wpos.xz * 0.9).b * w.y + texture(noise_tex, wpos.xy * 0.9).b * w.z;
	vec3 c = paint(COLOR.rgb);
	c *= mix(vec3(0.82, 0.84, 0.92), vec3(1.14, 1.05, 0.94), smoothstep(0.3, 0.7, patches.r));
	c *= 0.42 + 0.95 * height + 0.22 * (specks - 0.5);
	// The ore breaks through the stone in ragged spots, with a stained edge around them
	float through = ore + (fine - 0.5) * 1.5 + (specks - 0.5) * 0.5;
	float metal = smoothstep(0.50, 0.58, through) * smoothstep(0.02, 0.12, ore);
	c = mix(c, ore_color * 0.45, smoothstep(0.15, 0.50, through) * smoothstep(0.0, 0.3, ore) * 0.6);
	float moss = smoothstep(0.52, 0.80, dot(n, up) * 0.75 + (patches.g - 0.5) * 1.3 + (1.0 - height) * 0.25) * (1.0 - smoothstep(0.0, 0.35, ore));
	c = mix(c, mix(paint(vec3(0.30, 0.44, 0.22)), paint(vec3(0.50, 0.58, 0.28)), specks) * (0.7 + 0.5 * height), moss * 0.85);
	ALBEDO = mix(c, ore_color * (0.7 + 0.6 * height), metal);
	METALLIC = 0.6 * metal;
	ROUGHNESS = mix(0.9, 0.34 + 0.2 * specks, metal);
	SPECULAR = mix(0.3, 0.5, metal);
	bump -= n * dot(bump, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump * 1.2), 0.0)).xyz);
}
