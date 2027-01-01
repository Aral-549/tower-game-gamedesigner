extends Node3D
## The real city (built by the city's own CityWorld script, copied unchanged to city_src/) plus the data the
## living-city systems need: street graph, walk navmesh, doors, seats, talk spots, bus stops, pads, crossings,
## traffic lights. Same duck-typed API as scripts/city.gd, so people, cars, flyers and the player can use it.
const CW := preload("res://city/city_world.gd")
const Graph := preload("res://living/sim/real_city/rc_graph.gd")
const Sig := preload("res://living/sim/brain/signals.gd")
const CURB := 0.08
const CELL := 16.0
const CURB_W := 1.5            # walkable kerb strip kept on each side of every arterial
const CROSS_AT := 9.0          # crossing centre, metres before the junction centre
const CROSS_HALF := 1.75       # half width of a crossing
const MIN_X_EDGE := 22.0
const STOP_LINE := 12.8        # cars stop this far before the junction centre

const DISTRICTS := ["tower_core", "amber_midtown", "upper_terraces", "steam_seam", "rust_brooklyn", "dead_queens_frozen_bay"]
# names from art/WORLD_MAP_GRAPH.json
const NAMES := {"tower_core": "Tower Plaza", "amber_midtown": "Amber Midtown", "upper_terraces": "Upper Terraces",
	"steam_seam": "The Steam Seam", "rust_brooklyn": "Rust Brooklyn", "dead_queens_frozen_bay": "Dead Queens & Frozen Bay"}
# people per building in the district (Amber's towers are crowded, the bay is thin), tower plaza is fixed
const PER_BUILDING := {"tower_core": 0.0, "amber_midtown": 1.6, "upper_terraces": 1.0, "steam_seam": 1.3,
	"rust_brooklyn": 1.0, "dead_queens_frozen_bay": 0.5}
const TOWER_PEOPLE := 6
# wake / sleep hour: warm Amber stays up late, Rust Brooklyn is a night street, Steam Seam works early
const SLEEP := {"tower_core": [6.5, 21.5], "amber_midtown": [8.0, 1.5], "upper_terraces": [6.5, 22.5],
	"steam_seam": [6.0, 22.0], "rust_brooklyn": [9.0, 3.0], "dead_queens_frozen_bay": [6.0, 21.5]}

var clock := 0.0
var graph = Graph.new()
var cols: Array = []                    # solid things: {poly:PackedVector2Array, top:float, bb:Rect2, grp:Node}
var _cgrid := {}
var _egrid := {}
var buildings := {}                     # district -> number of buildings
var groups := {}                        # building group node -> {bb:Rect2, top:float, topcol:int, district:String}
var seats: Array = []
var doors: Array = []
var stops: Array = []
var talk_spots: Array = []
var pads: Array = []
var work_spots: Array = []
var crosswalks: Array = []              # {c:Vector3, dir:Vector2 (across the road), hw, axis, node, edge}
var _xgrid := {}
var nav_map: RID
var nav_region: NavigationRegion3D
var nav_mesh: NavigationMesh
var sig_mats := {}
var anchor := Vector3.ZERO              # a point of the main walkable network
var dist_polys := {}                    # district -> Array of Vector3 (reachable polygon centres)
var dock_pos: Array = []                # Vector2 world positions of the 6 sky docks, DOCKS order
var docks: Array = []                   # keys of DOCKS_PX in order
var stats := {}
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 77
	var t0 := Time.get_ticks_msec()
	CW.build(self)
	_tick("city built", t0)
	_collect()
	_tick("collect", t0)
	graph.build(CW.roads, CW.links)
	_tick("graph", t0)
	_index_edges()
	_make_crossings()
	_bake_nav()
	_tick("nav", t0)
	_lights_visual()
	_crossing_visual()
	_tick("visuals", t0)

func _tick(what: String, t0: int) -> void:
	if OS.get_cmdline_user_args().has("--timing") or OS.get_environment("RC_TIMING") != "":
		print("  [rc] %s %d ms" % [what, Time.get_ticks_msec() - t0])

