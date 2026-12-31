shader_type canvas_item;
render_mode unshaded;
// Lights a whole fighter as one shape, so the neon edge follows the outline and not every joint.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 ambient : source_color = vec3(0.5, 0.52, 0.78);
uniform vec3 left_col : source_color = vec3(0.18, 0.9, 0.94);
uniform vec3 right_col : source_color = vec3(1.0, 0.18, 0.6);
uniform vec3 core_col : source_color = vec3(1.0, 0.55, 0.2);
uniform vec3 spark_col : source_color = vec3(1.0, 0.85, 0.6);
uniform vec2 core = vec2(0.5);
uniform vec2 spark = vec2(0.5);
uniform float core_power = 0.0;
uniform float spark_power = 0.0;
uniform float ground = 0.8;
uniform float zoom = 0.62;
float al(vec2 uv) { return textureLod(screen, uv, 0.0).a; }
void fragment() {
	vec2 px = vec2(0.5625, 1.0) / 720.0 * zoom;
	vec4 c = textureLod(screen, SCREEN_UV, 0.0);
	if (c.a > 0.001) c.rgb /= c.a;
	float hi = max(c.r, max(c.g, c.b));
	float emit = smoothstep(0.5, 0.68, hi - min(c.r, min(c.g, c.b)));
	float feet = smoothstep(0.35, 0.0, ground - SCREEN_UV.y);
	vec3 o = c.rgb * ambient * mix(1.1, 0.84, feet);
	o += vec3(0.30, 0.42, 0.62) * feet * 0.10;
	float r1 = c.a - al(SCREEN_UV + vec2(5.0, -2.5) * px); float r2 = c.a - al(SCREEN_UV + vec2(17.0, -7.0) * px);
	float l1 = c.a - al(SCREEN_UV + vec2(-5.0, -2.5) * px); float l2 = c.a - al(SCREEN_UV + vec2(-17.0, -7.0) * px);
	o += right_col * (max(r1, 0.0) * 0.34 + max(r2, 0.0) * (0.03 + 0.62 * hi));
	o += left_col * (max(l1, 0.0) * 0.28 + max(l2, 0.0) * (0.03 + 0.5 * hi));
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float d = length((SCREEN_UV - core) * asp) / zoom;
	o += core_col * (0.05 + c.rgb * 0.9) * core_power * exp(-d * d * 34.0);
	float e = length((SCREEN_UV - spark) * asp) / zoom;
	o += spark_col * (0.04 + c.rgb * 0.6) * spark_power * exp(-e * e * 14.0);
	o = mix(o, c.rgb * 1.1, emit);
	COLOR = vec4(o * c.a, c.a) * vec4(COLOR.rgb * COLOR.a, COLOR.a);
	if (COLOR.a > 0.001) COLOR.rgb /= COLOR.a;
}
