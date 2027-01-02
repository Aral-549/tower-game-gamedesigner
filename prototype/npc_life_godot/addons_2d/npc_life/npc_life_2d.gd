class_name NpcLife2D
extends Node
## Drop this node under a `Level` (ExteriorBorough). It fills `World` with Y-sorted NPC2D people who follow a day
## schedule, walk the level's NavigationRegion2D, sit on Seat2D, talk at TalkSpot2D, wait at Stop2D, wait for
## the light at CrosswalkZone2D, and flee from danger. Density per borough is in `people`.
const NPC_SCENE := preload("NPC.tscn")
const Sched := preload("brain/schedule.gd")
const SKINS := ["res://sprites/characters/lower_city/npc_01.png", "res://sprites/characters/lower_city/npc_02.png",
	"res://sprites/characters/lower_city/npc_03.png", "res://sprites/characters/lower_city/npc_04.png",
	"res://sprites/characters/lower_city/npc_05.png"]

## people per borough scene name (Tower Plaza empty and clean, Steam Seam / Amber busy)
@export var people := {"SteamSeam": 22, "AmberMidtown": 26, "UpperTerraces": 10, "DeadQueens": 6,
	"RustBrooklyn": 14, "TowerPlaza": 4}
@export var default_people := 12
@export var start_hour := 20.0
@export var day_seconds := 960.0
@export var actor_scale := 0.14
@export var px_per_metre := 46.0
@export var depth_factor := 0.62
@export var population_scale := 1.0

var hour := 20.0
var clock := 0.0
var level: Node2D
var npcs: Array = []
var ready_done := false
var skins: Array = []

func _ready() -> void:
	level = get_parent() as Node2D
	hour = start_hour
	if level.has_method("get") and "actor_scale" in level:
		actor_scale = level.actor_scale
	for p in SKINS:
		if ResourceLoader.exists(p):
			skins.append(load(p))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_populate()
	ready_done = true

func nav_map() -> RID:
	return level.get_node("NavigationRegion2D").get_navigation_map()

func random_walk_point() -> Vector2:
	return NavigationServer2D.map_get_random_point(nav_map(), 1, true)

func _populate() -> void:
	var world: Node2D = level.get_node("World")
	var n := int(round(people.get(String(level.name), default_people) * population_scale))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(level.name))
	var doors: Array = []
	if world.has_node("Portals"):
		for p in world.get_node("Portals").get_children():
			doors.append(p.global_position)
	for k in n:
		var npc: NPC2D = NPC_SCENE.instantiate()
		npc.life = self
		npc.actor_scale = actor_scale
		npc.px_per_metre = px_per_metre
		npc.depth_factor = depth_factor
		if not skins.is_empty():
			npc.tex = skins[k % skins.size()]
		var hrs := Sched.personal_hours("Neon Market" if k % 3 != 0 else "Home Stacks", rng)
		npc.ws = hrs.x
		npc.ss = hrs.y
		world.add_child(npc)
		npc.home = doors[rng.randi() % doors.size()] if not doors.is_empty() else random_walk_point()
		npc.work = random_walk_point()
		npc.position = random_walk_point()
		npc._last = npc.position
		npc.slot = Sched.activity(hour, npc.ws, npc.ss)
		if npc.slot == "home":
			npc.hide_inside()
		else:
			npc.brain.timer = rng.randf_range(0.2, 6.0)
		npcs.append(npc)

func _physics_process(dt: float) -> void:
	clock += dt
	hour = fposmod(hour + dt * 24.0 / day_seconds, 24.0)

## danger at a screen position: everyone within `radius` px flinches then flees; panic spreads.
func danger(pos: Vector2, radius := 380.0) -> void:
	for n: NPC2D in npcs:
		if n.hidden_inside:
			continue
		var d := n.position.distance_to(pos)
		if d < radius:
			n.react(pos, d / radius * 0.5)
	# crowd flee: neighbours of a panicked person join in a moment later
	for n: NPC2D in npcs:
		if n.brain.pending_react >= 0.0 or n.brain.state == NPC2D.S.FLINCH:
			for o: NPC2D in npcs:
				if o != n and not o.hidden_inside and o.position.distance_to(n.position) < 150.0:
					o.react(pos, randf_range(0.15, 0.7))
