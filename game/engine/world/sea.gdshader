shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D surface : filter_linear, repeat_enable;
uniform float world_size = 1024.0;
varying vec3 at;

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float inside = step(max(abs(at.x), abs(at.z)), world_size * 0.5);
	float d = mix(30.0, -texture(surface, (at.xz + 0.5) / world_size).r, inside);
	float t = TIME;
	vec2 w = vec2(sin(at.x * 0.7 + t * 1.1) + sin(at.z * 1.3 - t * 0.9 + at.x * 0.4), cos(at.z * 0.8 + t) + cos(at.x * 1.1 + t * 1.2 - at.z * 0.3));
	float far = length(at - CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(w.x * 0.05, 1.0, w.y * 0.05) / (1.0 + vec3(far, 0.0, far) * 0.02)), 0.0)).xyz);
	vec3 c = mix(vec3(0.10, 0.52, 0.50), vec3(0.01, 0.10, 0.20), smoothstep(0.3, 11.0, d));
	float line = 0.30 + 0.22 * sin(t * 0.8 + (at.x + at.z) * 0.05);
	float foam = smoothstep(line + 0.16, line, d) * step(-0.5, d);
	ALBEDO = mix(c, vec3(0.95), foam * 0.8);
	ALPHA = max(mix(0.45, 0.93, smoothstep(0.0, 7.0, d)), foam * 0.75);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
