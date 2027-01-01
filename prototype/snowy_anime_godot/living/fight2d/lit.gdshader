shader_type canvas_item;
render_mode unshaded;
// Lights a whole cut-out as one shape (from fight_godot/shaders/lit.gdshader, made to work in a window of any shape).
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 ambient : source_color = vec3(0.74, 0.74, 0.98);
uniform vec3 left_col : source_color = vec3(0.30, 0.86, 0.90);
uniform vec3 right_col : source_color = vec3(0.98, 0.42, 0.74);
uniform vec3 core_col : source_color = vec3(1.0, 0.55, 0.2);
uniform vec2 core = vec2(0.5);
uniform float core_power = 0.0;
uniform float ground = 0.8;
uniform float zoom = 0.62;
uniform vec2 lamp = vec2(0.5);
uniform vec3 lamp_col : source_color = vec3(1.0, 0.62, 0.28);
uniform float lamp_power = 0.7;
uniform float snow = 0.7;
float al(vec2 uv) { return textureLod(screen, uv, 0.0).a; }
void fragment() {
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 px = vec2(1.0 / asp.x, 1.0) / 720.0 * zoom;
	vec4 c = textureLod(screen, SCREEN_UV, 0.0);
	if (c.a > 0.001) c.rgb /= c.a;
	float hi = max(c.r, max(c.g, c.b));
	float emit = smoothstep(0.5, 0.68, hi - min(c.r, min(c.g, c.b)));
	float feet = smoothstep(0.35, 0.0, ground - SCREEN_UV.y);
	vec3 o = c.rgb * ambient * mix(1.1, 0.84, feet) + vec3(0.30, 0.42, 0.62) * feet * 0.10;
	float r1 = c.a - al(SCREEN_UV + vec2(5.0, -2.5) * px); float r2 = c.a - al(SCREEN_UV + vec2(17.0, -7.0) * px);
	float l1 = c.a - al(SCREEN_UV + vec2(-5.0, -2.5) * px); float l2 = c.a - al(SCREEN_UV + vec2(-17.0, -7.0) * px);
	o += right_col * (max(r1, 0.0) * 0.26 + max(r2, 0.0) * (0.03 + 0.5 * hi));
	o += left_col * (max(l1, 0.0) * 0.22 + max(l2, 0.0) * (0.03 + 0.4 * hi));
	float d = length((SCREEN_UV - core) * asp) / zoom;
	o += core_col * (0.05 + c.rgb * 0.9) * core_power * exp(-d * d * 34.0);
	if (c.a > 0.01) {
		vec2 g = vec2(0.0);
		for (int i = 0; i < 10; i++) {
			float a = float(i) * 0.6283; vec2 q = vec2(cos(a), sin(a));
			g -= q * (al(SCREEN_UV + q * 12.0 * px) * 0.6 + al(SCREEN_UV + q * 30.0 * px) * 0.4);
		}
		vec3 n = normalize(vec3(g * 0.63, 0.75));
		vec2 to = (lamp - SCREEN_UV) * asp / zoom; float far = length(to);
		float lit = max(dot(n, normalize(vec3(to, 0.16))), 0.0);
		o *= 0.62 + 0.62 * (0.5 - 0.5 * n.y);      // the sky lights what faces up
		o += lamp_col * (c.rgb * 1.5 + 0.05) * smoothstep(0.25, 0.75, lit) * lamp_power * exp(-far * far * 7.0);
		float top = c.a - al(SCREEN_UV + vec2(0.0, -7.0) * px);
		o = mix(o, vec3(0.80, 0.86, 1.0), snow * smoothstep(0.35, 0.9, top) * smoothstep(-0.3, -0.6, n.y));
	}
	o = mix(o, c.rgb * 1.1, emit);
	COLOR = vec4(o, c.a);
}
