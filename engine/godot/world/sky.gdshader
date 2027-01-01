shader_type sky;
// Alien sky: teal above, peach at the horizon, soft clouds and a ringed planet.
// Everything is given relative to the sky, which turns so that "up" is up for the player.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_way = vec3(0.0, 0.5, -0.86);
uniform vec3 planet_way = vec3(0.6, 0.3, 0.74);

vec3 paint(vec3 c) { return pow(c, vec3(2.2)); }

vec3 air(vec3 way) {
	float h = max(way.y, 0.0);
	vec3 c = mix(paint(vec3(0.97, 0.68, 0.55)), paint(vec3(0.52, 0.76, 0.74)), smoothstep(0.0, 0.30, h));
	c = mix(c, paint(vec3(0.10, 0.40, 0.52)), smoothstep(0.12, 0.80, h));
	float near_sun = max(dot(way, sun_way), 0.0);
	c += paint(vec3(1.0, 0.72, 0.45)) * (pow(near_sun, 6.0) * 0.22 + pow(near_sun, 90.0) * 0.55);
	return c;
}

void sky() {
	vec3 way = EYEDIR;
	vec3 c = air(way);
	if (!AT_CUBEMAP_PASS) {
		// The planet: a ball far away with a flat ring around its middle.
		vec3 middle = planet_way * 10.0;
		const float R = 2.1;
		vec3 axis = normalize(vec3(0.32, 0.88, 0.22));
		float b = dot(way, middle);
		float gap = dot(middle, middle) - b * b;
		float ball_at = 1e6;
		vec3 far = c;
		float edge = R * R - gap;
		if (b > 0.0 && edge > 0.0) {
			ball_at = b - sqrt(edge);
			vec3 n = (way * ball_at - middle) / R;
			float lat = dot(n, axis);
			float bands = texture(noise_tex, vec2(lat * 0.9, lat * 0.13 + atan(n.x, n.z) * 0.015)).r;
			vec3 body = mix(paint(vec3(0.70, 0.36, 0.36)), paint(vec3(0.96, 0.76, 0.58)), smoothstep(0.32, 0.68, bands));
			float day = smoothstep(-0.35, 0.55, dot(n, sun_way));
			far = mix(far, body * day * 1.25 + c * 0.22, 0.85 * smoothstep(0.0, 0.10, edge));
		}
		float slant = dot(way, axis);
		float t = dot(middle, axis) / slant;
		if (t > 0.0) {
			float out_there = length(way * t - middle) / R;
			float ring = smoothstep(1.32, 1.38, out_there) * (1.0 - smoothstep(2.15, 2.25, out_there));
			ring *= 0.35 + 0.65 * smoothstep(0.35, 0.62, texture(noise_tex, vec2(out_there * 0.55, 0.3)).g);
			if (t > ball_at) ring *= 1.0 - smoothstep(0.0, 0.05, edge);
			far = mix(far, paint(vec3(0.96, 0.86, 0.75)), ring * 0.72);
		}
		c = mix(c, far, smoothstep(-0.02, 0.07, way.y));
		c += vec3(1.0, 0.86, 0.66) * smoothstep(0.99955, 0.9998, dot(way, sun_way)) * 7.0;
	}
	if (way.y > 0.01) {
		vec2 uv = way.xz / (way.y + 0.16) * 0.11;
		float big = texture(noise_tex, uv).r;
		float small = texture(noise_tex, uv * 3.1 + 0.4).g;
		float fine = texture(noise_tex, uv * 9.0).b;
		float body = big * 0.62 + small * 0.27 + fine * 0.11;
		float cloud = smoothstep(0.56, 0.72, body - 0.10 * smoothstep(0.90, 0.98, dot(way, planet_way))) * smoothstep(0.01, 0.16, way.y);
		vec3 lit = mix(paint(vec3(0.80, 0.66, 0.68)), paint(vec3(1.0, 0.95, 0.88)), smoothstep(0.78, 0.56, body));
		lit += paint(vec3(1.0, 0.75, 0.5)) * pow(max(dot(way, sun_way), 0.0), 10.0) * 0.5;
		c = mix(c, lit, cloud * 0.82);
	}
	if (way.y < 0.0) c = mix(c, paint(vec3(0.52, 0.54, 0.48)), smoothstep(0.0, -0.4, way.y));
	COLOR = c;
}
