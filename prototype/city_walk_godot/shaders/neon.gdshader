// Neon sign tube / panel: emissive (HDR, feeds glow). Eye-safe:
// - most signs are steady;
// - a few (flicker > 0.5) breathe slowly (2-4 s cycles, never below 70 %);
// - reduce_flicker = 1 keeps every sign steady.
// Dead signs when the floor is broken.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.18, 0.6, 1.0);
uniform float energy = 3.0;
uniform float seed = 0.0;
uniform float flicker = 0.0;

global uniform float mood;
global uniform float neon_level;
global uniform float reduce_flicker;
#include "res://shaders/cutaway.gdshaderinc"

varying vec3 wpos;

float hash(float x) {
	return fract(sin(x * 127.1 + 11.3) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = 0.0;
	if (view_cut(VERTEX, wpos, rim) || small_cut(VERTEX, wpos, FRAGCOORD.xy) || focus_cut(wpos)) {
		discard;
	}
	float f = 1.0;
	if (flicker > 0.5) {
		// Slow, smooth breathing: sum of two slow sines, 0.75 .. 1.0.
		float b = 0.5 + 0.25 * sin(TIME * 1.7 + seed * 6.0) + 0.25 * sin(TIME * 0.9 + seed * 2.0);
		f = mix(1.0, 0.75 + 0.25 * b, 1.0 - reduce_flicker * 0.85);
	}
	float alive = step(hash(seed * 3.3 + 1.0), mix(0.2, 1.0, mood));
	// Tube look: brighter core across the short side, painted unevenness.
	float core = 0.78 + 0.22 * sin(UV.y * 3.14159);
	core *= 0.9 + 0.1 * vh_noise(wpos.xy * 3.0 + wpos.zy * 3.0);
	float e = energy * f * alive * neon_level * core;
	float fd = focus_dim(wpos);
	// emissive: dim harder outside a room so bright signs do not clip to white
	ALBEDO = focus_grade(color.rgb * max(e, 0.05), fd) * fd;
}
