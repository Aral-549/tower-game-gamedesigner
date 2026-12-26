class_name IsoCamera
extends Camera3D
## Locked iso camera (STYLE_BIBLE section 2): orthographic, 30 deg down,
## 45 deg turned. Pan only: it follows the target, never orbits or rotates.
## v2: Z steps between fixed zoom levels (a hard cut, as the bible asks); a
## small look-ahead toward the walk direction; entering a place glides the
## camera onto the room and zooms in smoothly (user request), leaving glides
## back out.

@export var pitch_deg := 30.0
@export var yaw_deg := 45.0
@export var distance := 110.0
@export var follow_speed := 4.0
@export var look_ahead := 2.6         # m at street zoom, scales with zoom

const ZOOMS := [40.0, 26.0, 64.0]     # street, close, wide (m of view height)
const ZOOM_NAMES := ["street", "close", "wide"]
const INTERIOR_ZOOM := 13.0

var target: Node3D
var zoom_i := 0
var interior := false
var room_center := Vector3.ZERO
var _ahead := Vector3.ZERO
var _want_size := 40.0
var _glide := false


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	_want_size = ZOOMS[zoom_i]
	size = _want_size
	near = 1.0
	far = 320.0
	basis = Basis.from_euler(Vector3(deg_to_rad(-pitch_deg), deg_to_rad(yaw_deg), 0.0))


func cycle_zoom() -> void:
	set_zoom((zoom_i + 1) % ZOOMS.size())


func set_zoom(i: int) -> void:
	zoom_i = clampi(i, 0, ZOOMS.size() - 1)
	_want_size = ZOOMS[zoom_i]
	size = _want_size          # hard cut
	_glide = false


## v3: fit a room (corner points) to the whole screen. Returns the focus
## point and ortho size that frame every corner with a small margin.
func fit_points(points: Array, aspect: float, margin := 1.06) -> Array:
	var bx := global_transform.basis.x
	var by := global_transform.basis.y
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	var mid := Vector3.ZERO
	for p in points:
		var q := Vector2((p as Vector3).dot(bx), (p as Vector3).dot(by))
		mn = mn.min(q)
		mx = mx.max(q)
		mid += p
	mid /= points.size()
	var c := (mn + mx) * 0.5
	var focus := mid + bx * (c.x - mid.dot(bx)) + by * (c.y - mid.dot(by))
	var span := mx - mn
	var sz := maxf(span.y, span.x / maxf(aspect, 0.1)) * margin
	return [focus, sz]


func set_interior(on: bool, center := Vector3.ZERO, instant := false, fit_size := INTERIOR_ZOOM) -> void:
	interior = on
	room_center = center
	_want_size = fit_size if on else ZOOMS[zoom_i]
	_glide = not instant
	if instant:
		size = _want_size
		snap()


func zoom_name() -> String:
	return "interior" if interior else ZOOM_NAMES[zoom_i]


func _focus() -> Vector3:
	if interior:
		return room_center
	return target.global_position + Vector3(0, 1.0, 0)


func snap() -> void:
	if target:
		_ahead = Vector3.ZERO
		global_position = _focus() + global_transform.basis.z * distance


func _process(delta: float) -> void:
	if target == null:
		return
	var v := Vector3.ZERO
	if target is CharacterBody3D:
		v = (target as CharacterBody3D).velocity
		v.y = 0.0
	var want_ahead := Vector3.ZERO
	if v.length() > 0.5 and not interior:
		want_ahead = v.normalized() * look_ahead * size / ZOOMS[0]
	_ahead = _ahead.lerp(want_ahead, 1.0 - exp(-1.6 * delta))
	var speed := 2.6 if _glide else follow_speed
	if _glide:
		size = lerpf(size, _want_size, 1.0 - exp(-2.6 * delta))
		if absf(size - _want_size) < 0.05:
			size = _want_size
			_glide = false
	var want := _focus() + _ahead + global_transform.basis.z * distance
	global_position = global_position.lerp(want, 1.0 - exp(-speed * delta))
	if current:
		var vp := global_transform.affine_inverse() * (target.global_position + Vector3(0, 1.0, 0))
		RenderingServer.global_shader_parameter_set("player_vpos", vp)
		RenderingServer.global_shader_parameter_set("view_dir_w", -global_transform.basis.z)
