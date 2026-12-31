// Shared: read the painted city (3x2 window of 2048 px cells) at a world point.
uniform sampler2D c00 : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D c10 : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D c20 : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D c01 : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D c11 : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D c21 : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 cam_right;
uniform vec3 cam_up;
uniform vec3 cam_back;
uniform vec2 left_top;
uniform vec2 px_per_m;
uniform float cell = 2048.0;
uniform vec2 win_origin;

vec3 paint_at(vec3 wp, float lod) {
	vec2 s = vec2(dot(wp, cam_right), dot(wp, cam_up));
	vec2 g = vec2(s.x - left_top.x, left_top.y - s.y) * px_per_m / cell;
	vec2 ci = floor(g) - win_origin;
	vec2 uv = fract(g);
	if (ci.y == 0.0) {
		if (ci.x == 0.0) return textureLod(c00, uv, lod).rgb;
		if (ci.x == 1.0) return textureLod(c10, uv, lod).rgb;
		if (ci.x == 2.0) return textureLod(c20, uv, lod).rgb;
	} else if (ci.y == 1.0) {
		if (ci.x == 0.0) return textureLod(c01, uv, lod).rgb;
		if (ci.x == 1.0) return textureLod(c11, uv, lod).rgb;
		if (ci.x == 2.0) return textureLod(c21, uv, lod).rgb;
	}
	return vec3(0.05, 0.07, 0.14);
}
float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float lum(vec3 c) { return dot(c, vec3(0.3, 0.55, 0.15)); }

// flying cars shine down ahead of them: xyz + strength, and direction
uniform vec4 lamp_pos[12];
uniform vec4 lamp_dir[12];
uniform int lamp_n = 0;
vec3 headlights(vec3 wp, vec3 n) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < lamp_n; i++) {
		vec3 rel = wp - lamp_pos[i].xyz;
		float f = dot(rel, lamp_dir[i].xyz);
		if (f < 0.0 || f > 22.0) continue;
		float side = length(rel - lamp_dir[i].xyz * f);
		float cone = smoothstep(0.7 + f * 0.30, 0.2 + f * 0.12, side);
		float face = max(dot(n, -normalize(rel + vec3(0.0, -0.9, 0.0))), 0.0);
		sum += vec3(1.0, 0.8, 0.5) * cone * exp(-f * 0.085) * smoothstep(0.0, 1.2, f) * (0.35 + face) * lamp_pos[i].w;
	}
	return sum;
}
