shader_type canvas_item;
uniform vec2 view_m = vec2(39.0, 22.0);
uniform vec2 cam_m;                  // camera centre in screen metres, so flakes stay in the world
uniform float amount = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }
void fragment() {
	vec2 m = (UV - 0.5) * view_m; 
	float a = 0.0;
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float size = 1.0 + fi * 0.85;                 // metres between flakes
		float sp = 1.1 + fi * 0.75;
		vec2 p = m * vec2(1.0, 1.0) + vec2(cam_m.x, -cam_m.y) * (1.0 + fi * 0.06);
		p += vec2(TIME * (0.55 + fi * 0.3) + sin(TIME * 0.5 + p.y * 0.4 + fi) * 0.35, -TIME * sp);
		p += vec2(fi * 3.7, fi * 9.1);
		vec2 c = floor(p / size);
		vec2 f = p / size - c;
		float r = h(c + fi * 17.0);
		vec2 o = vec2(0.2 + 0.6 * r, 0.2 + 0.6 * h(c + 5.0));
		float rad = (0.022 + 0.018 * fi * (0.4 + r)) / size;
		float on = step(1.0 - 0.75 * amount, h(c + 11.0));
		a += on * smoothstep(rad, rad * 0.35, length((f - o) * vec2(1.0, 0.8))) * (0.75 - fi * 0.1);
	}
	COLOR = vec4(0.86, 0.92, 1.0, min(a, 0.85));
}
