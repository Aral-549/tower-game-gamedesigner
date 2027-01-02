extends Node
## One place for all keys (contracts/controls_v1.md). Everybody else asks for an action: hit(event, "attack"), held("guard"), move().
## A binding is a short text: k:87 = key (by its place on the board), m:1 = mouse button, j:0 = controller button, a:5 = trigger.
signal changed
const ON := 0.5                     # a trigger counts from here ...
const OFF := 0.33                   # ... until here
## action -> [name in the list, place, first key, second key (fixed), controller]
const TABLE := {
	"up": ["Move up", "foot", "k:87", "k:4194320", ""],
	"down": ["Move down", "foot", "k:83", "k:4194322", ""],
	"left": ["Move left", "foot", "k:65", "k:4194319", ""],
	"right": ["Move right", "foot", "k:68", "k:4194321", ""],
	"attack": ["Attack", "foot", "m:1", "k:74", "j:10"],
	"guard": ["Guard, deflect", "foot", "m:2", "k:75", "j:9"],
	"run": ["Step, run", "foot", "k:4194325", "", "j:1"],
	"power": ["Caught power", "foot", "k:4194326", "k:76", "a:5"],
	"jump": ["Jump, vault", "foot", "k:32", "", "j:0"],
	"use": ["Use, talk, take", "foot", "k:69", "", "j:2"],
	"tap": ["Two taps", "foot", "k:84", "", "j:11"],
	"car": ["Call the car", "foot", "k:67", "", "j:3"],
	"goal": ["Show the goal", "foot", "k:4194306", "", "j:14"],
	"paint": ["Paint the car", "foot", "k:80", "", "j:12"],
	"help": ["All keys", "foot", "k:72", "", "j:4"],
	"drop": ["Leave the job", "foot", "k:4194308", "", "j:13"],
	"fly_fwd": ["Fly forward", "fly", "k:87", "k:4194320", "a:5"],
	"fly_back": ["Fly back", "fly", "k:83", "k:4194322", "a:4"],
	"fly_left": ["Turn left", "fly", "k:65", "k:4194319", ""],
	"fly_right": ["Turn right", "fly", "k:68", "k:4194321", ""],
	"fly_up": ["Fly up", "fly", "k:32", "", "j:0"],
	"fly_down": ["Fly down", "fly", "k:4194326", "", "j:1"],
	"fly_boost": ["Boosters", "fly", "k:4194325", "", "j:10"],
	"fly_out": ["Get out", "fly", "k:69", "", "j:2"],
	"fly_dock": ["Back to dock", "fly", "k:82", "", "j:13"],
}
const SPARE := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]      # the menu keeps these
const PAD_SPARE := [JOY_BUTTON_START]
const PAD_X := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 6: "Menu", 7: "LS", 8: "RS", 9: "LB", 10: "RB", 11: "Pad up", 12: "Pad down", 13: "Pad left", 14: "Pad right"}
const PAD_P := {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Share", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", 11: "Pad up", 12: "Pad down", 13: "Pad left", 14: "Pad right"}
## the key names that are written in the game's prompts -> the action they stand for, on foot and in the air
const SAID := {"E": ["use", "fly_out"], "C": ["car", ""], "H": ["help", ""], "P": ["paint", "paint"], "T": ["tap", ""], "R": ["", "fly_dock"], "J": ["attack", ""],
	"K": ["guard", ""], "Tab": ["goal", "goal"], "Shift": ["run", "fly_boost"], "Space": ["jump", "fly_up"], "Ctrl": ["power", "fly_down"], "Backspace": ["drop", "drop"]}

var g
var keys := {}                       # action -> text, keyboard and mouse
var pads := {}
var swap := false                    # A and B trade places
var dead := 2                        # 1 to 5
var pad := false                     # the controller was touched last
var ps := false
var trig := {}                       # trigger axis -> is down
var seen_ev = null
var seen_down := false
var lost := false

static func normal() -> Dictionary:
	return {"keys": {}, "pads": {}, "swap": false, "dead": 2}