# ============================================================= solids
func _collect() -> void:
	var dock_xz := []
	for k in CW.DOCKS_PX:
		docks.append(k)
		dock_xz.append(CW.m(CW.DOCKS_PX[k]))
	dock_pos = dock_xz
	for body in find_children("*", "StaticBody3D", true, false):
		var g: Node = body
		while g.get_parent() != self and g.get_parent() != null:
			g = g.get_parent()
		var grp: Node = g if g != body else null
		for ch in body.get_children():
			if not (ch is CollisionShape3D):
				continue
			var sh = ch.shape
			var xf: Transform3D = ch.global_transform
			var pts := PackedVector2Array()
			var top := -1e9
			if sh is BoxShape3D:
				var s: Vector3 = sh.size
				if s.x > 300.0:
					continue
				for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var w: Vector3 = xf * Vector3(c[0] * s.x * 0.5, 0, c[1] * s.z * 0.5)
					pts.append(Vector2(w.x, w.z))
				for c8 in [-1, 1]:
					for c9 in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
						top = maxf(top, (xf * Vector3(c9[0] * s.x * 0.5, c8 * s.y * 0.5, c9[1] * s.z * 0.5)).y)
			elif sh is CylinderShape3D:
				var r: float = sh.radius * xf.basis.x.length()
				var sides := 12 if r < 2.0 else 32      # corners lie outside the circle, or people brush through big round towers
				var ro := r / cos(PI / sides)
				for i in sides:
					var a := TAU * i / sides
					pts.append(Vector2(xf.origin.x + cos(a) * ro, xf.origin.z + sin(a) * ro))
				top = xf.origin.y + sh.height * 0.5 * xf.basis.y.length()
			else:
				continue
			if top < 0.45:
				continue
			var bb := Rect2(pts[0], Vector2.ZERO)
			for p in pts:
				bb = bb.expand(p)
			cols.append({"poly": pts, "top": top, "bb": bb, "grp": grp})
			var idx := cols.size() - 1
			for cx in range(floori(bb.position.x / CELL), floori(bb.end.x / CELL) + 1):
				for cz in range(floori(bb.position.y / CELL), floori(bb.end.y / CELL) + 1):
					if not _cgrid.has(Vector2i(cx, cz)):
						_cgrid[Vector2i(cx, cz)] = []
					_cgrid[Vector2i(cx, cz)].append(idx)
			if grp != null:
				if not groups.has(grp):
					groups[grp] = {"bb": bb, "top": top, "topcol": idx}
				else:
					var gi: Dictionary = groups[grp]
					gi["bb"] = (gi["bb"] as Rect2).merge(bb)
					if top > gi["top"]:
						gi["top"] = top
						gi["topcol"] = idx
	for g in groups:
		var p: Vector3 = g.global_position
		groups[g]["district"] = CW.area_at(p.x, p.z)

func _solid_near(p: Vector2) -> Array:
	var out := []
	var cx := floori(p.x / CELL)
	var cz := floori(p.y / CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append_array(_cgrid.get(Vector2i(cx + dx, cz + dz), []))
	return out

## distance from p to the nearest solid (0 inside), capped at 12 m
func dist_to_solid(p: Vector2) -> float:
	var best := 12.0
	for idx in _solid_near(p):
		var poly: PackedVector2Array = cols[idx]["poly"]
		if Geometry2D.is_point_in_polygon(p, poly):
			return 0.0
		for i in poly.size():
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % poly.size()]
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best

func in_building(p: Vector3, margin := 0.0) -> bool:
	var q := Vector2(p.x, p.z)
	return dist_to_solid(q) <= margin and _top_at(q) > 0.45

func _top_at(q: Vector2) -> float:
	var t := 0.0
	for idx in _solid_near(q):
		if Geometry2D.is_point_in_polygon(q, cols[idx]["poly"]):
			t = maxf(t, cols[idx]["top"])
	return t

func roof_at(p: Vector3) -> float:
	return _top_at(Vector2(p.x, p.z))

# ============================================================= streets
func _index_edges() -> void:
	for i in graph.edges.size():
		var e: Dictionary = graph.edges[i]
		var a: Vector2 = graph.nodes[e["a"]]["pos"]
		var b: Vector2 = graph.nodes[e["b"]]["pos"]
		var bb := Rect2(a, Vector2.ZERO).expand(b).grow(e["hw"] + 1.0)
		for cx in range(floori(bb.position.x / CELL), floori(bb.end.x / CELL) + 1):
			for cz in range(floori(bb.position.y / CELL), floori(bb.end.y / CELL) + 1):
				if not _egrid.has(Vector2i(cx, cz)):
					_egrid[Vector2i(cx, cz)] = []
				_egrid[Vector2i(cx, cz)].append(i)

func edge_a(i: int) -> Vector2:
	return graph.nodes[graph.edges[i]["a"]]["pos"]

func edge_b(i: int) -> Vector2:
	return graph.nodes[graph.edges[i]["b"]]["pos"]

## signed distance to the nearest street surface (negative = on a street): metres past the street edge
func street_gap(p: Vector2, only_inner := false) -> float:
	var best := 99.0
	var seen := {}
	for e in _egrid.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
		if seen.has(e):
			continue
		seen[e] = true
		var hw: float = graph.edges[e]["hw"] - (CURB_W if only_inner else 0.0)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, edge_a(e), edge_b(e))) - hw)
	return best

## true on the carriageway of a street, a crossing or a bridge deck (cars may be there)
func on_road(p: Vector3) -> bool:
	return street_gap(Vector2(p.x, p.z), false) < -0.2

