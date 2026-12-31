extends Node
## A scripted stroll for the camera: walk, run, slide, vault. Used with --write-movie.
var g
func run(game) -> void:
	g = game
	var h = g.player
	h.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	var best = null
	var bs := -1.0
	for b in g.city.barriers:             # the most lively barrier that no building hides
		var near := 0.0
		for n in g.mgr.npcs:
			if n.visible and n.position.distance_to(Vector3(b["c"].x, 0, b["c"].y)) < 16.0:
				near += 1.0
		h.position = Vector3(b["c"].x, 0.1, b["c"].y)
		if g._hidden():
			near -= 6.0
		if near > bs:
			bs = near
			best = b
	var o: Vector2 = (best["d"] as Vector2).orthogonal()
	for sgn in [1.0, -1.0]:
		var c: Vector2 = best["c"]
		var land := Vector3(c.x + o.x * sgn * 1.6, 0.1, c.y + o.y * sgn * 1.6)
		if h._free_at(land):
			o *= sgn
			break
	var start: Vector3 = g.city.nav_point(Vector3(best["c"].x - o.x * 14.0, 0.1, best["c"].y - o.y * 14.0))
	h.position = h.clear_spot(start + Vector3(0, 0.05, 0))
	g.look = h.position
	for i in 30:
		await get_tree().process_frame
	var pts := [Vector3(best["c"].x - o.x * 1.25, 0, best["c"].y - o.y * 1.25), Vector3(best["c"].x + o.x * 4.0, 0, best["c"].y + o.y * 4.0)]
	for k in 7:
		pts.append(g.city.nav_point(pts[-1] + Vector3([20, -4, -22, 16, 24, -12, -20][k], 0, [-6, 22, 4, -20, 8, 20, -8][k])))
	for k in pts.size():
		if k == 1:
			var d: Vector3 = pts[1] - h.position
			h.yaw = atan2(d.x, d.z)
			h.auto["jump"] = true
			await get_tree().physics_frame
			await get_tree().physics_frame
			h.auto["jump"] = false
		h.auto["run"] = k >= 2 and k % 3 != 1
		await _go(pts[k])
	h.auto["move"] = Vector2.ZERO
	for i in 60:
		await get_tree().process_frame
	get_tree().quit()
func _go(p: Vector3) -> void:
	var h = g.player
	var path := NavigationServer3D.map_get_path(g.city.nav_map, h.position, p, true)
	var b := CityWorld.cam_basis()
	var r := Vector3(b.x.x, 0, b.x.z).normalized()
	var f := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var i := 0
	var n := 0
	while i < path.size() and n < 420:
		n += 1
		var d: Vector3 = path[i] - h.position
		d.y = 0
		if d.length() < 0.5:
			i += 1
			continue
		h.auto["move"] = Vector2(d.normalized().dot(r), -d.normalized().dot(f))
		await get_tree().physics_frame
