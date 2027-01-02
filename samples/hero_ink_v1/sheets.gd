extends SceneTree
## Draws the hero's resting body as three flat sheets for the painter: body (front, left, back, right), arms, head.
## run: gd.sh --path prototype/snowy_anime_godot -s <this file> -- out=<folder>
const Outfit := preload("hero_outfit.gd")
const W := 1344
const H := 768
const SH := "shader_type spatial; render_mode unshaded, cull_disabled; uniform int part; uniform vec3 eye; varying vec3 r; varying vec3 n; varying float cd;
void vertex() { r = VERTEX; n = NORMAL; cd = CUSTOM0.w; }
float h1(vec2 q) { return fract(sin(dot(q, vec2(41.3, 289.1))) * 43758.5); }
float ns(vec2 q) { vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	bool arm = abs(r.x) > 0.205 && r.y > 1.15;
	if (part == 1 ? !arm : arm) discard;
	if (part >= 2 && r.y < 1.38) discard;
	if (part == 3 && abs(cd - 11.45) < 0.4 && r.y < 1.735 && abs(r.x) < 0.10 && r.z > 0.04) discard;
	float l = dot(normalize(n), normalize(eye + vec3(-0.35, 0.75, 0.25)));
	float s = l > 0.55 ? 1.0 : (l > 0.05 ? 0.72 : 0.42);
	vec3 cc = COLOR.rgb;
	// pencilled folds: long ones hanging from the belt, slanted ones on the chest, rings at knees and ankles, creases round the sleeve
	float side = abs(eye.x) > 0.5 ? r.z * eye.x : r.x;
	float fold = 0.0;
	if (r.y > 1.15 && arm) fold = smoothstep(0.60, 0.72, ns(vec2(abs(r.x) * 26.0 + side * 2.0, (r.y + r.z) * 9.0)));
	else if (r.y > 1.04) fold = smoothstep(0.60, 0.70, ns(vec2(side * 15.0 + r.y * 7.0, r.y * 9.0 - side * 8.0)));
	else if (r.y > 0.64) fold = smoothstep(0.56, 0.66, ns(vec2(side * 24.0 / (1.0 + (1.0 - r.y)), r.y * 2.2))) * smoothstep(0.99, 0.90, r.y);
	else fold = smoothstep(0.58, 0.68, ns(vec2(side * 9.0, r.y * 26.0 + side * 12.0)));
	if (COLOR.a > 0.1 || r.y > 1.5) fold = 0.0;
	s *= 1.0 - 0.55 * fold;
	s *= 0.80 + 0.4 * ns(r.xy * 60.0 + r.z * 50.0);
	// drawn guides for the painter: lit sole, eyes, coat front
	vec3 lit = mix(cc * cc * s * 1.5, cc * cc * 1.5, COLOR.a);
	if (part == 0 && r.y < 0.030) lit = vec3(0.01, 0.75, 0.70);
	if (part == 2 && eye.z > 0.5 && n.z > 0.3 && abs(abs(r.x) - 0.036) < 0.014 && abs(r.y - 1.668) < 0.008 && cc.r > 0.7) lit = vec3(0.01);
	if (part == 3 && cc.r > 0.7 && n.z > 0.2 && r.y > 1.55) {      // the face, pencilled in
		lit = cc * cc * (n.x > 0.45 ? 0.95 : 1.25);
		vec2 e = vec2(abs(r.x) - 0.040, r.y - 1.670);
		float lid = 0.0125 - 14.0 * e.x * e.x;
		if (abs(e.x) < 0.024 && e.y < lid && e.y > -0.0095 + 9.0 * e.x * e.x) {
			lit = vec3(0.80, 0.82, 0.86);
			float ir = length(e * vec2(1.0, 0.85));
			if (ir < 0.0105) lit = ir < 0.0050 ? vec3(0.0) : vec3(0.02, 0.22, 0.30);
			if (length(e - vec2(-0.003, 0.004)) < 0.0024) lit = vec3(1.0);
		}
		if (abs(e.x) < 0.026 && abs(e.y - lid) < 0.0030) lit = vec3(0.004);
		if (abs(e.x + 0.001) < 0.026 && abs(e.y - 0.026 + e.x * 0.10 + 6.0 * e.x * e.x) < 0.0036) lit = vec3(0.008);
		if (abs(r.x) < 0.007 && abs(r.y - 1.628) < 0.0018) lit = vec3(0.20, 0.07, 0.05);
		if (abs(r.x) < 0.019 && abs(r.y - 1.598 + r.x * r.x * 8.0) < 0.0020) lit = vec3(0.12, 0.03, 0.03);
	}
	ALBEDO = lit;
}"
const INK := "shader_type spatial; render_mode unshaded, cull_front; uniform int part; uniform float w; varying vec3 r;
void vertex() { r = VERTEX; VERTEX += normalize(NORMAL) * w; }
void fragment() { bool arm = abs(r.x) > 0.205 && r.y > 1.15; if (part == 1 ? !arm : arm) discard; if (part >= 2 && r.y < 1.38) discard; ALBEDO = vec3(0.004, 0.005, 0.012); }"
# one picture: centre, direction the camera looks from, up, metres high, cell
func _initialize() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
	var F := Vector3.BACK; var B := Vector3.FORWARD; var U := Vector3.UP
	var body := []
	for d in [F, Vector3.RIGHT, B, Vector3.LEFT]: body.append([Vector3(0, 0.95, -0.02), d, U, 1.92])
	var head := []
	for d in [F, Vector3.RIGHT, B, Vector3.LEFT]: head.append([Vector3(0, 1.64, -0.01), d, U, 0.52 * 768.0 / 336.0])
	var arms := []
	for row in [[F, U], [B, U], [U, B], [Vector3.DOWN, F]]:
		for sx in [-1.0, 1.0]: arms.append([Vector3(sx * 0.53, 1.415 if row[1] == U else 1.42, -0.035), row[0], row[1], 0.20])
	var face := [[Vector3(0, 1.645, -0.01), F, U, 0.34]]
	for p in 4:
		var set: Array = [body, arms, head, face][p]
		var cw: int = W / [4, 2, 4, 1][p]
		var ch: int = H if p != 1 else H / 4
		var sheet := Image.create(W, H, false, Image.FORMAT_RGB8)
		for k in set.size():
			var v := SubViewport.new(); v.size = Vector2i(cw, ch) * 2; v.own_world_3d = true; v.msaa_3d = Viewport.MSAA_8X
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
			var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
			e.environment.background_color = Color(0.20, 0.22, 0.30); v.add_child(e)
			var mi := MeshInstance3D.new(); mi.mesh = Outfit.hero(); v.add_child(mi)
			var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH; m.set_shader_parameter("part", p); m.set_shader_parameter("eye", set[k][1])
			var ink := ShaderMaterial.new(); ink.shader = Shader.new(); ink.shader.code = INK; ink.set_shader_parameter("part", p); ink.set_shader_parameter("w", [0.007, 0.003, 0.0035, 0.002][p])
			m.next_pass = ink; mi.material_override = m
			var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = set[k][3]; v.add_child(c)
			c.look_at_from_position(set[k][0] + set[k][1] * 3.0, set[k][0], set[k][2]); c.current = true
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, cw, ch), Vector2i(k % (W / cw) * cw, k / (W / cw) * ch))
			v.queue_free()
		sheet.save_png("%s/%s.png" % [out, ["body", "arms", "head", "face"][p]])
	print("OK sheets")
	quit()
