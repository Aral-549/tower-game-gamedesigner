# Golden case: loading painted tiles never stands still (BUGLOG 2027-01-02). From prototype/snowy_anime_godot, needs no window:
#   timeout 300 godot --headless --path . -s ../../tests/golden/paint_threads_v1.gd      last line must be: RESULT bad=0
# A freeze shows as a run that does not end: the timeout is part of the test.
extends SceneTree
const P = preload("res://living/paint.gd")
func _initialize():
	var bad := 0
	var files := []
	for f in DirAccess.get_files_at("res://living/paint_rust/cells/"): if f.ends_with(".jpg"): files.append("res://living/paint_rust/cells/" + f)
	var worst := 0
	for r in 60:                                 # the old loader stood still after 14 rounds of this
		var p = P.new(); var t := Time.get_ticks_msec()
		for k in 24:
			var job := {}; p._give(P._read_half.bind(files[(r + k) % files.size()], job), job); p.whole_jobs.append(job)
		for j in p.whole_jobs:
			p._wait_for(j)
			if not j.has("img") or j.has("bad"): bad += 1
		p.finish(); worst = maxi(worst, Time.get_ticks_msec() - t)
	print("OK   60 rounds of 24 tiles, slowest ", worst, " ms, tiles missing ", bad)
	for r in 20:                                 # leaving in the middle of loading ends at once
		var p = P.new()
		for k in 200:
			var job := {}; p._give(P._read_half.bind(files[k % files.size()], job), job)
		OS.delay_msec(r * 7)
		var t := Time.get_ticks_msec(); p.finish()
		if Time.get_ticks_msec() - t > 2500: bad += 1; print("BAD  leaving took ", Time.get_ticks_msec() - t, " ms")
	print("OK   left 20 times in the middle")
	var q = P.new()                              # the tile wanted now is not last in the line
	var all := []
	for k in 120:
		var job := {}; q._give(P._read_half.bind(files[k % files.size()], job), job); all.append(job)
	q._wait_for(all[-1]); var later := all.filter(func(j): return not q._is_done(j)).size(); q.finish()
	if later < 50: bad += 1
	print("OK   " if later >= 50 else "BAD  ", "a wanted tile jumps the line (", later, " still waiting)")
	print("RESULT bad=%d" % bad); quit()
