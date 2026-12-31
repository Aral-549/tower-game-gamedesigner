shader_type sky;
uniform vec3 fog_c : source_color = vec3(0.10, 0.10, 0.22);
uniform sampler2D moon_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;     // painted moon, made by mat/make_moon.py
uniform vec3 moon_dir = vec3(0.62, 0.36, -0.70);
uniform float moon_r = 0.088;        // radius in radians: far bigger than the real 0.0045, the "long lens" look of films
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void sky() {
	float y = EYEDIR.y;
	vec3 top = vec3(0.006, 0.010, 0.040);
	vec3 col = mix(fog_c, top, smoothstep(0.0, 0.55, y));
	float az = atan(EYEDIR.x, EYEDIR.z);
	col += mix(vec3(0.20, 0.03, 0.20), vec3(0.02, 0.14, 0.22), 0.5 + 0.5 * sin(az * 2.0)) * exp(-max(y, 0.0) * 9.0) * smoothstep(-0.10, 0.04, y);
	if (y > 0.02) {
		vec2 p = EYEDIR.xz / (y + 0.18);
		float c = vn(p * 1.1 + TIME * 0.012) * 0.6 + vn(p * 2.7 - TIME * 0.01) * 0.3 + vn(p * 6.0) * 0.1;
		vec3 md = normalize(moon_dir);
		float m = acos(clamp(dot(EYEDIR, md), -1.0, 1.0));
		float cloud = smoothstep(0.42, 0.62, c);
		vec3 mx = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(EYEDIR, mx), -dot(EYEDIR, cross(mx, md))) / sin(moon_r);
		q = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * q;       // it hangs a little tilted
		// stars, drowned by the moon's light close to it
		vec2 sg = vec2(az * 60.0, y * 75.0);
		vec2 sc = floor(sg);
		float sr = h2(sc);
		float star = step(0.90, sr) * smoothstep(0.11, 0.02, length(fract(sg) - 0.3 - 0.4 * vec2(h2(sc + 7.0), h2(sc + 13.0))));
		star *= (0.25 + 0.75 * h2(sc + 3.0)) * (0.75 + 0.25 * sin(TIME * 2.0 + sr * 900.0));
		star *= smoothstep(0.08, 0.35, y) * smoothstep(moon_r * 1.3, 0.75, m);
		col += vec3(0.62, 0.72, 0.95) * star * (1.0 - cloud);
		float k = m / moon_r;
		// light spread by thin air and ice: a tight glow, then the corona's faint blue and brown rings
		float air = max(k - 1.0, 0.0);
		float veil = 0.45 + 0.55 * smoothstep(0.30, 0.60, c);
		col += vec3(0.055, 0.070, 0.125) * exp(-air * 2.6) * veil + vec3(0.030, 0.042, 0.090) * exp(-air * 0.55);
		col += vec3(0.012, 0.018, 0.036) * (smoothstep(1.62, 1.58, k) + smoothstep(2.45, 2.40, k)) * smoothstep(0.98, 1.02, k) * veil;      // two flat rings of light, painted rather than blurred
		col = mix(col, vec3(0.035, 0.045, 0.11) + vec3(0.10, 0.12, 0.22) * exp(-m * 2.5) + vec3(0.06, 0.02, 0.08) * exp(-y * 5.0), cloud * 0.8 * smoothstep(0.02, 0.2, y));
		if (dot(EYEDIR, md) > 0.0 && max(abs(q.x), abs(q.y)) < 1.0) {
			vec4 t = textureLod(moon_tex, q * 0.5 + 0.5, 0.6);
			vec3 mc = t.rgb * vec3(0.33, 0.37, 0.50);      // a night moon: the neon below stays the brightest thing
			mc *= mix(vec3(0.86, 0.70, 0.86), vec3(1.0), smoothstep(0.10, 0.34, y));      // violet haze lower down
			float wisp = vn(p * vec2(3.0, 9.0) + TIME * 0.02) * 0.6 + vn(p * vec2(8.0, 21.0) - TIME * 0.015) * 0.4;
			float cover = clamp(cloud * 0.62 + smoothstep(0.52, 0.80, wisp) * 0.30, 0.0, 0.8);
			col = mix(col, mc, t.a * (1.0 - cover));
			col += vec3(0.05, 0.06, 0.10) * cover * t.a;                    // the cloud in front glows from behind
		}
		// clouds near the moon get a silver edge
		float rim = smoothstep(0.42, 0.50, c) * smoothstep(0.62, 0.50, c);
		col += vec3(0.11, 0.13, 0.19) * rim * exp(-air * 1.3) * smoothstep(0.95, 1.05, k) * 0.7;
	}
	if (y > 0.02) {
		// a bank of painted clouds drifts across the moon: it always hides more than half and never all of it
		vec3 md = normalize(moon_dir);
		if (dot(EYEDIR, md) > 0.5) {
			vec3 mx = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
			vec2 q = vec2(dot(EYEDIR, mx), -dot(EYEDIR, cross(mx, md))) / sin(moon_r);
			float near = exp(-dot(q, q) * 0.16);
			vec2 w = vec2(q.x * 0.55 - TIME * 0.018, q.y * 1.5);
			w += vec2(vn(w * 1.7 + 5.0), vn(w * 1.7 + 19.0)) * 0.55;
			float puff = vn(w) * 0.55 + vn(w * 2.3 + 8.0) * 0.28 + vn(w * 5.1 + 3.0) * 0.17 - 0.5;
			puff = min(puff, 0.20);          // the top of the moon always stays free
			// low bank, and one thinner streak over the upper part
			float bank = (q.y + 0.12) * 0.9 + puff * 1.7 - max(q.y - 2.2, 0.0) * 1.4;
			float streak = 0.14 - abs(q.y + 0.52 + 0.10 * q.x) * 1.1 + puff * 0.5;
			float d = max(bank, streak);
			float fade = smoothstep(5.5, 2.0, length(q * vec2(0.62, 1.0)));
			float body = smoothstep(0.0, 0.10, d) * fade;
			// three flat tones: silver edge by the moon, violet middle, dark belly
			vec3 cc = mix(vec3(0.115, 0.130, 0.225), vec3(0.066, 0.066, 0.140), smoothstep(0.16, 0.22, d));
			cc = mix(cc, vec3(0.040, 0.036, 0.092), smoothstep(0.48, 0.58, d));
			cc += vec3(0.085, 0.100, 0.145) * smoothstep(0.13, 0.05, d) * near;
			col = mix(col, cc, body * 0.96);
		}
	}
	COLOR = col;
}
