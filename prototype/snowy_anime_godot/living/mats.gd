extends RefCounted
## The 12 material layers. A painted 2048 px file in mat/ replaces the local stand-in of the same name.
const NAMES := ["hull", "machine", "quilt", "wool", "canvas", "leather", "wood", "concrete", "rustwall", "road", "snow", "hair"]
enum { HULL, MACHINE, QUILT, WOOL, CANVAS, LEATHER, WOOD, CONCRETE, RUSTWALL, ROAD, SNOW, HAIR }
const NONE := -1.0
const GLASS := -2.0
static var tex: Texture2DArray
static var mean := PackedVector4Array()

static func code(layer: int, strength := 0.9, turned := false) -> float:
	return layer + clampf(strength, 0.0, 0.98) * 0.5 + (100.0 if turned else 0.0)

static func setup(mats: Array) -> void:
	if tex == null:
		var imgs: Array[Image] = []
		var size := 0
		for n in NAMES:
			var im := Image.new()
			im.load_png_from_buffer(FileAccess.get_file_as_bytes("res://living/mat/%s.png" % n))
			im.convert(Image.FORMAT_RGB8)
			size = maxi(size, im.get_width())
			imgs.append(im)
		for im in imgs:
			if im.get_width() != size:
				im.resize(size, size, Image.INTERPOLATE_CUBIC)
			var one: Image = im.duplicate()
			one.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
			var small: Image = im.duplicate()
			small.resize(16, 16, Image.INTERPOLATE_LANCZOS)
			var s := Vector3.ZERO
			for y in 16:
				for x in 16:
					var c := small.get_pixel(x, y).srgb_to_linear()
					s += Vector3(c.r, c.g, c.b) / 256.0
			mean.append(Vector4(maxf(s.x, 0.02), maxf(s.y, 0.02), maxf(s.z, 0.02), 1.0))
			im.generate_mipmaps()
			im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
		tex = Texture2DArray.new()
		tex.create_from_images(imgs)
		print(JSON.stringify({"stage": "materials", "layers": imgs.size(), "px": size}))
	for m in mats:
		m.set_shader_parameter("mats", tex)
		m.set_shader_parameter("mat_mean", mean)
