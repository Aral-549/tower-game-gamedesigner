extends "res://living/sim/real_city/rc_city.gd"
## The simulation's city with three changes: most people live in Rust Brooklyn, low snowy barriers to vault,
## and the static meshes merged by "painted" / "not painted" so the painting is only projected on what it shows.
const SHARE := {"rust_brooklyn": 1.15, "steam_seam": 0.45, "tower_core": 1.0, "amber_midtown": 0.2, "upper_terraces": 0.25, "dead_queens_frozen_bay": 0.3}
const CHUNK := 48.0
const V := preload("res://living/vehicles.gd")
const Fly := preload("res://living/fly.gd")
const M := preload("res://living/mats.gd")
var people_scale := 1.0
var chimneys: Array = []          # tops of the thin roof pipes
var painted_nodes: Array = []    # the merged meshes the painting is projected on (flying gives them another material)
var big_walls: Array = []        # [transform, size] of the main boxes of houses: painted walls to borrow from
var front_nodes: Array = []      # the same shapes, only for the "nearest surface" pictures
var still_skiffs: Array = []     # the parked and hanging skiffs of the static city: hidden while flying
var barriers: Array = []          # {c, ax, hx, hz, top}

## height of the DRAWN ground (world.gdshader lifts snow by 3 cm and roads by 0 to 2 cm). Kept per 25 cm square.
var _gy := {}
func ground_y(p: Vector3) -> float:
	var key := Vector2i(floori(p.x * 4.0), floori(p.z * 4.0))
	var had = _gy.get(key)
	if had != null:
		return had
	var at := (Vector2(key) + Vector2(0.5, 0.5)) * 0.25
	var y := 0.03
	if Geometry2D.is_point_in_polygon(at, _bay()):
		y = 0.07
	for r in CW.roads:
		if _on_strip(at, r[0], r[1], r[2]):
			y = maxf(y, 0.09 if r[2] > 3.0 else 0.07)
	for l in CW.links:
		if _on_strip(at, l[1], l[2], 3.5):
			y = 0.21
	_gy[key] = y
	return y

var _bay_pts := PackedVector2Array()
func _bay() -> PackedVector2Array:
	if _bay_pts.is_empty():
		for p in CW.BAY_PX:
			_bay_pts.append(CW.m(p))
	return _bay_pts

## same outline as CityWorld._strip(): a box that reaches 0.3 half-widths past both ends
func _on_strip(p: Vector2, a: Vector2, b: Vector2, hw: float) -> bool:
	var d := (b - a).normalized()
	var s := (p - a).dot(d)
	return s > -0.3 * hw and s < a.distance_to(b) + 0.3 * hw and absf((p - a).dot(d.orthogonal())) < hw

func people_for(d: String) -> int:
	return int(round(super.people_for(d) * SHARE[d] * people_scale))

## traffic flies overhead, so people cross whenever they like
func ped_may_cross(_axis: String) -> bool:
	return true

## signals hang at flying height, for the skiffs; no poles and no zebra stripes on the street
func _crossing_visual() -> void:
	pass

func _lights_visual() -> void:
	super._lights_visual()
	for n in get_children():
		if n is MultiMeshInstance3D and n.has_meta("sig") == false:
			var is_sig := false
			for k in sig_mats:
				if n.material_override == sig_mats[k]:
					is_sig = true
			if is_sig:
				n.position.y = 1.9
			else:
				n.visible = false
				n.queue_free()

## the original waits for one far walk between fixed points; when the first point lies on an islet it waits its full 30 s
func wait_sync() -> void:
	var vs := nav_mesh.get_vertices()
	var n := nav_mesh.get_polygon_count()
	var t_end := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < t_end:
		await get_tree().process_frame
		if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
			continue
		for a in 12:
			var p: Vector3 = vs[nav_mesh.get_polygon(a * n / 12)[0]]
			for b in 12:
				var q: Vector3 = vs[nav_mesh.get_polygon(b * n / 12)[0]]
				if p.distance_to(q) < 60.0:
					continue
				var path := NavigationServer3D.map_get_path(nav_map, p, q, true)
				if path.size() > 2 and path[path.size() - 1].distance_to(q) < 0.6:
					for j in 5:
						await get_tree().physics_frame
					return
	push_error("walk map not ready after 30 s")

