class_name NPC2D
extends Node2D
## Y-sorted pedestrian for the isometric 2D game. Same node layout as Player.tscn (Visual/Sprite, bottom-centre
## pivot on the node origin) so the parent's Y-sort works. All decisions come from brain/ped_brain.gd
## (engine neutral); this node only converts coordinates, follows NavigationAgent2D and animates the sprite.
## There are no walk frames in the art: walking = bob + sway, sit = eased squash/lean, like Player.gd.
const Brain := preload("brain/ped_brain.gd")
const Sched := preload("brain/schedule.gd")
const S := Brain.S

@export var tex: Texture2D
@export var actor_scale := 0.14
@export var depth_factor := 0.62      # same as Player.depth_factor: screen y is squashed
@export var px_per_metre := 46.0      # 0.14 scale * ~590 px sprite = ~83 px for a 1.8 m person
@export var district := "Neon Market"

var brain := Brain.new()
var life                      # NpcLife2D
var home := Vector2.ZERO
var work := Vector2.ZERO
var ws := 7.0
var ss := 23.0
var slot := ""
var seat: Seat2D
var stop: Stop2D
var talk: TalkSpot2D
var talk_slot := 0
var hidden_inside := false
var hide_t := 0.0
var _t := 0.0
var _sit := 0.0               # 0 standing .. 1 seated (eased)
var _flinch := 0.0
var _look := 0.0
var max_step := 0.0
var jumps := 0
var _last := Vector2.ZERO
var _safe := Vector2.ZERO
var _have_safe := false

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite
@onready var agent: NavigationAgent2D = $NavigationAgent2D

func _ready() -> void:
	add_to_group("npc")
	brain.unit = px_per_metre
	brain.walk_speed = randf_range(1.0, 1.35)
	brain.crossing_gate = _gate
	brain.on_idle_done = _plan_next
	brain.on_flee_start = _flee_goal
	if tex:
		sprite.texture = tex
		var s := tex.get_size()
		sprite.offset = Vector2(-s.x * 0.5, -s.y)
	visual.scale = Vector2.ONE * actor_scale
	agent.velocity_computed.connect(func(v: Vector2) -> void:
		_safe = v
		_have_safe = true)
	_last = position

# ground (brain) <-> screen
func to_ground(p: Vector2) -> Vector2:
	return Vector2(p.x, p.y / depth_factor)

func to_screen(g: Vector2) -> Vector2:
	return Vector2(g.x, g.y * depth_factor)

func _physics_process(dt: float) -> void:
	if hidden_inside:
		hide_t -= dt
		if hide_t <= 0.0 and Sched.activity(life.hour, ws, ss) != "home":
			_appear()
		return
	var h := Sched.activity(life.hour, ws, ss)
	if h != slot and brain.state in [S.IDLE, S.WALKING, S.STOP_WAIT, S.WAIT_CROSS, S.TALK_WAIT, S.TALKING, S.SITTING]:
		if brain.state == S.SITTING:
			brain.timer = 0.0
		else:
			_plan_next()
	brain.pos = to_ground(position)
	brain.clock = life.clock
	brain.unit = px_per_metre
	_drive_navigation()
	_talk_partner()
	var was := brain.state
	brain.tick(dt)
	_on_state_change(was)
	var v := brain.velocity()
	if agent.avoidance_enabled and brain.state in [S.WALKING, S.FLEE]:
		agent.velocity = to_screen(v)
		if _have_safe and _safe.length() > 1.0:
			v = to_ground(_safe)
	var step := v * dt
	if brain.state == S.ARRIVE:
		step = step.limit_length(brain.max_step_to_goal())
	position += to_screen(step)
	_animate(dt)
	var d := position.distance_to(_last)
	max_step = maxf(max_step, d)
	if d > maxf(6.5 * px_per_metre * dt, 9.0):
		jumps += 1
	_last = position

