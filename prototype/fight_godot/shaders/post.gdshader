shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float bw = 0.0;
uniform float invert = 0.0;
uniform float split = 0.0;
uniform float lines = 0.0;
uniform vec2 focus = vec2(0.5);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float gray = 0.0;
uniform float bars = 0.0;
uniform float seed = 0.0;
uniform float ground = 0.86;
uniform float wet = 0.0;
uniform float slices = 0.0;      // the picture slips sideways in bands, like damaged footage
float h(float n) { return fract(sin(n * 91.345 + seed * 17.13) * 47453.55); }
void fragment() {
	vec2 uv = SCREEN_UV;
	if (slices > 0.01) {
		float band = floor(uv.y * 26.0 + h(3.0) * 5.0);
		uv.x += (h(band) - 0.5) * step(0.55, h(band + 40.0)) * slices * 0.09;
	}
	vec2 d = (uv - focus) * split * 0.03;
	vec3 c = vec3(texture(screen, uv + d).r, texture(screen, uv).g, texture(screen, uv - d).b);
	float dn = uv.y - ground;
	if (wet > 0.0 && dn > 0.0) {
		float w = sin(uv.y * 260.0 + seed * 0.7) * 0.0022 + sin(uv.y * 90.0 - seed * 0.4) * 0.002;
		vec3 m = texture(screen, vec2(uv.x + w * (1.0 + dn * 12.0), ground - dn * 1.25)).rgb;
		c = mix(c, c * 0.55 + m * 0.6, wet * smoothstep(0.24, 0.0, dn));
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float hot = step(0.72, c.r) * step(0.38, c.r - c.b);
	c = mix(c, vec3(l), gray * (1.0 - hot));
	if (bw > 0.5) {
		float v = step(0.40, l);
		v = mix(v, 1.0 - v, invert);
		c = mix(mix(vec3(0.05, 0.06, 0.1), vec3(1.0), v), vec3(1.0, 0.45, 0.08), hot);
	}
	vec2 q = (uv - focus) * vec2(1.78, 1.0);
	float ang = atan(q.y, q.x) * 22.0;
	float cell = floor(ang);
	float ray = step(0.72, h(cell)) * smoothstep(0.5, 0.15, abs(fract(ang) - 0.5));
	float reach = 0.42 + 0.35 * h(cell + 9.0);
	c = mix(c, bw > 0.5 ? vec3(0.05, 0.06, 0.1) : vec3(1.0), ray * smoothstep(reach, reach + 0.25, length(q)) * lines * 0.7);
	c = mix(c, flash.rgb, flash.a);
	c *= step(bars, uv.y) * step(bars, 1.0 - uv.y);
	COLOR = vec4(c, 1.0);
}
