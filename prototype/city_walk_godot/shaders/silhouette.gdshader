// Player silhouette shown only where something hides the player.
// Drawn as a next pass with no depth test; it compares its own depth with the
// scene depth and draws a soft outline + faint fill only when occluded.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, blend_mix, cull_back, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 color : source_color = vec4(0.55, 0.9, 0.95, 1.0);
global uniform float see_amt;        // v3: on only in tall-building zones

void fragment() {
	if (see_amt < 0.01) {
		discard;
	}
	float scene = texture(depth_tex, SCREEN_UV).r;
	// Reverse-Z: larger = closer. Occluded when the scene is in front of us.
	float occluded = step(FRAGCOORD.z + 0.0008, scene);
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = color.rgb;
	ALPHA = occluded * (0.18 + 0.6 * fres) * see_amt;
}