## Everything drawn that is big enough to bump into gets a body (contract solid_city_v1). Low pieces stop walkers and
## are cut out of the walk map; the rest (layer 2) only matters to flying cars and their camera.
const HEAD := 1.9                  # lower edge above this: people walk under it
const TRIM := 0.15                 # thinner than this is paint on a wall: windows, flat signs, floor plates
func _make_solid() -> void:
	var low := 0
	var high := 0
	for mi in CW.surfaces:
		var mesh: Mesh = mi.mesh
		if mesh is ArrayMesh or mesh is TorusMesh or mesh is SphereMesh or _in_skiff(mi):      # ground, rings (fly.gd), domes (_dome_body), skiffs
			continue
		var size := mesh.get_aabb().size
		var xf: Transform3D = mi.global_transform
		var box := xf * mesh.get_aabb()
		if minf(size.x, minf(size.y, size.z)) < TRIM or box.end.y < 0.45 or maxf(size.x, size.z) > 130.0:
			continue
		if maxf(size.x, size.z) > 20.0 and size.y < 0.3 and box.position.y > 30.0:             # the thin light rail under a sky lane
			continue
		var beside: Node = mi.get_parent().get_child(mi.get_index() + 1) if mi.get_index() + 1 < mi.get_parent().get_child_count() else null
		var has_body: bool = beside is StaticBody3D and beside.position.is_equal_approx(mi.position)
		var lying: bool = mesh is CylinderMesh and absf(xf.basis.y.normalized().y) < 0.9
		if has_body and not lying:
			continue
		var pts := _corners(mesh)
		var near := box.position.y < HEAD
		if not has_body:
			var sb := StaticBody3D.new()
			sb.collision_layer = 1 if near else 2
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			if mesh is BoxMesh:
				cs.shape = BoxShape3D.new()
				cs.shape.size = mesh.size
			else:
				var hull3 := ConvexPolygonShape3D.new()
				hull3.points = pts           # before it is attached: an empty hull is an error
				cs.shape = hull3
			sb.add_child(cs)
			sb.transform = xf
			add_child(sb)
		if near:
			low += 1
			var flat := PackedVector2Array()
			for v in pts:
				var w: Vector3 = xf * v
				flat.append(Vector2(w.x, w.z))
			var hull := Geometry2D.convex_hull(flat)
			hull.remove_at(hull.size() - 1)             # the last point repeats the first
			_add_col(hull, box.end.y)
		else:
			high += 1
	print(JSON.stringify({"stage": "solid", "low_pieces": low, "high_pieces": high}))

