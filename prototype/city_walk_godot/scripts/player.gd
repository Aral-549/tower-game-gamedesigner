class_name Player
extends CharacterBody3D
## Placeholder player: a 1.75 m capsule. WASD / arrows move it relative to
## the iso screen (up = up on screen). Shift runs.

@export var walk_speed := 4.2   # m/s
@export var run_speed := 7.5
@export var gravity := 20.0

var brush_tex: Texture2D
var paint_tex: Texture2D
var fine_tex: Texture2D
var cam_basis := Basis()
var frozen := false


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)

	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.32
	cm.height = 1.75
	mi.mesh = cm
	mi.position.y = 0.875
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/toon.gdshader")
	mat.set_shader_parameter("albedo", Color("#6E5A9E"))
	mat.set_shader_parameter("brush_tex", brush_tex)
	mat.set_shader_parameter("grime", 0.0)
	mat.set_shader_parameter("paint_tex", paint_tex)
	mat.set_shader_parameter("fine_tex", fine_tex)
	mat.set_shader_parameter("rim_strength", 0.9)   # moon-white rim
	mat.set_shader_parameter("see_through", false)
	mat.set_shader_parameter("zone_bounce", 0.6)
	# Outline / silhouette, drawn only where a wall hides the player.
	var sil := ShaderMaterial.new()
	sil.shader = preload("res://shaders/silhouette.gdshader")
	sil.render_priority = 10
	mat.next_pass = sil
	mi.material_override = mat
	add_child(mi)

	# Visor so facing reads from the iso view.
	var v := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.08, 0.12)
	v.mesh = bm
	v.position = Vector3(0, 1.5, -0.28)
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://shaders/neon.gdshader")
	vm.set_shader_parameter("color", Color("#2EE6F0"))
	vm.set_shader_parameter("energy", 2.2)
	vm.set_shader_parameter("flicker", 0.0)
	v.material_override = vm
	add_child(v)

	# Soft contact shadow blob.
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.1, 1.1)
	sh.mesh = pm
	sh.position.y = 0.04
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.02, 0.02, 0.07, 0.55)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	g.gradient = grad
	sm.albedo_texture = g
	sh.material_override = sm
	add_child(sh)


func _physics_process(delta: float) -> void:
	var iv := Vector2.ZERO if frozen else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var fwd := -cam_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := cam_basis.x
	right.y = 0.0
	right = right.normalized()
	var dir := right * iv.x - fwd * iv.y
	if dir.length() > 1.0:
		dir = dir.normalized()
	var sp := run_speed if Input.is_action_pressed("run") else walk_speed
	velocity.x = dir.x * sp
	velocity.z = dir.z * sp
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-14.0 * delta))
