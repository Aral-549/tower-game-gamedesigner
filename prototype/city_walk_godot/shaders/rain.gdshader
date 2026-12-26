// Calm screen-space rain (eye-safe):
// - few, 1 px thin, low-contrast, slightly slanted streaks;
// - mostly toward the screen edges, a clear circle around the player;
// - long streaks moving at a steady speed, so nothing strobes.
// amount: 0 off, 0.5 light, 1 heavy.
shader_type canvas_item;

uniform float amount = 0.5;
uniform vec2 player_uv = vec2(0.5, 0.5);
uniform float clear_radius = 0.2;     // fraction of screen height
uniform float slant = 0.16;
uniform vec4 tint : source_color = vec4(0.72, 0.78, 0.92, 1.0);

float hash(float x) {
	return fract(sin(x * 91.345 + 3.1) * 47453.5453);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / res.y;
	vec2 p = vec2(UV.x * aspect, UV.y);
	float density = mix(0.1, 0.32, clamp(amount * 2.0 - 1.0, 0.0, 1.0)) * step(0.01, amount);
	float total = 0.0;
	for (int l = 0; l < 3; l++) {
		float fl = float(l);
		float cols = 55.0 + fl * 35.0;
		float qx = (p.x + p.y * slant) * cols;
		float ci = floor(qx);
		float r = hash(ci + fl * 91.7);
		if (r > density) {
			continue;
		}
		float speed = 0.55 + 0.35 * hash(ci * 1.7 + fl * 5.0) + fl * 0.12;
		float len = 0.07 + 0.05 * hash(ci * 2.3 + fl);
		float y = fract(p.y * 0.8 + hash(ci * 3.9 + fl) - TIME * speed);
		float along = y / len;
		float s = step(along, 1.0) * smoothstep(0.0, 0.35, along) * (1.0 - smoothstep(0.6, 1.0, along));
		float px_per_col = res.y / cols;
		float dx = abs(fract(qx) - 0.5) * px_per_col;
		float w = 1.0 - smoothstep(0.35, 1.1, dx);
		total += s * w * (0.55 + 0.25 * fl);
	}
	vec2 dp = (UV - player_uv) * vec2(aspect, 1.0);
	float clear = smoothstep(clear_radius, clear_radius * 2.3, length(dp));
	vec2 e = abs(UV - 0.5) * 2.0;
	float edge = mix(0.3, 1.0, smoothstep(0.35, 0.95, max(e.x, e.y)));
	float a = clamp(total, 0.0, 1.0) * clear * edge * mix(0.12, 0.2, amount);
	COLOR = vec4(tint.rgb, a);
}