func _make_crossings() -> void:
	for n in graph.nodes.size():
		var nd: Dictionary = graph.nodes[n]
		if not nd["light"]:
			continue
		for e in nd["adj"]:
			if graph.edges[e]["bridge"] or graph.edges[e]["len"] < MIN_X_EDGE:
				continue
			var arm: Vector2 = graph.arm(e, n)
			var c: Vector2 = (nd["pos"] as Vector2) + arm * CROSS_AT
			var cw := {"c": Vector3(c.x, CURB, c.y), "dir": arm.orthogonal(), "hw": graph.edges[e]["hw"],
				"axis": graph.axis_of(e, n), "node": n, "edge": e, "gap_at": CROSS_AT}
			crosswalks.append(cw)
			var key := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
			if not _xgrid.has(key):
				_xgrid[key] = []
			_xgrid[key].append(cw)

func crosswalks_near(p: Vector3) -> Array:
	var out := []
	var cx := floori(p.x / CELL)
	var cz := floori(p.z / CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append_array(_xgrid.get(Vector2i(cx + dx, cz + dz), []))
	return out

# ============================================================= signals (same rules as brain/signals.gd)
func light(axis: String, t := -1.0) -> String:
	return Sig.light(axis, clock if t < 0.0 else t)

func time_to_green(axis: String) -> float:
	return Sig.time_to_green(axis, clock)

func ped_may_cross(axis: String) -> bool:
	return Sig.ped_may_cross(axis, clock)

func car_may_go(axis: String, gap: float, v: float) -> bool:
	return Sig.car_may_go(axis, clock, gap, v)

func _process(_d: float) -> void:
	for axis in ["x", "z"]:
		var s := light(axis)
		sig_mats[axis + "R"].emission_energy_multiplier = 3.0 if s == "R" else 0.05
		sig_mats[axis + "Y"].emission_energy_multiplier = 3.0 if s == "Y" else 0.05
		sig_mats[axis + "G"].emission_energy_multiplier = 3.0 if s == "G" else 0.05

# ============================================================= walk navmesh
func _rect_poly(a: Vector2, b: Vector2, hw: float) -> PackedVector2Array:
	var d := (b - a).normalized()
	var n := d.orthogonal() * hw
	return PackedVector2Array([a + n, b + n, b - n, a - n])

func _bridge_node(n: int) -> bool:
	for e in graph.nodes[n]["adj"]:
		if graph.edges[e]["bridge"]:
			return true
	return false

func _bake_nav() -> void:
	var src := NavigationMeshSourceGeometryData2D.new()
	CW._init_shapes()
	for k in CW.polys:
		var inset := Geometry2D.offset_polygon(CW.polys[k], -0.9)
		for pl in inset:
			src.add_traversable_outline(pl)
	for l in CW.links:
		src.add_traversable_outline(_rect_poly(l[1], l[2], 3.2))
	for c in cols:
		src.add_obstruction_outline(c["poly"])
	# arterial kerb strips: the middle of every street is closed to walkers except at crossings
	var closed := 0
	for i in graph.edges.size():
		var e: Dictionary = graph.edges[i]
		if e["bridge"]:
			continue
		var a: Vector2 = edge_a(i)
		var b: Vector2 = edge_b(i)
		var L: float = e["len"]
		var gaps := []
		for end in [["a", 0.0], ["b", L]]:
			var n: int = e[end[0]]
			if graph.nodes[n]["light"] and L >= MIN_X_EDGE:
				var d: float = CROSS_AT if end[0] == "a" else L - CROSS_AT
				gaps.append([d - CROSS_HALF, d + CROSS_HALF])
		# where a bridge deck runs into the street, keep a landing open so walkers reach the kerbs
		for end in [["a", 0.0], ["b", L]]:
			if _bridge_node(e[end[0]]):
				gaps.append([-1.0, 7.0] if end[0] == "a" else [L - 7.0, L + 1.0])
		gaps.sort_custom(func(p, q): return p[0] < q[0])
		var dir: Vector2 = e["dir"]
		var t0 := 0.0
		for g in gaps + [[L, L]]:
			if g[0] - t0 > 0.5:
				pass
			if g[0] - t0 > 0.5:
				src.add_obstruction_outline(_rect_poly(a + dir * t0, a + dir * g[0], e["hw"] - CURB_W))
				closed += 1
			t0 = maxf(t0, g[1])
	var np := NavigationPolygon.new()
	np.agent_radius = 0.3
	np.cell_size = 0.15
	NavigationServer2D.bake_from_source_geometry_data(np, src)
	var verts := np.get_vertices()
	var v3 := PackedVector3Array()
	var remap := PackedInt32Array()
	var uniq := {}
	for v in verts:
		var key := Vector2i(roundi(v.x * 20.0), roundi(v.y * 20.0))
		if not uniq.has(key):
			uniq[key] = v3.size()
			v3.append(Vector3(v.x, CURB, v.y))
		remap.append(uniq[key])
	nav_mesh = NavigationMesh.new()
	nav_mesh.cell_size = 0.15
	nav_mesh.cell_height = 0.1
	nav_mesh.set_vertices(v3)
	for i in np.get_polygon_count():
		var poly := PackedInt32Array()
		for k in np.get_polygon(i):
			var m := remap[k]
			if poly.is_empty() or poly[poly.size() - 1] != m:
				poly.append(m)
		if poly.size() > 1 and poly[0] == poly[poly.size() - 1]:
			poly.remove_at(poly.size() - 1)
		if poly.size() >= 3:
			nav_mesh.add_polygon(poly)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.15)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	nav_region = NavigationRegion3D.new()
	nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)
	nav_map = nav_region.get_navigation_map()
	stats["nav_polys"] = nav_mesh.get_polygon_count()
	stats["closed_pieces"] = closed

