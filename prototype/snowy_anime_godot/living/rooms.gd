extends Node
## Rooms in the ink style, and behind their glass what really lies outside the door the hero came through. Contract: contracts/rooms_ink_v1.md
## Uses the material of story.gd (living/room.gdshader). Anything missing: the old picture stays.
const DIR := "res://living/rooms/"

var g                               # living_city
var dir := DIR                      # other folder only in checks
var on := false                     # the picture shown now is one of ours
var shown: Texture2D                # what this file put on the wall last
var key := ""
var box := {}                       # room -> Rect2 of its glass, 0..1

func setup(game) -> void:
	g = game
	g._log({"stage": "rooms", "painted": _count(DIR, "jpg"), "views": _count(DIR + "views/", "jpg")})

func _count(dir: String, ext: String) -> int:
	var n := 0
	for f in (DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()):
		n += 1 if f.get_extension() == ext else 0
	return n

static func _tex(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var im := Image.load_from_file(path)
	return ImageTexture.create_from_image(im) if im != null and not im.is_empty() else null

func _glass_box(nm: String, im: Image) -> Rect2:
	if not box.has(nm):
		var s: Image = im.duplicate()
		s.resize(160, 90, Image.INTERPOLATE_BILINEAR)
		var a := Vector2(1, 1)
		var b := Vector2.ZERO
		for y in 90:
			for x in 160:
				if s.get_pixel(x, y).r > 0.5:
					a = a.min(Vector2(x / 160.0, y / 90.0))
					b = b.max(Vector2((x + 1) / 160.0, (y + 1) / 90.0))
		box[nm] = Rect2(a, (b - a).max(Vector2(0.01, 0.01)))
	return box[nm]

func door() -> int:
	return CityWorld.doors.find(g.door_now)

## called every frame by story.gd: puts our picture up when the hero has come into another room or through another door
func frame(m: ShaderMaterial) -> void:
	var v = g.room_view
	if not g.in_room:
		if key != "":
			key = ""                     # 5K pictures are not kept while nobody is in the room
			on = false
			shown = null
			v.pic.texture = null
			m.set_shader_parameter("view", null)
			m.set_shader_parameter("glass", null)
			m.set_shader_parameter("open", 0.0)
		return
	var want := "%s#%d" % [v.room, door()]
	if want != key or on and v.pic.texture != shown:
		key = want
		var nm: String = v.room.get_file().get_basename()
		var pic := _tex(dir + nm + ".jpg")
		var glass := _tex(dir + nm + "_glass.png")
		var out := _tex(dir + "views/%03d.jpg" % door())
		on = pic != null
		if on:
			shown = pic
			v.pic.texture = pic
		var has: bool = on and glass != null and out != null
		m.set_shader_parameter("open", 1.0 if has else 0.0)
		if has:
			var r := _glass_box(nm, glass.get_image())
			m.set_shader_parameter("glass", glass)
			m.set_shader_parameter("view", out)
			m.set_shader_parameter("area", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		g._log({"stage": "room", "room": nm, "door": door(), "painted": on, "view": has})
	m.set_shader_parameter("at", v.pos.x)
