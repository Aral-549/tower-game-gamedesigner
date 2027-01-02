extends Node
## Everything the living city lets you hear (contract city_sound_v1). Files: snd/ (effects made by make_sounds.py, music from audio/floors).
const DIR := "res://living/snd/"
const KINDS := {"snow": 4, "road": 3, "swing": 3, "body": 3, "deflect": 2, "block": 2}      # several takes of one sound
const ONES := ["slide", "heavy", "blade", "windup", "warning", "broken", "battery", "fall", "cut", "door", "fire0", "fire1", "fire2", "fire3", "fire4", "run", "pass", "ignite", "radio"]
const LOOPS := ["wind", "town", "engine", "boost"]

var g                                 # living_city
var takes := {}                       # name -> [streams]
var last := {}                        # name -> take used last
var voices: Array[AudioStreamPlayer] = []
var loops := {}
var music: AudioStreamPlayer
var muffle: AudioEffectLowPassFilter
var open := 0.0                       # 0 = music far away, 1 = the fight
var level := 0.0                      # everything fades in after loading
var muted := false
var missing := 0
var hush := 0.0                       # 1 = everything holds its breath (still.gd)

static func _bus(nm: String, db: float) -> int:
	var k := AudioServer.get_bus_index(nm)
	if k < 0:
		k = AudioServer.bus_count
		AudioServer.add_bus(k)
		AudioServer.set_bus_name(k, nm)
		AudioServer.set_bus_send(k, "Master")
	AudioServer.set_bus_volume_db(k, db)
	return k

func _wav(nm: String, loop := false) -> AudioStream:
	var p := DIR + nm + ".wav"
	var s: AudioStreamWAV = null
	if FileAccess.file_exists(p):
		s = AudioStreamWAV.load_from_file(p)
	if s == null:
		missing += 1
		g._log({"stage": "sound_missing", "file": p})
		return null
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s

func setup(game) -> void:
	g = game
	var mb := _bus("Music", 0.0)
	_bus("Street", 0.0)
	_bus("Effects", 0.0)
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)
	if AudioServer.get_bus_effect_count(mb) == 0:
		AudioServer.add_bus_effect(mb, AudioEffectLowPassFilter.new())
	muffle = AudioServer.get_bus_effect(mb, 0)
	for nm in KINDS:
		takes[nm] = range(KINDS[nm]).map(func(k): return _wav(nm + str(k))).filter(func(s): return s != null)
	for nm in ONES:
		takes[nm] = [_wav(nm)].filter(func(s): return s != null)
	for k in 14:
		var v := AudioStreamPlayer.new()
		v.bus = "Effects"
		add_child(v)
		voices.append(v)
	for nm in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = _wav(nm, true)
		p.bus = "Street"
		p.volume_db = -60.0
		add_child(p)
		loops[nm] = p
		if p.stream != null:
			p.play()
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	music.volume_db = -60.0
	add_child(music)
	var mp := DIR + "street_loop.ogg"
	if FileAccess.file_exists(mp):
		var m := AudioStreamOggVorbis.load_from_file(mp)
		m.loop = true
		music.stream = m
		music.play()
	else:
		missing += 1
		g._log({"stage": "sound_missing", "file": mp})
	g._log({"stage": "sound", "effects": takes.size(), "missing": missing})

## db = how loud against the file; vary = how much the pitch may wander
func play(nm: String, db := 0.0, vary := 0.05, pitch := 1.0) -> void:
	var all: Array = takes.get(nm, [])
	if all.is_empty() or muted:
		return
	var k := randi() % all.size()
	if all.size() > 1 and k == last.get(nm, -1):
		k = (k + 1) % all.size()
	last[nm] = k
	var v: AudioStreamPlayer = null
	for c in voices:
		if not c.playing:
			v = c
			break
	if v == null:                       # all busy: take the one that has played longest, but never a deflect
		for c in voices:
			if c.get_meta("nm", "") != "deflect" and (v == null or c.get_playback_position() > v.get_playback_position()):
				v = c
	if v == null:
		return
	v.set_meta("nm", nm)
	v.stream = all[k]
	v.volume_db = db + randf_range(-1.2, 0.6)
	v.pitch_scale = pitch * (1.0 + randf_range(-vary, vary))
	v.play()

func step(hard: bool, quick := false) -> void:
	play("road" if hard else "snow", -9.0 if quick else -12.0, 0.09)

func toggle() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)

func _to(p: AudioStreamPlayer, db: float, dt: float, speed := 2.0) -> void:
	p.volume_db = linear_to_db(maxf(lerpf(db_to_linear(p.volume_db), db_to_linear(db) * level * (1.0 - hush), 1.0 - exp(-dt * (14.0 if hush > 0.0 else speed))), 0.0005))

func frame(dt: float) -> void:
	level = minf(level + dt / 2.5, 1.0)
	var fight: bool = g.duel.active and g.duel.loud
	var fly: bool = g.fly.flying
	var room: bool = g.in_room
	open = move_toward(open, 1.0 if fight else 0.0, dt / (1.0 if fight else 2.0))
	var e := open * open * (3.0 - 2.0 * open)
	muffle.cutoff_hz = exp(lerpf(log(320.0 if room else 650.0), log(16000.0), e))
	var past: bool = g.still != null and g.still.on      # only wind there, no music
	_to(music, -60.0 if past else lerpf(-19.0 if room else -15.0, -13.0, e), dt, 3.0)
	_to(loops["wind"], -27.0 if past and g.still.indoors() else -32.0 if room else (-10.0 if fly or g.title else -19.0), dt)
	_to(loops["town"], -60.0 if g.title else -34.0 if room else (-30.0 if fly else -25.0), dt)
	_to(loops["engine"], (-17.0 if not g.fly.landed else -26.0) if fly else -60.0, dt, 4.0)
	_to(loops["boost"], lerpf(-60.0, -11.0, g.fly.burn) if fly and g.fly.burn > 0.02 else -60.0, dt, 9.0)
	loops["boost"].pitch_scale = 0.9 + 0.2 * clampf(g.fly.v / 34.0, 0.0, 1.0)
	loops["engine"].pitch_scale = lerpf(loops["engine"].pitch_scale, 0.85 + 0.55 * clampf(absf(g.fly.v) / 30.0, 0.0, 1.0), minf(dt * 3.0, 1.0))