func wait_sync() -> void:
	var vs := nav_mesh.get_vertices()
	var n := nav_mesh.get_polygon_count()
	var probe := []
	for k in 6:
		probe.append(vs[nav_mesh.get_polygon(k * n / 6)[0]])
	var t_end := Time.get_ticks_msec() + 30000
	var i := 0
	while Time.get_ticks_msec() < t_end:
		i += 1
		await get_tree().process_frame
		OS.delay_msec(5)
		if i < 3:
			continue
		var far := false
		for k in range(1, 6):
			var path := NavigationServer3D.map_get_path(nav_map, probe[0], probe[k], true)
			if path.size() > 2 and path[path.size() - 1].distance_to(probe[k]) < 0.6 and probe[0].distance_to(probe[k]) > 60.0:
				far = true
		if far:
			if OS.get_environment("RC_TIMING") != "":
				print("  [rc] synced after ", i, " frames, iter ", NavigationServer3D.map_get_iteration_id(nav_map))
			break
	for j in 5:
		await get_tree().physics_frame

func anchor_guess() -> Vector3:
	var vs := nav_mesh.get_vertices()
	return vs[0]

## Closest navmesh point, cached on a 5 cm grid: walkers call this every step (it was 45 ms of each 66 ms tick).
## A cell whose first query was already on the mesh answers "p itself"; any other cell answers its stored point.
## shortcut: error is at most one cell (5 cm) next to a mesh edge; clear the cache if the navmesh is rebaked.
const NAV_Q := 20.0
var _nav_cache := {}
func nav_point(p: Vector3) -> Vector3:
	var k := Vector3i(roundi(p.x * NAV_Q), roundi(p.y * NAV_Q), roundi(p.z * NAV_Q))
	var hit = _nav_cache.get(k)
	if hit != null:
		return p if hit is bool else hit
	var q := NavigationServer3D.map_get_closest_point(nav_map, p)
	if _nav_cache.size() > 400000:
		_nav_cache.clear()
	if absf(q.x - p.x) < 1e-4 and absf(q.z - p.z) < 1e-4 and absf(q.y - p.y) < 0.05:
		_nav_cache[k] = true
	else:
		_nav_cache[k] = q
	return q

