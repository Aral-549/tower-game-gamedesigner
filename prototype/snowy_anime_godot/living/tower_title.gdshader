shader_type canvas_item;
// The painted tower behind the start screen: it breathes light, leans a little, and lights up once when a game starts.
uniform vec2 lean = vec2(0.0);       // -1..1, moves the near light a little against the painting
uniform float zoom = 1.0;
uniform float still = 0.0;           // 1 = calm camera: no breathing, no drift
uniform float fire = 0.0;            // 0..1, a game is starting
uniform float view_aspect = 1.7778;
uniform float pic_aspect = 1.7778;
uniform vec2 heart = vec2(0.675, 0.26);      // the brightest place of the aura
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }      // no sin: it gave seams between cells
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	// fill the window; what does not fit is cut off on the left first, so the tower stays
	vec2 k = view_aspect > pic_aspect ? vec2(1.0, pic_aspect / view_aspect) : vec2(view_aspect / pic_aspect, 1.0);
	vec2 mid = vec2(mix(heart.x, 0.5, k.x), 0.5);
	vec2 p = clamp(mid + (UV - 0.5) * k / (1.06 * zoom) + lean * 0.012, 0.0, 1.0);
	float t = TIME * (1.0 - still);
	vec3 col = texture(TEXTURE, p).rgb;
	float lum = max(col.r, max(col.g, col.b));
	vec2 d = (p - heart) * vec2(pic_aspect, 1.0);
	float r = length(d);
	// slow veils of light rise round the tower; only what already shines gets brighter
	vec2 w = d + 0.10 * vec2(vn(d * 5.0 + t * 0.07), vn(d * 5.0 + 9.0 - t * 0.05));      // bent, so no straight columns
	float veil = vn(vec2(w.x * 7.0 + w.y * 1.5, w.y * 2.6 + t * 0.10)) * 0.5 + vn(vec2(w.x * 16.0 - w.y * 3.0, w.y * 5.0 + t * 0.17)) * 0.3 + vn(w * 31.0 + t * 0.1) * 0.2;
	float breath = 0.5 + 0.5 * sin(t * 0.55);
	float glow = smoothstep(0.25, 0.85, lum) * exp(-r * 1.6);
	col += col * glow * ((veil - 0.45) * 0.9 + 0.22 * breath) * (1.0 - still * 0.7);
	col += col * fire * fire * (0.15 + 0.9 * exp(-r * 2.6));
	COLOR = vec4(col, 1.0);
}
