extends RefCounted
## Street graph extracted from the city's own road list (CityWorld.roads + CityWorld.links).
## Arterials (half width 4.5) and bridge decks become edges between nodes; nodes sit where streets cross,
## meet (T) or end. Nothing here edits the city. All positions are Vector2 (x, z) in metres.
const MERGE := 9.0           # nodes closer than this are one node
const MIN_LIGHT_EDGE := 20.0 # a junction only gets lights if every arm is at least this long

var nodes: Array = []        # {pos:Vector2, adj:Array[int] (edge ids), light:bool, grp:Dictionary (edge id -> 0/1), portal:bool, comp:int}
var edges: Array = []        # {a:int, b:int, hw:float, bridge:bool, len:float, dir:Vector2, label:String}
var warnings: Array = []

func node_at(p: Vector2) -> int:
	for i in nodes.size():
		if (nodes[i]["pos"] as Vector2).distance_to(p) < MERGE:
			return i
	nodes.append({"pos": p, "adj": [], "light": false, "grp": {}, "portal": false, "comp": -1})
	return nodes.size() - 1

func _add_edge(a: int, b: int, hw: float, bridge: bool, label := "") -> void:
	if a == b:
		return
	for e in edges:
		if (e["a"] == a and e["b"] == b) or (e["a"] == b and e["b"] == a):
			return
	var pa: Vector2 = nodes[a]["pos"]
	var pb: Vector2 = nodes[b]["pos"]
	var L := pa.distance_to(pb)
	if L < 3.0:
		return
	edges.append({"a": a, "b": b, "hw": hw, "bridge": bridge, "len": L, "dir": (pb - pa) / L, "label": label})
	var id := edges.size() - 1
	nodes[a]["adj"].append(id)
	nodes[b]["adj"].append(id)

func build(roads: Array, links: Array) -> void:
	var segs := []
	for r in roads:
		if r[2] >= 4.0:
			segs.append([r[0] as Vector2, r[1] as Vector2])
	var splits := []
	for i in segs.size():
		splits.append([])
	for i in segs.size():
		for j in range(i + 1, segs.size()):
			var x = Geometry2D.segment_intersects_segment(segs[i][0], segs[i][1], segs[j][0], segs[j][1])
			if x != null:
				splits[i].append(x)
				splits[j].append(x)
	for i in segs.size():           # T junctions: an end that lies on another street
		for end in segs[i]:
			for j in segs.size():
				if i == j:
					continue
				var cp := Geometry2D.get_closest_point_to_segment(end, segs[j][0], segs[j][1])
				if cp.distance_to(end) < 0.8:
					splits[j].append(cp)
	for i in segs.size():
		var a: Vector2 = segs[i][0]
		var pts: Array = [a]
		var sp: Array = splits[i]
		sp.sort_custom(func(p, q): return a.distance_to(p) < a.distance_to(q))
		pts.append_array(sp)
		pts.append(segs[i][1])
		for k in pts.size() - 1:
			if pts[k].distance_to(pts[k + 1]) > 0.5:
				_add_edge(node_at(pts[k]), node_at(pts[k + 1]), 4.5, false)
	for l in links:
		var na := node_at(l[1])
		var nb := node_at(l[2])
		_add_edge(na, nb, 3.5, true, l[0])
	for l in links:                  # a bridge end with no street: join the nearest node
		for end in [l[1], l[2]]:
			var n := node_at(end)
			if nodes[n]["adj"].size() < 2:
				var best := -1
				var bd := 80.0
				for k in nodes.size():
					if k != n and (nodes[k]["pos"] as Vector2).distance_to(nodes[n]["pos"]) < bd and nodes[k]["adj"].size() > 0:
						bd = (nodes[k]["pos"] as Vector2).distance_to(nodes[n]["pos"])
						best = k
				if best >= 0:
					_add_edge(n, best, 4.5, false, "feeder")
					warnings.append("bridge end %s had no street, joined to nearest node (%.0f m)" % [l[0], bd])
	_finish()

func other(e: int, n: int) -> int:
	return edges[e]["b"] if edges[e]["a"] == n else edges[e]["a"]

## unit vector from node n along edge e
func arm(e: int, n: int) -> Vector2:
	return edges[e]["dir"] if edges[e]["a"] == n else -(edges[e]["dir"] as Vector2)

func _finish() -> void:
	for n in nodes:
		n["portal"] = n["adj"].size() == 1
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		if n["adj"].size() < 3:
			continue
		var first: Vector2 = arm(n["adj"][0], i)
		var groups := {}
		var has := [false, false]
		var short := false
		for e in n["adj"]:
			var g := 0 if absf(arm(e, i).dot(first)) > 0.7 else 1
			groups[e] = g
			has[g] = true
			if edges[e]["len"] < MIN_LIGHT_EDGE:
				short = true
		n["grp"] = groups
		n["light"] = has[0] and has[1] and not short
	# connected components
	var comp := 0
	for i in nodes.size():
		if nodes[i]["comp"] >= 0:
			continue
		var stack := [i]
		nodes[i]["comp"] = comp
		while not stack.is_empty():
			var k: int = stack.pop_back()
			for e in nodes[k]["adj"]:
				var o := other(e, k)
				if nodes[o]["comp"] < 0:
					nodes[o]["comp"] = comp
					stack.append(o)
		comp += 1
	if comp > 1:
		warnings.append("street graph has %d separate parts" % comp)

func components() -> int:
	var m := -1
	for n in nodes:
		m = maxi(m, n["comp"])
	return m + 1

## signal axis ("x"/"z") of the car arm e at node n
func axis_of(e: int, n: int) -> String:
	return "x" if nodes[n]["grp"].get(e, 0) == 0 else "z"