func reachable(p: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(nav_map, anchor, p, true)
	return path.size() > 0 and path[path.size() - 1].distance_to(p) < 0.6

# ============================================================= data that needs the navmesh to be live
func setup_data() -> void:
	# reachable polygon centres (after the server has synced)
	var polys: Array = []
	var vs := nav_mesh.get_vertices()
	for i in nav_mesh.get_polygon_count():
		var idx := nav_mesh.get_polygon(i)
		var c := Vector3.ZERO
		for k in idx:
			c += vs[k]
		c /= idx.size()
		polys.append({"c": c, "idx": idx})
	# anchor: the polygon that reaches the most of a random sample
	var best_n := -1
	var best_c := Vector3.ZERO
	var cands := []
	for k in 8:
		cands.append(polys[_rng.randi() % polys.size()]["c"])
	var sample := []
	for k in 80:
		sample.append(polys[_rng.randi() % polys.size()]["c"])
	for c in cands:
		anchor = c
		var n := 0
		for s in sample:
			if reachable(s):
				n += 1
		if n > best_n:
			best_n = n
			best_c = c
	if OS.get_environment("RC_TIMING") != "":
		var pp := NavigationServer3D.map_get_path(nav_map, anchor, sample[0], true)
		print("  [rc] anchor ", anchor, " best_n ", best_n, " path ", pp.size(), " iter ", NavigationServer3D.map_get_iteration_id(nav_map), " sample0 ", sample[0])
	anchor = best_c
	var main_c: Array = []
	for pl in polys:
		if reachable(pl["c"]):
			main_c.append(pl)
	stats["polys_main"] = main_c.size()
	for d in DISTRICTS:
		dist_polys[d] = []
	for pl in main_c:
		var c: Vector3 = pl["c"]
		dist_polys[CW.area_at(c.x, c.z)].append(pl)
	_make_doors()
	_make_street_furniture()
	_make_pads()
	_door_visual()

## random walkable point in a district (a polygon centre pulled towards one corner)
func random_walk_point(district: String, rng: RandomNumberGenerator) -> Vector3:
	var lst: Array = dist_polys.get(district, [])
	if lst.is_empty():
		return anchor
	var pl: Dictionary = lst[rng.randi() % lst.size()]
	var vs := nav_mesh.get_vertices()
	var idx: PackedInt32Array = pl["idx"]
	return (pl["c"] as Vector3).lerp(vs[idx[rng.randi() % idx.size()]], rng.randf() * 0.8)

func _clear_spot(q: Vector2, need: float) -> bool:
	return dist_to_solid(q) >= need and street_gap(q) > need * 0.4

func _district_points(d: String, n: int, need: float, spread := 0.0) -> Array:
	var out := []
	var tries := 0
	while out.size() < n and tries < n * 60:
		tries += 1
		var p := random_walk_point(d, _rng)
		var q := Vector2(p.x, p.z)
		if not _clear_spot(q, need) or street_gap(q) < 1.0:
			continue
		var ok := true
		for o in out:
			if (o as Vector3).distance_to(p) < maxf(spread, 3.0):
				ok = false
				break
		if ok:
			out.append(p)
	return out

func _face_to_street(q: Vector2) -> Vector2:
	var best := 1e9
	var dirv := Vector2(0, 1)
	for e in _egrid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
		var cp := Geometry2D.get_closest_point_to_segment(q, edge_a(e), edge_b(e))
		if q.distance_to(cp) < best:
			best = q.distance_to(cp)
			dirv = (cp - q).normalized() if best > 0.01 else dirv
	if best > 30.0:
		# no street nearby: face the nearest wall
		for r in [4.0, 8.0]:
			for i in 8:
				var a := TAU * i / 8.0
				if dist_to_solid(q + Vector2(cos(a), sin(a)) * r) < 1.0:
					return Vector2(cos(a), sin(a))
	return dirv

func _is_dock_group(g: Node) -> bool:
	var gp: Vector3 = g.global_position
	for dp in dock_pos:
		if Vector2(gp.x, gp.z).distance_to(dp) < 3.0:
			return true
	return false

func _make_doors() -> void:
	var per := {}
	for g in groups:
		if _is_dock_group(g) or (groups[g]["bb"] as Rect2).size.x > 40.0:
			continue
		var d: String = groups[g]["district"]
		buildings[d] = buildings.get(d, 0) + 1
	# the city's own front doors (CityWorld.doors: every grand building and every third house, each with a room)
	for dd in CW.doors:
		var q: Vector2 = dd["pos"]
		var p3 := Vector3(q.x, CURB, q.y)
		var np := nav_point(p3)
		if np.distance_to(p3) > 1.5 or not reachable(np):
			continue
		var best: Node = null
		var bd := 1e9
		for g in groups:
			var dist: float = Vector2(g.global_position.x, g.global_position.z).distance_to(q)
			if dist < bd:
				bd = dist
				best = g
		var gc := Vector2(best.global_position.x, best.global_position.z)
		var face := (q - gc).normalized()
		var wall := q - face * clampf(dist_to_solid(q), 0.0, 3.0)
		var area: String = dd["area"]
		doors.append({"pos": np, "district": area, "face": face, "wall": wall, "room": dd["room"], "kind": dd["kind"]})
		per[area] = per.get(area, 0) + 1
	stats["doors"] = per
	stats["buildings"] = buildings

func people_for(d: String) -> int:
	if d == "tower_core":
		return TOWER_PEOPLE
	return int(round(buildings.get(d, 0) * PER_BUILDING[d]))

func _mat(c: Color, emis := Color(0, 0, 0), e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = e
	return m

func _box(pos: Vector3, size: Vector3, m: Material, yaw := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _multibox(xforms: Array, m: Material) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

static func xf(pos: Vector3, size: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), pos)

## Draw-call merge: every static MeshInstance3D of the city (about 8 500) becomes one ArrayMesh per
## material look per 96 m chunk (chunks keep frustum culling working). Collision bodies stay as they are; the
## source meshes are only hidden. The animated signal materials are left alone.
const MERGE_CHUNK := 96.0
func merge_static() -> void:
	var t0 := Time.get_ticks_msec()
	var skip := {}
	for k in sig_mats:
		skip[sig_mats[k]] = true
	var buckets := {}          # key -> [material, shadow, verts, normals, indices]
	var hidden := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_meta("merged", false):
			continue
		var mat: Material = mi.material_override
		if mat == null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0)
		if not (mat is StandardMaterial3D) or skip.has(mat):
			continue
		var sm: StandardMaterial3D = mat
		var key := "%s|%s|%s|%.3f|%.2f|%d|%d" % [sm.albedo_color, sm.emission_enabled, sm.emission,
			sm.emission_energy_multiplier, sm.roughness, sm.transparency, mi.cast_shadow]
		var xf := mi.global_transform
		var cell := Vector2i(floori(xf.origin.x / MERGE_CHUNK), floori(xf.origin.z / MERGE_CHUNK))
		var bk := key + "@" + str(cell)
		var parts := []
		for s in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				parts.clear()
				break
			var arr: Array = mi.mesh.surface_get_arrays(s)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				parts.clear()
				break
			parts.append(arr)
		if parts.is_empty():
			continue
		if not buckets.has(bk):
			buckets[bk] = [sm, mi.cast_shadow, []]
		buckets[bk][2].append([xf, parts])
		mi.visible = false
		hidden += 1
	var root := Node3D.new()
	root.name = "Merged"
	add_child(root)
	for bk in buckets:
		var b: Array = buckets[bk]
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var I := PackedInt32Array()
		for item in b[2]:
			var xf: Transform3D = item[0]
			var nb := xf.basis.inverse().transposed()
			for arr in item[1]:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns = arr[Mesh.ARRAY_NORMAL]
				var ix = arr[Mesh.ARRAY_INDEX]
				var base := V.size()
				var has_n: bool = ns != null and (ns as PackedVector3Array).size() == vs.size()
				for i in vs.size():
					V.append(xf * vs[i])
					N.append((nb * (ns[i] if has_n else Vector3.UP)).normalized())
				if ix == null or (ix as PackedInt32Array).is_empty():
					for i in vs.size():
						I.append(base + i)
				else:
					for i in ix:
						I.append(base + i)
		if I.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_INDEX] = I
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out := MeshInstance3D.new()
		out.mesh = am
		out.material_override = b[0]
		out.cast_shadow = b[1]
		out.set_meta("merged", true)
		root.add_child(out)
	stats["merged_from"] = hidden
	stats["merged_to"] = root.get_child_count()
	_tick("merge %d meshes -> %d" % [hidden, root.get_child_count()], t0)

