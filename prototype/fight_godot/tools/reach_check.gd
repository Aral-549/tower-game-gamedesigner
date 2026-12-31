extends SceneTree
## Looks for reach faults in every fighter and every blow: drawing against rules. Run after adding or changing any villain:
##   godot --headless --path . -s tools/reach_check.gd
## contracts/combat_v2.md part F. Prints one line per fault and ends with the count (exit code 1 when there are any).
const PAST := 165.0      # a weapon may reach this far past his middle, no more
const SHORT := 25.0      # and may stop this far before it
var faults := 0

func fault(t: String) -> void: faults += 1; print("FAULT  ", t)

func tip_of(n: Fighter, clip: String) -> float:
	var k: Dictionary = Moves.CLIPS[clip]; var p := {}
	for q in k.keys: if q[0] == k.hit: p = Moves.pose(q[2], q[3])
	p.x = 0.0; n.apply(p)
	var way: String = p.trail if p.trail != "" else "jfist"
	if clip == "elbow": return (n.solve(p).fore_j as Transform2D).origin.x + 20.0
	return n.solve(p)["tip_" + way].origin.x

func _initialize() -> void:
	var world := Node2D.new(); root.add_child(world)
	var boy := Fighter.new(); world.add_child(boy); boy.setup("b", 0.0, 1)
	var her := Fighter.new(); world.add_child(her); her.setup("m", 0.0, 1)
	# weapon against height
	her.apply(her._idle()); var ck: Transform2D = her.solve(her.cur).crook_a
	var long := (ck * Vector2(0, -440)).distance_to(ck * Vector2(0, 286)); var tall := absf(her.head_top().y)
	if absf(long - tall) > 12.0: fault("Matron's staff is %d long, she is %d tall" % [long, tall])
	# his blows: does the drawing end where the rules stop him?
	for m in Combat.BOY:
		var t := tip_of(boy, m); var r: float = Combat.BOY[m].tip
		if absf(t - r) > 35.0: fault("boy %s: drawn %d, rules %d" % [m, t, r])
	# villains' blows
	for m in Combat.FOE:
		var t := tip_of(her, m); var a: Dictionary = Combat.FOE[m]
		if t - a.stand > PAST: fault("%s goes %d past him" % [m, t - a.stand])
		if a.stand - t > SHORT: fault("%s stops %d before him" % [m, a.stand - t])
		if absf(a.reach - t) > 60.0: fault("%s: drawn reach %d, rules %d" % [m, t, a.reach])
	print("reach check: %d faults" % faults); quit(1 if faults else 0)