## the corner points of a simple mesh, each once
func _corners(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mesh is CylinderMesh:
		for side in [[mesh.bottom_radius, -0.5], [mesh.top_radius, 0.5]]:
			if side[0] < 0.02:
				out.append(Vector3(0, mesh.height * side[1], 0))
				continue
			for k in 12:
				out.append(Vector3(cos(TAU * k / 12.0) * side[0], mesh.height * side[1], sin(TAU * k / 12.0) * side[0]))
		return out
	var seen := {}
	for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var k := Vector3i((v * 1000.0).round())
		if not seen.has(k):
			seen[k] = true
			out.append(v)
	return out

func _add_col(pts: PackedVector2Array, top: float) -> void:
	var bb := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bb = bb.expand(p)
	cols.append({"poly": pts, "top": top, "bb": bb, "grp": null})
	for cx in range(floori(bb.position.x / CELL), floori(bb.end.x / CELL) + 1):
		for cz in range(floori(bb.position.y / CELL), floori(bb.end.y / CELL) + 1):
			var k := Vector2i(cx, cz)
			if not _cgrid.has(k):
				_cgrid[k] = []
			_cgrid[k].append(cols.size() - 1)

func _collect() -> void:
	super._collect()
	_make_solid()
	var poly: PackedVector2Array = CW.polys["rust_brooklyn"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for r in CW.roads:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5, poly):
			continue
		var d := (b - a).normalized()
		var t := 9.0
		while t < a.distance_to(b) - 7.0:
			var step := rng.randf_range(7.0, 12.0)
			for side in ([1.0, -1.0] if rng.randf() < 0.5 else [-1.0, 1.0]):
				var c: Vector2 = a + d * t + d.orthogonal() * side * (r[2] + 1.5)
				var ok := dist_to_solid(c) > 1.55 and Geometry2D.is_point_in_polygon(c, poly) and CW._edge_dist(c, poly) > 3.0
				for r2 in CW.roads:
					if CW._seg_dist(c, r2[0], r2[1]) < r2[2] + 0.9:
						ok = false
				for l in CW.links:
					if CW._seg_dist(c, l[1], l[2]) < 6.0:
						ok = false
				for dr in CW.doors:
					if c.distance_to(dr["pos"]) < 3.2:
						ok = false
				if ok:
					_barrier(c, d)
					break
			t += step

func _barrier(c: Vector2, d: Vector2) -> void:
	var hx := 1.15
	var hz := 0.26
	var top := 0.82
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(hz * 2, top, hx * 2)
	cs.shape = sh
	sb.add_child(cs)
	sb.position = Vector3(c.x, top * 0.5, c.y)
	sb.rotation.y = atan2(d.x, d.y)
	add_child(sb)
	var o := d.orthogonal()
	var pts := PackedVector2Array([c + d * hx + o * hz, c - d * hx + o * hz, c - d * hx - o * hz, c + d * hx - o * hz])
	var bb := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bb = bb.expand(p)
	cols.append({"poly": pts, "top": top, "bb": bb, "grp": null})
	for cx in range(floori(bb.position.x / CELL), floori(bb.end.x / CELL) + 1):
		for cz in range(floori(bb.position.y / CELL), floori(bb.end.y / CELL) + 1):
			var k := Vector2i(cx, cz)
			if not _cgrid.has(k):
				_cgrid[k] = []
			_cgrid[k].append(cols.size() - 1)
	barriers.append({"c": c, "d": d, "hx": hx, "hz": hz, "top": top})

func _barrier_mesh() -> ArrayMesh:
	var m := V.MB.new()
	m.code = M.code(M.CONCRETE, 0.95)
	m.loft([[-1.15, 0.26, 0.0, 0.72, 0.13], [1.15, 0.26, 0.0, 0.72, 0.13]], Color(0.34, 0.33, 0.38, 0.0))
	m.code = M.code(M.SNOW, 0.9)
	m.loft([[-1.12, 0.19, 0.70, 0.86, 0.07], [1.12, 0.19, 0.70, 0.86, 0.07]], Color(0.78, 0.86, 1.0, 0.0))
	m.code = M.code(M.HULL, 0.8)
	for z in [-0.7, 0.0, 0.7]:
		m.box(Vector3(0, 0.42, z), Vector3(0.50, 0.12, 0.34), Color(0.88, 0.50, 0.16, 0.25))
	return m.mesh()

## where a vertex sits on its face: across, up from the bottom, face width, face height (metres)
static func _face(mesh: Mesh, v: Vector3, n: Vector3, uv: Vector2) -> PackedFloat32Array:
	if mesh is BoxMesh:
		var s: Vector3 = mesh.size
		if absf(n.y) > 0.5:
			return PackedFloat32Array([v.x, v.z, s.x, s.z])
		if absf(n.x) > 0.5:
			return PackedFloat32Array([v.z, v.y + s.y * 0.5, s.z, s.y])
		return PackedFloat32Array([v.x, v.y + s.y * 0.5, s.x, s.y])
	if mesh is CylinderMesh and absf(n.y) < 0.9:
		var w: float = TAU * maxf(mesh.bottom_radius, mesh.top_radius)
		return PackedFloat32Array([(uv.x - 0.5) * w, v.y + mesh.height * 0.5, w, mesh.height])
	return PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

func _in_skiff(mi: Node) -> bool:
	var g := mi.get_parent()
	if g == null or g == self or g.get_child_count() != 3:
		return false
	var hull = g.get_child(0)
	return hull is MeshInstance3D and hull.mesh is CylinderMesh and is_equal_approx(hull.mesh.height, 5.0) and is_equal_approx(hull.mesh.top_radius, 1.3)

## domes have no body in the city; flying cars need one (layer 2: only they feel it)
func _dome_body(xf: Transform3D, mesh: SphereMesh) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	cs.shape = sh
	sb.add_child(cs)
	sb.transform = xf
	add_child(sb)

## the building a piece belongs to (null for streets, bridges and flying things)
func _block(mi: Node3D) -> Node3D:
	var top: Node3D = null
	var n: Node = mi.get_parent()
	while n is Node3D and n != self:
		if (n as Node3D).global_position.length() > 0.5:
			top = n
		n = n.get_parent()
	return top

## Fibonacci colouring: hue number k is k golden angles (137.5 degrees) round the wheel, so no two are close.
## A building takes the hue furthest from its neighbours'. Strength follows 8 : 3 : 2 = calm : clear : bold.
const MOOD := {"amber_midtown": Color(0.80, 0.56, 0.24), "dead_queens_frozen_bay": Color(0.16, 0.50, 0.58),
	"upper_terraces": Color(0.66, 0.36, 0.52), "tower_core": Color(0.42, 0.34, 0.70)}
var zones := {}                      # building -> district
func _dye(items: Array) -> Dictionary:
	const HUES := 13
	const NEAR := 26.0
	var out := {}
	var used := []
	used.resize(HUES)
	used.fill(0)
	var done := []                   # [place, hue]
	for it in items:
		var g := _block(it[0])
		if not it[4] or g == null or out.has(g) or _in_skiff(it[0]):
			continue
		var at := Vector2(g.global_position.x, g.global_position.z)
		var zone := CityWorld.area_at(at.x, at.y)
		var close := []                   # [hue, distance] of the coloured buildings around it
		for d in done:
			var far: float = at.distance_to(d[0])
			if far < NEAR:
				close.append([d[1], far])
		var best := 0
		var best_s := -1e9
		for k in HUES:
			var h := fposmod(0.03 + k * 0.381966, 1.0)
			var gap := 0.5
			for d in close:
				gap = minf(gap, absf(fposmod(h - float(d[0]) + 0.5, 1.0) - 0.5) + float(d[1]) / NEAR * 0.12)
			var s: float = gap - float(used[k]) * 0.03
			if s > best_s:
				best_s = s
				best = k
		used[best] += 1
		var hue := fposmod(0.03 + best * 0.381966, 1.0)
		done.append([at, hue])
		var i := done.size() * 5 % 13             # spreads the three strengths evenly
		var sat := 0.40 if i < 8 else (0.58 if i < 11 else 0.74)
		var val := 0.52 if i < 8 else (0.60 if i < 11 else 0.66)
		if hue > 0.22 and hue < 0.42:             # plain green looks like a toy: greyer
			sat *= 0.65
		var c := Color.from_hsv(hue, sat, val)
		if MOOD.has(zone):                        # every district keeps its own mood under the many colours
			c = c.lerp(MOOD[zone], 0.38)
		out[g] = c
		zones[g] = zone
	print(JSON.stringify({"stage": "dye", "buildings": out.size(), "hues_used": used}))
	return out

## painted: material for what the painting shows. props: material for everything the simulation added.
func merge_for_paint(painted: Material, props: Material, front_mat: Material) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var is_painted := {}
	for s in CW.surfaces:
		is_painted[s] = true
	var skip := {}
	for k in sig_mats:
		skip[sig_mats[k]] = true
		(sig_mats[k] as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var buckets := {}
	var kill := []
	var items := []                  # [node, mesh, material, transform, painted]
	var lift := 0.0
	for node in find_children("*", "GeometryInstance3D", true, false):
		if node.is_queued_for_deletion():
			continue
		if node is MeshInstance3D and node.mesh != null:
			var mat: Material = node.material_override
			if mat == null and node.mesh.get_surface_count() > 0:
				mat = node.get_active_material(0)
			items.append([node, node.mesh, mat, node.global_transform, is_painted.has(node)])
			var pad := node.mesh as CylinderMesh
			if pad != null and not is_painted.has(node) and pad.height < 0.15 and pad.top_radius > 2.0:      # a landing pad: dark plate, lit rim and ring, not one blank glowing disc
				var dark := StandardMaterial3D.new()
				dark.albedo_color = Color(0.13, 0.15, 0.22)
				for part in [[0.93, dark], [0.42, mat], [0.36, dark]]:
					lift += 0.012
					items.append([node, pad, part[1], node.global_transform * Transform3D(Basis().scaled(Vector3(part[0], 1, part[0])), Vector3(0, lift, 0)), false])
				lift = 0.0
		elif node is MultiMeshInstance3D and node.multimesh != null:
			var mm0: MultiMesh = node.multimesh
			for q in mm0.instance_count:
				items.append([node, mm0.mesh, node.material_override, node.global_transform * mm0.get_instance_transform(q), false])
	var dye := _dye(items)
	var gone := {}
	for it in items:
		var mi: Node3D = it[0]
		var mesh: Mesh = it[1]
		if skip.has(it[2]) or not (it[2] is StandardMaterial3D):
			continue
		var sm: StandardMaterial3D = it[2]
		var xf: Transform3D = it[3]
		var p: bool = it[4]
		if p and mesh is CylinderMesh and sm.albedo_color.is_equal_approx(CW.METAL) and mi.rotation_degrees.is_zero_approx():
			var cy: CylinderMesh = mesh
			if cy.top_radius >= 0.28 and cy.top_radius <= 0.7 and cy.height >= 2.4:
				chimneys.append(xf * Vector3(0, cy.height * 0.5, 0))
		var col := sm.albedo_color
		if p:
			var snow: bool = col.is_equal_approx(CW.SNOW)
			col.a = 1.0 if sm.emission_enabled else (0.5 if snow else (0.2 if col.is_equal_approx(CW.WATER) else 0.0))
		else:
			col = Color(col.r, col.g, col.b, 0.0)
			if sm.emission_enabled:
				var e := sm.emission
				col = Color(e.r, e.g, e.b, clampf(sm.emission_energy_multiplier * 0.45, 0.0, 0.9))
		var own := 0.0
		if p and not sm.emission_enabled and col.a < 0.1 and dye.has(_block(mi)) and not Color(col, 1.0).is_equal_approx(CW.METAL) and not Color(col, 1.0).is_equal_approx(CW.PINE) and not (Color(col, 1.0).is_equal_approx(CW.IVORY) and not MOOD.has(zones[_block(mi)])):
			var dc: Color = dye[_block(mi)]
			var tone := clampf(col.get_luminance() / 0.42, 0.75, 1.15)           # its darker parts stay darker
			col = Color(dc.r * tone, dc.g * tone, dc.b * tone, 0.0)
			own = 0.4 if MOOD.has(zones[_block(mi)]) else 1.0      # 0.4: only from the air; the street painting there keeps its own colours
		if not p and mesh is BoxMesh and is_equal_approx(maxf(mesh.size.x, mesh.size.z), 4.6):      # the bus stop's loose light bar
			kill.append(mi)
			continue
		var ctr: Vector3 = xf * mesh.get_aabb().get_center()
		var key := [p, floori(ctr.x / CHUNK), floori(ctr.z / CHUNK), p and (_in_skiff(mi) or (mesh is TorusMesh and xf.origin.y > 40.0 and Fly.in_lane(Vector2(xf.origin.x, xf.origin.z))))]
		if p and mesh is SphereMesh and (mesh as SphereMesh).radius > 1.0:
			_dome_body(xf, mesh)
		if not buckets.has(key):
			buckets[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "u": PackedFloat32Array(), "s": PackedFloat32Array(), "m": PackedFloat32Array()}
		var bk: Dictionary = buckets[key]
		var code := M.NONE
		if not p and not sm.emission_enabled:
			var ac := sm.albedo_color
			code = M.code(M.WOOD, 0.95) if ac.r > ac.b * 1.6 and ac.g > ac.r * 0.5 else (M.code(M.HULL, 0.95) if ac.r > ac.b * 1.5 else M.code(M.MACHINE, 0.9))
		elif not p and sm.emission_energy_multiplier < 1.0:
			code = M.code(M.WOOD, 0.95)
		if not p and mesh is BoxMesh and is_equal_approx(mesh.size.x, 3.8):          # stall roof: lit cloth, not a flat glowing slab
			col = Color(0.62, 0.10, 0.30, 0.12)
			code = M.code(M.QUILT, 0.95)
		var nb := xf.basis.inverse().transposed()
		# the painting shows two sides of every building. The other two borrow from the opposite side: each point also
		# knows its place after half a turn of the building (small parts turn with the house, big ones round themselves)
		var turn := xf
		var ab := mesh.get_aabb().size
		var house := _block(mi) if p else null
		if house != null and maxf(ab.x, maxf(ab.y, ab.z)) < 2.6:
			turn = house.global_transform
		if house != null and own > 0.0 and mesh is BoxMesh and minf(ab.x, ab.z) > 5.0 and ab.y > 8.0:
			big_walls.append([xf, ab])
		var half_turn := turn * Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3.ZERO) * turn.affine_inverse()
		var across := atan2(-xf.basis.x.z, xf.basis.x.x)
		for s in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns = arr[Mesh.ARRAY_NORMAL]
			var ix = arr[Mesh.ARRAY_INDEX]
			var base: int = bk["v"].size()
			var has_n: bool = ns != null and ns.size() == vs.size()
			var uv = arr[Mesh.ARRAY_TEX_UV]
			var face_seed := fposmod(sin(xf.origin.x * 12.9898 + xf.origin.z * 78.233 + xf.origin.y * 3.1) * 43758.5453, 1.0)
			for q in vs.size():
				bk["v"].append(xf * vs[q])
				bk["n"].append((nb * (ns[q] if has_n else Vector3.UP)).normalized())
				bk["c"].append(col)
				if p:
					var tw: Vector3 = half_turn * bk["v"][-1]
					bk["m"].append_array(PackedFloat32Array([tw.x, tw.y, tw.z, across]))
					bk["u"].append_array(_face(mesh, vs[q], ns[q] if has_n else Vector3.UP, uv[q] if uv != null and uv.size() == vs.size() else Vector2.ZERO))
					bk["s"].append_array(PackedFloat32Array([face_seed, 1.0 if mesh is BoxMesh else (2.0 if mesh is CylinderMesh else 0.0), own, 0.0]))
				else:
					var lp: Vector3 = (xf.basis.orthonormalized().inverse() * (bk["v"][-1] - xf.origin)) + Vector3(1, 0, 1) * fposmod(xf.origin.x * 0.37, 1.0)
					bk["u"].append_array(PackedFloat32Array([lp.x, lp.y, lp.z, code]))
			if ix == null or ix.is_empty():
				for q in vs.size():
					bk["i"].append(base + q)
			else:
				for q in ix:
					bk["i"].append(base + q)
		if not gone.has(mi):
			gone[mi] = true
			kill.append(mi)
	for mi in kill:
		mi.queue_free()
	CW.surfaces.clear()
	for key in buckets:
		var bk: Dictionary = buckets[key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = bk["v"]
		a[Mesh.ARRAY_NORMAL] = bk["n"]
		a[Mesh.ARRAY_COLOR] = bk["c"]
		a[Mesh.ARRAY_INDEX] = bk["i"]
		var am := ArrayMesh.new()
		if key[0]:
			a[Mesh.ARRAY_CUSTOM0] = bk["u"]
			a[Mesh.ARRAY_CUSTOM1] = bk["s"]
			a[Mesh.ARRAY_CUSTOM2] = bk["m"]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, V.CF | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
		else:
			a[Mesh.ARRAY_CUSTOM0] = bk["u"]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, V.CF)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = painted if key[0] else props
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if key[0]:
			(still_skiffs if key[3] else painted_nodes).append(mi)
			var f := MeshInstance3D.new()     # the same shape for the "nearest surface" picture
			f.mesh = am
			f.material_override = front_mat
			f.layers = 1 << 9
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(f)
			front_nodes.append(f)
	if not barriers.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _barrier_mesh()
		mm.instance_count = barriers.size()
		for k in barriers.size():
			var br: Dictionary = barriers[k]
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, atan2(br["d"].x, br["d"].y)), Vector3(br["c"].x, 0.0, br["c"].y)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = props
		add_child(mmi)
	return {"from": kill.size(), "to": buckets.size(), "barriers": barriers.size(), "ms": Time.get_ticks_msec() - t0}
