shader_type canvas_item;
render_mode unshaded;
// The workshop when its battery is gone: the radiator is dark iron, the room is blue, Moth is the only warm light.
uniform float cold = 0.0;
uniform vec2 heart = vec2(0.655, 0.47);
uniform vec2 lamp = vec2(0.5);
uniform float lamp_on = 0.0;
// the real view behind the glass, with snow falling outside (rooms.gd)
uniform float open = 0.0;
uniform sampler2D view : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D glass : filter_linear, repeat_disable;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);      // where the glass is: x, y, width, height
uniform float at = 0.5;                            // the hero's place: the view shifts a little against the frame
float rnd(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float flakes(vec2 p, float size, float fall, float sd) {
	p = p / size + vec2(sin(TIME * 0.35 + sd) * 0.6 + sd * 7.0, -TIME * fall);
	vec2 c = floor(p);
	float r = rnd(c + sd);
	vec2 o = vec2(0.25 + 0.5 * rnd(c + sd + 3.1), 0.25 + 0.5 * rnd(c + sd + 5.7));
	return step(0.76, r) * smoothstep(0.16, 0.05, length(fract(p) - o));
}
vec3 outside(vec2 uv) {
	vec2 q = (uv - area.xy) / area.zw;
	float wide = area.z * 1.7778 / area.w;           // shape of the glass against the 1.75 of the view
	vec2 k = wide > 1.75 ? vec2(1.0, 1.75 / wide) : vec2(wide / 1.75, 1.0);
	vec2 t = vec2(0.5) + (q - 0.5) * k * 0.93 + vec2((0.5 - at) * 0.05, 0.0);
	vec3 o = texture(view, t).rgb;
	vec2 p = uv * vec2(1.7778, 1.0);
	float s = flakes(p, 0.016, 2.2, 1.0) * 0.40 + flakes(p, 0.026, 2.0, 2.0) * 0.6 + flakes(p, 0.042, 1.7, 3.0) * 0.8;
	return mix(o, vec3(0.86, 0.92, 1.0), clamp(s, 0.0, 0.9));
}
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (open > 0.0) c = mix(c, outside(UV), smoothstep(0.25, 0.75, texture(glass, UV).r));
	vec2 asp = vec2(1.7778, 1.0);
	float d = length((UV - heart) * asp);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float warm = smoothstep(0.05, 0.30, c.r - c.b);
	float hot = warm * smoothstep(0.42, 0.10, d);
	vec3 n = vec3(l) * vec3(0.34, 0.54, 0.92) * (1.0 - 0.62 * warm * smoothstep(0.8, 0.1, d));
	n = mix(n, vec3(0.10, 0.13, 0.22) * (0.35 + l), hot);
	n = mix(n, c * vec3(0.55, 0.68, 0.95), 0.35 * (1.0 - hot));
	float ld = length((UV - lamp) * asp);
	n += (mix(c, vec3(l) * 0.30, hot) * 1.5 + 0.01) * vec3(1.0, 0.66, 0.32) * lamp_on * exp(-ld * ld * 22.0);
	COLOR = vec4(mix(c, n, cold), 1.0);
}
