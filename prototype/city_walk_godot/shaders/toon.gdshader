// Painted surface shader (buildings, props, player, interiors).
// - World-scale triplanar brush strokes (textures cropped from the reference
//   paintings + synthetic dabs), uneven paint coverage, dry-brush edge wear.
// - Per-building paint through instance uniforms: base color, wall material
//   (1 concrete, 2 brick, 3 rusted metal, 4 tiles, 5 plaster), stroke angle /
//   size, grime and streak amount, box size (edges, base-to-top gradient).
// - Light: 3 soft steps whose edges are broken by the strokes, so pools of
//   neon and lamp light end in brushed edges, not clean bands.
// - Zone light pockets (ambient level + bounce tint), cutaway, painted rim.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 albedo : source_color = vec4(0.23, 0.17, 0.42, 1.0);
uniform sampler2D brush_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D fine_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float brush_scale = 0.12;
uniform float brush_strength = 0.15;   // v3b: was 0.45
uniform float stroke_amt = 0.33;       // v3b: stroke contrast vs v2 (1.0 = v2)
uniform float grime = 0.35;
uniform float rim_strength = 0.12;
uniform vec4 rim_color : source_color = vec4(0.72, 0.78, 0.95, 1.0);
uniform bool see_through = true;
uniform float mat_type = 1.0;          // used when no instance paint is set
uniform float zone_bounce = 1.0;
uniform bool small_fade = false;       // signs, poles, awnings, railings: thin out near the player

instance uniform vec4 i_color = vec4(0.0);   // rgb base, a = material (0 = use uniforms)
instance uniform vec4 i_stroke = vec4(0.0);  // angle (rad), size mult, grime, streaks
instance uniform vec4 i_size = vec4(0.0);    // half size xyz, w = floor height (< 0: stage-set cut top)
instance uniform vec4 i_sheet = vec4(-1.0, 0.0, 9.0, 0.0);  // v3: facade cell (-1 none), amount, tile m, roof cell
// v4 object bundle (world/objects/<id>): own painted street faces + rules.
instance uniform vec4 i_face = vec4(-1.0, -1.0, 1.0, 0.0);   // layer +Z face, layer +X face, height m, amount
instance uniform vec4 i_frect = vec4(0.0, 0.0, 1.0, 1.0);    // building x0, z0, width, depth
instance uniform vec4 i_light = vec4(0.35, 0.2, 0.25, 1.0);  // lit windows night, dusk, neon broken, neon saved
instance uniform vec4 i_flags = vec4(1.0, 0.5, 0.0, 0.0);    // cutaway allowed, rain sheen
uniform sampler2DArray face_tex : source_color, filter_linear_mipmap, repeat_disable;
global uniform float neon_level;
global uniform float rain_amount;

// v3: painted facade atlas (3 x 3 cells, SDXL img2img from the approved refs,
// seamless). Cells: 0 market, 1 stacks, 2 shack, 3 brick, 4 tower, 5 alley,
// 6 roof, 7 interior wall, 8 paving.
uniform sampler2D facade_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float facade_glow = 1.6;      // painted windows / signs in the sheet glow
uniform float facade_base = 0.32;     // dim self-lit share of the painted sheet

global uniform float mood;
#include "res://shaders/cutaway.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;
varying vec3 lpos;
varying vec3 onrm;
varying float v_stroke;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lpos = VERTEX;
	onrm = NORMAL;
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Triplanar sample, uv rotated by the stroke angle and stretched into strokes.
float tri(sampler2D t, vec3 p, vec3 n, float sc, float ang, vec2 stretch) {
	vec3 b = pow(abs(n), vec3(4.0));
	b /= (b.x + b.y + b.z + 0.0001);
	float x = texture(t, rot2(p.zy * sc, ang) * stretch).r;
	float y = texture(t, rot2(p.xz * sc, ang + 0.7) * stretch).r;
	float z = texture(t, rot2(p.xy * sc, ang) * stretch).r;
	return x * b.x + y * b.y + z * b.z;
}

float line(float v, float w) {
	float f = abs(fract(v) - 0.5);
	return 1.0 - smoothstep(0.5 - w, 0.5, f);
}

