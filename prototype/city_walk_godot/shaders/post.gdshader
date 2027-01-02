// Screen post, in STYLE_BIBLE order, plus a soft painterly filter:
// 0. Kuwahara (4 quadrants, radius 2 px) blended in at low strength, so edges
//    stay but flat areas clump into paint dabs.
// 1. Grade toward the palette. (Glow = WorldEnvironment, haze = fog.)
// 2. Even, soft film grain. With reduce_flicker the grain is still (no
//    per-frame shimmer); otherwise it changes 12 times a second.
// 3. Soft vignette.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.028;
uniform float vignette = 0.38;
uniform float dusk = 0.0;
uniform float paint = 0.23;          // Kuwahara mix (v3b: a third of before, shapes stay crisp)
uniform int radius = 2;
uniform float ink = 0.7;             // v4: dark ink lines on edges, like the refs
uniform float black_out = 0.0;       // 1 = inside a small room (outside pure black)
uniform vec4 focus_rect = vec4(0.0, 0.0, 1.0, 1.0);   // room on screen (uv min, max)
uniform float focus_amt = 0.0;                         // 0 street .. 1 inside

global uniform float mood;
global uniform float reduce_flicker;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 kuwahara(vec2 uv, vec2 px) {
	vec3 m[4];
	vec3 s[4];
	for (int k = 0; k < 4; k++) {
		m[k] = vec3(0.0);
		s[k] = vec3(0.0);
	}
	float n = float((radius + 1) * (radius + 1));
	for (int j = -radius; j <= 0; j++) {
		for (int i = -radius; i <= 0; i++) {
			vec3 a = texture(screen_tex, uv + vec2(float(i), float(j)) * px).rgb;
			vec3 b = texture(screen_tex, uv + vec2(float(-i), float(j)) * px).rgb;
			vec3 c = texture(screen_tex, uv + vec2(float(i), float(-j)) * px).rgb;
			vec3 d = texture(screen_tex, uv + vec2(float(-i), float(-j)) * px).rgb;
			m[0] += a; s[0] += a * a;
			m[1] += b; s[1] += b * b;
			m[2] += c; s[2] += c * c;
			m[3] += d; s[3] += d * d;
		}
	}
	float best = 1e9;
	vec3 outc = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec3 mean = m[k] / n;
		vec3 var = abs(s[k] / n - mean * mean);
		float v = var.r + var.g + var.b;
		if (v < best) {
			best = v;
			outc = mean;
		}
	}
	return outc;
}

void fragment() {
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	// Bright emissive pixels (neon, lit windows, and their glow halo) skip the
	// paint filter, so signs stay crisp and colors never smear into each other.
	float src_l = max(src.r, max(src.g, src.b));
	float paint_m = paint * (1.0 - smoothstep(0.32, 0.6, src_l));
	vec3 c = paint_m > 0.001 ? mix(src, kuwahara(SCREEN_UV, SCREEN_PIXEL_SIZE), paint_m) : src;
	if (ink > 0.0) {
		vec3 w = vec3(0.299, 0.587, 0.114);
		vec2 px = SCREEN_PIXEL_SIZE * 1.3;
		float gx = dot(texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb - texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).rgb, w);
		float gy = dot(texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb - texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).rgb, w);
		float e = smoothstep(0.035, 0.14, length(vec2(gx, gy))) * (1.0 - smoothstep(0.4, 0.7, src_l));
		c = mix(c, vec3(0.02, 0.025, 0.07), e * ink);
	}
	if (focus_amt > 0.0) {
		// Soft blur of the world outside the room (mip blur, cheap).
		vec2 o = max(focus_rect.xy - SCREEN_UV, SCREEN_UV - focus_rect.zw);
		float m = smoothstep(0.0, 0.06, max(o.x, o.y)) * focus_amt;
		vec3 b = textureLod(screen_tex, SCREEN_UV, 3.0).rgb * 0.5
			+ textureLod(screen_tex, SCREEN_UV + vec2(0.004, 0.003), 2.5).rgb * 0.25
			+ textureLod(screen_tex, SCREEN_UV - vec2(0.004, 0.003), 2.5).rgb * 0.25;
		c = mix(c, b, m);
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// Broken floor drains color to gray.
	c = mix(vec3(l), c, mix(0.1, 1.0, mood));
	// v3 (plan doc): most of the frame near-black, light only from windows,
	// signs and lamps. Push dark mids down, let saturated neon / amber stay.
	float chroma = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	c *= mix(0.62, 1.0, smoothstep(0.04, 0.32, l));
	c = mix(vec3(l), c, 1.0 + 0.35 * smoothstep(0.05, 0.25, chroma));
	// Lift only the very deepest shadows toward Night Navy (none in a small
	// room, where outside must stay pure black).
	vec3 navy = vec3(0.043, 0.055, 0.141);
	c = c + navy * (1.0 - smoothstep(0.0, 0.12, l)) * 0.22 * (1.0 - black_out);
	c = mix(c, c * vec3(0.94, 0.95, 1.07), 0.5 * (1.0 - smoothstep(0.2, 0.7, l)));
	// Moderate contrast: soft shoulder on highlights (eye comfort).
	c = c / (1.0 + max(c - 0.75, vec3(0.0)) * 0.8);
	// Dusk: warmer lilac, less contrast.
	c = mix(c, mix(vec3(0.24, 0.19, 0.33), c, 0.82) * vec3(1.08, 0.97, 1.0), dusk);
	float t = reduce_flicker > 0.5 ? 0.0 : floor(TIME * 12.0);
	float g = hash(floor(FRAGCOORD.xy) + fract(t * 0.137) * 100.0) - 0.5;
	c += g * grain * mix(1.0, smoothstep(0.0, 0.05, l), black_out);
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * smoothstep(0.3, 0.85, length(d * vec2(1.3, 1.0)));
	COLOR = vec4(c, 1.0);
}
