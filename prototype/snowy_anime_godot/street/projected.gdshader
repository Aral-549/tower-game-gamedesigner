shader_type spatial;
render_mode unshaded, cull_disabled;
// Shows the painting projected from the fixed paint camera onto the hidden 3D.
uniform sampler2D paint : source_color, filter_linear;
uniform mat4 paint_vp;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 c = paint_vp * vec4(wp, 1.0);
	vec2 uv = c.xy / c.w * 0.5 + 0.5;
	uv.y = 1.0 - uv.y;
	ALBEDO = texture(paint, uv).rgb;
}