void fragment() {
	float rim_cut = 0.0;
	bool can_cut = i_flags.x > 0.5;
	if (see_through && can_cut && view_cut(VERTEX, wpos, rim_cut)) {
		discard;
	}
	if (focus_cut(wpos) || (small_fade && can_cut && small_cut(VERTEX, wpos, FRAGCOORD.xy))) {
		discard;
	}
	bool painted = i_color.a > 0.0;
	vec3 base = painted ? i_color.rgb : albedo.rgb;
	float mt = painted ? i_color.a : mat_type;
	float ang = painted ? i_stroke.x : 0.0;
	float smul = painted ? i_stroke.y : 1.0;
	float gr = painted ? i_stroke.z : grime;
	float streaks = painted ? i_stroke.w : 0.4;

	// Brush strokes: big strokes, fine dabs, uneven coverage.
	// v3b: strokes kept visible but subtle (about a third of v2), so shapes read crisp.
	float big = tri(paint_tex, wpos, wnrm, 0.17 * smul, ang, vec2(1.0, 1.0));
	float fine = tri(fine_tex, wpos, wnrm, 0.33 * smul, ang * 1.5, vec2(1.0, 1.0));
	float cover = smoothstep(0.2, 0.8, tri(brush_tex, wpos, wnrm, 0.05, 0.0, vec2(1.0, 2.0)) + (big - 0.5) * 0.35);
	v_stroke = 0.5 + (big * 0.7 + fine * 0.3 - 0.5) * stroke_amt;
	vec3 under = base * vec3(0.93, 0.92, 0.97);          // cooler, darker underpaint
	vec3 col = mix(under, base, cover);
	col *= mix(1.0 - 0.14 * stroke_amt * 3.0, 1.0 + 0.12 * stroke_amt * 3.0, big) * mix(1.0 - 0.12 * stroke_amt * 3.0, 1.0 + 0.1 * stroke_amt * 3.0, fine);

	// Material pattern, along the face (u) and up (y).
	vec3 an = abs(wnrm);
	bool top = an.y > 0.6;
	float u = an.x > an.z ? wpos.z : wpos.x;
	if (!top) {
		if (mt > 1.5 && mt < 2.5) {           // brick courses with staggered joints
			float row = floor(wpos.y / 0.3);
			float jx = line(u / 0.62 + row * 0.5, 0.04);
			float jy = line(wpos.y / 0.3, 0.06);
			col *= 1.0 - 0.14 * max(jx, jy);
			col *= 0.92 + 0.16 * vh_hash(vec2(floor(u / 0.62 + row * 0.5), row));
		} else if (mt > 2.5 && mt < 3.5) {    // corrugated rusted metal
			col *= 0.9 + 0.1 * sin(u * 21.0);
			float rust = smoothstep(0.55, 0.75, vh_noise(vec2(u * 0.7, wpos.y * 0.35)) + (fine - 0.5) * 0.6);
			col = mix(col, vec3(0.30, 0.15, 0.09) * mix(0.7, 1.2, big), rust * 0.75);
		} else if (mt > 3.5 && mt < 4.5) {    // tiles
			float g = max(line(u / 0.5, 0.05), line(wpos.y / 0.5, 0.05));
			col *= 0.94 + 0.12 * vh_hash(floor(vec2(u, wpos.y) / 0.5));
			col = mix(col, col * 1.3 + 0.01, g * 0.5);
		} else if (mt > 0.5 && mt < 1.5) {    // cast concrete: form-work seams
			col *= 1.0 - 0.1 * max(line(wpos.y / 1.6, 0.025), line(u / 3.1, 0.02));
		}
		// Floor slab bands.
		if (painted && i_size.w != 0.0) {
			col *= 1.0 - 0.18 * line((wpos.y - 0.2) / abs(i_size.w), 0.035);
		}
		// Grime streaks running down from ledges, dirt near the ground.
		float st = texture(paint_tex, vec2(u * 0.55, wpos.y * 0.02)).r;
		float drip = smoothstep(0.5, 0.75, st) * streaks;
		col *= 1.0 - drip * 0.35;
		col *= mix(1.0 - gr * 0.55, 1.0, smoothstep(0.0, 2.8, wpos.y));
	} else {
		// Flat roofs: tar, patched, darker, calmer strokes.
		col = mix(base * mix(0.85, 1.1, fine), col, 0.4);
		col *= 0.6 * mix(0.85, 1.15, vh_noise(wpos.xz * 0.4));
	}

	// v3: painted facade / roof sheet over the procedural paint.
	vec3 sheet_emit = vec3(0.0);
	float cellf = top ? i_sheet.w : i_sheet.x;
	if (painted && cellf >= 0.0 && i_sheet.y > 0.0) {
		vec2 fuv = top ? wpos.xz / i_sheet.z : vec2(u / i_sheet.z, -wpos.y / i_sheet.z);
		vec2 cell = vec2(mod(cellf, 3.0), floor(cellf / 3.0));
		vec2 auv = (cell + 0.01 + fract(fuv) * 0.98) / 3.0;
		vec3 fac = textureGrad(facade_tex, auv, dFdx(fuv) / 3.0, dFdy(fuv) / 3.0).rgb;
		float fl = max(fac.r, max(fac.g, fac.b));
		// Keep the building's own hue a little so neighbours still differ.
		vec3 tinted = fac * mix(vec3(1.0), base / max(dot(base, vec3(0.333)), 0.01) * 0.5 + 0.5, 0.3);
		col = mix(col, tinted * 1.15, i_sheet.y);
		// The sheet is a painting with its own light: a dim self-lit base so
		// its strokes and detail read in the dark, plus its windows / neon glow.
		sheet_emit = fac * (facade_base + smoothstep(0.22, 0.7, fl) * facade_glow) * i_sheet.y;
	}

	// v4: this building's own painting on its street faces (painted over a
	// Godot render of the same faces, so windows and signs line up).
	if (painted && i_face.w > 0.0 && !top) {
		bool fx = an.x > an.z;
		float layer = fx ? i_face.y : i_face.x;
		// Only the street faces (+X, +Z) carry the painting; back walls keep the procedural paint.
		bool street_face = fx ? wnrm.x > 0.0 : wnrm.z > 0.0;
		if (layer >= 0.0 && street_face) {
			float uu = fx ? (i_frect.y + i_frect.w - wpos.z) / i_frect.w : (wpos.x - i_frect.x) / i_frect.z;
			vec2 fuv = clamp(vec2(uu, 1.0 - wpos.y / i_face.z), 0.0, 1.0);
			vec3 fac = texture(face_tex, vec3(fuv, layer)).rgb;
			float fl = max(fac.r, max(fac.g, fac.b));
			float dusk = clamp((1.0 - neon_level) / 0.45, 0.0, 1.0);
			float lit = mix(i_light.x, i_light.y, dusk) / 0.35;
			float neon = mix(i_light.z, i_light.w, mood);
			col = mix(col, fac * 1.1, i_face.w);
			sheet_emit = fac * (facade_base + smoothstep(0.22, 0.7, fl) * facade_glow * clamp(lit * neon, 0.0, 2.0)) * i_face.w;
		}
	}

	// Painted gradient: dark base to lighter top of each building.
	if (painted && i_size.y > 0.0) {
		float h = clamp((lpos.y + i_size.y) / (2.0 * i_size.y), 0.0, 1.0);
		col *= mix(0.7, 1.12, h);
		// Dry-brush highlight on box edges.
		vec3 ed = i_size.xyz - abs(lpos);
		float e;
		vec3 on = abs(onrm);
		if (on.x > 0.5) { e = min(ed.y, ed.z); }
		else if (on.y > 0.5) { e = min(ed.x, ed.z); }
		else { e = min(ed.x, ed.y); }
		float edge = 1.0 - smoothstep(0.04, 0.45, e);
		float dry = edge * smoothstep(0.45, 0.7, fine + big * 0.3);
		col = mix(col, col * 1.55 + vec3(0.02, 0.02, 0.035), dry * 0.25);
		// Thin hand-drawn ink line on the box edges (Night Navy, not black).
		float ink = 1.0 - smoothstep(0.03, 0.06, e);   // crisp, even edge line
		col = mix(col, vec3(0.018, 0.02, 0.05), ink * 0.8);
	} else {
		col *= mix(1.0 - gr * 0.4, 1.0, clamp(wpos.y / 3.0, 0.0, 1.0));
	}

	// Stage-set building (near side of a street): its top is a painted cut,
	// a flat dark section with a light brushed line along the edge.
	if (painted && i_size.w < 0.0 && onrm.y > 0.5) {
		vec3 ed2 = i_size.xyz - abs(lpos);
		float e2 = min(ed2.x, ed2.z);
		col = vec3(0.03, 0.03, 0.07) * mix(0.8, 1.25, big);
		float edge_line = 1.0 - smoothstep(0.05, 0.16 + fine * 0.08, e2);
		col = mix(col, base * 2.2 + vec3(0.03, 0.025, 0.05), edge_line * 0.8);
	}
	// Inside faces seen through a cut: flat dark section color.
	if (!FRONT_FACING) {
		col = vec3(0.035, 0.035, 0.075) * mix(0.8, 1.2, big);
	}
	// Cut edge: thin dark painted line.
	col = mix(col, vec3(0.02, 0.025, 0.06), rim_cut * 0.85);

	vec4 z = zone_at(wpos);
	float fd = focus_dim(wpos);
	col = focus_grade(col, fd);
	ALBEDO = col;
	ROUGHNESS = 1.0 - rain_amount * i_flags.y * 0.5;
	AO = z.a;
	AO_LIGHT_AFFECT = 0.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	rim *= smoothstep(0.4, 0.65, v_stroke);
	vec3 haze = z.rgb * 0.06 * (1.0 - smoothstep(0.0, 14.0, wpos.y));
	EMISSION = (rim_color.rgb * rim * rim_strength + col * z.rgb * 1.8 * zone_bounce + haze + sheet_emit) * fd;
}

void light() {
	float v = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float e = v + (v_stroke - 0.5) * brush_strength * 0.7;
	// 3 soft steps, edges broken by the stroke texture.
	float s = smoothstep(0.03, 0.11, e) * 0.42 + smoothstep(0.18, 0.3, e) * 0.33 + smoothstep(0.36, 0.48, e) * 0.25;
	DIFFUSE_LIGHT += LIGHT_COLOR * s / PI;
}
