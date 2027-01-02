## v4 tool: render the flat front of every building's two street faces
## (+X and +Z), so the Kaggle painter can paint over the REAL 3D shape.
## Windows, signs and ledges in the painting then land where the 3D ones are.
##
## Run (needs a display, not --headless):
##   godot --path . -s res://tools/render_fronts.gd -- --out=<folder>
## Writes <out>/front_<id>_<x|z>.png, roof_<id>.png (top down), iso_<id>.png
## (locked iso angle, 30 down / 45 turned) and <out>/fronts.json.
extends SceneTree

const PX_PER_M := 64.0
const CAM_OUT := 1.4          # m in front of the face; nearer things are cut by the near plane

var city: CityGen
var vp: SubViewport
var cam: Camera3D
var jobs: Array = []
var k := -1
var wait := 0
var out_dir := ""
var meta: Array = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for g in ["cut_radius", "see_amt", "focus_on"]:
		RenderingServer.global_shader_parameter_set(g, 0.0)
	RenderingServer.global_shader_parameter_set("roof_cut_box", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("side_clip", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("mood", 1.0)
	RenderingServer.global_shader_parameter_set("neon_level", 1.0)
	RenderingServer.global_shader_parameter_set("rain_amount", 0.0)

	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	city = CityGen.new()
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
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 0.8
	vp.add_child(sun)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.05
	cam.far = CAM_OUT + 3.0
	vp.add_child(cam)
	cam.current = true

	for i in city.buildings.size():
		var b: Dictionary = city.buildings[i]
		if float(b["h"]) <= 1.0:
			continue
		var r: Rect2 = b["rect"]
		var h := float(b["h"]) + 0.6
		# +Z face: spans x, camera looks -Z.  +X face: spans z, camera looks -X.
		jobs.append({"id": i, "face": "z", "w": r.size.x, "h": h,
			"pos": Vector3(r.get_center().x, h * 0.5, r.end.y + CAM_OUT), "yaw": 0.0})
		jobs.append({"id": i, "face": "x", "w": r.size.y, "h": h,
			"pos": Vector3(r.end.x + CAM_OUT, h * 0.5, r.get_center().y), "yaw": PI * 0.5})
		# Roof: straight down, just above the top (near plane hides what is higher).
		jobs.append({"id": i, "face": "roof", "w": r.size.x, "h": r.size.y, "size": r.size.y,
			"pos": Vector3(r.get_center().x, h + 0.4, r.get_center().y), "rot": Vector3(-PI * 0.5, 0, 0), "far": h + 1.0})
		# Iso: the game's locked camera angle, framed on this building.
		var basis := Basis.from_euler(Vector3(deg_to_rad(-30.0), deg_to_rad(45.0), 0.0))
		var c := Vector3(r.get_center().x, h * 0.5, r.get_center().y)
		var span := maxf(h * 1.2, (r.size.x + r.size.y) * 0.75)
		jobs.append({"id": i, "face": "iso", "w": span, "h": span, "size": span,
			"pos": c + basis.z * 60.0, "rot": basis.get_euler(), "far": 120.0, "near": 1.0})
	print("fronts to render: ", jobs.size())
	process_frame.connect(_step)


func _step() -> void:
	if wait > 0:
		wait -= 1
		return
	if k >= 0:
		var j: Dictionary = jobs[k]
		var img := vp.get_texture().get_image()
		var name := ("front_%03d_%s.png" % [j["id"], j["face"]]) if j["face"] in ["x", "z"] else ("%s_%03d.png" % [j["face"], j["id"]])
		img.save_png(out_dir.path_join(name))
		meta.append({"id": j["id"], "face": j["face"], "w": j["w"], "h": j["h"], "file": name,
			"px": [img.get_width(), img.get_height()]})
	k += 1
	if k >= jobs.size():
		var f := FileAccess.open(out_dir.path_join("fronts.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(meta, " "))
		print("done ", meta.size())
		quit()
		return
	var j: Dictionary = jobs[k]
	vp.size = Vector2i(maxi(64, int(j["w"] * PX_PER_M)), maxi(64, int(j["h"] * PX_PER_M)))
	cam.size = j.get("size", j["h"])
	cam.position = j["pos"]
	cam.rotation = j.get("rot", Vector3(0, j.get("yaw", 0.0), 0))
	cam.near = j.get("near", 0.05)
	cam.far = j.get("far", CAM_OUT + 3.0)
	wait = 3
