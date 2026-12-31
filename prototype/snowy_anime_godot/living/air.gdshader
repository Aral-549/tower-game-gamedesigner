shader_type spatial;
render_mode unshaded, cull_disabled;
#include "paint.gdshaderinc"
#include "mats.gdshaderinc"
#include "ground.gdshaderinc"
// The same city seen from a flying car (contract sky_lane_flight_v1), wearing the same painting as the street view.
// The painting shows each house from one side only. Walls it never saw borrow from the same house's painted side;
// what is still left (deep alleys) is drawn here in the painting's own colours.
uniform sampler2DArray whole : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D near_map : filter_nearest, repeat_disable;
uniform vec2 map_m = vec2(616.0, 396.0);
uniform vec2 cells = vec2(21.0, 13.5);
uniform vec4 give_at[24];            // painted walls to borrow: middle of the bottom edge + width
uniform vec4 give_side[24];          // their direction + height
uniform int give_n = 0;
uniform float show = 0.0;            // 1 = check colours: green painted, blue borrowed, red drawn
varying vec3 tw;                     // this point after half a turn of the house
varying flat float across;
vec3 whole_at(vec3 p, float m_per_px) {
	vec2 g = vec2(dot(p, cam_right) - left_top.x, left_top.y - dot(p, cam_up)) / map_m * cells;
	if (g.x < 0.0 || g.y < 0.0 || g.x >= cells.x || g.y >= cells.y) return vec3(0.02, 0.03, 0.07);
	vec2 c = floor(g);
	float lod = max(log2(max(m_per_px, 0.0001) * px_per_m.y), 0.0);       // 0 = full size
	vec3 far = textureLod(whole, vec3(clamp(g - c, 0.0006, 0.9994), c.y * cells.x + c.x), max(lod - 1.0, 0.0)).rgb;
	vec2 w = c - win_origin;
	if (lod < 1.0 && w.x >= 0.0 && w.x <= 2.0 && w.y >= 0.0 && w.y <= 1.0) return mix(paint_at(p, lod), far, lod);
	return far;
}
bool seen(vec3 p, vec3 nn) {         // does the painting show this very point of a wall that faces nn?
	vec2 u = vec2(dot(p, cam_right) - left_top.x, left_top.y - dot(p, cam_up)) / map_m;
	if (min(u.x, u.y) < 0.0 || max(u.x, u.y) > 1.0) return false;
	vec2 size = vec2(textureSize(near_map, 0));
	vec2 t = floor(u * size);
	vec2 r = texelFetch(near_map, ivec2(t), 0).rg;
	// the picture knows the middle of its dot, not p: follow the wall's slope to there, or the answer flickers from dot to dot
	vec2 off = ((t + 0.5) / size - u) * map_m * vec2(1.0, -1.0);
	float here = dot(p, cam_back) - (dot(nn, cam_right) * off.x + dot(nn, cam_up) * off.y) / max(dot(nn, cam_back), 0.12);
	return dot(nn, cam_back) > 0.03 && abs((r.r + r.g - 64.0) * 8.0 - here) < 0.63;
}
// CUSTOM0 = place on the face (across, up, face width, face height) in metres; CUSTOM1.x = seed, .y = 1 box, 2 round, 0 other
varying vec3 wp;
varying vec3 wn;
varying vec4 fc;
varying flat vec4 sd;
void vertex() {
	VERTEX += NORMAL * fract(CUSTOM1.x * 37.7) * 0.05;      // two boxes may share one plane: a few cm apart they no longer flicker
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	fc = CUSTOM0;
	sd = CUSTOM1;
	tw = (MODEL_MATRIX * vec4(CUSTOM2.xyz, 1.0)).xyz;
	across = CUSTOM2.w;
}
float h1(float x) { return fract(sin(x * 127.1 + 3.7) * 43758.5453); }
vec3 neon_pick(float r) {
	if (r < 0.34) return vec3(1.0, 0.16, 0.52);
	if (r < 0.68) return vec3(0.10, 0.80, 1.0);
	if (r < 0.88) return vec3(1.0, 0.45, 0.10);
	return vec3(0.42, 0.24, 1.0);
}
float cut_box(vec2 p, vec2 h, float c) {      // box with cut corners; c = size of the cut
	vec2 q = abs(p) - h;
	float cut = p.x * p.y < 0.0 ? (q.x + q.y + c) * 0.7071 : -9.0;      // only top left and bottom right
	return max(max(q.x, q.y), cut);
}
vec3 haze_at(vec3 p) {          // colour of the street light in this part of town
	float a = vnoise(p.xz * 0.022 + 7.0);
	vec3 c = mix(vec3(0.05, 0.42, 0.62), vec3(0.62, 0.08, 0.42), smoothstep(0.35, 0.6, a));
	return mix(c, vec3(0.70, 0.30, 0.08), smoothstep(0.55, 0.8, vnoise(p.xz * 0.031 + 31.0)));
}
vec3 snow_col(vec3 p, vec3 nz) {
	float drift = vnoise(p.xz * 0.5 + p.y) * 0.6 + vnoise(p.xz * 2.0) * 0.4;
	return mix(vec3(0.27, 0.37, 0.62), vec3(0.66, 0.78, 0.98), smoothstep(0.2, 0.7, drift)) + nz * 0.07;      // must read as white snow at night; neon only tints it
}
vec3 golden_turn(vec3 c) {      // the same colour turned 137.5 degrees round the wheel: the building's second colour
	const float C = -0.7373; const float S = 0.6756;
	const vec3 K = vec3(0.57735);
	return max(c * C + cross(K, c) * S + K * dot(K, c) * (1.0 - C), vec3(0.004));
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 base = pow(COLOR.rgb, vec3(1.6)) * vec3(0.50, 0.55, 0.92) * 0.42;
	if (sd.z > 0.2) base = pow(COLOR.rgb, vec3(1.9)) * vec3(0.80, 0.76, 0.92) * 0.95;      // this building has its own colour
	bool glow = COLOR.a >= 0.7;
	bool water = COLOR.a > 0.15 && COLOR.a < 0.3;
	vec3 nz = haze_at(wp);
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float px = max(length(fwidth(wp)) * 0.7, 0.0005);
	vec3 col;
	if (glow) {
		col = pow(COLOR.rgb, vec3(1.5)) * 1.35;
		if (abs(n.y) < 0.4 && sd.y > 0.5 && sd.y < 1.5 && fc.z > 0.35 && fc.w > 0.35) {
			vec2 q0 = vec2(fc.x, fc.y - fc.w * 0.5);
			vec2 hs = fc.zw * 0.5;
			px = max(length(fwidth(fc.xy)) * 0.7, 0.0005);
			float near = smoothstep(0.35, 0.08, px);
			float e = min(hs.x - abs(q0.x), hs.y - abs(q0.y));
			float id = h1(sd.x * 53.0);
			if (COLOR.r > 0.9 && COLOR.g > 0.55 && fc.w < 3.0) {
				// a window the way the painting has them: a warm pane, brushed unevenly, dark frame and bars
				vec3 lc = id < 0.74 ? vec3(1.0, 0.68, 0.20) : (id < 0.88 ? vec3(0.20, 0.70, 0.80) : vec3(0.95, 0.26, 0.55));
				vec3 g = lc * (0.42 + 0.50 * vnoise(q0 * 1.9 + sd.x * 60.0) + 0.22 * vnoise(q0 * vec2(9.0, 3.0) + sd.x * 20.0));
				float bar = min(abs(q0.x), abs(q0.y - hs.y * 0.25));
				g = mix(g, vec3(0.05, 0.03, 0.05), near * 0.85 * smoothstep(0.030 + px, 0.030 - px, bar));
				col = mix(g, vec3(0.020, 0.016, 0.030), near * smoothstep(0.09 + px, 0.09 - px, e));
			} else if (fc.z > 0.6 && fc.w > 0.6) {
				// a sign: dark plate, bright rim, made-up letters
				vec3 sc = col;
				float g = max(min(fc.z, fc.w) * 0.72, 0.4);
				vec2 k = q0 / g + 50.5;
				vec2 lk = (fract(k) * 1.25 - 0.125) * 3.0;
				vec2 li = floor(lk); vec2 lf = fract(lk) - 0.5;
				float gid = dot(floor(k), vec2(7.0, 13.0)) + floor(sd.x * 997.0);
				float st = min(hash2(li + gid) > 0.42 ? abs(lf.y) : 1.0, hash2(li.yx + gid + 4.0) > 0.42 ? abs(lf.x) : 1.0);
				float in3 = step(0.0, min(lk.x, lk.y)) * step(max(lk.x, lk.y), 3.0);
				float pk = px * 3.75 / g;
				vec3 plate = vec3(0.015, 0.012, 0.035) + sc * 0.12;
				plate = mix(plate, sc * 1.25 + 0.25, in3 * smoothstep(0.17 + pk, 0.17 - pk, st));
				plate = mix(plate, sc * 1.5, smoothstep(0.07 + px, 0.07 - px, e));
				col = mix(sc * 0.7, plate, near);
			}
		}
		if (n.y > 0.7) col = col * 0.16 * (0.6 + 0.8 * vnoise(wp.xz * 1.5)) + snow_col(wp, nz) * 0.45;      // lit pads lie under thin snow
	} else if (water) {
		float a = vnoise(wp.xz * vec2(0.25, 0.6) + vec2(TIME * 0.12, TIME * 0.2));
		float b = vnoise(wp.xz * vec2(0.9, 1.7) - vec2(TIME * 0.17, TIME * 0.1));
		col = mix(vec3(0.006, 0.018, 0.05), vec3(0.02, 0.06, 0.12), a) + nz * 0.22 * smoothstep(0.45, 0.85, a * 0.5 + b * 0.6);
	} else if (abs(n.y) > 0.5) {
		if (n.y < 0.0) {
			col = base * 0.35 + nz * 0.05;
		} else if (wp.y < -0.5) {
			// the frozen sea: dark sheets of ice, thin cracks, wind-blown snow, a far reflection of the town
			float sheet = vnoise(wp.xz * 0.045) * 0.7 + vnoise(wp.xz * 0.16) * 0.3;
			col = mix(vec3(0.012, 0.022, 0.060), vec3(0.030, 0.055, 0.125), smoothstep(0.3, 0.7, sheet));
			float cr = abs(vnoise(wp.xz * 0.11 + 3.0) * 0.65 + vnoise(wp.xz * 0.33) * 0.35 - 0.5);
			col += vec3(0.10, 0.17, 0.30) * smoothstep(0.010 + px * 0.05, 0.0, cr) * smoothstep(1.2, 0.1, px);
			col = mix(col, vec3(0.26, 0.35, 0.56), smoothstep(0.42, 0.68, vnoise(wp.xz * vec2(0.05, 0.12) + 9.0)) * 0.55);
			col += nz * 0.05;
		} else if (wp.y < 0.32 && COLOR.a < 0.3) {
			// street: dark ice with the neon lying in it, snow at the sides
			vec3 tx = clamp(mat_at(wp, vec3(0, 1, 0), 9.0, 0.0), 0.0, 1.8);
			float ice = smoothstep(0.35, 0.7, vnoise(wp.xz * vec2(0.35, 0.5)));
			col = vec3(0.024, 0.032, 0.070) * tx * tx + nz * (0.04 + 0.34 * ice) * tx;
			bool lane = sd.y > 0.5 && sd.y < 1.5 && fc.z > 6.0 && fc.w > 4.0 && fc.w < 10.0;
			float drift = vnoise(wp.xz * 0.16 + 19.0) * 0.6 + vnoise(wp.xz * 0.7) * 0.4;
			if (lane) {
				// a road: wet and dark in the middle, a light strip set into each side, dashes on the wide ones, snow banks
				bool wide = fc.w > 7.0;
				float half_w = fc.w * 0.5;
				float side = half_w - abs(fc.y);
				vec3 lc = wide ? vec3(0.08, 0.72, 1.0) : vec3(1.0, 0.22, 0.58);
				float strip = abs(side - 0.75);
				float worn = smoothstep(0.25, 0.45, vnoise(vec2(fc.x * 0.35, 3.0 + sd.x * 50.0)));
				float lp = max(px, 0.02);
				col = mix(col, snow_col(wp, nz) * 0.85, smoothstep(0.62, 0.75, drift) * 0.55);
				col += lc * 0.22 * exp(-strip * 1.3) * worn;
				col = mix(col, lc * 1.15, smoothstep(0.09 + lp, 0.09 - lp, strip) * worn * min(1.0, 0.10 / lp));
				if (wide) col = mix(col, vec3(1.0, 0.62, 0.22) * 0.9, smoothstep(0.08 + lp, 0.08 - lp, abs(fc.y)) * step(0.45, fract(fc.x / 4.0)) * min(1.0, 0.12 / lp));
				col = mix(col, snow_col(wp, nz), smoothstep(0.55, 0.30, side + (drift - 0.5) * 0.5));
			} else {
				col = mix(col, snow_col(wp, nz) * 0.85, smoothstep(0.36, 0.56, drift) * 0.9);
			}
		} else {
			vec3 tx = clamp(mat_at(wp, vec3(0, 1, 0), 10.0, 0.0), 0.0, 1.6);
			col = snow_col(wp, nz) * mix(vec3(1.0), tx, 0.9);
			if (wp.y < 1.0) {
				// neon lies on the snow in big soft pools, blue shade between them
				float pool = smoothstep(0.42, 0.72, vnoise(wp.xz * 0.055 + 41.0) * 0.7 + vnoise(wp.xz * 0.21) * 0.3);
				col = mix(col * vec3(0.52, 0.64, 0.95), col * (vec3(0.72, 0.76, 0.90) + nz * 0.75), pool);
			}
			if (wp.y > 1.0) {
				float bare = smoothstep(0.50, 0.58, vnoise(wp.xz * 0.55 + sd.x * 40.0) * 0.8 + vnoise(wp.xz * 2.3) * 0.2);
				vec3 roof = (sd.z > 0.2 && h1(sd.x * 71.0) > 0.5 ? golden_turn(base) : base) * 1.5 + vec3(0.010, 0.014, 0.034);
				vec2 tile = abs(fract((fc.xy + 0.001) / 1.6) - 0.5);                      // roof plates
				roof *= 1.0 - 0.55 * smoothstep(0.46 - px * 0.6, 0.49, max(tile.x, tile.y)) * smoothstep(0.5, 0.1, px);
				vec3 rt = clamp(mat_at(wp, vec3(0, 1, 0), 1.0, 0.0), 0.0, 1.8);
				col = mix(col, roof * rt * rt + nz * 0.04, bare * 0.95);
			}
			if (sd.y > 0.5 && sd.y < 1.5 && fc.z > 1.0) {
				float e = min(fc.z * 0.5 - abs(fc.x), fc.w * 0.5 - abs(fc.y));
				col *= 1.0 - 0.45 * smoothstep(0.42 + px, 0.42 - px, e) * smoothstep(0.30 - px, 0.30 + px, e);
				col = mix(col, vec3(0.010, 0.014, 0.035), smoothstep(0.07 + px, 0.07 - px, e) * smoothstep(0.5, 0.1, px));
			}
		}
	} else {
		float key = dot(normalize(n.xz + vec2(1e-5)), normalize(vec2(-0.45, 0.9)));
		float cel = key > 0.35 ? 1.25 : (key > -0.4 ? 0.85 : 0.55);
		int des = int(floor(sd.x * 3.999));
		float W = fc.z; float H = fc.w;
		bool face = sd.y > 0.5 && W > 0.05;
		vec3 q = face ? vec3(fc.xy, 0.0) + vec3(floor(sd.x * 91.0), 0.0, 0.0) : vec3((wp.x - wp.z) * 0.7071, wp.y, 0.0);
		vec3 tx = clamp(mat_at(q, vec3(0, 0, 1), des == 0 ? 7.0 : (des == 1 ? 8.0 : (des == 2 ? 1.0 : 0.0)), 0.0), 0.15, 1.8);
		vec3 skin = base;
		if (face && sd.z > 0.2 && W > 2.6 && H > 3.2) {
			// painted pattern in the second colour: base band, slanted sweep, centre stripe or plates
			vec3 two = golden_turn(base) * 1.15;
			float pat = h1(sd.x * 311.0 + 4.0);
			float edge = max(px, 0.01);
			float m = 0.0;
			if (pat < 0.30) m = smoothstep(edge, -edge, fc.y - min(H * 0.22, 4.5));
			else if (pat < 0.55) m = smoothstep(edge, -edge, abs(fc.x * 0.8 + (fc.y - H * 0.5) * 0.6) - min(W, H) * 0.16);
			else if (pat < 0.78) m = smoothstep(edge, -edge, abs(fc.x) - W * 0.14);
			else m = step(0.62, hash2(floor(vec2(fc.x, fc.y) / vec2(2.7, 2.9)) + floor(sd.x * 331.0)));
			skin = mix(base, two, m * 0.9);
			// plate seams, and dirt that ran down from every ledge
			vec2 sm = abs(fract(vec2(fc.x + W * 0.5, fc.y) / vec2(1.35, 1.45)) - 0.5);
			skin *= 1.0 - 0.5 * smoothstep(0.47 - edge * 0.6, 0.495, max(sm.x, sm.y)) * smoothstep(0.35, 0.08, px);
			float run = vnoise(vec2(fc.x * 2.6 + sd.x * 90.0, fc.y * 0.16)) * 0.65 + vnoise(vec2(fc.x * 7.0, fc.y * 0.4)) * 0.35;
			skin = mix(skin, skin * vec3(0.38, 0.33, 0.36), smoothstep(0.52, 0.80, run) * 0.8 * smoothstep(0.30, 0.06, px));
		}
		tx = mix(tx, tx * tx, 0.7 * smoothstep(0.20, 0.04, px));                                        // stronger grain
		col = (skin * 1.05 + vec3(0.008, 0.011, 0.028)) * tx * cel;
		col += nz * 0.20 * exp(-max(wp.y, 0.0) / 9.0) * tx;                // street light climbing the wall
		if (face) {
			px = max(length(fwidth(fc.xy)) * 0.7, 0.0005);
			float a = fc.x; float b = fc.y;
			float seed = floor(sd.x * 997.0);
			if (W > 2.6 && H > 3.2) {
				// 0 cut-corner pods, 1 ribbon glass, 2 wide split panels, 3 tall light slots
				vec2 want = des == 0 ? vec2(2.7, 2.9) : (des == 1 ? vec2(4.6, 3.3) : (des == 2 ? vec2(3.4, 3.2) : vec2(1.5, 3.6)));
				vec2 half_s = des == 0 ? vec2(1.05, 0.66) : (des == 1 ? vec2(9.0, 0.52) : (des == 2 ? vec2(1.40, 1.02) : vec2(0.27, 1.50)));
				vec2 area = vec2(W - 0.5, H - 1.0);
				vec2 cnt = max(floor(area / want), vec2(1.0));
				vec2 cs = area / cnt;
				half_s = min(half_s, cs * 0.5 - vec2(des == 1 ? 0.10 : 0.25, 0.25));
				vec2 g = vec2(a / area.x + 0.5, (b - 0.5) / area.y) * cnt;
				vec2 id = floor(g);
				vec2 p = (fract(g) - 0.5) * cs;
				if (g.x > 0.0 && g.y > 0.0 && g.x < cnt.x && g.y < cnt.y && min(half_s.x, half_s.y) > 0.1) {
					float r = hash2(id + seed * 1.7);
					float r2 = hash2(id.yx + seed * 3.1 + 5.0);
					float cutc = des == 0 ? 0.50 : (des == 1 ? 0.0 : (des == 2 ? 0.55 : 0.30));
					float ds = cut_box(p, half_s, min(cutc, half_s.x));
					float lit = step(des == 1 ? 0.62 : 0.54, r);
					vec3 lc = r2 < 0.36 ? vec3(1.0, 0.56, 0.20) : (r2 < 0.70 ? vec3(0.16, 0.76, 1.0) : (r2 < 0.86 ? vec3(1.0, 0.22, 0.60) : vec3(0.72, 0.86, 1.0)));
					vec3 led = neon_pick(h1(seed + 21.0));           // one strip colour for the whole building
					// floor line with snow on it
					float fl = abs(p.y + cs.y * 0.5 - 0.10);
					if (des == 0 || des == 3) {
						col = mix(col, col * 0.35, smoothstep(0.20 + px, 0.20 - px, fl) * 0.8);
						col = mix(col, vec3(0.55, 0.67, 0.92) + nz * 0.06, smoothstep(0.09 + px, 0.09 - px, abs(fl - 0.02)) * step(0.25, vnoise(vec2(a * 0.8, id.y * 7.0 + seed))) * 0.95);
					}
					col += lc * lit * 0.20 * exp(-max(ds, 0.0) * 2.2) * step(0.0, ds);
					col = mix(col, vec3(0.010, 0.013, 0.032), smoothstep(0.17 + px, 0.17 - px, ds));
					col = mix(col, base * 1.7 * cel + vec3(0.02, 0.03, 0.06), smoothstep(0.11 + px, 0.11 - px, ds));
					// the room behind, or dark glass with two hard streaks
					vec2 w01 = p / half_s;
					vec3 room = lc * (0.62 + 0.45 * smoothstep(1.0, -0.6, w01.y));
					float blind = step(1.0 - 1.5 * h1(r * 91.0), w01.y) * step(0.5, fract(p.y * 6.5));
					room *= 1.0 - 0.45 * blind * smoothstep(0.12, 0.03, px);
					// a hologram screen floating in some rooms
					vec2 hp = (w01 - vec2(0.35 - 0.7 * h1(r + 2.0), 0.05)) * half_s;
					float hs2 = max(abs(hp.x) - 0.24, abs(hp.y) - 0.20);
					if (des != 3 && r2 > 0.25 && r2 < 0.5) room = mix(room, vec3(0.35, 0.95, 1.0) * (0.75 + 0.45 * step(0.5, fract(hp.y * 11.0 + TIME * 0.4))), smoothstep(px, -px, hs2));
					float who = length((w01 - vec2(h1(r) - 0.5, -0.45)) * half_s * vec2(1.0, 0.8)) - 0.20;
					float body = max(abs((w01.x - h1(r) + 0.5) * half_s.x) - 0.26, (w01.y + 0.72) * half_s.y);
					if (des != 3 && r2 > 0.45 && r > 0.8) room *= 1.0 - 0.85 * smoothstep(px, -px, min(who, body));
					float st = fract((p.x + p.y * 0.8) * 0.42 + r);
					vec3 glass = vec3(0.012, 0.028, 0.070) + nz * 0.05 + vec3(0.06, 0.13, 0.22) * (step(0.60, st) * step(st, 0.74) + step(0.79, st) * step(st, 0.83) * 0.7);
					vec3 pane = mix(glass, room * 1.15, lit);
					// joints: none in pods and slots, slim fins in ribbons, one slanted joint in panels
					float bars = des == 1 ? abs(abs(p.x) - half_s.x * 0.5) : (des == 2 ? abs(p.x - half_s.x * 0.35 + p.y * 0.35) * 0.94 : 9.0);
					pane *= 1.0 - 0.85 * smoothstep(0.030 + px, 0.030 - px, bars) * smoothstep(0.4, 0.1, px);
					col = mix(col, pane, smoothstep(px, -px, ds));
					// light strip set into the frame: all round pods, under ribbons, one side of panels, none on slots
					float strip = des == 0 ? abs(ds - 0.065) : (des == 1 ? max(abs(p.y + half_s.y + 0.07), abs(p.x) - half_s.x) : (des == 2 ? max(abs(ds - 0.065), p.x + half_s.x * 0.55) : 9.0));
					float live = step(0.30, h1(r * 57.0 + 3.0)) * step(0.25, h1(seed + 23.0));
					col = mix(col, led * 1.25 + 0.12, smoothstep(0.034 + px, 0.034 - px, strip) * live * smoothstep(0.35, 0.10, px));
					col += led * live * 0.10 * exp(-strip * 5.0) * step(0.0, ds);
					// snow on the sill
					float top = -half_s.y - 0.13 + 0.07 * vnoise(vec2(a * 3.0, id.y + seed));
					float sill = max(abs(p.x) - half_s.x - 0.10, max(p.y - top, -half_s.y - 0.32 - p.y));
					col = mix(col, vec3(0.62, 0.74, 0.97) + (nz + lc * lit) * 0.10, smoothstep(px, -px, sill));
				}
				// pipes down the wall
				if (des == 1 || des == 2) {
					for (int k = 0; k < 2; k++) {
						float at = (h1(seed + float(k) * 9.0) - 0.5) * (W - 1.0);
						float dp = (a - at) / 0.17;
						if (abs(dp) < 1.35) {
							vec3 pc = mix(vec3(0.03, 0.035, 0.07), vec3(0.13, 0.17, 0.30), smoothstep(-0.9, -0.2, dp) * smoothstep(0.7, 0.0, dp));
							pc *= 1.0 - 0.5 * step(0.92, fract(b * 0.45));
							col = mix(vec3(0.008, 0.010, 0.026), pc, step(abs(dp), 1.0));
						}
					}
				}
				// one upright neon sign on some walls
				if (W > 3.6 && H > 6.5 && h1(seed + 0.5) > 0.42) {
					vec3 sc = neon_pick(h1(seed + 2.0));
					float len = min(1.8 + 3.2 * h1(seed + 3.0), H * 0.30);
					vec2 c0 = vec2((h1(seed + 4.0) - 0.5) * (W - 2.4), H * (0.45 + 0.30 * h1(seed + 5.0)));
					vec2 sp = vec2(a, b) - c0;
					float dd = max(abs(sp.x) - 0.62, abs(sp.y) - len);
					float on = h1(seed + 6.0) > 0.8 ? 0.4 + 0.6 * step(0.3, hash2(vec2(floor(TIME * 9.0), seed))) : 1.0;
					col += sc * on * 0.42 * exp(-max(dd, 0.0) * 0.85) * tx;
					if (dd < 0.06) {
						col = vec3(0.015, 0.012, 0.035) + sc * 0.10 * on;
						col = mix(col, sc * 1.5 * on, smoothstep(0.05 + px, 0.05 - px, abs(dd + 0.07)));
						float gl = len * 2.0 / max(floor(len * 2.0 / 1.05), 1.0);
						float gy = (sp.y + len) / gl;
						vec2 gc = vec2(sp.x / 0.40, (fract(gy) - 0.5) * gl / 0.40);
						if (max(abs(gc.x), abs(gc.y)) < 1.0) {
							// strokes on a 3x3 grid read as letters without being any real sign
							vec2 k3 = (gc * 0.5 + 0.5) * 3.0;
							vec2 ki = floor(k3); vec2 kf = fract(k3) - 0.5;
							float gid = floor(gy) * 13.0 + seed;
							float s1 = step(0.42, hash2(ki + gid)); float s2 = step(0.42, hash2(ki.yx + gid + 4.0));
							float stroke = min(s1 > 0.5 ? abs(kf.y) : 1.0, s2 > 0.5 ? abs(kf.x) : 1.0);
							float pk = px * 3.7;
							col = mix(col, (sc * 0.8 + 0.45) * 1.35 * on, smoothstep(0.16 + pk, 0.16 - pk, stroke));
						}
					}
				}
			}
			// ink edge, then a thin light edge; snow hanging over the top
			float ed = sd.y < 1.5 ? W * 0.5 - abs(a) : 9.0;
			float ln = smoothstep(0.6, 0.1, px);
			col += vec3(0.05, 0.09, 0.17) * cel * smoothstep(0.17 + px, 0.17 - px, ed) * ln;
			col = mix(col, vec3(0.008, 0.011, 0.030), smoothstep(0.065 + px, 0.065 - px, ed) * ln);
			if (H > 0.8) {
				float hang = 0.26 + 0.46 * vnoise(vec2(a * 1.3 + seed, 2.0)) + 0.14 * vnoise(vec2(a * 5.0, seed));
				float s2 = H - b;
				float lim = min(hang, H * 0.3);
				col = mix(col, vec3(0.012, 0.016, 0.04), smoothstep(lim + 0.05 + px, lim + 0.05 - px, s2) * ln);
				col = mix(col, vec3(0.62, 0.74, 0.98) + nz * 0.07, smoothstep(lim + px, lim - px, s2));
			}
		}
	}
	// ---- the painting ----
	float mpp = max(length(fwidth(wp)) * 0.7, 0.0005);
	vec3 at = wp;
	float got = 0.0;
	bool wall = abs(n.y) < 0.5;
	bool sea_floor = wp.y < -1.55 && n.y > 0.7 && abs(COLOR.r - 0.55) > 0.02;
	if (sea_floor || (water && wp.y < -1.2)) discard;      // living/ocean.gd draws the sea
	bool ground = is_ground(wp, n, COLOR.a);
	if (ground) {
		col = ground_look(wp, fc, sd, (whole_at(wp, 1.1) * 2.0 + whole_at(wp + vec3(1.7, 0.0, 0.6), 1.1) + whole_at(wp + vec3(-1.7, 0.0, -0.6), 1.1) + whole_at(wp + vec3(0.6, 0.0, -1.7), 1.1) + whole_at(wp + vec3(-0.6, 0.0, 1.7), 1.1)) / 6.0, mpp);
		if (seen(wp, n)) col = mix(col, whole_at(wp, mpp), 0.10);
		got = 1.0;
	}
	if (!water && !ground) {
		vec3 ex = vec3(cos(across), 0.0, -sin(across));
		vec3 ez = vec3(sin(across), 0.0, cos(across));
		vec3 side = abs(dot(n, ex)) > 0.7 ? ez : ex;
		bool front_side = dot(n, cam_back) > 0.03;
		vec3 p0 = front_side ? wp : tw;
		vec3 nt = vec3(-n.x, n.y, -n.z);
		vec3 nf = front_side ? n : nt;
		if (front_side && seen(wp, n)) got = 1.0;
		else if (seen(tw, nt)) { at = tw; got = 2.0; }
		else if (wall && sd.y > 0.5 && fc.w > 3.0) {
			// a house in front hides this part: take the same wall some floors up, or further along
			float s_along = front_side ? 1.0 : -1.0;
			for (int k = 1; k < 13 && got < 0.5; k++) {
				float up = float(k) * 2.9;
				vec3 q = p0 + vec3(0.0, up, 0.0);
				if (fc.y + up < fc.w - 0.3 && seen(q, nf)) { at = q; got = 2.0; }
			}
			for (int k = 1; k < 9 && got < 0.5 && sd.y < 1.5; k++) {
				float al = float((k + 1) / 2) * 2.7 * (k % 2 == 0 ? 1.0 : -1.0);
				vec3 q = p0 + side * al * s_along;
				if (abs(fc.x + al) < fc.z * 0.5 - 0.2 && seen(q, nf)) { at = q; got = 2.0; }
			}
		} else if (!wall && sd.y > 0.5 && sd.y < 1.5) {
			// ground and roofs behind a house: the next clear piece of the same slab, along its long side
			bool lx = fc.z > fc.w;
			vec3 dir = lx ? ex : ez;
			float a = lx ? fc.x : fc.y; float lim = (lx ? fc.z : fc.w) * 0.5 - 0.2;
			for (int k = 1; k < 17 && got < 0.5; k++) {
				float al = float((k + 1) / 2) * 3.1 * (k % 2 == 0 ? 1.0 : -1.0);
				if (abs(a + al) < lim && seen(wp + dir * al, n)) { at = wp + dir * al; got = 2.0; }
			}
		}
		if (got < 0.5 && wall && give_n > 0 && sd.y > 0.5) {
			if (!glow && fc.w > 2.4 && fc.z > 1.5) {
				int k = int(h1(sd.x * 17.0) * 0.999 * float(give_n));
				vec4 ga = give_at[k]; vec4 gs = give_side[k];
				float a = mod(fc.x + ga.w * (0.5 + 40.0), ga.w) - ga.w * 0.5;
				float from_top = mod(fc.w - fc.y, gs.w);          // hang it from the roof edge
				at = ga.xyz + gs.xyz * a + vec3(0.0, gs.w - from_top, 0.0);
				got = 3.0;
			}
		}
		if (glow && got > 1.5 && wall && fc.w < 3.2 && fc.z < 3.2) got = 0.0;      // a window on a side the painting never saw keeps its own pane
		if (got > 0.5) {
			col = whole_at(at, mpp);
			if (sd.z > 0.5) col = dyed(col, COLOR.rgb);
			bool snow = COLOR.a > 0.3 && COLOR.a < 0.7;
			if (snow) col = mix(col, col * vec3(0.66, 0.76, 0.98), smoothstep(0.30, 0.75, lum(col)));
			float matte = 1.0 - smoothstep(0.45, 0.85, lum(col));
			if (got > 2.5 && sd.z > 0.5) col *= min(1.0, 0.16 / (lum(col) + 0.001));      // this house has its own windows: leave out the borrowed ones
			if (glow) col *= 1.25;
			else {
				vec3 soft = whole_at(at, 0.9);
				if (snow && n.y > 0.55) {
					float drift = vnoise(wp.xz * 0.55) * 0.6 + vnoise(wp.xz * 2.1) * 0.3 + vnoise(wp.xz * 7.0) * 0.1;
					vec3 sb = mix(vec3(0.16, 0.23, 0.46), vec3(0.50, 0.62, 0.86), smoothstep(0.25, 0.75, drift));
					vec3 sn = sb * mix(vec3(1.0), soft / (lum(soft) + 0.12), 0.45) * (0.55 + 1.5 * lum(soft)) + soft * 0.35;
					col = mix(col, max(sn, col * 0.75), 0.6 * (1.0 - smoothstep(0.16, 0.45, lum(col))));
				}
				col *= mix(1.0, 0.70 + 0.16 * dot(n, MOON), matte);
			}
		} else {
			// drawn, in the tone the painting has at the nearest clear ground
			vec3 away = normalize(vec3(-cam_back.x, 0.0, -cam_back.z));
			vec3 q = wp;
			for (int k = 1; k < 10; k++) {
				q = wp + away * float(k) * 4.0;
				if (seen(q, vec3(0.0, 1.0, 0.0))) break;
			}
			vec3 soft = whole_at(q, 1.2);
			float l = lum(col);
			if (!wall && wp.y < 1.0) col = mix(col, soft * (0.55 + l * 1.3), 0.8);
			else if (!glow) col = mix(col, soft / (lum(soft) + 0.03) * l, 0.55 * (1.0 - smoothstep(0.2, 0.5, l)));
		}
		if (show > 0.5) col = (got > 2.5 ? vec3(0.9, 0.7, 0.0) : got > 1.5 ? vec3(0.1, 0.2, 1.0) : (got > 0.5 ? vec3(0.0, 0.8, 0.1) : vec3(1.0, 0.0, 0.0))) * (0.3 + lum(col));
	}
	if (n.y > 0.7 && !glow && !water && show < 0.5) {
		// moonlight: a broken silver path on ice and water, a thin sheen on snow, always toward the moon
		const vec3 MD = vec3(0.6187, 0.3593, -0.6986);
		vec3 vd = normalize(CAMERA_POSITION_WORLD - wp);
		vec2 rip = vec2(vnoise(wp.xz * 0.9 + TIME * 0.05), vnoise(wp.zx * 1.1 + 40.0 - TIME * 0.04)) - 0.5;
		vec3 hn = normalize(vec3(rip.x * 0.22, 1.0, rip.y * 0.22));
		float sp = max(dot(normalize(vd + MD), hn), 0.0);
		bool sea = water || wp.y < -0.5;
		col += vec3(0.62, 0.68, 0.80) * (sea ? pow(sp, 130.0) * 0.35 : pow(sp, 24.0) * 0.08 * (0.3 + lum(col)));
	}
	if (!glow) col += headlights(wp, n) * (0.10 + 0.9 * lum(col));
	// neon mist lies low over the streets
	float mist = exp(-max(wp.y, 0.0) / 11.0) * (1.0 - exp(-dist * 0.011));
	col = mix(col, nz * 0.34 + vec3(0.03, 0.03, 0.09), mist * 0.12);
	ALBEDO = col;
}
