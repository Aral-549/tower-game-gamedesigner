shader_type spatial;
render_mode unshaded, cull_disabled;
// Near = white, far = black. For the ControlNet depth guide.
uniform float near_d = 40.0;
uniform float far_d = 100.0;
varying float vd;
void vertex() {
	vd = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	float t = clamp((vd - near_d) / (far_d - near_d), 0.0, 1.0);
	ALBEDO = vec3(pow(1.0 - t, 1.6));
}
