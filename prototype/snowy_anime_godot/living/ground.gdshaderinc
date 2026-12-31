// The ground, drawn once for both views (street and flying car). Needs paint.gdshaderinc before it.
// tone = the painting's blurred light at this place, so neon pools stay where the painter put them. px = metres per screen dot.
float g_line(float d, float w, float px) { return smoothstep(w + px, w - px, d) * min(1.0, w * 2.5 / max(px, 0.0001)); }
vec3 g_snow(vec2 p, vec3 tone, float px) {
	vec2 w = p + vec2(vnoise(p * 0.33 + 3.0), vnoise(p * 0.33 + 47.0)) * 2.4;
	float h = vnoise(w * vec2(0.20, 0.34)) * 0.58 + vnoise(w * vec2(0.62, 0.95)) * 0.28 + vnoise(p * 2.3) * 0.14;
	float e = 0.008 + px * 0.05;
	// layered drifts in four flat tones, a bright lip where one lies over the next
	vec3 c = vec3(0.115, 0.170, 0.360);
	c = mix(c, vec3(0.215, 0.305, 0.530), smoothstep(0.36 - e, 0.36 + e, h));
	c = mix(c, vec3(0.365, 0.480, 0.710), smoothstep(0.48 - e, 0.48 + e, h));
	c = mix(c, vec3(0.560, 0.670, 0.870), smoothstep(0.61 - e, 0.61 + e, h));
	float lip = max(smoothstep(0.018, 0.0, abs(h - 0.378)), smoothstep(0.016, 0.0, abs(h - 0.496))) * smoothstep(0.25, 0.04, px);
	c += vec3(0.10, 0.12, 0.13) * lip;
	// old skid tracks of landed cars
	float lane = p.x * 0.42 + p.y * 0.91 + sin(p.x * 0.11) * 2.0;
	float tr = abs(abs(mod(lane, 17.0) - 8.5) - 0.85);
	c = mix(c, vec3(0.100, 0.150, 0.320), g_line(tr, 0.13, px) * step(0.55, vnoise(vec2(p.x * 0.05, floor(lane / 17.0) * 7.0))) * 0.7);
	// paving shows where the wind swept it clean
	float sweep = vnoise(p * 0.27 + 61.0) * 0.68 + vnoise(p * 1.1 + 5.0) * 0.32;
	float bare = smoothstep(0.66 - e, 0.66 + e, sweep);
	if (bare > 0.0) {
		vec2 q = mat2(vec2(0.966, 0.259), vec2(-0.259, 0.966)) * p / vec2(1.7, 0.85);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 id = floor(q); vec2 f = (fract(q) - 0.5) * vec2(1.7, 0.85);
		float edge = min(0.85 - abs(f.x), 0.425 - abs(f.y));
		float r = hash2(id + 9.0);
		vec3 s = mix(vec3(0.038, 0.046, 0.098), vec3(0.090, 0.100, 0.175), floor(r * 3.99) / 3.0);
		s *= 0.80 + 0.35 * vnoise(p * vec2(3.0, 9.0));
		s = mix(s, s * 1.7 + vec3(0.02, 0.03, 0.05), g_line(abs(edge - 0.075), 0.022, px) * step(0.0, f.y));       // light on one lip
		s = mix(s, vec3(0.010, 0.012, 0.034), g_line(edge, 0.035, px));
		float ck = abs(vnoise(p * 1.4 + r * 30.0) - 0.5);
		s = mix(s, vec3(0.010, 0.012, 0.034), step(0.70, r) * g_line(ck * 0.5, 0.010, px));
		c = mix(c, s, bare);
		c = mix(c, vec3(0.60, 0.72, 0.92), smoothstep(0.030, 0.0, abs(sweep - 0.652)) * smoothstep(0.25, 0.04, px) * 0.6);
	}
	float g = step(0.9965, hash2(floor(p * 9.0))) * smoothstep(0.08, 0.02, px);
	c += 0.35 * g * step(0.55, fract(TIME * 0.3 + hash2(floor(p * 9.0) + 3.0)));
	float l = lum(tone);
	return c * mix(vec3(1.0), clamp(tone / (l + 0.05), 0.0, 2.2), 0.42) * (0.62 + 1.5 * min(l, 0.45));
}
vec3 g_road(vec2 p, vec2 a, float wide, float seed, vec3 tone, float px) {
	// a = metres along and across the road, wide = its width
	float side = wide * 0.5 - abs(a.y);
	vec2 q = a / vec2(3.4, wide / max(floor(wide / 2.1), 1.0));
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 id = floor(q);
	vec2 cell_m = vec2(3.4, wide / max(floor(wide / 2.1), 1.0));
	vec2 f = (fract(q) - 0.5) * cell_m;
	vec2 hs = cell_m * 0.5;
	float edge = min(min(hs.x - abs(f.x), hs.y - abs(f.y)), (hs.x + hs.y - abs(f.x) - abs(f.y)) * 0.7071 - 0.22);       // plates with cut corners
	float r = hash2(id + seed * 31.0);
	vec3 c = mix(vec3(0.026, 0.032, 0.076), vec3(0.060, 0.068, 0.130), floor(r * 3.99) / 3.0);
	float brush = vnoise(vec2(a.x * 1.1, a.y * 7.0) + r * 40.0);
	c *= 0.78 + 0.45 * smoothstep(0.35, 0.65, brush);
	c = mix(c, c * 1.9 + vec3(0.012, 0.020, 0.040), g_line(abs(edge - 0.10), 0.025, px));
	c = mix(c, vec3(0.006, 0.008, 0.024), g_line(edge, 0.045, px));
	float ck = abs(vnoise(p * 0.9 + 13.0) * 0.7 + vnoise(p * 2.7) * 0.3 - 0.5);
	c = mix(c, vec3(0.006, 0.008, 0.024), g_line(ck, 0.007, px) * step(0.45, vnoise(p * 0.15 + 80.0)));
	// a drain or hatch in some plates
	if (r > 0.86) {
		vec2 b = abs(f) - vec2(0.62, 0.36);
		float d = max(b.x, b.y);
		vec3 hc = mix(vec3(0.075, 0.085, 0.150), vec3(0.010, 0.012, 0.030), step(0.5, fract(f.x * 5.0)));
		c = mix(c, mix(hc, vec3(0.040, 0.048, 0.095), smoothstep(0.02, 0.10, px)), smoothstep(px, -px, d));
		c = mix(c, vec3(0.13, 0.16, 0.25), g_line(abs(d), 0.03, px));
	}
	float l = lum(tone);
	vec3 hue = clamp(tone / (max(tone.r, max(tone.g, tone.b)) + 0.03), 0.0, 1.0);
	c *= mix(vec3(1.0), hue * 1.6, 0.35) * (0.9 + 1.6 * min(l, 0.5));
	// puddles: crisp shapes holding the neon, a lighter band and a thin bright shore
	float pd = vnoise(p * 0.42 + 23.0) * 0.66 + vnoise(p * vec2(1.3, 1.0) + 7.0) * 0.34;
	float e = 0.006 + px * 0.05;
	float wet = smoothstep(0.675 - e, 0.675 + e, pd);
	vec3 neon = mix(vec3(0.06, 0.55, 0.80), vec3(0.42, 0.14, 0.52), smoothstep(0.42, 0.58, vnoise(p * 0.045 + 7.0)));
	neon = mix(neon, hue * 0.9, smoothstep(0.05, 0.25, l));
	float band = vnoise(vec2(p.x + p.y, (p.x - p.y) * 0.22) * 0.9 + vec2(0.0, TIME * 0.05));
	vec3 wc = vec3(0.010, 0.016, 0.050) + neon * (0.07 + 0.16 * smoothstep(0.50, 0.53, band) + 0.20 * smoothstep(0.64, 0.67, band));
	c = mix(c, wc, wet);
	c += neon * 0.22 * smoothstep(0.014, 0.0, abs(pd - 0.680)) * smoothstep(0.30, 0.05, px);
	// light strip set into both sides, worn in places
	vec3 lc = wide > 7.0 ? vec3(0.08, 0.62, 0.85) : vec3(0.85, 0.20, 0.50);
	float st = abs(side - 0.95);
	float worn = smoothstep(0.42, 0.50, vnoise(vec2(a.x * 0.22, seed * 50.0 + sign(a.y) * 9.0)));
	c += lc * 0.10 * exp(-st * 1.8) * worn;
	c = mix(c, lc * 0.85, g_line(st, 0.045, px) * worn);
	// snow pushed to both sides, with a scalloped edge
	float bank = 0.42 + 0.55 * vnoise(vec2(a.x * 0.8 + seed * 90.0, sign(a.y) * 3.0)) + 0.16 * vnoise(vec2(a.x * 3.1, 5.0));
	vec3 sn = g_snow(p, tone, px);
	c = mix(c, vec3(0.008, 0.011, 0.032), smoothstep(bank + 0.13 + px, bank + 0.13 - px, side) * 0.8);
	c = mix(c, sn * 1.12, smoothstep(bank + px, bank - px, side));
	// thin snow blown over the middle
	float dust = vnoise(vec2(a.x * 0.35, a.y * 1.7) + seed * 20.0) * 0.6 + vnoise(p * 1.9) * 0.4;
	return mix(c, sn * 0.85, smoothstep(0.66 - e, 0.66 + e, dust) * (1.0 - wet));
}
bool is_ground(vec3 wp, vec3 n, float a) { return n.y > 0.7 && wp.y < 0.40 && wp.y > -1.2 && a < 0.7; }
vec3 ground_look(vec3 wp, vec4 fc, vec4 sd, vec3 tone, float px) {
	float lng = max(fc.z, fc.w); float wide = min(fc.z, fc.w);
	if (sd.y > 0.5 && sd.y < 1.5 && lng > 8.0 && wide > 3.4 && wide < 12.0)
		return g_road(wp.xz, fc.z > fc.w ? fc.xy : fc.yx, wide, sd.x, tone, px);
	return g_snow(wp.xz, tone, px);
}
