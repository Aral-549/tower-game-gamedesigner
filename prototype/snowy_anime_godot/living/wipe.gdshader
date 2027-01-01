shader_type canvas_item;
// A screenful of brush strokes. cover 0 -> 1: ink sweeps in from the left; gone 0 -> 1: it dries off the same way.
uniform float cover = 0.0;
uniform float gone = 0.0;
uniform vec3 ink = vec3(0.035, 0.04, 0.075);
uniform vec3 light = vec3(0.24, 0.93, 1.0);
uniform float aspect = 1.7778;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }      // no sin: it gave seams between cells
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
// how far past the brush this point is, > 0 = painted
float front(vec2 p, float t, float sd) {
	float y = p.y + p.x * 0.10 + 0.012 * sin(p.x * 9.0 + sd);
	float row = floor(y * 8.0);
	float late = 0.30 * h(vec2(row, sd));
	float bristle = (vn(vec2(p.x * 5.0, y * 150.0 + sd * 7.0)) - 0.5) * 0.16 + (vn(vec2(p.x * 2.0, y * 34.0)) - 0.5) * 0.10;
	return t * 1.75 - late - 0.14 - p.x + bristle;      // all points are past 0 at t = 1, none at t = 0
}
void fragment() {
	float a = cover >= 1.0 ? 1.0 : cover <= 0.0 ? 0.0 : smoothstep(0.0, 0.006, front(UV, cover, 1.0));
	float edge = cover >= 1.0 || cover <= 0.0 ? 0.0 : a * smoothstep(0.05, 0.0, front(UV, cover, 1.0));
	if (gone > 0.0) {
		float f = front(UV, gone, 5.0);
		a *= 1.0 - smoothstep(0.0, 0.006, f);
		edge = a * smoothstep(-0.05, 0.0, f);
		if (gone >= 1.0) a = 0.0;
	}
	COLOR = vec4(mix(ink, light, edge * 0.55), a);
}