func _door_visual() -> void:
	var xs := []
	for d in doors:
		var f: Vector2 = d["face"]
		var w: Vector2 = d["wall"]
		xs.append(xf(Vector3(w.x + f.x * 0.06, 1.1, w.y + f.y * 0.06), Vector3(1.0, 2.2, 0.12), atan2(f.x, f.y)))
	_multibox(xs, _mat(Color(0.12, 0.08, 0.06), Color(1.0, 0.7, 0.35), 0.6))

# ============================================================= street furniture
func _add_seat(pos: Vector3, fwd: Vector3, kind: String, dn: String) -> int:
	seats.append({"pos": pos, "fwd": fwd, "kind": kind, "occ": null, "district": dn, "nb": -1})
	return seats.size() - 1

func _make_street_furniture() -> void:
	var bench_m := _mat(Color(0.3, 0.2, 0.14))
	var base_m := _mat(Color(0.14, 0.14, 0.18))
	for d in DISTRICTS:
		var pop := maxi(people_for(d), 6)
		# benches (two seats each), facing the street
		for p in _district_points(d, maxi(2, int(pop / 6.0)), 2.6, 12.0):
			var q := Vector2(p.x, p.z)
			var f2 := _face_to_street(q)
			var out := Vector3(f2.x, 0, f2.y)
			var tdir := Vector3(-out.z, 0, out.x)
			var yaw := atan2(out.x, out.z)
			_box(p + Vector3(0, 0.42, 0), Vector3(1.9, 0.08, 0.5), bench_m, yaw)
			_box(p - out * 0.22 + Vector3(0, 0.75, 0), Vector3(1.9, 0.5, 0.06), bench_m, yaw)
			_box(p + Vector3(0, 0.2, 0), Vector3(1.7, 0.4, 0.4), base_m, yaw)
			var s1 := _add_seat(p + tdir * 0.45, out, "bench", d)
			var s2 := _add_seat(p - tdir * 0.45, out, "bench", d)
			seats[s1]["nb"] = s2
			seats[s2]["nb"] = s1
		# talk spots
		for p in _district_points(d, maxi(2, int(pop / 5.0)), 1.8, 6.0):
			var tdir2 := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
			talk_spots.append({"a": p - tdir2 * 0.65, "b": p + tdir2 * 0.65, "occ": [null, null], "district": d})
		# work posts near doors' fronts
		for p in _district_points(d, maxi(2, int(pop / 4.0)), 1.4, 5.0):
			var f3 := _face_to_street(Vector2(p.x, p.z))
			work_spots.append({"pos": p, "district": d, "face": Vector3(f3.x, 0, f3.y)})
		# noodle counters (busy districts)
		var stalls := 3 if d == "rust_brooklyn" else (2 if d == "amber_midtown" or d == "steam_seam" else (1 if d != "tower_core" else 0))
		for p in _district_points(d, stalls, 3.2, 25.0):
			var f4 := _face_to_street(Vector2(p.x, p.z))
			var out2 := Vector3(f4.x, 0, f4.y)
			var yaw2 := atan2(out2.x, out2.z)
			var tdir3 := Vector3(-out2.z, 0, out2.x)
			var cp: Vector3 = p - out2 * 1.1
			_box(cp + Vector3(0, 0.5, 0), Vector3(3.6, 1.0, 0.9), _mat(Color(0.3, 0.1, 0.12)), yaw2)
			_box(cp + Vector3(0, 2.4, 0), Vector3(3.8, 0.12, 1.2), _mat(Color(1, 0.35, 0.6), Color(1, 0.3, 0.6), 2.0), yaw2)
			for k in [-1.2, 0.0, 1.2]:
				var sp: Vector3 = p + tdir3 * k
				_box(sp + Vector3(0, 0.22, 0), Vector3(0.4, 0.44, 0.4), _mat(Color(0.35, 0.3, 0.3)), yaw2)
				_add_seat(sp, -out2, "stool", d)
		# bus stops on the kerb of an arterial in this district
		var made := 0
		var tries := 0
		while made < (1 if d == "tower_core" else 2) and tries < 200:
			tries += 1
			var ei: int = _rng.randi() % graph.edges.size()
			var e: Dictionary = graph.edges[ei]
			if e["bridge"] or e["len"] < 50.0:
				continue
			var t := _rng.randf_range(20.0, e["len"] - 20.0)
			var mid: Vector2 = edge_a(ei) + (e["dir"] as Vector2) * t
			if CW.area_at(mid.x, mid.y) != d:
				continue
			var sgn := 1.0 if _rng.randf() < 0.5 else -1.0
			var nrm: Vector2 = (e["dir"] as Vector2).orthogonal() * sgn
			var kerb: Vector2 = mid + nrm * (e["hw"] - 0.75)
			var out3 := Vector3(-nrm.x, 0, -nrm.y)
			var tang := Vector3(e["dir"].x, 0, e["dir"].y)
			var base := nav_point(Vector3(kerb.x, CURB, kerb.y))
			var spots := []
			var okk := reachable(base) and base.distance_to(Vector3(kerb.x, CURB, kerb.y)) < 0.5
			for k in [-1.4, 0.0, 1.4]:
				var sp2 := nav_point(base + tang * k)
				if sp2.distance_to(base + tang * k) > 0.5:
					okk = false
				spots.append({"pos": sp2, "occ": null, "face": out3})
			if not okk:
				continue
			made += 1
			_box(base + Vector3(0, 2.6, 0) - out3 * 0.2, Vector3(0.2, 0.1, 4.6) if absf(tang.z) > 0.5 else Vector3(4.6, 0.1, 0.2), _mat(Color(0.1, 0.12, 0.18), Color(1.0, 0.7, 0.35), 1.5))
			stops.append({"name": "%s bus %d" % [NAMES[d], made], "kind": "bus", "entry": base, "spots": spots,
				"district": d, "station": -1, "world": base})

