shader_type canvas_item;
render_mode unshaded;
// One flat painting that moves: light goes up or down, frost, snow, a slow sideways drift. Never turns in space.
uniform sampler2D pic : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D near : filter_linear, repeat_disable;      // white = close to us
uniform sampler2D cut : source_color, filter_linear_mipmap, repeat_disable;      // the figure as its own layer
uniform float layer = 0.0;           // 1 = there is such a layer, and pic is what lies behind it
uniform vec3 point = vec3(0.5, 0.5, 0.0);      // one small warm light far away
uniform float deep = 0.0;            // 1 = there is such a map
uniform vec4 fire = vec4(0.5, 0.5, 0.0, 0.0);      // ellipse in which the flame moves: middle, half sizes
uniform vec4 cone = vec4(0.5, 0.5, 0.0, 0.0);      // loudspeaker: middle, radius, how far it is pushed out
uniform vec4 wind = vec4(0.5, 0.5, 0.0, 0.0);      // hair and scarf: middle, half sizes
uniform vec3 steam = vec3(0.5, 0.5, 0.0);          // where it rises, how much
uniform vec3 breath = vec3(0.5, 0.5, 0.0);         // mouth, 0..1 of one breath
uniform float view_aspect = 1.7778;
uniform float pic_aspect = 1.7778;
uniform float zoom = 1.0;
uniform vec2 pan = vec2(0.0);
uniform vec2 heart = vec2(0.5);      // where the light is
uniform float glow = 1.0;            // 0 = the warm light is out
uniform float cold = 0.0;            // 0..1 blue of the dead room
uniform float frost = 0.0;
uniform float snow = 0.0;
uniform float beat = 0.0;            // drawn time, moves 12 times a second
uniform float now = 0.0;             // smooth time
uniform float sway = 0.0;
uniform vec2 lamp = vec2(0.5);       // Moth's light
uniform float lamp_on = 0.0;
uniform float show = 1.0;
uniform sampler2D lit : source_color, filter_linear_mipmap, repeat_disable;      // the same view with its lamps on
uniform vec4 wave = vec4(0.5, 0.5, 0.0, 0.0);      // the lamps come on outward from here: middle, how far by now, 1 = used
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 3.0) * 0.15 + noise(p * 9.1) * 0.07; }
void fragment() {
	vec2 k = view_aspect > pic_aspect ? vec2(1.0, pic_aspect / view_aspect) : vec2(view_aspect / pic_aspect, 1.0);
	vec2 q = (UV - 0.5) * k + 0.5;
	q = heart + (q - heart) / max(zoom, 1.0);
	vec2 q0 = q;                         // near things slide and grow more than far ones
	for (int i = 0; i < 5; i++) {
		float n = mix(smoothstep(0.3, 1.0, q.y), texture(near, q).r, deep);
		q = heart + (q0 - heart) / (1.0 + deep * 0.5 * (zoom - 1.0) * n) + pan * mix(0.25, 1.0, n);
	}
	if (fire.z > 0.0) {
		vec2 e = (q - fire.xy) / fire.zw;
		float in_ = smoothstep(1.0, 0.55, length(e));
		q += in_ * fire.zw * 0.42 * (vec2(noise(vec2(q.x * 46.0, q.y * 22.0 + beat * 2.6)), noise(vec2(q.x * 40.0 + 9.0, q.y * 20.0 + beat * 3.1))) - 0.5);
	}
	if (cone.z > 0.0) {
		float e = length((q - cone.xy) * vec2(pic_aspect, 1.0));
		q = cone.xy + (q - cone.xy) * (1.0 - cone.w * smoothstep(cone.z, cone.z * 0.35, e));
	}
	if (wind.z > 0.0 && layer < 0.5) {
		float in_ = smoothstep(1.0, 0.2, length((q - wind.xy) / wind.zw)) * mix(1.0, smoothstep(0.55, 0.75, texture(near, q).r), deep);
		q += in_ * vec2(0.0042 * sin(beat * 3.4 + q.y * 42.0) + 0.0018 * sin(beat * 7.0 + q.x * 90.0), 0.0016 * sin(beat * 4.3 + q.x * 60.0));
	}
	vec2 asp = vec2(pic_aspect, 1.0);
	float d = length((q - heart) * asp);
	q.x += sway * 0.0022 * sin(beat * 2.1 + q.y * 16.0) * smoothstep(0.55, 0.1, d);
	vec3 c = texture(pic, clamp(q, 0.001, 0.999)).rgb;
	if (wave.w > 0.0) {                  // house by house: each little patch has its own moment
		vec2 w = (q - wave.xy) * vec2(pic_aspect, 1.9);
		float when = length(w) + 0.16 * hash(floor(q * vec2(46.0, 34.0))) + 0.10 * noise(q * 14.0);
		vec3 o = texture(lit, clamp(q, 0.001, 0.999)).rgb;
		c = mix(c, o * (1.0 + 0.03 * sin(beat * 1.9 + when * 30.0)), smoothstep(0.0, 0.11, wave.z - when));
	}
	if (layer > 0.0) {
		vec2 p = heart + (q0 - heart) / (1.0 + 0.45 * (zoom - 1.0)) + pan * 1.6;
		float in_ = wind.z > 0.0 ? smoothstep(1.0, 0.2, length((p - wind.xy) / wind.zw)) : 0.0;
		p += in_ * vec2(0.0030 * sin(beat * 3.4 + p.y * 34.0) + 0.0012 * sin(beat * 7.0 + p.x * 90.0), 0.0012 * sin(beat * 4.3 + p.x * 60.0));
		vec4 g = texture(cut, p);
		c = mix(c, g.rgb, g.a);
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float warm = smoothstep(0.02, 0.30, c.r - c.b);
	float breathe = 1.0 + 0.045 * sin(beat * 1.9) + 0.03 * sin(beat * 3.1);
	c *= mix(1.0, mix(0.20, breathe, glow), warm);
	c = mix(c, vec3(l) * vec3(0.30, 0.52, 0.95) * 0.95 * (1.0 - 0.3 * warm * (1.0 - glow)), cold * 0.72 * (1.0 - warm * glow));
	c += vec3(1.0, 0.46, 0.12) * glow * breathe * 0.10 * exp(-d * d * 7.0);
	float ld = length((q - lamp) * asp);
	c += (c * 2.4 + 0.02) * vec3(1.0, 0.62, 0.26) * lamp_on * exp(-ld * ld * 16.0);
	if (point.z > 0.0) {
		float pd = length((q - point.xy) * asp);
		c += vec3(1.0, 0.55, 0.18) * point.z * breathe * (1.4 * exp(-pd * pd * 90000.0) + 0.55 * exp(-pd * pd * 2600.0) + 0.16 * exp(-pd * pd * 200.0));
	}
	if (steam.z > 0.0) {
		vec2 e = (q - steam.xy) * asp;
		float up = clamp(-e.y / 0.42, 0.0, 1.0);
		float body = smoothstep(0.05 + 0.16 * up, 0.0, abs(e.x + 0.05 * sin(up * 6.0 - now * 0.9))) * smoothstep(0.0, 0.12, up) * (1.0 - up);
		c += vec3(0.80, 0.62, 0.52) * steam.z * body * smoothstep(0.35, 0.75, fbm(e * vec2(11.0, 7.0) + vec2(0.0, beat * 0.9)));
	}
	if (breath.z > 0.0 && breath.z < 1.0) {
		vec2 e = (q - breath.xy - vec2(0.045, -0.012) * breath.z) * asp;
		float r = 0.012 + 0.055 * breath.z;
		c += vec3(0.62, 0.66, 0.80) * 0.55 * (1.0 - breath.z) * smoothstep(0.0, 0.12, breath.z) * smoothstep(r, r * 0.2, length(e)) * smoothstep(0.25, 0.7, fbm(e * 30.0 + beat * 0.5));
	}
	if (frost > 0.0) {                   // rime: soft at the rim, with fine ice needles of very different length
		vec2 f = vec2(UV.x * view_aspect, UV.y);
		float in_ = min(min(f.x, view_aspect - f.x), min(f.y, 1.0 - f.y));
		float far = frost * (0.05 + 0.20 * fbm(f * 2.3 + 2.0));
		float soft = smoothstep(far, far * 0.1, in_);
		float grain = 0.55 + 0.9 * (fbm(f * 42.0) - 0.35);
		float lines = 0.0;
		for (int i = 0; i < 3; i++) {       // needles in three directions, only inside the rime
			float a = 0.5 + 1.05 * float(i); vec2 d = vec2(cos(a), sin(a));
			vec2 w = vec2(dot(f, d) * 7.0, dot(f, vec2(-d.y, d.x)) * 75.0);
			lines = max(lines, smoothstep(0.66, 0.92, noise(w + float(i) * 13.0)));
		}
		c = mix(c, vec3(0.40, 0.60, 0.82) * grain, soft * 0.62);
		c += vec3(0.42, 0.52, 0.60) * lines * soft * 0.55;
	}
	if (snow > 0.0) {
		for (int i = 0; i < 4; i++) {
			float s = 9.0 + 7.0 * float(3 - i);
			vec2 p = UV * vec2(view_aspect, 1.0) * s + vec2(now * (0.5 + 0.25 * float(i)) + pan.x * s * 2.0, -now * (1.3 + 0.55 * float(i)));
			vec2 id = floor(p);
			float h = hash(id + float(i) * 31.0);
			vec2 at = vec2(0.25 + 0.5 * hash(id + 5.0), 0.25 + 0.5 * hash(id + 11.0)) + vec2(0.13 * sin(now * 1.3 + h * 40.0), 0.0);
			float r = 0.05 + 0.09 * hash(id + 17.0);
			c = mix(c, vec3(0.80, 0.90, 1.0), snow * step(0.62, h) * smoothstep(r, r * 0.55, length(fract(p) - at)) * (0.45 + 0.13 * float(i)));
		}
	}
	COLOR = vec4(c, show);
}