func setup(game) -> void:
	g = game
	process_mode = Node.PROCESS_MODE_ALWAYS
	back_to_normal()
	# Godot's own actions know the stick and the cross of a controller too; here only controls.gd does
	for a in ["ui_left", "ui_right", "ui_up", "ui_down", "ui_accept", "ui_cancel"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				InputMap.action_erase_event(a, e)
	Input.joy_connection_changed.connect(_plug)
	for d in Input.get_connected_joypads():
		_plug(d, true)

func back_to_normal() -> void:
	for a in TABLE:
		keys[a] = TABLE[a][2]
		pads[a] = TABLE[a][4]
	swap = false
	dead = 2
	changed.emit()

# ================================================================= saving: only what differs
func pack() -> Dictionary:
	var d := {"keys": {}, "pads": {}, "swap": swap, "dead": dead}
	for a in TABLE:
		if keys[a] != TABLE[a][2]:
			d["keys"][a] = keys[a]
		if pads[a] != TABLE[a][4]:
			d["pads"][a] = pads[a]
	return d

func unpack(d) -> void:
	back_to_normal()
	if not d is Dictionary:
		return
	if d.get("swap") is bool:
		swap = d["swap"]
	if (d.get("dead") is float or d.get("dead") is int) and is_finite(d["dead"]):
		dead = clampi(int(d["dead"]), 1, 5)
	for w in [["keys", keys, 2], ["pads", pads, 4]]:
		var q = d.get(w[0])
		if not q is Dictionary:
			continue
		for a in q:
			if TABLE.has(a) and q[a] is String and _good(q[a], w[0] == "pads") and not (w[0] == "pads" and TABLE[a][4] == ""):
				w[1][a] = q[a]
		if _double(w[1]) :
			g._log({"stage": "controls", "broken": w[0]})
			for a in TABLE:
				w[1][a] = TABLE[a][w[2]]
	changed.emit()

static func _good(s: String, for_pad: bool) -> bool:
	var p := s.split(":")
	if p.size() != 2 or not p[1].is_valid_int():
		return false
	var n := int(p[1])
	if for_pad:
		return p[0] == "j" and n >= 0 and n <= 20 and not n in PAD_SPARE or p[0] == "a" and n in [4, 5]
	return p[0] == "m" and n >= 1 and n <= 9 and not n in [4, 5, 6, 7] or p[0] == "k" and n > 0 and not n in SPARE and OS.get_keycode_string(n) != ""

func _double(m: Dictionary) -> bool:
	var got := {}
	for a in m:
		if m[a] == "":
			continue
		var k: String = TABLE[a][1] + m[a]
		if got.has(k):
			return true
		got[k] = a
	return false

# ================================================================= changing
## the text for what was just pressed, "" = not allowed or not for this list
func read_event(ev: InputEvent, for_pad: bool) -> String:
	var s := ""
	if not ev.is_pressed() and not ev is InputEventJoypadMotion or ev.is_echo():
		return ""
	if for_pad:
		if ev is InputEventJoypadButton:
			s = "j:%d" % ev.button_index
		elif ev is InputEventJoypadMotion and ev.axis in [4, 5] and ev.axis_value >= ON:
			s = "a:%d" % ev.axis
	elif ev is InputEventKey:
		s = "k:%d" % code(ev)
	elif ev is InputEventMouseButton:
		s = "m:%d" % ev.button_index
	return s if s != "" and _good(s, for_pad) else ""

## gives the key to the action; whoever had it in the same place takes the old one. Returns that other action or "".
func give(a: String, s: String, for_pad: bool) -> String:
	var m: Dictionary = pads if for_pad else keys
	var other := ""
	for b in m:
		if b != a and m[b] == s and TABLE[b][1] == TABLE[a][1]:
			other = b
	if other != "":
		m[other] = m[a]
	m[a] = s
	g._log({"stage": "controls", "action": a, "to": s, "traded_with": other})
	changed.emit()
	return other

# ================================================================= reading
static func code(ev: InputEventKey) -> int:
	return ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode

## everything that plays the action now; a second key that the player gave to something else is not one any more
func _all(a: String) -> Array:
	var out := [keys[a]]
	var two: String = TABLE[a][3]
	if two != "" and two != keys[a]:
		var free := true
		for b in keys:
			free = free and not (keys[b] == two and TABLE[b][1] == TABLE[a][1])
		if free:
			out.append(two)
	return out

func _pad_of(a: String) -> String:
	var s: String = pads[a]
	if swap:
		s = {"j:0": "j:1", "j:1": "j:0"}.get(s, s)
	return s

## true once for each press of this action, on any device
func hit(ev: InputEvent, a: String) -> bool:
	if ev is InputEventKey:
		return ev.pressed and not ev.echo and _all(a).has("k:%d" % code(ev))
	if ev is InputEventMouseButton:
		return ev.pressed and _all(a).has("m:%d" % ev.button_index)
	if ev is InputEventJoypadButton:
		return ev.pressed and _pad_of(a) == "j:%d" % ev.button_index
	if ev is InputEventJoypadMotion:
		return _edge(ev) and _pad_of(a) == "a:%d" % ev.axis
	return false

## a trigger sends many events for one pull: only the one that passes ON counts
func _edge(ev: InputEventJoypadMotion) -> bool:
	if ev == seen_ev:
		return seen_down
	seen_ev = ev
	seen_down = false
	if ev.axis in [4, 5]:
		if ev.axis_value >= ON and not trig.get(ev.axis, false):
			trig[ev.axis] = true
			seen_down = true
		elif ev.axis_value < OFF:
			trig[ev.axis] = false
	return seen_down

func _is_down(s: String) -> bool:
	if s == "":
		return false
	var n := int(s.substr(2))
	match s[0]:
		"k":
			return Input.is_physical_key_pressed(n)
		"m":
			return Input.is_mouse_button_pressed(n)
		"j":
			return Input.get_connected_joypads().any(func(d): return Input.is_joy_button_pressed(d, n))
		"a":
			return trig.get(n, false)
	return false

func held(a: String) -> bool:
	return _all(a).any(_is_down) or _is_down(_pad_of(a))

func stick() -> Vector2:
	var best := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if v.length() > best.length():
			best = v
	return shape(best, dead)

## nothing inside the dead zone, then from 0 to 1 without a jump
static func shape(v: Vector2, zone: int) -> Vector2:
	var z := 0.08 * zone
	return Vector2.ZERO if v.length() <= z else v.normalized() * clampf((v.length() - z) / (0.95 - z), 0.0, 1.0)

static func _n(b: bool) -> float:
	return 1.0 if b else 0.0

## where he wants to go: x right, y down the screen
func move() -> Vector2:
	var v := Vector2(_n(held("right")) - _n(held("left")), _n(held("down")) - _n(held("up")))
	v += Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down")) + stick()
	return v.clamp(-Vector2.ONE, Vector2.ONE)

func fly() -> Dictionary:
	return {"fwd": clampf(_n(held("fly_fwd")) - _n(held("fly_back")), -1.0, 1.0),
		"turn": clampf(_n(held("fly_right")) - _n(held("fly_left")) + stick().x, -1.0, 1.0),
		"up": _n(held("fly_up")) - _n(held("fly_down")), "boost": held("fly_boost")}

## keys with a fixed meaning (sound, light, full screen) give way to an action
func plain(ev: InputEvent, k: int, place := "foot") -> bool:
	if not ev is InputEventKey or not ev.pressed or ev.echo or code(ev) != k:
		return false
	for a in TABLE:
		if TABLE[a][1] == place and keys[a] == "k:%d" % k:
			return false
	return true

func menu_key(ev: InputEvent) -> bool:
	return ev is InputEventKey and ev.pressed and not ev.echo and code(ev) == KEY_ESCAPE or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_START

# ================================================================= which device, and what its keys are called
func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton:
		_use(true, ev.device)
	elif ev is InputEventJoypadMotion:
		_edge(ev)
		if absf(ev.axis_value) > 0.4:
			_use(true, ev.device)
	elif ev is InputEventKey or ev is InputEventMouseButton:
		_use(false)

func _use(p: bool, device := 0) -> void:
	if p:
		var nm := Input.get_joy_name(device).to_lower()
		ps = nm.contains("ps") or nm.contains("sony") or nm.contains("dualsh") or nm.contains("dualse") or nm.contains("playstation")
	if p != pad:
		pad = p
		g._log({"stage": "controls", "device": "controller" if p else "keyboard"})
		changed.emit()

func _plug(d: int, there: bool) -> void:
	g._log({"stage": "controls", "plug": there, "name": Input.get_joy_name(d)})
	if there:
		lost = false
	elif Input.get_connected_joypads().is_empty():
		trig.clear()
		if pad:
			lost = true
			pad = false
			changed.emit()
			g.menu.pause()

func name_of(s: String) -> String:
	if s == "":
		return "-"
	var n := int(s.substr(2))
	match s[0]:
		"m":
			return {1: "Left mouse", 2: "Right mouse", 3: "Middle mouse"}.get(n, "Mouse %d" % n)
		"j":
			return (PAD_P if ps else PAD_X).get(n, "Button %d" % n)
		"a":
			return (["L2", "R2"] if ps else ["LT", "RT"])[n - 4]
	var k := DisplayServer.keyboard_get_keycode_from_physical(n) if DisplayServer.get_name() != "headless" else n
	return OS.get_keycode_string(k if k != 0 else n)

func label(a: String) -> String:
	if pad:
		if a in ["up", "down", "left", "right", "fly_left", "fly_right"]:
			return "Stick"
		return name_of(_pad_of(a))
	return name_of(keys[a])

## "E" in a prompt -> the key that does it now
func say(s: String) -> String:
	var air: bool = g.fly != null and g.fly.flying
	match s:
		"WASD":
			return _row(["up", "left", "down", "right"])
		"W S":
			return _row(["fly_fwd", "fly_back"] if air else ["up", "down"])
		"A D":
			return _row(["fly_left", "fly_right"] if air else ["left", "right"])
	var q: Array = SAID.get(s, ["", ""])
	var a: String = q[1 if air else 0]
	return label(a) if a != "" else ({"Esc": "Menu" if not ps else "Options", "Enter": "A" if not ps else "Cross"}.get(s, s) if pad else s)

func _row(l: Array) -> String:
	var n: Array = l.map(label)
	if n.all(func(x): return x == n[0]):
		return n[0]
	return ("" if n.all(func(x): return x.length() == 1) and l.size() > 2 else " ").join(n)
