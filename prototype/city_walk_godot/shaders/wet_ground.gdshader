// Wet asphalt / paving: painted strokes, puddle mask, gentle rain ripples in
// the puddles, low roughness so screen-space reflections pick up the neon,
// light pools with brushed edges, zone tint (light pockets).
shader_type spatial;
render_mode diffuse_lambert;

uniform vec4 albedo : source_color = vec4(0.11, 0.115, 0.19, 1.0);
uniform sampler2D brush_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D fine_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.85;
uniform float puddle_scale = 0.035;
uniform float paving = 0.0;            // 1 = sidewalk slabs
// v3: painted ground sheet (SDXL img2img from the approved refs, seamless).
uniform sampler2D color_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float color_amt = 0.0;
uniform float color_tile = 9.0;        // m per tile

global uniform float mood;
global uniform float rain_amount;
#include "res://shaders/cutaway.gdshaderinc"

varying vec3 wpos;
varying float v_stroke;
varying float v_puddle;
varying float v_fd;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// One ring per 0.9 m cell, random phase, slow (about one ring per 1.6 s).
vec2 ripple(vec2 p, out float ring) {
	vec2 cell = floor(p / 0.9);
	vec2 f = fract(p / 0.9) - 0.5;
	float h = vh_hash(cell);
	vec2 o = vec2(vh_hash(cell + 3.1), vh_hash(cell + 7.7)) - 0.5;
	vec2 d = f - o * 0.5;
	float age = fract(TIME * 0.6 + h);
	float r = age * 0.42;
	float dist = length(d);
	ring = (1.0 - smoothstep(0.0, 0.03, abs(dist - r))) * (1.0 - age) * step(h, 0.6);
	return normalize(d + 0.0001) * ring;
}

void fragment() {
	float big = texture(paint_tex, wpos.xz * vec2(0.06, 0.11)).r;
	float fine = texture(fine_tex, wpos.xz * 0.25).r;
	v_stroke = big * 0.7 + fine * 0.3;
	float p = smoothstep(0.42, 0.66, texture(brush_tex, wpos.xz * puddle_scale).r + (big - 0.5) * 0.15) * wetness;
	v_puddle = p;
	vec3 col = albedo.rgb * mix(0.97, 1.03, big) * mix(0.97, 1.03, fine);   // v3b: subtler strokes
	if (paving > 0.5) {
		vec2 g = abs(fract(wpos.xz / 1.2) - 0.5);
		float j = 1.0 - smoothstep(0.46, 0.5, max(g.x, g.y));
		col *= 0.9 + 0.12 * vh_hash(floor(wpos.xz / 1.2));
		col = mix(col * 0.7, col, j);
	}
	vec3 gsheet = vec3(0.0);
	if (color_amt > 0.0) {
		gsheet = texture(color_tex, wpos.xz / color_tile).rgb;
		col = mix(col, gsheet * 1.1, color_amt);
	}
	// Wet: darker albedo but strong painted sheen (shows the ground clearly).
	col = mix(col, col * 0.85, p);
	float ring = 0.0;
	vec2 rp = ripple(wpos.xz, ring) * rain_amount * p;
	ring *= rain_amount * p;
	vec4 z = zone_at(wpos);
	float fd = focus_dim(wpos);
	v_fd = fd;
	col = focus_grade(col, fd);
	ALBEDO = col + vec3(0.05, 0.06, 0.09) * ring * fd;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(rp.x, 0.0, rp.y, 0.0)).xyz * 0.6);
	METALLIC = 0.0;
	SPECULAR = 0.5 * fd;
	ROUGHNESS = mix(0.65, 0.05, p);
	AO = z.a;
	AO_LIGHT_AFFECT = 0.0;
	// Zone bounce + low haze in the zone color, and a faint moon sheen so wet
	// ground reads even far from lights.
	// Painted neon puddle reflections in the sheet glow softly.
	float gl = max(gsheet.r, max(gsheet.g, gsheet.b));
	vec3 gemit = gsheet * smoothstep(0.2, 0.6, gl) * 0.9 * color_amt;
	EMISSION = (col * z.rgb * 1.8 + z.rgb * 0.05 + vec3(0.025, 0.03, 0.05) * p * (0.6 + big * 0.6) + gemit) * fd;
}

void light() {
	float v = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float e = v + (v_stroke - 0.5) * 0.3;
	float s = smoothstep(0.02, 0.1, e) * 0.45 + smoothstep(0.22, 0.36, e) * 0.35 + smoothstep(0.5, 0.68, e) * 0.2;
	DIFFUSE_LIGHT += LIGHT_COLOR * s / PI;
	// Painted shine, long and soft, stronger in puddles.
	vec3 hv = normalize(LIGHT + VIEW);
	float sp = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), 24.0) * ATTENUATION;
	sp = smoothstep(0.12, 0.4, sp + (v_stroke - 0.5) * 0.25);
	SPECULAR_LIGHT += LIGHT_COLOR * sp * (0.12 + v_puddle * 0.9) * 0.5 * v_fd;
}
