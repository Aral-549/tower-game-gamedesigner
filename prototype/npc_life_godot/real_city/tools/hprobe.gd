extends SceneTree
func _init() -> void:
	for p in ["res://assets/characters/UAL1_Standard.glb", "res://assets/characters/Mannequin_F.glb"]:
		var m: Node3D = load(p).instantiate()
		root.add_child(m)
		var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
		var top := 0.0
		for i in sk.get_bone_count():
			top = maxf(top, sk.get_bone_global_rest(i).origin.y)
		var mi: MeshInstance3D = sk.get_child(0)
		print(p, " mesh aabb ", mi.get_aabb(), " top bone ", top)
	quit()
