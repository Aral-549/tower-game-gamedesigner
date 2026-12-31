shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// distance toward the camera, split in two positive channels (half floats are finest near 0 = the hero)
uniform vec3 cam_back;
uniform vec3 hero;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = dot(wp - hero, cam_back) / 128.0;
	ALBEDO = vec3(max(x, 0.0), max(-x, 0.0), 0.0);
}
