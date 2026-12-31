shader_type sky;
uniform vec3 fog_c : source_color = vec3(0.10, 0.10, 0.22);
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void sky() {
	float y = EYEDIR.y;
	vec3 top = vec3(0.006, 0.010, 0.040);
	vec3 col = mix(fog_c, top, smoothstep(0.0, 0.55, y));
	float az = atan(EYEDIR.x, EYEDIR.z);
	col += mix(vec3(0.20, 0.03, 0.20), vec3(0.02, 0.14, 0.22), 0.5 + 0.5 * sin(az * 2.0)) * exp(-max(y, 0.0) * 9.0) * smoothstep(-0.10, 0.04, y);
	if (y > 0.02) {
		vec2 p = EYEDIR.xz / (y + 0.18);
		float c = vn(p * 1.1 + TIME * 0.012) * 0.6 + vn(p * 2.7 - TIME * 0.01) * 0.3 + vn(p * 6.0) * 0.1;
		float m = acos(clamp(dot(EYEDIR, normalize(vec3(0.62, 0.36, -0.70))), -1.0, 1.0));
		float cloud = smoothstep(0.42, 0.62, c);
		col += vec3(0.62, 0.72, 0.95) * smoothstep(0.082, 0.079, m) * (1.0 - cloud * 0.75) + vec3(0.10, 0.14, 0.26) * exp(-m * 5.0);
		col = mix(col, vec3(0.035, 0.045, 0.11) + vec3(0.10, 0.12, 0.22) * exp(-m * 2.5) + vec3(0.06, 0.02, 0.08) * exp(-y * 5.0), cloud * 0.8 * smoothstep(0.02, 0.2, y));
	}
	COLOR = col;
}