func _drive_navigation() -> void:
	if brain.state in [S.WALKING, S.FLEE]:
		var gs := to_screen(brain.goal)
		if agent.target_position.distance_to(gs) > 4.0:
			agent.target_position = gs
		brain.next_point = to_ground(agent.get_next_path_position())
		brain.nav_done = agent.is_navigation_finished()

func _gate(p: Vector2, dir: Vector2) -> String:
	var ahead := to_screen(p + dir * 0.8 * px_per_metre)
	var here := to_screen(p)
	for z: CrosswalkZone2D in get_tree().get_nodes_in_group("npc_crosswalk"):
		if not z.contains_global(here) and z.contains_global(ahead, 0.0):
			return z.axis
	return ""

func _talk_partner() -> void:
	if talk == null:
		return
	var other = talk.occupant[1 - talk_slot]
	brain.partner_ready = other != null and other.brain.state in [S.TALK_WAIT, S.TALKING]
	brain.partner_talking = other != null and other.brain.state == S.TALKING
	if other != null:
		brain.partner_pos = other.to_ground(other.position)

func _on_state_change(was: int) -> void:
	if was == brain.state:
		return
	if brain.state == S.IDLE:
		if was == S.SIT_EXIT or was == S.TALKING or was == S.TALK_WAIT:
			_release()
		if was in [S.WALKING, S.ARRIVE] and brain.goal_kind == "hide":
			hide_inside()

# --------------------------------------------------------------- decisions
func _release() -> void:
	if seat and seat.occupant == self:
		seat.occupant = null
	seat = null
	if stop and stop.occupant == self:
		stop.occupant = null
	stop = null
	if talk:
		talk.occupant[talk_slot] = null
	talk = null

func _plan_next() -> void:
	_release()
	slot = Sched.activity(life.hour, ws, ss)
	if slot == "home":
		brain.go_to(to_ground(home), "hide")
		return
	if slot == "work" and work != Vector2.ZERO:
		brain.go_to(to_ground(work), "post")
		return
	var r := randf()
	if r < 0.3 and _try_seat():
		return
	if r < 0.55 and _try_talk():
		return
	if r < 0.67 and _try_stop():
		return
	brain.go_to(to_ground(life.random_walk_point()), "wander")

func cmd_sit(s: Seat2D) -> void:
	_release()
	slot = Sched.activity(life.hour, ws, ss)
	seat = s
	s.occupant = self
	# approach: a hand in front of the seat in its facing direction, then turn and sit down
	var fwd := to_ground(s.global_position + s.facing.normalized() * 10.0) - to_ground(s.global_position)
	brain.cmd_sit(to_ground(s.global_position) + fwd.normalized() * 0.33 * px_per_metre, fwd)

func _try_seat() -> bool:
	var best: Seat2D = null
	var bd := 1e9
	for s: Seat2D in get_tree().get_nodes_in_group("npc_seat"):
		if s.occupant != null:
			continue
		var d := position.distance_to(s.global_position) + randf() * 300.0
		if d < bd:
			bd = d
			best = s
	if best == null:
		return false
	cmd_sit(best)
	return true

func _try_talk() -> bool:
	var best: TalkSpot2D = null
	var bs := 0
	var bd := 1e9
	for t: TalkSpot2D in get_tree().get_nodes_in_group("npc_talk"):
		var sl := -1
		if t.occupant[0] == null and t.occupant[1] != null:
			sl = 0
		elif t.occupant[1] == null and t.occupant[0] != null:
			sl = 1
		elif t.occupant[0] == null and t.occupant[1] == null:
			sl = randi() % 2
		if sl < 0:
			continue
		var d := position.distance_to(t.slot_pos(sl)) + randf() * 200.0 - (400.0 if t.occupant[1 - sl] != null else 0.0)
		if d < bd:
			bd = d
			best = t
			bs = sl
	if best == null:
		return false
	talk = best
	talk_slot = bs
	best.occupant[bs] = self
	brain.go_to(to_ground(best.slot_pos(bs)), "talk")
	return true

