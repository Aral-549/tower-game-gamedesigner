shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
#include "paint.gdshaderinc"
// The winter sea around the city, for both views: flat painted tones, swell lines, foam and ice at the shore,
// neon streaks near the city, a broken moon path, and a clear horizon.
uniform sampler2D shore : filter_linear, repeat_disable;       // metres to the nearest land / 128
uniform vec4 shore_box;                                       // x0, z0, width, depth
uniform float air = 0.0;
uniform vec3 moon_dir = vec3(0.62, 0.36, -0.70);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// drifting ice: metres to the edge of the nearest piece (below 0 = on it) and its number.
// Every piece is its own rounded, uneven plate with open water round it.
vec2 floe(vec2 p, float big, float dens) {
	vec2 q = p / big; vec2 i = floor(q);
	vec2 best = vec2(9.0, 0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = i + vec2(float(x), float(y));
		float r = hash2(c + 3.0); float r2 = hash2(c + 37.0);
		if (r2 > dens) continue;
		vec2 at = c + 0.5 + 0.20 * vec2(sin(TIME * 0.06 + r * 6.28), cos(TIME * 0.05 + r2 * 40.0));
		vec2 dv = q - at;
		float a = r * 6.28 + 0.12 * sin(TIME * 0.09 + r * 9.0);
		dv = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * dv * vec2(1.0, 1.25 + r * 0.5);
		float d = 0.0;
		for (int k = 0; k < 6; k++) {        // six uneven sides, summed softly so the corners stay round
			float b = (float(k) + 0.7 * hash2(vec2(float(k), r * 91.0))) * 1.0472;
			float s = max(dot(dv, vec2(cos(b), sin(b))) / (0.72 + 0.5 * hash2(vec2(r * 57.0, float(k)))), 0.0);
			s *= s; s *= s;
			d += s * s;
		}
		d = pow(d, 0.125) - (0.16 + 0.20 * hash2(c + 71.0));
		if (d < best.x) best = vec2(d, r);
	}
	return vec2(best.x * big, best.y);
}
void fragment() {
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	vec3 vd = air > 0.5 ? normalize(CAMERA_POSITION_WORLD - wp) : cam_back;
	float px = max(length(fwidth(p)) * 0.7, 0.001);
	vec2 su = (p - shore_box.xy) / shore_box.zw;
	float land = texture(shore, clamp(su, 0.002, 0.998)).r * 128.0;
	land += length(max(max(-su, su - 1.0), 0.0) * shore_box.zw);
	float t = TIME;
	// swell: two slow wave trains running to the shore, bent by noise
	vec2 bend = vec2(vnoise(p * 0.030 + t * 0.03), vnoise(p * 0.030 + 31.0 - t * 0.02)) * 9.0;
	float s1 = sin(dot(p + bend, vec2(0.21, 0.14)) - t * 0.75);
	float s2 = sin(dot(p + bend.yx, vec2(-0.11, 0.33)) - t * 0.95);
	float chop = vnoise(p * vec2(0.55, 0.85) + vec2(t * 0.35, -t * 0.22)) * 0.62 + vnoise(p * vec2(1.5, 2.1) - vec2(t * 0.45, t * 0.3)) * 0.38;
	float far = smoothstep(0.25, 1.6, px);                    // fine water melts together far away
	// far out the even wave trains would make a grid: big uneven patches of wind take over
	float calm = smoothstep(60.0, 260.0, dist) * air;
	s1 *= 1.0 - calm; s2 *= 1.0 - calm;
	float wind = vnoise(p * vec2(0.012, 0.020) + t * 0.012) * 0.6 + vnoise(p * vec2(0.045, 0.060) + 9.0 - t * 0.02) * 0.4;
	float h = 0.5 + 0.17 * s1 + 0.12 * s2 + (wind - 0.5) * 0.75 * calm + (chop - 0.5) * 0.75 * (1.0 - far * 0.9);
	float e = 0.010 + min(px * 0.10, 0.16);
	vec3 c = vec3(0.010, 0.026, 0.078);
	c = mix(c, vec3(0.016, 0.052, 0.125), smoothstep(0.40 - e, 0.40 + e, h));
	c = mix(c, vec3(0.026, 0.092, 0.180), smoothstep(0.55 - e, 0.55 + e, h));
	c = mix(c, vec3(0.055, 0.165, 0.265), smoothstep(0.69 - e, 0.69 + e, h));
	float shallow = exp(-max(land, 0.0) / 16.0);
	c += vec3(0.004, 0.050, 0.062) * shallow * (0.6 + 0.8 * smoothstep(0.5, 0.52, h));
	// thin white crests, only on the tops and only in places
	float crest = abs(h - 0.735);
	float patchy = smoothstep(0.50, 0.62, vnoise(p * 0.07 + vec2(t * 0.02, 9.0)));
	c = mix(c, vec3(0.36, 0.52, 0.66), smoothstep(0.022, 0.006, crest) * patchy * (1.0 - far));
	// neon of the city lying in the water as long broken streaks
	float along = dot(p, normalize(vec2(vd.z, -vd.x) + vec2(1e-4)));
	float nid = floor(along / 5.5);
	float nr = hash2(vec2(nid, 4.0));
	vec3 nc = nr < 0.36 ? vec3(0.05, 0.62, 0.85) : (nr < 0.66 ? vec3(0.85, 0.12, 0.50) : vec3(0.95, 0.50, 0.12));
	float inside = 0.5 - abs(fract(along / 5.5) - 0.5);
	float glow = exp(-max(land - 2.0, 0.0) / 24.0) * step(0.35, hash2(vec2(nid, 11.0)));
	float dash = smoothstep(0.50 - e, 0.50 + e, h) * smoothstep(0.06, 0.24, inside + (chop - 0.5) * 0.3);
	c += nc * glow * dash * 0.34;
	// moon path: short flat dashes, wider toward the horizon
	if (air > 0.5) {
		vec2 md = normalize(moon_dir.xz);
		vec2 to = normalize(p - CAMERA_POSITION_WORLD.xz);
		float off = acos(clamp(dot(md, to), -1.0, 1.0));
		float lane = smoothstep(0.17, 0.03, off + (vnoise(p * 0.12) - 0.5) * 0.10);
		c += vec3(0.20, 0.25, 0.38) * lane * smoothstep(0.56 - e, 0.56 + e, h);
	}
	// foam rolls in along the shore in three uneven lines
	if (land < 14.0) {
		float wob = (vnoise(p * 0.45 + 3.0) - 0.5) * 2.2 + (vnoise(p * 1.6) - 0.5) * 0.7;
		float x = land + wob;
		for (int k = 0; k < 3; k++) {
			float ph = fract(t * 0.055 + float(k) / 3.0);
			float at = mix(10.0, 0.4, ph);
			float w = mix(0.07, 0.30, ph);
			float ln = smoothstep(w + px, w - px, abs(x - at)) * smoothstep(0.0, 0.25, ph) * smoothstep(0.34, 0.46, vnoise(p * 0.5 + float(k) * 13.0));
			c = mix(c, vec3(0.42, 0.58, 0.72), ln * 0.85);
		}
	}
	// ice: a snowy shelf frozen to the shore, then big plates and small bits thinning out to sea
	if (land < 75.0) {
		vec2 dp = p + vec2(t * 0.10, t * 0.05);
		vec2 wob = (vec2(vnoise(p * 0.8), vnoise(p * 0.8 + 21.0)) - 0.5) * 0.7;
		vec2 lean = -normalize(vd.xz + vec2(1e-4)) * min(0.34 * length(vd.xz) / max(vd.y, 0.15), 1.1);     // how far the thickness shows below the top
		float open = smoothstep(75.0, 12.0, land);
		float d = 99.0; float under = 99.0; float id = 0.0;
		for (int k = 0; k < 2; k++) {
			vec2 q = dp + wob + (k == 0 ? vec2(0.0) : lean);
			vec2 f1 = floe(q, 11.0, 0.16 + 0.46 * open * open);
			vec2 f2 = floe(q + 40.0, 3.1, 0.55 * exp(-max(land - 4.0, 0.0) / 9.0));
			float sh = land + (k == 0 ? 0.0 : 0.34) - 3.4 - 3.2 * (vnoise(p * 0.11 + 5.0) - 0.4) - 1.1 * (vnoise(p * 0.55) - 0.5);
			vec2 m = f1.x < f2.x ? f1 : f2;
			if (sh < m.x) m = vec2(sh, 0.37);
			if (k == 0) { d = m.x; id = m.y; } else under = m.x;
		}
		vec3 rimc = mix(vec3(0.10, 0.62, 0.74), nc, step(0.45, hash2(vec2(floor(along / 11.0), id * 9.0))) * exp(-land / 40.0));
		// pale teal under water round every piece, with a crisp painted edge
		c = mix(c, vec3(0.016, 0.125, 0.170), smoothstep(1.15 + px, 1.0 - px, min(d, under)) * 0.60);
		c = mix(c, vec3(0.030, 0.190, 0.235), smoothstep(0.42 + px, 0.36 - px, min(d, under)) * 0.60);
		// the cut side: deep blue ice, darker at the water
		vec3 sidec = mix(vec3(0.020, 0.075, 0.150), vec3(0.045, 0.190, 0.270), smoothstep(0.35, 0.65, vnoise(vec2(along * 0.45, id * 60.0))));
		c = mix(c, sidec, smoothstep(px, -px, under));
		// the top: blue-violet ice with a soft cap of snow, a little neon on it
		float in_m = -d;
		float drift = vnoise(p * vec2(0.42, 0.70) + id * 40.0) * 0.65 + vnoise(p * 1.5 + id * 90.0) * 0.35;
		vec3 top = mix(vec3(0.066, 0.110, 0.235), vec3(0.100, 0.165, 0.310), smoothstep(0.44, 0.47, drift));
		float cap = drift + smoothstep(0.1, 1.6, in_m) * 0.30 - 0.62;
		top = mix(top, vec3(0.190, 0.265, 0.450), smoothstep(-0.012, 0.012, cap) * 0.95);
		top = mix(top, vec3(0.310, 0.405, 0.610), smoothstep(-0.012, 0.012, cap - 0.13) * 0.90);
		float ck = abs(vnoise(p * 0.36 + id * 70.0) - 0.5);
		top = mix(top, vec3(0.022, 0.085, 0.165), smoothstep(0.012, 0.004, ck) * smoothstep(0.30, 0.05, px));
		top += rimc * 0.07 * exp(-in_m * 1.4);
		top = mix(top, rimc * 0.62 + 0.05, smoothstep(0.085 + px * 0.6, 0.05, in_m) * smoothstep(0.45, 0.06, px) * 0.85);
		c = mix(c, top, smoothstep(px, -px, d));
	}
	if (air > 0.5) {
		// the same colour the sky has at its foot, so sea and sky meet in one clean line
		float az = atan(-vd.x, -vd.z);
		vec3 foot = vec3(0.10, 0.10, 0.22) * 0.62 + mix(vec3(0.20, 0.03, 0.20), vec3(0.02, 0.14, 0.22), 0.5 + 0.5 * sin(az * 2.0)) * 0.55;
		c = mix(c, foot * 0.80, (1.0 - exp(-dist * 0.0021)) * 0.80);
	}
	ALBEDO = c;
}
