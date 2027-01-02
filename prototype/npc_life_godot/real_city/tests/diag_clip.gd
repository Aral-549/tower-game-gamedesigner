extends SceneTree
const Ch := preload("res://scripts/character.gd")
func _init() -> void:
	var lib := Ch.get_lib()
	for cn in ["Walk", "Jog_Fwd", "Idle"]:
		var a: Animation = lib.get_animation(cn)
		print(cn, " length ", a.length, " loop ", a.loop_mode)
	var c := Ch.new()
	root.add_child(c)
	await process_frame
	c.setup(false, Color.WHITE, 1.0)
	await process_frame
	var sk: Skeleton3D = c.skeleton
	var fl := sk.find_bone("foot_l")
	var fr := sk.find_bone("foot_r")
	for spd in [0.8, 1.0, 1.2, 1.6]:
		c.go("Move")
		c.set_speed(spd)
		c.advance(0.5)
		var tt := 0.0
		var prev := [sk.global_transform * sk.get_bone_global_pose(fl).origin, sk.global_transform * sk.get_bone_global_pose(fr).origin]
		var back := 0.0
		var n := 0
		var zs := []
		while tt < 4.0:
			c.advance(1.0/60.0)
			tt += 1.0/60.0
			var f := [sk.global_transform * sk.get_bone_global_pose(fl).origin, sk.global_transform * sk.get_bone_global_pose(fr).origin]
			var k := 0 if prev[0].y <= prev[1].y else 1
			back += -(f[k].z - prev[k].z) if true else 0.0
			zs.append(f[0].z)
			prev = f
		var mn: float = zs.min(); var mx: float = zs.max()
		print("set_speed ", spd, " scale ", Ch.scale_for(spd), " stance back speed ", back / tt, " foot z range ", mx - mn, " forward axis check")
	quit(0)
