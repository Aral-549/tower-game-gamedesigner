shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix, cull_disabled;
// flat marks on the ground. INSTANCE_CUSTOM: x = kind (0 shadow, 1 footprint, 2 door glow, 3 slide), y = birth time
uniform float now;
varying vec4 cu;
void vertex() { cu = INSTANCE_CUSTOM; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (cu.x < 0.5) {
		// cu.y = height of what casts it (0 = on the ground): softer when high, with the engines' light round it
		float h = clamp(cu.y, 0.0, 1.0);
		float s = smoothstep(1.0, 0.35, d);
		if (cu.z > 0.5) {
			float core = smoothstep(0.80, 0.42 - 0.2 * h, d);
			float halo = smoothstep(1.0, 0.55, d) * (1.0 - core);
			ALBEDO = mix(vec3(0.0, 0.004, 0.02), vec3(0.16, 0.62, 0.85), halo * 0.9);
			ALPHA = core * (0.80 - 0.22 * h) + halo * 0.30;
		} else { ALBEDO = vec3(0.01, 0.015, 0.05); ALPHA = 0.5 * s; }
	}
	else if (cu.x < 1.5) {
		float age = (now - cu.y) / 20.0;
		float sole = smoothstep(1.0, 0.75, length(p * vec2(1.0, 1.0)));
		ALBEDO = vec3(0.06, 0.10, 0.26); ALPHA = 0.55 * sole * clamp(1.0 - age, 0.0, 1.0);
	} else if (cu.x < 2.5) { ALBEDO = vec3(1.0, 0.66, 0.30); ALPHA = 0.42 * smoothstep(1.0, 0.0, d) * (0.85 + 0.15 * sin(now * 2.0)); }
	else if (cu.x > 3.5) {          // warm light of a street heater or lamp; cu.y = how warm
		float f = 1.0 - smoothstep(0.0, 1.0, d);
		ALBEDO = mix(vec3(1.0, 0.36, 0.08), vec3(1.0, 0.66, 0.28), f); ALPHA = 0.50 * f * sqrt(f) * cu.y;
	}
	else { float age = (now - cu.y) / 6.0; ALBEDO = vec3(0.65, 0.8, 1.0); ALPHA = 0.35 * smoothstep(1.0, 0.5, abs(p.x)) * clamp(1.0 - age, 0.0, 1.0); }
}
