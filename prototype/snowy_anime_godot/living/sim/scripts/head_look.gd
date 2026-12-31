extends SkeletonModifier3D
## Adds a yaw (radians, skeleton space) on top of the animated head pose. No animation track is touched.
var yaw := 0.0
var _bone := -1

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or absf(yaw) < 0.002:
		return
	if _bone < 0:
		_bone = sk.find_bone("Head")
	var g := sk.get_bone_global_pose(_bone)
	g.basis = Basis(Vector3.UP, yaw) * g.basis
	sk.set_bone_global_pose(_bone, g)
