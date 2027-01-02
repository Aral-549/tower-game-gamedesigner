extends RefCounted
## Sample only: puts the painted sheets on the running game's hero without changing a game file.
static func smooth_mesh(src: ArrayMesh) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var sum := {}
	for k in v.size():
		var key := Vector3i((v[k] * 2000.0).round())
		sum[key] = sum.get(key, Vector3.ZERO) + n[k]
	var c1 := PackedFloat32Array()
	for k in v.size():
		n[k] = (sum[Vector3i((v[k] * 2000.0).round())] as Vector3).normalized()
		for q in 3: c[k * 4 + q] = v[k][q]
		c1.append_array(PackedFloat32Array([n[k].x, n[k].y, n[k].z, 0.0]))
		# legs hidden by the coat carry on with the trousers' paint instead of the coat's
		if absf(a[Mesh.ARRAY_COLOR][k].r - 0.15) + absf(a[Mesh.ARRAY_COLOR][k].g - 0.16) + absf(a[Mesh.ARRAY_COLOR][k].b - 0.25) < 0.03 and v[k].y > 0.60: c[k * 4 + 1] = 0.60 - (v[k].y - 0.60) * 0.5
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_CUSTOM1] = c1
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return m

static func shader(here: String) -> Shader:
	var t := FileAccess.get_file_as_string("res://living/toon.gdshader")
	t = t.replace('#include "paint.gdshaderinc"', '#include "res://living/paint.gdshaderinc"').replace('#include "mats.gdshaderinc"', '#include "res://living/mats.gdshaderinc"\n' + FileAccess.get_file_as_string(here + "/hero_paint.gdshaderinc") + "\nvarying vec3 rest_n;")
	t = t.replace("code = CUSTOM0.w;", "code = CUSTOM0.w; rest_n = CUSTOM1.xyz;")
	# the painting brings its own folds and shadows: softer steps of light on top of it
	t = t.replace("float cel = l > 0.52 ? 1.12 : (l > 0.02 ? 0.80 : 0.50);", "float cel = l > 0.42 ? 0.98 : (l > -0.05 ? 0.72 : 0.44);")
	var a := t.find("	vec3 rn = ")
	var b := t.find("	vec3 col = flat_c")
	t = t.substr(0, a) + "	vec3 pic = hero_at(rest, normalize(rest_n));\n	float lit_part = COLOR.a * smoothstep(0.10, 0.35, max(pic.r, max(pic.g, pic.b)) - min(pic.r, min(pic.g, pic.b)));\n	vec3 own = flat_c;\n	float weave = 1.0;\n	if (code > -0.5 && rest.y < 1.52) { float tn = step(99.0, code); float cc = code - 100.0 * tn; weave = mix(1.0, clamp(lum(mat_at(rest, normalize(rest_n), floor(cc), tn)), 0.55, 1.5), 0.55); }\n	bool pur = pic.r > pic.g * 1.7 && pic.b > pic.g * 1.7 && pic.r > 0.07;\n	bool cya = pic.g > pic.r * 2.5 && pic.b > pic.r * 2.5 && pic.g > 0.20;\n	if (rest.y < 1.52 && rest.y > 0.10 && ((pur && own.r < own.g * 1.3) || (cya && COLOR.a < 0.3))) pic = own * 0.75;   // a neighbour's colour that ran over the edge\n	bool gold = pic.r > 0.5 && pic.b < pic.r * 0.35 && abs(rest.x) > 0.25;\n	lit_part = gold || cya ? lit_part * (gold ? 0.35 : 1.0) : 0.0;\n	if (rest.x < -0.25 && rest.y > 1.1 && !gold) pic *= 0.72;\n	bool face = own.r > 0.35 && own.r > own.b * 1.2 && own.g < own.r * 0.9 && rest.y > 1.545 && rest.y < 1.80 && abs(rest.x) < 0.11 && normalize(rest_n).z > 0.15 && code < -0.5;\n	vec2 fq = vec2(0.5 + rest.x / 0.595, 0.5 - (rest.y - 1.645) / 0.34);\n	vec3 fp = textureGrad(hero_tex, vec3(fq, 3.0), dFdx(fq), dFdy(fq)).rgb;\n	if (face) { pic = fp * vec3(0.80, 0.69, 0.68); lit_part = 0.0; }\n	else if (rest.y < 1.545 && rest.y > 1.44 && abs(rest.x) < 0.13 && pic.r > 0.35 && pic.g > pic.b) pic = vec3(0.20, 0.05, 0.28);   // no bare neck through the scarf\n	flat_c = pic * weave;\n	if (!face && rest.y > 1.5 && abs(rest.x) < 0.2) {\n		if (abs(code - 1.0) < 0.5 || COLOR.r > 0.95 && COLOR.a > 0.5) { flat_c = own; lit_part = COLOR.a; }\n		else if (COLOR.a > 0.02 && COLOR.g > COLOR.r) { flat_c = mix(pic, vec3(0.02, 0.62, 0.52) * (0.75 + 2.0 * lum(pic)), min(COLOR.a * 1.6, 1.0)); lit_part = 0.0; }\n	}\n	if (rest.x > 0.69 && rest.y > 1.1) flat_c = own * (0.35 + 0.65 * smoothstep(0.05, 0.6, lum(pic)));\n" + t.substr(b)
	t = t.replace("vec3 col = flat_c * tint * cel", "if (face) cel = 0.90 + 0.10 * smoothstep(-0.4, 0.2, l);\n	vec3 col = flat_c * tint * cel")
	t = t.replace("* (0.55 + 0.75 * star);", "* (0.55 + 0.75 * star) * (rest.y > 1.5 ? 0.25 : 1.0);")
	# ink hatching where the light does not reach, drawn on the cloth itself
	t = t.replace("vec3 col = flat_c * tint", "vec2 hq = abs(rest_n.x) > abs(rest_n.z) ? rest.zy : rest.xy;\n	float hl = (hq.x * 0.8 + hq.y) * 62.0 + vnoise(hq * 14.0) * 1.3;\n	float hw = fwidth(hl);\n	float hatch = 1.0 - smoothstep(0.16, 0.16 + hw * 1.2, abs(fract(hl) - 0.5));\n	hatch *= smoothstep(0.34, -0.10, l + (vnoise(hq * 9.0) - 0.5) * 0.7) * (1.0 - smoothstep(0.35, 0.7, hw));\n	flat_c *= 1.0 - 0.75 * hatch * (1.0 - step(1.52, rest.y)) * (1.0 - lit_part);\n	vec3 col = flat_c * tint")
	t = t.replace("mix(col, flat_c * 1.7, COLOR.a)", "mix(col, flat_c * 1.7, lit_part)").replace("step(0.70, rim)", "step(0.82, rim)")
	var s := Shader.new()
	s.code = t
	return s

