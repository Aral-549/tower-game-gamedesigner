extends RefCounted
## Loads the painted city cells around the camera (on its own threads) and hands them to the shaders.
## Not on WorkerThreadPool: packing a picture asks the same pool for help and waits; with every pool thread doing that,
## all of them wait for ever and the game stands still (BUGLOG 2027-01-02).
const PAINT := "res://city/paint/"
const RUST := "res://living/paint_rust/"      # neon-and-snow Rust Brooklyn, when it is there
const INK := "res://living/paint_ink/"        # the same district in the ink style of the painted shots, twice as fine
const GUIDE := "res://city/guide/"
var dir := ""
var meta: Dictionary
var mats: Array = []             # ShaderMaterials that read the painting
var cache := {}                  # Vector2i -> Texture2D or null
var jobs := {}                   # Vector2i -> {task, img}
var win := Vector2i(-99, -99)
var missing := {}
var ppm := 69.8

const HANDS := 5
var hands: Array[Thread] = []
var line: Array = []             # jobs not begun yet
var lock := Mutex.new()
var bell := Semaphore.new()
var closing := false

func _give(work: Callable, job: Dictionary, first := false) -> void:
	job["work"] = work
	job["done"] = false
	if hands.is_empty():
		closing = false
		for k in HANDS:
			var th := Thread.new()
			th.start(_hand)
			hands.append(th)
	lock.lock()
	if first: line.push_front(job)
	else: line.append(job)
	lock.unlock()
	bell.post()

func _hand() -> void:
	while true:
		bell.wait()
		lock.lock()
		var job = null if closing or line.is_empty() else line.pop_front()
		var stop := closing
		lock.unlock()
		if stop:
			return
		if job == null:
			continue
		job["work"].call()
		lock.lock()
		job.erase("work")
		job["done"] = true
		lock.unlock()

func _is_done(job: Dictionary) -> bool:
	lock.lock()
	var d: bool = job["done"]
	lock.unlock()
	return d

func _wait_for(job: Dictionary) -> void:
	lock.lock()
	var k := line.find_custom(func(j): return is_same(j, job))
	if k > 0:                      # wanted now: it jumps the line
		line.remove_at(k)
		line.push_front(job)
	lock.unlock()
	while not _is_done(job):
		OS.delay_usec(300)

func setup(force_dir := "") -> void:
	dir = force_dir if force_dir != "" else (INK if FileAccess.file_exists(INK + "cells.json") else RUST if FileAccess.file_exists(RUST + "cells.json") else PAINT if FileAccess.file_exists(PAINT + "cells.json") else GUIDE)
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "cells.json"))
	ppm = meta["px_h"] / meta["m_h"]
	print(JSON.stringify({"stage": "paint", "dir": dir, "px_per_m": snappedf(ppm, 0.1)}))

func add(m: ShaderMaterial) -> void:
	var b := CityWorld.cam_basis()
	m.set_shader_parameter("cam_right", b.x)
	m.set_shader_parameter("cam_up", b.y)
	m.set_shader_parameter("cam_back", b.z)
	m.set_shader_parameter("left_top", Vector2(meta["left"], meta["top"]))
	m.set_shader_parameter("px_per_m", Vector2(meta["px_w"] / meta["m_w"], ppm))
	m.set_shader_parameter("cell", float(meta["cell"]))
	m.set_shader_parameter("bump", 0.15 if dir == INK else 1.0)
	mats.append(m)

func _path(k: Vector2i) -> String:
	var p := dir + "cells/cell_%02d_%02d.jpg" % [k.x, k.y]
	if FileAccess.file_exists(p):
		return p
	p = PAINT + "cells/cell_%02d_%02d.jpg" % [k.x, k.y]
	if FileAccess.file_exists(p):              # a one-district painting sits on top of the whole-city one
		return p
	p = GUIDE + "cells/cell_%02d_%02d.jpg" % [k.x, k.y]
	if k.x >= 0 and k.y >= 0 and k.x < int(meta["cell_cols"]) and k.y < int(meta["cell_rows"]) and not missing.has(k):
		missing[k] = true
		print(JSON.stringify({"stage": "paint", "missing_cell": [k.x, k.y], "using_guide": FileAccess.file_exists(p)}))
	return p if FileAccess.file_exists(p) else ""

