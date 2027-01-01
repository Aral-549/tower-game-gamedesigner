extends Node3D
## One person in a street fight: the same CC0 body, clothes and shader as the city, posed straight from the motion clips.
## The caller says which clip and which moment of it; this file mixes, so a blow lands on the exact frame the rules say.
## No speed lines, no trails: weight comes from the clips, the timing and the small body moves in _extra().
const Character := preload("res://living/sim/scripts/character.gd")
const SCALE := 0.956
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "Head"]
static var clips := {}                # name -> {len, rot: {bone: track}, pos: {bone: track}, a: Animation}

var model: Node3D
var skel: Skeleton3D
var mesh: MeshInstance3D
var bones := 0
var upper := PackedByteArray()        # 1 = above the hips
var rot: Array[Quaternion] = []       # what is shown now
var pos: Array[Vector3] = []
var old_rot: Array[Quaternion] = []   # where a change of clip started from
var old_pos: Array[Vector3] = []
var rest_rot: Array[Quaternion] = []
var rest_pos: Array[Vector3] = []
var mix := 1.0
var mix_len := 0.1
var id := {}
# small body moves on top of the clips, in radians and metres
var lean := 0.0                       # chest forward (+) or back
var twist := 0.0
var sink := 0.0
var breath := 0.0
var raise_l := 0.0                    # 0..1, left hand up and open: "enough"
var clock := 0.0

static func _load() -> void:
	if not clips.is_empty():
		return
	for glb in [Character.GLB_M, Character.GLB_U2]:
		var n: Node = glb.instantiate()
		var ap: AnimationPlayer = n.get_node("AnimationPlayer")
		for c in ap.get_animation_list():
			if clips.has(c):
				continue
			var a := ap.get_animation(c)
			var d := {"len": a.length, "rot": {}, "pos": {}, "a": a}
			for t in a.get_track_count():
				var b := String(a.track_get_path(t).get_concatenated_subnames())
				if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					d["rot"][b] = t
				elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					d["pos"][b] = t
			clips[c] = d
		n.free()

func setup(body: ArrayMesh, mat: Material) -> void:
	_load()
	model = Character.GLB_M.instantiate()
	add_child(model)
	model.get_node("AnimationPlayer").free()
	model.scale = Vector3(0.92, 1.0, 0.92) * SCALE
	skel = model.find_child("Skeleton3D", true, false)
	mesh = skel.get_child(0)
	mesh.mesh = body
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 2.0
	bones = skel.get_bone_count()
	upper.resize(bones)
	for b in bones:
		var nm := skel.get_bone_name(b)
		id[nm] = b
		var p := skel.get_bone_parent(b)
		upper[b] = 1 if nm in UPPER or (p >= 0 and upper[p] == 1) else 0
		var r := skel.get_bone_rest(b)
		rest_rot.append(r.basis.get_rotation_quaternion())
		rest_pos.append(r.origin)
	rot = rest_rot.duplicate()
	pos = rest_pos.duplicate()
	old_rot = rot.duplicate()
	old_pos = pos.duplicate()

## start mixing from what is shown now
func change(secs := 0.1) -> void:
	old_rot = rot.duplicate()
	old_pos = pos.duplicate()
	mix = 0.0
	mix_len = maxf(secs, 0.001)

func _rot_at(c: Dictionary, b: int, nm: String, t: float) -> Quaternion:
	return c["a"].rotation_track_interpolate(c["rot"][nm], t) if c["rot"].has(nm) else rest_rot[b]

func _pos_at(c: Dictionary, b: int, nm: String, t: float) -> Vector3:
	return c["a"].position_track_interpolate(c["pos"][nm], t) if c["pos"].has(nm) else rest_pos[b]

## low / t_low = whole body; high / t_high = another clip from the hips up (share 0..1), e.g. guard arms on walking legs
func pose(dt: float, low: String, t_low: float, high := "", t_high := 0.0, share := 1.0) -> void:
	clock += dt
	mix = minf(mix + dt / mix_len, 1.0)
	var w := mix * mix * (3.0 - 2.0 * mix)
	var a: Dictionary = clips[low]
	var h: Dictionary = clips[high] if high != "" else {}
	for b in bones:
		var nm := skel.get_bone_name(b)
		var q := _rot_at(a, b, nm, t_low)
		var p := _pos_at(a, b, nm, t_low)
		if high != "" and upper[b] == 1:
			q = q.slerp(_rot_at(h, b, nm, t_high), share)
		rot[b] = old_rot[b].slerp(q, w)
		pos[b] = old_pos[b].lerp(p, w)
		skel.set_bone_pose_rotation(b, rot[b])
		skel.set_bone_pose_position(b, pos[b])
	_extra()

func _turn(bone: String, by: Quaternion) -> void:       # by = turn in the body's own space
	var b: int = id[bone]
	var g := skel.get_bone_global_pose(b)
	var parent := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(b, parent.inverse() * by * g.basis.get_rotation_quaternion())

func _extra() -> void:
	var br := sin(clock * 2.3) * breath
	_turn("spine_01", Quaternion(Vector3.UP, twist * 0.5) * Quaternion(Vector3.RIGHT, lean * 0.5))
	_turn("spine_03", Quaternion(Vector3.UP, twist * 0.5) * Quaternion(Vector3.RIGHT, lean * 0.5 + br * 0.030))
	if raise_l > 0.0:
		_aim("upperarm_l", "lowerarm_l", Vector3(0.45, 0.30, 0.85), raise_l)
		_aim("lowerarm_l", "hand_l", Vector3(0.05, 1.0, 0.25), raise_l)
	model.position.y = -sink - absf(br) * 0.006

## turn a limb so it points along dir (body space: +z is forward)
func _aim(bone: String, child: String, dir: Vector3, amount: float) -> void:
	var a := skel.get_bone_global_pose(id[bone]).origin
	var c := skel.get_bone_global_pose(id[child]).origin
	_turn(bone, Quaternion.IDENTITY.slerp(Quaternion((c - a).normalized(), dir.normalized()), amount))

func bone_at(nm: String) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(id[nm]).origin
