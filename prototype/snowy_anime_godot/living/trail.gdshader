shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform vec3 tint = vec3(0.2, 0.8, 1.0);
uniform float power = 0.0;          // 0 idle .. 1 cruise .. 2 boost
void fragment() {
	float a = abs(UV.x * 2.0 - 1.0);
	float along = UV.y;               // 0 at the engine
	float f = pow(clamp(1.0 - along, 0.0, 1.0), 1.6) * (0.85 + 0.15 * sin(TIME * 40.0 + along * 30.0));
	ALBEDO = (tint * smoothstep(1.0, 0.0, a) + vec3(0.8) * smoothstep(0.35, 0.0, a) * (1.0 - along)) * f * (0.15 + 0.75 * power);
}
