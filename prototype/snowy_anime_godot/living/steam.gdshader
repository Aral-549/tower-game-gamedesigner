shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// one quad per puff; INSTANCE_CUSTOM.x = phase, .y = size
varying float age;
varying float seed;
void vertex() {
	seed = INSTANCE_CUSTOM.x;
	age = fract(TIME * 0.14 + seed);
	float s = INSTANCE_CUSTOM.y * (0.5 + age * 2.4);
	vec3 r = INV_VIEW_MATRIX[0].xyz; vec3 u = INV_VIEW_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[3].xyz + vec3(age * age * 2.2 + sin(seed * 40.0 + TIME) * 0.2, age * 4.2, age * 0.5);
	vec3 w = c + (r * VERTEX.x + u * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float wob = 0.12 * sin(atan(p.y, p.x) * 5.0 + seed * 30.0 + TIME * 0.6);
	float d = length(p) + wob;
	float a = smoothstep(0.92, 0.7, d);
	ALBEDO = mix(vec3(0.34, 0.42, 0.62), vec3(0.66, 0.74, 0.92), step(0.1, -p.y - p.x * 0.5 + 0.25));
	ALPHA = a * 0.42 * (1.0 - age) * smoothstep(0.0, 0.12, age);
}
