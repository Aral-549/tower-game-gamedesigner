extends SkeletonModifier3D
## Lifts the chin a little: the camera looks down on him and would only see hair.
@export var angle := 0.24
func _process_modification() -> void:
	var s := get_skeleton()
	for b in ["neck_01", "Head"]:
		var i := s.find_bone(b)
		var g := s.get_bone_global_pose(i)
		var side := Vector3.RIGHT     # the body's own left-right line
		g.basis = Basis(side, -angle * 0.5) * g.basis
		s.set_bone_global_pose(i, g)
