// Shared view helpers for every world shader.
//  1. Soft circle cutaway: only a ~4.5 m circle (with a brushed, uneven edge)
//     is cut out of whatever stands between the camera and the player.
//  2. Roof cut: the upper floors of the building the player stands next to
//     (camera side only) are cut above roof_cut_h, like a dollhouse.
//  3. Light-pocket zones: a small world-space texture gives each block its own
//     ambient level (a) and bounce / haze tint (rgb).
global uniform vec4 side_clip;       // side view: xy = axis, z = limit, w = on
global uniform vec3 player_vpos;     // player chest, camera view space
global uniform vec4 roof_cut_box;    // xz center, xz half size (half 0 = off)
global uniform float roof_cut_h;
global uniform float cut_radius;     // m, 0 = off
global uniform sampler2D zone_tex : filter_linear, repeat_disable;
global uniform vec4 zone_rect;       // xz origin, xz size of zone_tex

float vh_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vh_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(vh_hash(i), vh_hash(i + vec2(1, 0)), f.x),
		mix(vh_hash(i + vec2(0, 1)), vh_hash(i + vec2(1, 1)), f.x), f.y);
}

// Returns true when the fragment must go. rim = 0..1 close to a cut edge.
bool view_cut(vec3 vtx, vec3 wp, out float rim) {
	rim = 0.0;
	// 0. side view: hide everything on the camera's side of the street.
	if (side_clip.w > 0.5 && wp.y > 0.35 && dot(wp.xz, side_clip.xy) > side_clip.z) {
		return true;
	}
	// 1. circle
	if (cut_radius > 0.0 && wp.y > 0.3 && vtx.z > player_vpos.z + 0.6) {
		vec2 d = (vtx.xy - player_vpos.xy) * vec2(1.0, 0.85);
		float r = cut_radius + (vh_noise(wp.xz * 1.3 + wp.y * 0.9) - 0.5) * 1.1;
		float dist = length(d);
		if (dist < r) {
			return true;
		}
		rim = max(rim, 1.0 - smoothstep(0.0, 0.28, dist - r));
	}
	// 2. roof / upper floors
	if (roof_cut_box.z > 0.0) {
		vec2 q = abs(wp.xz - roof_cut_box.xy) - roof_cut_box.zw;
		if (max(q.x, q.y) < 0.0) {
			float h = roof_cut_h + (vh_noise(wp.xz * 2.1 + wp.zx) - 0.5) * 0.25;
			if (wp.y > h) {
				return true;
			}
			rim = max(rim, 1.0 - smoothstep(0.0, 0.22, h - wp.y));
		}
	}
	return false;
}

// Small occluders (signs, poles, cables, awnings, railings): thin out with a
// still (not animated) dither when they stand in front of the player.
// v3: strength follows cut_radius, which main.gd blends 0 .. 2.6 m only
// inside tall-building zones.
bool small_cut(vec3 vtx, vec3 wp, vec2 fc) {
	if (cut_radius <= 0.01 || wp.y < 0.3 || vtx.z < player_vpos.z + 0.3) {
		return false;
	}
	// v3b: a clean cut (no dither), so nothing looks half faded.
	float d = length((vtx.xy - player_vpos.xy) * vec2(1.0, 0.85));
	return d < 3.2 * clamp(cut_radius / 2.6, 0.0, 1.0);
}

// Interior focus. Two room kinds (focus_black):
//  0 = important place: outside stays faintly visible (dim, gray, blurred).
//  1 = small room: everything outside the room is pure black.
global uniform vec4 focus_box;       // xz center, xz half size
global uniform float focus_on;       // 0 .. 1
global uniform vec4 focus_tint;      // room ambient: rgb tint, a level
global uniform float focus_black;    // 0 important .. 1 small room
global uniform vec3 view_dir_w;      // camera forward, world space

float focus_dim(vec3 wp) {
	if (focus_on <= 0.0) {
		return 1.0;
	}
	vec2 q = abs(wp.xz - focus_box.xy) - focus_box.zw;
	float o = smoothstep(0.0, 0.35, max(q.x, q.y));
	return mix(1.0, mix(0.26, 0.0, focus_black), o * focus_on);
}

// Inside a room: anything outside the room that stands between the camera
// and the room (a neighbour's wall, sign, pole, stair) is cut away, so the
// whole room is always visible. The fragment is followed along the view ray
// down through the room's height; if the ray passes the room box, it goes.
bool focus_cut(vec3 wp) {
	if (focus_on < 0.5 || view_dir_w.y > -0.05) {
		return false;
	}
	vec2 q0 = abs(wp.xz - focus_box.xy) - focus_box.zw;
	if (max(q0.x, q0.y) < 0.05) {
		return false;
	}
	for (int i = 0; i < 9; i++) {
		float hy = 0.1 + float(i) * 0.42;
		if (wp.y <= hy) {
			break;
		}
		vec2 p = wp.xz + view_dir_w.xz * ((wp.y - hy) / -view_dir_w.y);
		vec2 q = abs(p - focus_box.xy) - focus_box.zw;
		if (max(q.x, q.y) < 0.45) {
			return true;
		}
	}
	return false;
}

vec3 focus_grade(vec3 c, float dim) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 g = mix(c, vec3(l) * vec3(0.85, 0.88, 1.1), clamp((1.0 - dim) * 1.3, 0.0, 1.0));
	return g * dim;
}

// Zone light pocket at a world position: rgb tint, a ambient level.
vec4 zone_at(vec3 wp) {
	if (focus_on > 0.5) {
		vec2 q = abs(wp.xz - focus_box.xy) - focus_box.zw;
		if (max(q.x, q.y) < 0.0) {
			return focus_tint;
		}
	}
	vec2 uv = (wp.xz - zone_rect.xy) / zone_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		// Interiors and the far edge: warm, medium ambient.
		return vec4(0.30, 0.20, 0.16, 0.75);
	}
	return texture(zone_tex, uv);
}
