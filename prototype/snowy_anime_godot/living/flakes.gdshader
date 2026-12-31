shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
// falling snow around the camera; the faster we fly, the longer the streaks. INSTANCE_CUSTOM.xyz = place in the box
uniform vec3 cam_vel;
uniform vec3 drift;                 // how far the wind has carried the snow so far
const float BOX = 44.0;
const vec3 WIND = vec3(1.4, -3.0, 0.6);
varying float fade;
void vertex() {
	vec3 p = INSTANCE_CUSTOM.xyz * BOX + drift;
	p = mod(p - CAMERA_POSITION_WORLD + BOX * 0.5, BOX) - BOX * 0.5;
	float d = length(p);
	vec3 rel = WIND - cam_vel;
	vec3 along = rel * 0.016;
	float len = max(length(along), 0.03);
	along = normalize(rel) * len;
	vec3 side = normalize(cross(along, p + vec3(1e-4)));
	float s = 0.030 + 0.030 * INSTANCE_CUSTOM.w;
	vec3 w = CAMERA_POSITION_WORLD + p + along * VERTEX.y * 2.0 + side * VERTEX.x * s * 2.0;
	fade = smoothstep(1.2, 3.5, d) * smoothstep(BOX * 0.5, BOX * 0.3, d) * mix(1.0, 0.45, smoothstep(0.05, 0.5, len));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(0.72, 0.82, 1.0);
	ALPHA = smoothstep(1.0, 0.3, length(p)) * fade * 0.85;
}