# ============================================================= landing pads
func _pad_disc(p: Vector3, r: float, col: Color) -> void:
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.1
	disc.mesh = cm
	disc.material_override = _mat(Color(0.1, 0.1, 0.15), col, 1.2)
	disc.position = p - Vector3(0, 0.0, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)

func _make_pads() -> void:
	# sky docks: two landing slots each on the city's own dock tower platforms
	var dock_y: float = CW.LANE_Y - 2.0 + 0.9
	for i in dock_pos.size():
		var dp: Vector2 = dock_pos[i]
		var yaw := deg_to_rad(15.0)
		for off in [Vector2(-4.2, -1.0), Vector2(-1.0, -5.0)]:
			var o := Vector2(off.x * cos(yaw) + off.y * sin(yaw), -off.x * sin(yaw) + off.y * cos(yaw))
			pads.append({"pos": Vector3(dp.x + o.x, dock_y, dp.y + o.y), "busy": false, "district": CW.area_at(dp.x, dp.y),
				"ground": false, "kind": "dock", "dock": i})
	# megastructure and tall-tower roofs
	var tops := []
	for g in groups:
		var gi: Dictionary = groups[g]
		var c: Dictionary = cols[gi["topcol"]]
		var bb: Rect2 = c["bb"]
		var gp: Vector3 = g.global_position
		var is_dock := false
		for dp in dock_pos:
			if Vector2(gp.x, gp.z).distance_to(dp) < 3.0:
				is_dock = true
		if is_dock or gi["top"] < 20.0 or minf(bb.size.x, bb.size.y) < 8.0:
			continue
		tops.append({"c": bb.get_center(), "y": gi["top"], "r": minf(bb.size.x, bb.size.y) * 0.5, "district": gi["district"]})
	tops.sort_custom(func(a, b): return a["y"] > b["y"])
	var per := {}
	for t in tops:
		if per.get(t["district"], 0) >= 3:
			continue
		per[t["district"]] = per.get(t["district"], 0) + 1
		var off2 := Vector2(2.8, 0) if t["r"] >= 5.0 and t["y"] > 60.0 else Vector2.ZERO
		var pp := Vector3(t["c"].x + off2.x, t["y"] + 0.05, t["c"].y + off2.y)
		pads.append({"pos": pp, "busy": false, "district": t["district"], "ground": false,
			"kind": "mega" if t["y"] > 38.0 and t["r"] >= 7.0 else "roof", "dock": -1})
		_pad_disc(pp, minf(t["r"] - 0.6, 3.6), Color(0.3, 0.9, 1.0))
	# ground pads on open snow, one or two per district
	for d in DISTRICTS:
		var want := 1 if d == "tower_core" else 2
		var got := 0
		var tries := 0
		while got < want and tries < 600:
			tries += 1
			var p := random_walk_point(d, _rng)
			var q := Vector2(p.x, p.z)
			if dist_to_solid(q) < 7.0 or street_gap(q) < 6.0:
				continue
			var okp := true
			for pd in pads:
				if pd["ground"] and (pd["pos"] as Vector3).distance_to(p) < 30.0:
					okp = false
			if not okp:
				continue
			got += 1
			var pp2 := Vector3(p.x, CURB + 0.05, p.z)
			pads.append({"pos": pp2, "busy": false, "district": d, "ground": true, "kind": "ground", "dock": -1})
			_pad_disc(pp2, 4.6, Color(1.0, 0.7, 0.3))
	var kinds := {}
	for p in pads:
		kinds[p["kind"]] = kinds.get(p["kind"], 0) + 1
	stats["pads"] = kinds

