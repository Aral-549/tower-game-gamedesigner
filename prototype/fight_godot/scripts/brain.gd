class_name MatronBrain
extends RefCounted
## contracts/enemy_brain_matron_v1.md: picks Matron's next chain.

const FAR := [["m_leap"], ["m_thrust"], ["m_leap", "m_spin"]]
const ONE := [["m_down", "m_up", "m_late"], ["m_spin", "m_down"], ["m_jab", "m_jab", "m_spin"], ["m_down", "m_up", "m_spin", "m_late"], ["m_thrust"], ["m_sweep"], ["m_hook"], ["m_leap"]]
const TWO := [["m_kick", "m_heel"], ["m_kick", "m_kick", "m_whirl"], ["m_whirl", "m_heel", "m_late"], ["m_down", "m_kick", "m_heel"], ["m_kick", "m_whirl", "m_kick", "m_heel"], ["m_thrust"], ["m_sweep"], ["m_hook"], ["m_leap", "m_kick"]]
var rng := RandomNumberGenerator.new()
var last: Array = []
var delay := 50
var only := ""   # practice: repeat one attack

func _init(s := 1) -> void: rng.seed = s

func think(c: Combat) -> void:
	if c.foe.state != "ready": delay = -1; return
	if c.foe.eager: c.foe.eager = false; delay = 6      # he let go: she takes over
	if delay < 0: delay = int(rng.randi_range(18, 46) * (1.0 if c.foe.phase == 1 else 0.65))
	delay -= 1
	if delay > 0: return
	var list: Array = FAR if c.gap() > 620.0 else (ONE if c.foe.phase == 1 else TWO)
	var pick: Array = last
	while pick == last or pick.is_empty(): pick = list[rng.randi_range(0, list.size() - 1)]
	if only != "": pick = [only]
	last = pick; c.foe.rest = rng.randi_range(34, 46); delay = -1
	c.foe_attack(pick)
