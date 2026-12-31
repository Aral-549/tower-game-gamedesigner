shader_type spatial;
render_mode unshaded, cull_disabled;
// The painted city is cut into cells. The game keeps a 3x2 window of cells loaded.
// Each surface point is projected through the fixed iso paint camera to a global
// pixel, then read from whichever loaded cell holds that pixel.
uniform sampler2D c00 : source_color, filter_linear, repeat_disable;
uniform sampler2D c10 : source_color, filter_linear, repeat_disable;
uniform sampler2D c20 : source_color, filter_linear, repeat_disable;
uniform sampler2D c01 : source_color, filter_linear, repeat_disable;
uniform sampler2D c11 : source_color, filter_linear, repeat_disable;
uniform sampler2D c21 : source_color, filter_linear, repeat_disable;
uniform vec3 cam_right;
uniform vec3 cam_up;
uniform vec2 left_top;      // screen-space metres of the painting's top-left corner
uniform vec2 px_per_m;      // global painted pixels per metre
uniform float cell;         // cell size in pixels
uniform vec2 win_origin;    // cell index of the window's top-left cell
uniform vec3 cam_back;      // points from the scene toward the camera
uniform vec3 player_pos;    // walls in front of the player go see-through
uniform float cut_r = 3.2;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 s = vec2(dot(wp, cam_right), dot(wp, cam_up));
	vec2 px = vec2(s.x - left_top.x, left_top.y - s.y) * px_per_m;
	vec2 ci = floor(px / cell) - win_origin;
	vec2 uv = fract(px / cell);
	vec3 col = vec3(0.5, 0.6, 0.75);
	if (ci.y == 0.0) {
		if (ci.x == 0.0) col = texture(c00, uv).rgb;
		else if (ci.x == 1.0) col = texture(c10, uv).rgb;
		else if (ci.x == 2.0) col = texture(c20, uv).rgb;
	} else if (ci.y == 1.0) {
		if (ci.x == 0.0) col = texture(c01, uv).rgb;
		else if (ci.x == 1.0) col = texture(c11, uv).rgb;
		else if (ci.x == 2.0) col = texture(c21, uv).rgb;
	}
	vec2 ps = vec2(dot(player_pos, cam_right), dot(player_pos, cam_up) + 0.9);
	float d = distance(s, ps);
	if (d < cut_r && dot(wp, cam_back) > dot(player_pos, cam_back) + 1.2 && wp.y > 0.3) {
		// dithered hole so the player is never hidden behind a building
		vec2 g = floor(FRAGCOORD.xy / 2.0);
		float keep = mod(g.x + g.y, 2.0);
		if (d < cut_r * 0.7 || keep < 0.5) discard;
	}
	ALBEDO = col;
}
