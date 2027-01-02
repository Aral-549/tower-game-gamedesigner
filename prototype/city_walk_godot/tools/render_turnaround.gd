## v4 tool: flat turnaround of ONE building (front, back, left, right, top),
## the gray-box guide for a Kaggle painted turnaround sheet.
##   godot --path . -s res://tools/render_turnaround.gd -- --id=<build index> --out=<folder>
## Writes <out>/front.png back.png left.png right.png top.png + views.json.
## front = +Z face, back = -Z, right = +X, left = -X (as seen standing in front of each).
extends SceneTree

const PX_PER_M := 64.0
const OUT_M := 1.4

var vp: SubViewport
var cam: Camera3D
var jobs: Array = []
var k := -1
var wait := 0
var out_dir := ""
var meta := {}


func _init() -> void:
	var id := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--id="):
			id = int(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out_dir)
	for g in ["cut_radius", "see_amt", "focus_on", "rain_amount"]:
		RenderingServer.global_shader_parameter_set(g, 0.0)
	RenderingServer.global_shader_parameter_set("roof_cut_box", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("side_clip", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("mood", 1.0)
	RenderingServer.global_shader_parameter_set("neon_level", 1.0)
	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var city := CityGen.new()
	vp.add_child(city)
	city.build()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.85)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	cam.current = true

	var b: Dictionary = city.buildings[id]
	var r: Rect2 = b["rect"]
	var h := float(b["h"]) + 1.2
	var c := r.get_center()
	meta = {"id": id, "w": r.size.x, "d": r.size.y, "h": h}
	jobs = [
		{"n": "front", "w": r.size.x, "h": h, "pos": Vector3(c.x, h * 0.5, r.end.y + OUT_M), "rot": Vector3.ZERO},
		{"n": "back", "w": r.size.x, "h": h, "pos": Vector3(c.x, h * 0.5, r.position.y - OUT_M), "rot": Vector3(0, PI, 0)},
		{"n": "right", "w": r.size.y, "h": h, "pos": Vector3(r.end.x + OUT_M, h * 0.5, c.y), "rot": Vector3(0, PI * 0.5, 0)},
		{"n": "left", "w": r.size.y, "h": h, "pos": Vector3(r.position.x - OUT_M, h * 0.5, c.y), "rot": Vector3(0, -PI * 0.5, 0)},
		{"n": "top", "w": r.size.x, "h": r.size.y, "pos": Vector3(c.x, h + 0.2, c.y), "rot": Vector3(-PI * 0.5, 0, 0), "far": h + 0.5},
	]
	process_frame.connect(_step)


func _step() -> void:
	if wait > 0:
		wait -= 1
		return
	if k >= 0:
		var j: Dictionary = jobs[k]
		vp.get_texture().get_image().save_png(out_dir.path_join(j["n"] + ".png"))
	k += 1
	if k >= jobs.size():
		var f := FileAccess.open(out_dir.path_join("views.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(meta, " "))
		print("done turnaround ", meta)
		quit()
		return
	var j: Dictionary = jobs[k]
	vp.size = Vector2i(int(j["w"] * PX_PER_M), int(j["h"] * PX_PER_M))
	cam.size = j["h"]
	cam.position = j["pos"]
	cam.rotation = j["rot"]
	cam.near = 0.05
	cam.far = j.get("far", OUT_M + 3.0)
	wait = 3
