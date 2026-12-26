shader_type canvas_item;
// Soft colour grade: cool lifted shadows toward Night Navy, slight desaturation,
// gentle highlight roll-off, soft vignette. Static: no animated grain (easy on the eyes).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec3 shadow_tint = vec3(0.043, 0.055, 0.141); // Night Navy #0B0E24
uniform float desat = 0.08;
uniform float vignette = 0.32;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desat);
	c *= vec3(0.98, 0.95, 1.04);
	c = mix(shadow_tint, c, smoothstep(-0.15, 0.35, l) * 0.12 + 0.88); // lift blacks to navy
	c = c / (1.0 + c * 0.18) * 1.14;                                  // roll off highlights
	float d = distance(UV, vec2(0.5));
	c *= 1.0 - smoothstep(0.42, 0.85, d) * vignette;
	COLOR = vec4(c, 1.0);
}