static func sheets(dir: String) -> Texture2DArray:
	var l: Array[Image] = []
	for n in ["body", "arms", "head", "face"]:
		var im := Image.load_from_file("%s/%s.png" % [dir, n])
		im.convert(Image.FORMAT_RGB8)
		im.generate_mipmaps()
		im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
		l.append(im)
	var t := Texture2DArray.new()
	t.create_from_images(l)
	return t

static func dress(g, here: String, dir: String) -> void:
	var m := smooth_mesh(load(here + "/hero_outfit.gd").hero())
	var sh := shader(here)
	var tx := sheets(dir)
	g.room_vp.size *= 2
	for c in g.room_view.who.get_children():
		if c is Sprite2D and c.texture is ViewportTexture: c.scale *= 0.5
	(g.room_rig.mesh.material_override.next_pass as ShaderMaterial).set_shader_parameter("w", 0.008)
	for r in [g.room_rig, g.player.rig]:
		var lift = load(here + "/head_up.gd").new()
		r.mesh.get_parent().add_child(lift)
		r.mesh.mesh = m
		var mt: ShaderMaterial = (r.mesh.material_override as ShaderMaterial).duplicate()
		mt.shader = sh
		mt.set_shader_parameter("hero_tex", tx)
		r.mesh.material_override = mt
