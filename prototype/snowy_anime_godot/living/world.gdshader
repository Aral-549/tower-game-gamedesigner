shader_type spatial;
render_mode unshaded, cull_disabled;
#include "paint.gdshaderinc"
#include "mats.gdshaderinc"
// COLOR.rgb = the plain colour of the hidden 3D, COLOR.a: 0 plain, 0.2 water, 0.5 snow, 1 glowing (windows, signs)
uniform sampler2D front : filter_nearest, repeat_disable;   // nearest-surface distance, no hole
uniform vec3 hero;
uniform float hole = 0.0;            // 0..1, opens when a building hides the hero
uniform float hole_r = 4.2;
uniform float snow_lock = 0.6;       // how strongly real snow is laid over the paint
varying vec3 wp;
varying vec3 wn;
varying float own;                   // 1 = this building has its own colour (COLOR.rgb)
uniform float dye = 1.0;
void vertex() {
	if (COLOR.a > 0.3 && COLOR.a < 0.7) VERTEX.y += 0.03;      // snow lies on top of the roof, they must not share one height
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = CUSTOM1.z;
}
void fragment() {
	vec3 n = wn;
	bool snow = COLOR.a > 0.3 && COLOR.a < 0.7;
	bool glow = COLOR.a >= 0.7;
	float depth_here = dot(wp - hero, cam_back);
	vec2 sp = vec2(dot(wp - hero, cam_right), dot(wp - hero, cam_up) - 0.8);
	float d = length(sp * vec2(1.0, 1.15));
	float edge = hole_r * hole + (vnoise(sp * 1.1) - 0.5) * 0.5;
	if (hole > 0.01 && d < edge && depth_here > 1.0 && wp.y > 0.35) discard;
	vec2 fr = texture(front, SCREEN_UV).rg;
	float front_d = (fr.r - fr.g) * 128.0;
	bool covered = hole > 0.01 && d < edge + 0.3 && front_d > depth_here + 0.5;
	vec3 soft = paint_at(wp, 6.0);
	vec3 col;
	float up = smoothstep(0.55, 0.8, n.y);
	if (covered) {
		// the painting only holds the wall in front, so the street behind is drawn from the plain 3D
		float shade = 0.55 + 0.45 * up + 0.12 * (vnoise(wp.xz * 1.7) - 0.5);
		col = pow(COLOR.rgb, vec3(1.7)) * vec3(0.50, 0.60, 0.95) * shade * 0.62 + soft * 0.18;
		float ml = snow ? 10.0 : (abs(n.y) > 0.5 ? (wp.y < 0.3 ? 9.0 : 7.0) : (COLOR.r > COLOR.b * 1.15 ? 8.0 : 7.0));
		vec3 wr = vec3((wp.x - wp.z) * 0.7071, wp.y, (wp.x + wp.z) * 0.7071);
		vec3 tx = clamp(mat_at(abs(n.y) > 0.5 ? wp : wr, abs(n.y) > 0.5 ? vec3(0, 1, 0) : (n.x * n.z < 0.0 ? vec3(0, 0, 1) : vec3(1, 0, 0)), ml, 0.0), 0.0, 1.8);
		if (!glow) col *= tx;
		if (abs(n.y) < 0.5) col *= mix(0.55, 1.05, smoothstep(0.0, 6.0, wp.y));
		if (glow) col = COLOR.rgb;
	} else {
		col = paint_at(wp, 0.0);
		if (own * dye > 0.5) {
			// keep the brushwork's light and dark, change what colour the wall is; windows, neon and its glow keep theirs
			float L = lum(col);
			vec3 mine = pow(COLOR.rgb, vec3(1.9));
			vec3 as_mine = mine / (lum(mine) + 0.02) * (L * 1.65 + 0.010);
			float lit = smoothstep(0.16, 0.34, L);
			float hi = max(col.r, max(col.g, col.b)); float lo = min(col.r, min(col.g, col.b));
			float neon = smoothstep(0.10, 0.24, hi - lo) * step(col.r * 0.55, col.b);      // pink, violet, cyan glow on it
			col = mix(col, as_mine, 0.85 * (1.0 - lit) * (1.0 - neon));
		}
		if (up > 0.5 && !glow && COLOR.a < 0.1 && wp.y < 0.3) {      // asphalt grain on the streets
			vec3 tx = clamp(mat_at(wp, vec3(0, 1, 0), 9.0, 0.0), 0.0, 1.8);
			col *= mix(vec3(1.0), tx, 0.55);
		}
	}
	if (snow && !covered) col = mix(col, col * vec3(0.66, 0.76, 0.98), smoothstep(0.30, 0.75, lum(col)));   // night snow, not paper white
	if (snow && up > 0.0) {
		float drift = vnoise(wp.xz * 0.55) * 0.6 + vnoise(wp.xz * 2.1) * 0.3 + vnoise(wp.xz * 7.0) * 0.1;
		vec3 base = mix(vec3(0.16, 0.23, 0.46), vec3(0.50, 0.62, 0.86), smoothstep(0.25, 0.75, drift));
		vec3 tint = soft / (lum(soft) + 0.12);
		vec3 sn = base * mix(vec3(1.0), tint, 0.45) * (0.55 + 1.5 * lum(soft)) + soft * 0.35;
		float glint = step(0.9965, hash2(floor(wp.xz * 14.0))) * step(0.6, fract(TIME * 0.35 + hash2(floor(wp.xz * 14.0) + 3.0)));
		sn += glint * 0.35;
		if (covered) sn *= 1.35 * mix(vec3(1.0), mat_at(wp, vec3(0, 1, 0), 10.0, 0.0), 0.9);
		float k = covered ? 0.85 : snow_lock * (1.0 - smoothstep(0.16, 0.45, lum(col)));   // where the paint has its own snow, keep it
		col = mix(col, max(sn, col * 0.75), k * up);
	}
	if (COLOR.a > 0.15 && COLOR.a < 0.3) {
		// the bay: dark moving water with ice at the shore light, not whatever the painter guessed
		vec2 q = vec2(dot(wp, cam_right), dot(wp, cam_up) * 1.7);
		float a = vnoise(q * vec2(0.35, 1.1) + vec2(TIME * 0.12, TIME * 0.22));
		float b = vnoise(q * vec2(0.8, 2.6) - vec2(TIME * 0.17, -TIME * 0.12));
		float line = smoothstep(0.045, 0.0, abs(a * 0.6 + b * 0.4 - 0.52));
		vec3 far = paint_at(wp + vec3(0.0, 5.0 + a * 1.5, 0.0), 4.0);
		col = mix(vec3(0.006, 0.020, 0.050), vec3(0.014, 0.050, 0.090), a) + far * 0.28 * (0.4 + b) + line * vec3(0.05, 0.13, 0.20);
	}
	if (glow) {
		float id = hash2(floor(wp.xz / 3.0) + floor(wp.y / 2.7) * 7.0);
		float f = 1.0;
		if (id > 0.93) f = 0.35 + 0.65 * step(0.32, hash2(vec2(floor(TIME * 11.0), id * 91.0)));
		else if (id > 0.7) f = 0.88 + 0.12 * sin(TIME * (1.0 + id * 2.0) + id * 40.0);
		col *= 1.25 * f;
	}
	vec3 bn = n;
	if (relief > 0.0) {
		bool water = COLOR.a > 0.15 && COLOR.a < 0.3;
		if (!covered && !water) {
			bn = paint_normal(wp, n, snow ? 2.2 : 4.0);
			float matte = 1.0 - smoothstep(0.45, 0.85, lum(col));      // neon and lit windows shine by themselves
			float turn = dot(bn, MOON) - dot(n, MOON);
			float side = 0.70 + 0.16 * dot(n, MOON);                   // roofs catch the sky, walls fall away
			vec3 nd; vec3 nt;
			neon_near(wp, nd, nt);
			float spill = min(max(dot(bn, nd), 0.0) * 2.4 + length(nd) * 0.7, 0.8);
			col *= mix(1.0, side * (1.0 + clamp(turn, -0.5, 0.7) * 0.75), relief * matte);
			col += nt * spill * (0.035 + 0.8 * lum(col)) * (1.0 - smoothstep(0.15, 0.50, lum(col))) * relief * matte;
		}
		float base = lum(soft) + 0.10;
		vec3 skin = clamp(col / base, 0.0, 1.6) * 0.20 + 0.04;             // the surface's own colour, without its painted light
		col += moth_light(wp, bn) * skin * relief * (glow ? 0.25 : 1.0);
	}
	vec3 hl = headlights(wp, bn);
	col += hl * (0.18 + 1.1 * lum(col)) * (snow ? 1.25 : 0.9);
	if (hole > 0.01) {
		float ring = smoothstep(0.16, 0.0, abs(d - edge)) * step(1.0, depth_here) * step(0.35, wp.y);
		col = mix(col, vec3(0.02, 0.03, 0.07), ring);
	}
	ALBEDO = col;
}