static func _read(path: String, job: Dictionary) -> void:
	var img := Image.new()
	if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
		img.generate_mipmaps()
		img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)      # 8x smaller, so sending it to the graphics card does not stall a frame
		job["img"] = img

func _want(k: Vector2i, now: bool) -> void:
	if cache.has(k):
		return
	if not jobs.has(k):
		var p := _path(k)
		if p == "":
			cache[k] = null
			return
		var job := {}
		_give(_read.bind(p, job), job, now)
		jobs[k] = job
	if now or _is_done(jobs[k]):
		_wait_for(jobs[k])
		var img = jobs[k].get("img")
		cache[k] = ImageTexture.create_from_image(img) if img != null else null
		jobs.erase(k)

func update(centre: Vector2, view: Vector2) -> void:
	var px := Vector2(centre.x - view.x * 0.5 - meta["left"], meta["top"] - (centre.y + view.y * 0.5)) * ppm
	var w := Vector2i(floori(px.x / meta["cell"]), floori(px.y / meta["cell"]))
	var fresh := 0
	for r in range(-1, 3):             # neighbours load ahead; at most one upload per frame
		for c in range(-1, 4):
			var k := w + Vector2i(c, r)
			var needed: bool = r >= 0 and r < 2 and c >= 0 and c < 3
			if needed and w != win:
				_want(k, true)
			elif fresh == 0 and not cache.has(k):
				_want(k, false)
				if cache.has(k):
					fresh += 1
	if w == win:
		return
	win = w
	for m in mats:
		m.set_shader_parameter("win_origin", Vector2(w))
		for r in 2:
			for c in 3:
				m.set_shader_parameter("c%d%d" % [c, r], cache.get(w + Vector2i(c, r)))
	for k in cache.keys():
		if absi(k.x - w.x - 1) > 4 or absi(k.y - w.y) > 3:
			cache.erase(k)

# ---- the whole painting at half size, for the view from a flying car ----
var whole_jobs := []
var whole: Texture2DArray

func whole_start() -> void:
	for r in int(meta["cell_rows"]):
		for c in int(meta["cell_cols"]):
			var job := {}
			_give(_read_half.bind(_path(Vector2i(c, r)), job), job)
			whole_jobs.append(job)

static func _read_half(path: String, job: Dictionary) -> void:
	var img := Image.new()
	if path == "" or img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		img = Image.create(1024, 1024, false, Image.FORMAT_RGB8)
		img.fill(Color(0.05, 0.07, 0.14))
		job["bad"] = true
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	img.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
	job["img"] = img

func whole_ready() -> Texture2DArray:
	if whole == null:
		var t0 := Time.get_ticks_msec()
		var imgs: Array[Image] = []
		var bad := 0
		for j in whole_jobs:
			_wait_for(j)
			imgs.append(j["img"])
			bad += 1 if j.has("bad") else 0
		whole_jobs.clear()
		whole = Texture2DArray.new()
		var err := whole.create_from_images(imgs)
		print(JSON.stringify({"stage": "whole_paint", "cells": imgs.size(), "unreadable": bad, "err": err, "waited_ms": Time.get_ticks_msec() - t0}))
	return whole

## what has not begun is dropped, so quitting does not wait for the whole city
func finish() -> void:
	lock.lock()
	closing = true
	for job in line:
		job.erase("work")          # it holds the job that holds it
	line.clear()
	lock.unlock()
	for th in hands:
		bell.post()
	for th in hands:
		th.wait_to_finish()
	hands.clear()
	whole_jobs.clear()
	jobs.clear()
