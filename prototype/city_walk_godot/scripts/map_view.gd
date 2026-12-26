class_name MapView
extends Control
## Minimap (corner) and full map (Tab / M). Drawn from the city data, turned
## 45 deg so "up" on the map is "up" on screen, like the iso camera.

var city: CityGen
var player: Node3D
var cam_basis := Basis()
var full := false
var inside_name := ""                 # set while inside a place
var street_pos := Vector3.ZERO        # where the player is on the street
var font: Font

const BG := Color(0.035, 0.04, 0.1, 0.88)
const STREET := Color("#2a2d48")
const BLOCK := Color("#141632")
const BUILDING := Color("#0b0d22")
const EDGE := Color("#3a3c66")
const PLAZA := Color("#3a2a3a")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font


func _process(_d: float) -> void:
	queue_redraw()


func _axes() -> Array:
	var r := cam_basis.x
	r.y = 0.0
	r = r.normalized()
	var dn := cam_basis.z
	dn.y = 0.0
	dn = dn.normalized()
	return [r, dn]


func _to_map(p: Vector3, center: Vector3, scale_px: float, mid: Vector2, ax: Array) -> Vector2:
	var d := p - center
	return mid + Vector2(d.dot(ax[0]), d.dot(ax[1])) * scale_px


func _rect_poly(r: Rect2, center: Vector3, s: float, mid: Vector2, ax: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for c in [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]:
		pts.append(_to_map(Vector3(c.x, 0, c.y), center, s, mid, ax))
	return pts


func _draw() -> void:
	if city == null or player == null:
		return
	var ax := _axes()
	var me := street_pos if inside_name != "" else player.global_position
	var box := Rect2(Vector2.ZERO, size)
	var s: float
	var center: Vector3
	if full:
		draw_rect(box, Color(0.02, 0.025, 0.07, 0.92))
		s = minf(size.x, size.y - 120.0) / (city.extent * 1.45)
		center = Vector3.ZERO
	else:
		draw_rect(box, BG)
		s = 1.7
		center = me
	var mid := box.size * 0.5 + (Vector2(0, 20) if full else Vector2.ZERO)
	# Streets = the whole district floor, blocks and buildings on top.
	var o := city.origin
	draw_colored_polygon(_rect_poly(Rect2(o, o, city.extent, city.extent), center, s, mid, ax), STREET)
	for r in city.block_rects:
		var col := PLAZA if r == city.plaza_rect else BLOCK
		draw_colored_polygon(_rect_poly(r, center, s, mid, ax), col)
	for b in city.buildings:
		var poly := _rect_poly(b["rect"], center, s, mid, ax)
		var c := BUILDING
		if b["place"] != "":
			c = Color("#2b2033")
		draw_colored_polygon(poly, c)
		if full:
			poly.append(poly[0])
			draw_polyline(poly, EDGE, 1.0)
	# Places.
	for p in city.places:
		var mp := _to_map(p["door"], center, s, mid, ax)
		if not box.grow(-6).has_point(mp):
			continue
		var pc: Color = p["color"]
		draw_circle(mp, 7.0 if full else 5.0, Color(0.03, 0.03, 0.08))
		draw_circle(mp, 5.0 if full else 3.5, pc.darkened(0.15))
		if full:
			draw_string(font, mp + Vector2(10, 5), p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#E8ECF5"))
	# Player arrow (points where the player faces).
	var fwd := -player.global_transform.basis.z if inside_name == "" else Vector3(0, 0, -1)
	var pm := _to_map(me, center, s, mid, ax)
	var dir := Vector2(fwd.dot(ax[0]), fwd.dot(ax[1])).normalized()
	var side := Vector2(-dir.y, dir.x)
	var k := 9.0 if full else 7.0
	var tri := PackedVector2Array([pm + dir * k, pm - dir * k * 0.6 + side * k * 0.6, pm - dir * k * 0.3, pm - dir * k * 0.6 - side * k * 0.6])
	draw_colored_polygon(tri, Color("#2EE6F0"))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color("#0B0E24"), 1.5)
	if full:
		draw_string(font, Vector2(28, 44), "NEON MARKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#FF7AC8"))
		draw_string(font, Vector2(30, 70), "Floor 1   -   you are in: %s" % (inside_name if inside_name != "" else city.zone_name_at(me) + " block"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#B8BEDA"))
		draw_string(font, Vector2(30, size.y - 24), "Tab / M: close map        arrow: you        dots: places you can enter (E)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#8E92B8"))
		draw_string(font, _to_map(Vector3(city.plaza_rect.get_center().x, 0, city.plaza_rect.get_center().y), center, s, mid, ax) + Vector2(-44, -6), "MARKET PLAZA", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#C9A8C0"))
	else:
		draw_rect(box, Color("#3a3c66"), false, 1.5)
		var lbl := inside_name if inside_name != "" else "NEON MARKET"
		draw_string(font, Vector2(8, size.y - 8), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#B8BEDA"))
