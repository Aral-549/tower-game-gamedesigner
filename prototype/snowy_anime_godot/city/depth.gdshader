shader_type spatial;
render_mode unshaded, cull_disabled;
// Depth packed in two channels so every tile shares one range (near = high).
// e = 1 near .. 0 far.  R = floor(e*255)/255, G = fract(e*255).  Background stays black (= far).
uniform float near_d = 40.0;
uniform float far_d = 540.0;
varying float vd;
vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void vertex() {
	vd = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	float e = 1.0 - clamp((vd - near_d) / (far_d - near_d), 0.0, 1.0);
	float d = e * 254.0;
	vec3 c = vec3(floor(d) / 255.0, fract(d), 0.0);
	// opengl3 saves the number as it is, vulkan bends it to screen brightness first. Bent numbers put level lines in the paint
	ALBEDO = OUTPUT_IS_SRGB ? c : to_linear(c);
}