# ============================================================= traffic light and crossing visuals
func _lights_visual() -> void:
	var cols_ := {"R": Color(1, 0.1, 0.1), "Y": Color(1, 0.8, 0.1), "G": Color(0.1, 1, 0.3)}
	var lists := {}
	for axis in ["x", "z"]:
		for k in ["R", "Y", "G"]:
			sig_mats[axis + k] = _mat(cols_[k] * 0.3, cols_[k], 0.05)
			lists[axis + k] = []
	var poles := []
	var nlight := 0
	for n in graph.nodes.size():
		var nd: Dictionary = graph.nodes[n]
		if not nd["light"]:
			continue
		nlight += 1
		for e in nd["adj"]:
			var arm: Vector2 = graph.arm(e, n)
			var right := Vector2(-arm.y, arm.x)       # approaching cars drive towards the node: their right is -(-arm.orthogonal)
			# approaching traffic travels along -arm; its right-hand side is the +orthogonal side of arm
			var hw: float = graph.edges[e]["hw"]
			var ax: String = graph.axis_of(e, n)
			var pos2: Vector2 = (nd["pos"] as Vector2) + arm * (STOP_LINE + 0.5) + arm.orthogonal() * (hw - 0.7)
			var p := Vector3(pos2.x, 0, pos2.y)
			poles.append(xf(p + Vector3(0, 2.2, 0), Vector3(0.14, 4.4, 0.14)))
			var toward := Vector3(arm.x, 0, arm.y)
			for k_i in 3:
				var k: String = ["R", "Y", "G"][k_i]
				lists[ax + k].append(xf(p + Vector3(0, 4.9 - k_i * 0.34, 0) + toward * 0.2, Vector3(0.22, 0.26, 0.22), atan2(arm.x, arm.y)))
	_multibox(poles, _mat(Color(0.12, 0.12, 0.16)))
	for key in lists:
		_multibox(lists[key], sig_mats[key])
	stats["light_nodes"] = nlight

func _crossing_visual() -> void:
	var bars := []
	for cw in crosswalks:
		var c: Vector3 = cw["c"]
		var across: Vector2 = cw["dir"]
		var along := Vector2(-across.y, across.x)         # direction of the road
		var yaw := atan2(along.x, along.y)
		var hw: float = cw["hw"] - CURB_W
		var k := -hw + 0.5
		while k < hw:
			bars.append(xf(Vector3(c.x + across.x * k, 0.095, c.z + across.y * k), Vector3(0.5, 0.01, 3.2), yaw))
			k += 1.1
	_multibox(bars, _mat(Color(0.88, 0.9, 0.95)))
