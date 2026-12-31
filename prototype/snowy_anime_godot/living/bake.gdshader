shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// distance toward the painter's camera over the whole city: steps of 8 m in red, the rest in green (stays exact to a centimetre)
uniform vec3 cam_back;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = dot(wp, cam_back) / 8.0 + 64.0;
	ALBEDO = vec3(floor(x), fract(x), 0.0);
}
