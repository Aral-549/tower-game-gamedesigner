shader_type canvas_item;
render_mode unshaded;
// A whole fighter as one flat shape (scan = 0) or as a projected copy made of lines (scan = 1).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 col : source_color = vec4(0.02, 0.03, 0.06, 1.0);
uniform float scan = 0.0;
uniform float tear = 0.0;      // the copy slides apart in bands
uniform float t = 0.0;
float h(float n) { return fract(sin(n * 78.233) * 43758.5453); }
void fragment() {
	float row = floor(SCREEN_UV.y / SCREEN_PIXEL_SIZE.y / 3.0);
	float band = floor(SCREEN_UV.y * 34.0);
	vec2 uv = SCREEN_UV + vec2((h(band) - 0.5) * tear * 0.22 + (h(row + floor(t)) - 0.5) * 0.0025 * scan, 0.0);
	vec4 c = textureLod(screen_texture, uv, 0.0);
	if (c.a > 0.0001) c.rgb /= c.a;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 holo = col.rgb * (0.30 + 1.1 * l) * (0.62 + 0.38 * step(0.5, fract(row * 0.5 + 0.01)));
	COLOR = vec4(mix(col.rgb, holo, scan), c.a * col.a * (1.0 - tear));
}