func _try_stop() -> bool:
	var best: Stop2D = null
	var bd := 1e9
	for s: Stop2D in get_tree().get_nodes_in_group("npc_stop"):
		if s.occupant != null:
			continue
		var d := position.distance_to(s.global_position) + randf() * 300.0
		if d < bd:
			bd = d
			best = s
	if best == null:
		return false
	stop = best
	best.occupant = self
	brain.go_to(to_ground(best.global_position), "stop")
	return true

func _flee_goal(src: Vector2) -> Vector2:
	var away := brain.pos - src
	if away.length() < 1.0:
		away = Vector2.from_angle(randf() * TAU)
	var best := brain.pos
	var bd := -1.0
	var map := agent.get_navigation_map()
	for k in 7:
		var dirv := away.normalized().rotated((k - 3) * 0.4)
		var cand := NavigationServer2D.map_get_closest_point(map, to_screen(brain.pos + dirv * 32.0 * px_per_metre))
		var g := to_ground(cand)
		var sc := g.distance_to(src) + randf() * 6.0 * px_per_metre
		if sc > bd:
			bd = sc
			best = g
	return best

## danger at a screen-space position: flinch, then run away. Neighbours of a running person panic too.
func react(src_screen: Vector2, delay := 0.0) -> void:
	if hidden_inside:
		return
	if seat:
		_release()
	brain.react(to_ground(src_screen), delay)

func _appear() -> void:
	hidden_inside = false
	visible = true
	position = home_screen()
	_last = position
	brain.speed = 0.0
	brain.timer = 0.2
	brain.state = S.IDLE
	_plan_next()

func home_screen() -> Vector2:
	return to_screen(home)

func hide_inside() -> void:
	hidden_inside = true
	visible = false
	hide_t = randf_range(5.0, 15.0)

# --------------------------------------------------------------- look
func _animate(dt: float) -> void:
	_t += dt * (11.0 * clampf(brain.speed / 1.2, 0.0, 3.2))
	var an := brain.anim
	var seated_target := 1.0 if an in ["sit", "sit_down"] else 0.0
	# eased: sit_down/stand_up take their clip length, so the squash IS the transition
	var rate := 1.0 / maxf(brain.t_sit_down, 0.2) if seated_target > _sit else 1.0 / maxf(brain.t_stand_up, 0.2)
	_sit = move_toward(_sit, seated_target, rate * dt)
	_flinch = move_toward(_flinch, 1.0 if an == "flinch" else 0.0, 7.0 * dt)
	var moving := brain.speed > 0.25 and _sit < 0.05
	var bob := -absf(sin(_t)) * 3.0 if moving else 0.0
	var sway := sin(_t) * (0.05 if brain.state == S.FLEE else 0.03) if moving else 0.0
	var nod := sin(Time.get_ticks_msec() * 0.008) * 0.025 if an == "talk" else 0.0
	var phone := 0.08 if an == "phone" else 0.0
	visual.position.y = lerpf(visual.position.y, bob, 0.5)
	visual.rotation = lerpf(visual.rotation, sway + nod + phone - _flinch * 0.18, 0.5)
	# seated: hips drop (squash from the feet line) and lean back slightly
	visual.scale = Vector2(actor_scale * (1.0 + 0.04 * _sit), actor_scale * (1.0 - 0.24 * _sit - 0.08 * _flinch))
	# facing: the one sprite is mirrored by horizontal heading; look at the player when near
	var dirv := brain.velocity()
	if dirv.length() < 1.0 and (brain.state in [S.TURN_SEAT, S.SIT_ENTER, S.SITTING, S.SIT_EXIT, S.TALKING, S.TALK_WAIT]):
		dirv = Vector2(sin(brain.yaw), cos(brain.yaw))
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and brain.state in [S.IDLE, S.STOP_WAIT, S.WAIT_CROSS] and position.distance_to(player.global_position) < 300.0:
		dirv = player.global_position - global_position
	if absf(dirv.x) > 1.0 and sprite:
		sprite.flip_h = dirv.x < 0.0
