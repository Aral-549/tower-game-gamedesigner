// Hologram ad (Big Holo Fish placeholder): additive, soft slow scanlines,
// fresnel edge. No glitch flashes (eye-safe).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.478, 0.784, 1.0);
uniform float energy = 1.0;

global uniform float mood;
global uniform float neon_level;
global uniform float reduce_flicker;

void fragment() {
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float speed = mix(0.6, 0.15, reduce_flicker);
	float scan = 0.85 + 0.15 * sin(FRAGCOORD.y * 0.9 - TIME * speed * 6.0);
	float a = (0.12 + fres * 0.8) * scan * mix(0.15, 1.0, mood) * neon_level;
	ALBEDO = color.rgb * energy * a;
}
