extends Node3D
## Humanoid rig (Quaternius CC0 mannequin) driven by one AnimationTree.
## Walk/Jog speed is blended + time-scaled from real ground speed so feet do not slide.
const GLB_M := preload("res://living/sim/assets/characters/UAL1_Standard.glb")
const GLB_F := preload("res://living/sim/assets/characters/Mannequin_F.glb")
const GLB_U2 := preload("res://living/sim/assets/characters/UAL2_Standard.glb")
const Motion := preload("res://living/sim/brain/motion.gd")
const HeadLook := preload("res://living/sim/scripts/head_look.gd")

# Ground speed (m/s) of the stance foot at animation speed 1.0, measured from the clips.
const WALK_V := 0.98
const JOG_V := 4.67

static var _lib: AnimationLibrary

var ap: AnimationPlayer
var tree: AnimationTree
var pb: AnimationNodeStateMachinePlayback
var head: SkeletonModifier3D
var mesh: MeshInstance3D
var skeleton: Skeleton3D
var model: Node3D

static func get_lib() -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	var m := GLB_M.instantiate()
	var p: AnimationPlayer = m.get_node("AnimationPlayer")
	for n in p.get_animation_list():
		_lib.add_animation(n, p.get_animation(n))
	m.free()
	var u := GLB_U2.instantiate()
	p = u.get_node("AnimationPlayer")
	for n in ["Idle_FoldArms", "Idle_TalkingPhone"]:
		_lib.add_animation(n, p.get_animation(n))
	u.free()
	return _lib

func setup(female: bool, tint: Color, height_scale := 1.0) -> void:
	model = (GLB_F if female else GLB_M).instantiate()
	add_child(model)
	var old := model.get_node_or_null("AnimationPlayer")
	if old:
		old.free()
	skeleton = model.find_child("Skeleton3D", true, false)
	mesh = skeleton.get_child(0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.8
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.scale = Vector3.ONE * height_scale
	ap = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	model.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", get_lib())
	head = HeadLook.new()
	skeleton.add_child(head)
	_build_tree()

func _anim(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a

func _tr(sm: AnimationNodeStateMachine, a: String, b: String, auto := false, xf := 0.22) -> void:
	var t := AnimationNodeStateMachineTransition.new()
	t.xfade_time = xf
	if auto:
		t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		t.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	sm.add_transition(a, b, t)

func _build_tree() -> void:
	var sm := AnimationNodeStateMachine.new()
	var bt := AnimationNodeBlendTree.new()
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 6.0
	bs.add_blend_point(_anim("Idle"), 0.0, -1, &"idle")
	bs.add_blend_point(_anim("Walk"), 1.0, -1, &"walk")
	bs.add_blend_point(_anim("Walk"), 1.8, -1, &"walk_fast")
	bs.add_blend_point(_anim("Jog_Fwd"), 4.6, -1, &"jog")
	bt.add_node("Loco", bs)
	bt.add_node("Scale", AnimationNodeTimeScale.new())
	bt.connect_node("Scale", 0, "Loco")
	bt.connect_node("output", 0, "Scale")
	sm.add_node("Move", bt)
	var clips := {"SitEnter": "Sitting_Enter", "SitIdle": "Sitting_Idle", "SitExit": "Sitting_Exit",
		"Talk": "Idle_Talking", "SitTalk": "Sitting_Talking", "Hit": "Hit_Chest",
		"Phone": "Idle_TalkingPhone", "Fold": "Idle_FoldArms", "Drive": "Driving"}
	for k in clips:
		sm.add_node(k, _anim(clips[k]))
	for s in ["Talk", "Phone", "Fold", "Drive"]:
		_tr(sm, "Move", s)
		_tr(sm, s, "Move")
	_tr(sm, "Move", "Hit", false, 0.08)
	_tr(sm, "Hit", "Move", true, 0.15)
	_tr(sm, "Move", "SitEnter", false, 0.2)
	_tr(sm, "SitEnter", "SitIdle", true, 0.1)
	_tr(sm, "SitIdle", "SitExit", false, 0.15)
	_tr(sm, "SitIdle", "SitTalk")
	_tr(sm, "SitTalk", "SitIdle")
	_tr(sm, "SitTalk", "SitExit", false, 0.15)
	_tr(sm, "SitExit", "Move", true, 0.2)
	sm.set_graph_offset(Vector2.ZERO)
	tree = AnimationTree.new()
	add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	tree.tree_root = sm
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	pb = tree.get("parameters/playback")
	pb.start("Move")

static func scale_for(v: float) -> float:
	return Motion.foot_scale(v)

func set_speed(v: float) -> void:
	tree.set("parameters/Move/Loco/blend_position", clampf(v, 0.0, 6.0))
	tree.set("parameters/Move/Scale/scale", scale_for(v))

func go(state: String) -> void:
	if pb.get_current_node() != state:
		pb.travel(state)

func cur() -> String:
	return String(pb.get_current_node())

func advance(dt: float) -> void:
	tree.advance(dt)

func set_look(yaw: float) -> void:
	head.yaw = yaw

func enable(on: bool) -> void:
	visible = on
