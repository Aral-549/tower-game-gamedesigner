shader_type spatial;
render_mode unshaded, cull_disabled;
#include "paint.gdshaderinc"
#include "mats.gdshaderinc"
// People, cars, benches. COLOR.rgb = flat colour, COLOR.a = own light. Tinted by the painting under them.
varying vec3 wn;
varying vec3 wp;
varying vec3 tint;
varying vec3 rest;
varying float code;
uniform float indoor = 0.0;
uniform float air = 0.0;             // 1 while flying: the painting is not on screen, so it must not tint
instance uniform float star = 0.0;   // the hero: brighter edge light so they are easy to find
void vertex() {
	rest = CUSTOM0.xyz;
	code = CUSTOM0.w;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 o = MODEL_MATRIX[3].xyz;
	if (abs(o.x) + abs(o.z) < 0.01) o = wp;       // merged props sit at the origin
	vec3 t = paint_at(vec3(o.x, 0.0, o.z), 7.0);
	tint = mix(vec3(0.62, 0.72, 1.0), t / (lum(t) + 0.06), 0.35) * (0.78 + 0.9 * min(lum(t), 0.5));
	if (air > 0.5) tint = vec3(0.80, 0.86, 1.10);
	if (indoor > 0.5) tint = vec3(1.02, 0.9, 0.82);
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) n = -n;
	float l = dot(n, normalize(vec3(-0.25, 0.8, 0.55)));
	float cel = l > 0.52 ? 1.12 : (l > 0.02 ? 0.80 : 0.50);
	vec3 flat_c = pow(COLOR.rgb, vec3(2.0));
	vec3 rn = normalize(cross(dFdx(rest), dFdy(rest)) + vec3(1e-7));
	if (code > -0.5) {
		float turn = step(99.0, code);
		float c = code - 100.0 * turn;
		vec3 tx = mat_at(rest, rn, floor(c), turn);
		flat_c *= mix(vec3(1.0), clamp(tx, 0.0, 1.9), fract(c) * 2.0 * (1.0 - COLOR.a));
	} else if (code < -1.5) {
		// glass: two hard streaks of sky light, the anime way
		float s = fract(rest.z * 0.9 + rest.y * 1.3 + rest.x * 0.35);
		flat_c = mix(flat_c * 0.8, vec3(0.30, 0.55, 0.75), step(0.62, s) * step(s, 0.76) * 0.7 + step(0.80, s) * step(s, 0.84) * 0.5);
	}
	vec3 col = flat_c * tint * cel * (1.45 + 0.35 * star);
	float rim = 1.0 - abs(dot(n, normalize(INV_VIEW_MATRIX[2].xyz)));
	col += step(0.70, rim) * step(0.0, n.y) * vec3(0.16, 0.30, 0.52) * (0.55 + 0.75 * star);
	col += headlights(wp, n) * flat_c * 1.6;
	ALBEDO = mix(col, flat_c * 1.7, COLOR.a);
}
