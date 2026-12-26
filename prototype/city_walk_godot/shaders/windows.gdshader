// Window quads drawn with a MultiMesh. INSTANCE_CUSTOM: r = lit seed (already
// divided by the building's lit factor), g = color pick (amber / pink / cyan /
// cold white), b = curtain seed, a = frame style (0 plain, 0.5 mullion, 1 blinds).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 amber : source_color = vec4(1.0, 0.706, 0.361, 1.0);
uniform vec4 pink : source_color = vec4(1.0, 0.478, 0.784, 1.0);
uniform vec4 cyan : source_color = vec4(0.18, 0.9, 0.94, 1.0);
uniform vec4 cold : source_color = vec4(0.75, 0.82, 1.0, 1.0);
uniform vec4 dark : source_color = vec4(0.05, 0.06, 0.13, 1.0);
uniform float energy = 1.25;
uniform sampler2D fine_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

global uniform float mood;
#include "res://shaders/cutaway.gdshaderinc"

varying vec3 wpos;
varying vec4 cd;

void vertex() {
	cd = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = 0.0;
	if (view_cut(VERTEX, wpos, rim) || focus_cut(wpos)) {
		discard;
	}
	float lit_ratio = mix(0.1, 0.55, mood);
	float on = step(cd.r, lit_ratio);
	vec3 c = cd.g < 0.55 ? amber.rgb : (cd.g < 0.75 ? pink.rgb : (cd.g < 0.9 ? cyan.rgb : cold.rgb));
	vec2 uv = UV;
	float frame = step(0.07, uv.x) * step(uv.x, 0.93) * step(0.07, uv.y) * step(uv.y, 0.93);
	if (cd.a > 0.3 && cd.a < 0.7) {
		frame *= 1.0 - step(abs(uv.x - 0.5), 0.03);      // mullion
	}
	float curtain = step(uv.y, cd.b * 0.6);
	float glow = mix(1.0, 0.5, uv.y) * mix(1.0, 0.4, curtain);
	if (cd.a > 0.7) {
		glow *= 0.65 + 0.35 * step(0.5, fract(uv.y * 9.0)); // blinds
	}
	// Painted glass: uneven, a bit smeared, never a flat sticker.
	float p = texture(fine_tex, wpos.xy * 0.7 + wpos.zy * 0.7).r;
	vec3 litc = c * energy * glow * mix(0.92, 1.05, p);   // v3b: clean glass, no smear
	vec3 off = dark.rgb * mix(0.7, 1.4, p);
	float fd = focus_dim(wpos);
	ALBEDO = focus_grade(mix(dark.rgb * 0.5, mix(off, litc, on), frame), fd) * fd;
}
