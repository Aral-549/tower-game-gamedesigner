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
// keep the brushwork's light and dark, change what colour the wall is; windows, neon and its glow keep theirs
vec3 dyed(vec3 col, vec3 wall) {
	float L = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 mine = pow(wall, vec3(1.9));
	vec3 as_mine = mine / (dot(mine, vec3(0.3, 0.55, 0.15)) + 0.02) * (L * 1.65 + 0.010);
	float lit = smoothstep(0.16, 0.34, L);
	float hi = max(col.r, max(col.g, col.b)); float lo = min(col.r, min(col.g, col.b));
	float neon = smoothstep(0.10, 0.24, hi - lo) * step(col.r * 0.55, col.b);      // pink, violet, cyan glow on it
	return mix(col, as_mine, 0.85 * (1.0 - lit) * (1.0 - neon));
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

// ---- volume light (same idea as the fight's lit.gdshader): the flat paint gets depth, and lamps move over it ----
uniform float relief = 0.0;          // 0 = the old flat look
uniform vec4 moth = vec4(0.0);       // Moth, the hero's little lamp: place + strength
const vec3 MOON = vec3(-0.250, 0.801, 0.551);
// brushwork as bumps: bright strokes stand out, ink lines sink in
vec3 paint_normal(vec3 wp, vec3 n, float k) {
	float e = 0.035;
	float dx = lum(paint_at(wp + cam_right * e, 1.0)) - lum(paint_at(wp - cam_right * e, 1.0));
	float dy = lum(paint_at(wp + cam_up * e, 1.0)) - lum(paint_at(wp - cam_up * e, 1.0));
	vec2 g = clamp(vec2(dx, dy) * k, -0.9, 0.9);
	return normalize(n - cam_right * g.x - cam_up * g.y);
}
// where the painted neon around this point shines from (direction * strength) and its colour
void neon_near(vec3 wp, out vec3 dir, out vec3 tone) {
	vec3 r = paint_at(wp + cam_right * 1.6, 5.0); vec3 l = paint_at(wp - cam_right * 1.6, 5.0);
	vec3 u = paint_at(wp + cam_up * 1.6, 5.0);    vec3 d = paint_at(wp - cam_up * 1.6, 5.0);
	// only colour counts as neon: grey walls and white snow give no light
	r -= min(r.r, min(r.g, r.b)); l -= min(l.r, min(l.g, l.b)); u -= min(u.r, min(u.g, u.b)); d -= min(d.r, min(d.g, d.b));
	dir = cam_right * (lum(r) - lum(l)) + cam_up * (lum(u) - lum(d));
	vec3 s = (r + l + u + d) * 0.25;
	tone = s / (max(s.r, max(s.g, s.b)) + 0.08);
}
uniform vec4 heat[6];                // lit street heaters near the picture: place + strength
uniform int heat_n = 0;
vec3 moth_light(vec3 wp, vec3 n) {
	vec3 to = moth.xyz - wp;
	float d2 = dot(to, to);
	float face = clamp(dot(n, to / sqrt(d2 + 0.01)) * 0.85 + 0.15, 0.0, 1.0);
	vec3 warm = vec3(0.0);
	for (int i = 0; i < heat_n; i++) {
		vec3 r = heat[i].xyz - wp;
		float q = dot(r, r);
		float fc = clamp(dot(n, r / sqrt(q + 0.01)) * 0.8 + 0.2, 0.0, 1.0);
		warm += vec3(1.0, 0.46, 0.12) * heat[i].w * fc * smoothstep(90.0, 4.0, q) * 9.0 / (1.0 + q * 0.28);
	}
	return warm + vec3(1.0, 0.50, 0.14) * moth.w * face * smoothstep(49.0, 4.0, d2) * 6.0 / (1.0 + d2 * 0.40);
}
