shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.05, 0.06, 0.12, 1.0);
uniform vec4 win_color : source_color = vec4(1.0, 0.7, 0.35, 1.0);
uniform float density = 0.45;
uniform float floor_h = 3.4;
uniform float col_w = 2.8;
varying vec3 wpos;
varying vec3 wnrm;
float hsh(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.85;
	if (abs(wnrm.y) < 0.5) {
		bool xw = abs(wnrm.x) > 0.5;
		float u = xw ? wpos.z : wpos.x;
		float o = xw ? floor(wpos.x) : floor(wpos.z);
		vec2 cell = vec2(floor(u / col_w), floor(wpos.y / floor_h));
		vec2 f = vec2(fract(u / col_w), fract(wpos.y / floor_h));
		float on = step(hsh(cell + vec2(o, o * 0.37)), density);
		float inside = step(0.2, f.x) * step(f.x, 0.8) * step(0.25, f.y) * step(f.y, 0.75);
		EMISSION = win_color.rgb * on * inside * 1.4;
	}
}
