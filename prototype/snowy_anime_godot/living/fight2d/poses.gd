extends RefCounted
## Poses and clips of the 2D street fight. Angles in degrees: a limb at 0 hangs down, negative swings it forward and up.
## t = back, h = head, bt/ft = far and near leg (thigh, knee), bf/ff = feet, ba/ja = far and near arm (upper arm, elbow),
## w = the cutter against the forearm, fl = which way its hook points, red = the glowing edge.
## Key = [frame, ease, base pose, changes]. Eases: x snap, o fast start, i slow start, s smooth, l even.
## "hit" is the frame of contact; duel_rules.gd says when that is, the clip is stretched to fit.
const NEUTRAL := {t=11.0, h=8.0, bt=Vector2(14, 6), ft=Vector2(-12, 14), bf=0.0, ff=0.0, ba=Vector2(44, -16), ja=Vector2(-12, -24),
	y=0.0, air=0.0, heat=0.2, hs="open", fist=0, mood="calm", w=-14.0, fl=-1.0, red=0.0, bl=0.0}

const POSES := {
	READY = {t=14.0, h=4.0, bt=Vector2(36, 2), ft=Vector2(-38, 44), bf=20.0, ba=Vector2(-50, -84), ja=Vector2(36, -62), hs="fist", fist=1, heat=0.45, mood="hard"},
	BLOCK = {t=4.0, h=10.0, bt=Vector2(40, 4), ft=Vector2(-46, 50), bf=22.0, ba=Vector2(-34, -52), ja=Vector2(-48, -134), hs="tap", fist=1, heat=0.5, mood="hard"},
	COIL = {t=40.0, h=-16.0, bt=Vector2(20, 60), ft=Vector2(-70, 80), bf=34.0, ba=Vector2(80, -20), ja=Vector2(58, -30), hs="fist", fist=1, heat=0.8, mood="hard"},
	PUNCH = {t=34.0, h=8.0, bt=Vector2(48, 4), ft=Vector2(-58, 62), bf=34.0, ba=Vector2(72, -34), ja=Vector2(-84, -6), hs="fist", fist=1, heat=0.8, mood="hard"},
	KNEEL = {t=34.0, h=30.0, bt=Vector2(8, 82), ft=Vector2(-86, 86), bf=62.0, ba=Vector2(-30, -20), ja=Vector2(-30, -10), hs="fist", fist=1, heat=0.1, mood="closed"},
	C_FIGHT = {t=18.0, h=-2.0, bt=Vector2(34, 10), ft=Vector2(-40, 46), bf=22.0, ba=Vector2(-58, -44), ja=Vector2(38, -88), w=-26.0, mood="hard"},
	C_LUNGE = {t=34.0, h=-6.0, bt=Vector2(52, 6), ft=Vector2(-58, 58), bf=36.0, ba=Vector2(56, -40), ja=Vector2(-80, -6), w=-6.0, mood="hard"},
	C_TELL = {t=-10.0, h=8.0, bt=Vector2(24, 44), ft=Vector2(-40, 60), bf=14.0, ba=Vector2(-90, -14), ja=Vector2(92, -44), w=-8.0, mood="hard", red=1.0},
	C_SAG = {t=30.0, h=26.0, bt=Vector2(18, 48), ft=Vector2(-52, 74), bf=34.0, ba=Vector2(-16, -14), ja=Vector2(-10, -16), w=0.0, mood="hurt"},
	C_YIELD = {t=6.0, h=10.0, bt=Vector2(24, 22), ft=Vector2(-22, 36), bf=8.0, ba=Vector2(-150, -26), ja=Vector2(18, -18), w=10.0, mood="scared"},
}

const CLIPS := {
	light1 = {hit=6, keys=[[4.2, "o", "READY", {t=2.0, ba=Vector2(24, -122), ja=Vector2(50, -50)}], [6, "x", "PUNCH", {ba=Vector2(-86, -3), ja=Vector2(58, -46), heat=0.5}], [11, "l", "PUNCH", {t=36.0, ba=Vector2(-84, -4), ja=Vector2(58, -46), heat=0.5}], [22, "s", "READY", {}]]},
	light2 = {hit=9, keys=[[6.3, "o", "READY", {t=36.0, h=-14.0, ja=Vector2(70, -56), ba=Vector2(-40, -60), heat=0.8}], [9, "x", "READY", {t=4.0, h=0.0, ja=Vector2(-104, -18), ba=Vector2(56, -40), bt=Vector2(44, 6), ft=Vector2(-40, 36), heat=0.9}],
		[15, "l", "READY", {t=1.0, h=0.0, ja=Vector2(-112, -18), ba=Vector2(58, -40), bt=Vector2(44, 6), ft=Vector2(-40, 36), heat=0.8}], [28, "s", "READY", {}]]},
	light3 = {hit=15, keys=[[6, "o", "READY", {t=-10.0, h=6.0, ja=Vector2(-200, -40), ba=Vector2(-64, -40), bt=Vector2(34, 20), ft=Vector2(-34, 50), heat=0.9}],
		[12.2, "l", "READY", {t=-16.0, h=8.0, ja=Vector2(-210, -46), ba=Vector2(-68, -40), bt=Vector2(34, 26), ft=Vector2(-34, 54), heat=1.0}], [15, "x", "COIL", {t=44.0, h=-4.0, ja=Vector2(-58, -6), ba=Vector2(76, -30), bt=Vector2(56, 10)}], [24, "l", "COIL", {t=47.0, h=-2.0, ja=Vector2(-50, -6), ba=Vector2(76, -30), bt=Vector2(56, 10)}], [42, "s", "READY", {}]]},
	heavy = {hit=20, keys=[[8, "o", "COIL", {t=-10.0, h=14.0, bt=Vector2(34, 40), ft=Vector2(-56, 58), ja=Vector2(84, -98), ba=Vector2(-78, -8), hs="open", heat=1.0}], [16, "l", "COIL", {t=-13.0, h=16.0, bt=Vector2(36, 42), ft=Vector2(-56, 58), ja=Vector2(88, -102), ba=Vector2(-80, -6), hs="open", heat=1.0}],
		[20, "x", "PUNCH", {heat=1.0}], [30, "l", "PUNCH", {t=37.0, heat=0.9}], [50, "s", "READY", {}]]},
	answer = {hit=5, keys=[[3, "o", "READY", {t=24.0, ja=Vector2(40, -90)}], [5, "x", "PUNCH", {t=18.0, h=-2.0, ja=Vector2(-98, -6), ba=Vector2(70, -60)}], [13, "l", "PUNCH", {t=21.0, ja=Vector2(-102, -8), ba=Vector2(70, -60)}], [26, "s", "READY", {}]]},
	dash = {hit=9, keys=[[5, "o", "COIL", {t=34.0, h=-10.0, ja=Vector2(66, -96), ba=Vector2(-60, -50), bt=Vector2(44, 40), ft=Vector2(-66, 84), heat=1.0}], [7.2, "l", "COIL", {t=38.0, h=-12.0, ja=Vector2(70, -100), ba=Vector2(-64, -46), bt=Vector2(52, 30), ft=Vector2(-70, 80), heat=1.0}],
		[9, "x", "PUNCH", {t=42.0, h=2.0, ja=Vector2(-90, -2), ba=Vector2(86, -20), bt=Vector2(60, 4), ft=Vector2(-68, 64), heat=1.0}], [16, "l", "PUNCH", {t=45.0, h=0.0, ja=Vector2(-86, -2), ba=Vector2(88, -18), bt=Vector2(60, 4), ft=Vector2(-68, 66), heat=0.8}], [30, "s", "READY", {}]]},
	kick = {hit=7, leg=true, keys=[[4.8, "o", "READY", {t=-4.0, h=6.0, bt=Vector2(16, 20), ft=Vector2(-78, 110), ff=10.0, ba=Vector2(-64, -80), ja=Vector2(44, -70)}],
		[7, "x", "READY", {t=-30.0, h=4.0, bt=Vector2(14, 10), bf=6.0, ft=Vector2(-86, 2), ff=-78.0, ba=Vector2(-30, -90), ja=Vector2(64, -40)}], [13, "l", "READY", {t=-32.0, h=4.0, bt=Vector2(14, 10), bf=6.0, ft=Vector2(-84, 4), ff=-76.0, ba=Vector2(-28, -90), ja=Vector2(66, -40)}], [26, "s", "READY", {}]]},
	cross = {hit=6, keys=[[4, "o", "READY", {t=-6.0, h=8.0, ba=Vector2(50, -110), ja=Vector2(-40, -100)}], [6, "x", "PUNCH", {t=42.0, h=0.0, ba=Vector2(-94, -2), ja=Vector2(72, -60), heat=0.5}], [12, "l", "PUNCH", {t=45.0, h=0.0, ba=Vector2(-92, -2), ja=Vector2(74, -60), heat=0.5}], [23, "s", "READY", {}]]},
	upper = {hit=11, keys=[[5, "o", "COIL", {t=46.0, h=-18.0, bt=Vector2(28, 62), ft=Vector2(-78, 92), ja=Vector2(36, -24), ba=Vector2(-50, -80), heat=1.0}], [8.8, "l", "COIL", {t=50.0, h=-20.0, bt=Vector2(28, 66), ft=Vector2(-80, 96), ja=Vector2(42, -24), ba=Vector2(-50, -80), heat=1.0}],
		[11, "x", "READY", {t=22.0, h=4.0, bt=Vector2(40, 4), ft=Vector2(-40, 34), ja=Vector2(-88, -26), ba=Vector2(60, -50), heat=1.0}], [14, "o", "READY", {t=-14.0, h=16.0, bt=Vector2(26, 2), ft=Vector2(-24, 14), ja=Vector2(-158, -18), ba=Vector2(70, -40), heat=0.9}], [22, "l", "READY", {t=-16.0, h=16.0, bt=Vector2(26, 2), ft=Vector2(-24, 14), ja=Vector2(-162, -16), ba=Vector2(70, -40), heat=0.7}], [36, "s", "READY", {}]]},
	finish = {hit=15, keys=[[5, "o", "COIL", {t=-20.0, h=18.0, bt=Vector2(34, 46), ft=Vector2(-60, 62), ja=Vector2(104, -112), ba=Vector2(-86, -6), hs="open", heat=1.0}], [12.8, "l", "COIL", {t=-27.0, h=22.0, bt=Vector2(36, 54), ft=Vector2(-60, 66), ja=Vector2(116, -118), ba=Vector2(-92, -4), hs="open", heat=1.0}],
		[15, "x", "PUNCH", {heat=1.0}], [17, "o", "PUNCH", {t=48.0, h=0.0, ja=Vector2(-74, -2), heat=1.0}], [40, "l", "PUNCH", {t=50.0, h=-2.0, ja=Vector2(-70, -2), heat=0.7}], [59, "s", "READY", {}]]},
	rocked = {keys=[[2, "x", "READY", {t=-24.0, h=-20.0, ba=Vector2(-110, -30), ja=Vector2(-130, -20), hs="open", fist=0, bt=Vector2(48, 10), ft=Vector2(-30, 50)}], [9, "o", "READY", {t=-16.0, h=-8.0, ba=Vector2(-90, -40), ja=Vector2(-90, -40), hs="open", fist=0}], [16, "s", "READY", {}]]},
	give = {hit=10, keys=[[6, "o", "COIL", {t=-16.0, h=12.0, ja=Vector2(112, -62), ba=Vector2(-82, -10), bt=Vector2(34, 42), ft=Vector2(-54, 60), hs="open", fist=0}], [7.5, "l", "COIL", {t=-18.0, h=13.0, ja=Vector2(118, -64), ba=Vector2(-84, -8), bt=Vector2(34, 44), ft=Vector2(-54, 60), hs="open", fist=0}],
		[10, "x", "PUNCH", {t=36.0, h=2.0, ja=Vector2(-84, 4), fist=0, bl=1.0}], [14, "o", "PUNCH", {t=46.0, h=-4.0, ja=Vector2(-40, 2), bt=Vector2(54, 8), fist=0}], [24, "l", "PUNCH", {t=47.0, h=-4.0, ja=Vector2(-34, 0), bt=Vector2(54, 8), fist=0}], [39, "s", "READY", {}]]},
	caught = {keys=[[3, "x", "BLOCK", {t=10.0, h=8.0, ja=Vector2(-70, -84), ba=Vector2(40, -70), heat=0.3, fist=0}], [24, "l", "BLOCK", {t=6.0, h=10.0, ja=Vector2(-62, -92), ba=Vector2(38, -70), heat=0.3, fist=1}], [36, "s", "BLOCK", {}]]},
	guard = {keys=[[5, "o", "BLOCK", {}]]},
	guard_hit = {keys=[[2, "x", "BLOCK", {t=-9.0, h=18.0}], [12, "o", "BLOCK", {t=-3.0}], [22, "s", "BLOCK", {}]]},
	deflect_a = {keys=[[3, "x", "BLOCK", {t=18.0, h=6.0, ja=Vector2(-104, -44), ba=Vector2(50, -60), heat=0.8}], [11, "l", "BLOCK", {t=20.0, ja=Vector2(-110, -40), ba=Vector2(52, -60), heat=0.8}], [22, "s", "BLOCK", {}]]},
	deflect_b = {keys=[[3, "x", "BLOCK", {t=26.0, h=0.0, ja=Vector2(-34, -24), ba=Vector2(60, -50), heat=0.8}], [11, "l", "BLOCK", {t=28.0, ja=Vector2(-26, -24), ba=Vector2(62, -50), heat=0.8}], [22, "s", "BLOCK", {}]]},
	step = {keys=[[5, "o", "COIL", {bt=Vector2(60, 20), bf=50.0, ft=Vector2(-74, 66)}], [12, "s", "COIL", {t=34.0, bt=Vector2(30, 60), ft=Vector2(-50, 60)}], [20, "s", "READY", {}]]},
	step_back = {keys=[[4, "o", "COIL", {t=4.0, h=6.0, bt=Vector2(44, 30), ft=Vector2(-44, 60)}], [11, "o", "READY", {t=-4.0, h=8.0, air=0.35, y=-10.0, ft=Vector2(-58, 42)}], [20, "s", "READY", {}]]},
	hurt = {keys=[[3, "x", "READY", {t=-32.0, h=-36.0, ba=Vector2(-84, -40), ja=Vector2(36, -30), hs="open", mood="closed"}], [12, "o", "READY", {t=-14.0, h=-12.0, ba=Vector2(-54, -56), ja=Vector2(30, -36), hs="open", mood="closed"}], [20, "s", "READY", {}]]},
	broken = {keys=[[4, "x", "READY", {t=-24.0, h=-24.0, ba=Vector2(-90, -30), ja=Vector2(-100, -20), hs="open", fist=0}], [22, "s", "KNEEL", {t=40.0, h=34.0, bt=Vector2(20, 50), ft=Vector2(-60, 74), bf=34.0}], [76, "l", "KNEEL", {t=44.0, h=38.0, bt=Vector2(20, 52), ft=Vector2(-60, 76), bf=34.0}], [90, "s", "READY", {}]]},
	down = {keys=[[4, "x", "READY", {t=-26.0, h=-28.0, ba=Vector2(-70, -40), ja=Vector2(20, -20), hs="open", mood="closed"}], [34, "s", "KNEEL", {}], [80, "s", "KNEEL", {t=58.0, h=58.0, ba=Vector2(-26, -8), ja=Vector2(-40, -6), heat=0.0}]]},
	# the Coat-cutter
	slash = {hit=12, keys=[[3, "o", "C_FIGHT", {t=-6.0, h=8.0, ja=Vector2(-186, -70), w=24.0, ba=Vector2(-74, -20), bt=Vector2(28, 30)}], [11.1, "l", "C_FIGHT", {t=-17.0, h=13.0, ja=Vector2(-206, -80), w=32.0, ba=Vector2(-82, -14), bt=Vector2(28, 46), ft=Vector2(-44, 56)}],
		[12, "i", "C_LUNGE", {}], [14, "o", "C_LUNGE", {t=42.0, ja=Vector2(-28, -16), w=4.0}], [18, "l", "C_LUNGE", {t=43.0, ja=Vector2(-22, -18), w=4.0}], [30, "s", "C_FIGHT", {}]]},
	thrust = {hit=12, keys=[[3, "o", "C_FIGHT", {t=-4.0, h=6.0, ja=Vector2(70, -142), w=-6.0, ba=Vector2(-92, -4), bt=Vector2(26, 38)}], [11.1, "l", "C_FIGHT", {t=-14.0, h=10.0, ja=Vector2(82, -150), w=-6.0, ba=Vector2(-96, -2), bt=Vector2(22, 54), ft=Vector2(-44, 58)}],
		[12, "i", "C_LUNGE", {t=44.0, h=-10.0, ja=Vector2(-90, 0), w=-2.0, ba=Vector2(70, -30), bt=Vector2(62, 4), ft=Vector2(-68, 62)}], [18, "l", "C_LUNGE", {t=46.0, h=-10.0, ja=Vector2(-88, 0), w=-2.0, ba=Vector2(72, -30), bt=Vector2(62, 4), ft=Vector2(-68, 64)}], [30, "s", "C_FIGHT", {}]]},
	low = {hit=12, keys=[[3, "o", "C_FIGHT", {t=44.0, h=-24.0, ja=Vector2(60, -30), w=16.0, ba=Vector2(-70, -40), bt=Vector2(36, 66), ft=Vector2(-84, 104)}], [11.0, "l", "C_FIGHT", {t=50.0, h=-28.0, ja=Vector2(74, -30), w=20.0, ba=Vector2(-74, -36), bt=Vector2(36, 72), ft=Vector2(-88, 112)}],
		[12, "i", "C_LUNGE", {t=48.0, h=-22.0, ja=Vector2(-58, -4), w=-8.0, ba=Vector2(60, -40), bt=Vector2(60, 26), ft=Vector2(-84, 98)}], [14, "o", "C_LUNGE", {t=40.0, h=-16.0, ja=Vector2(-112, -6), w=-10.0, ba=Vector2(60, -40), bt=Vector2(60, 20), ft=Vector2(-80, 90)}], [18, "l", "C_LUNGE", {t=38.0, h=-16.0, ja=Vector2(-116, -6), w=-10.0, ba=Vector2(60, -40), bt=Vector2(60, 20), ft=Vector2(-80, 90)}], [30, "s", "C_FIGHT", {}]]},
	flick = {hit=9, keys=[[3, "o", "C_FIGHT", {t=2.0, h=4.0, ja=Vector2(-44, -140), w=-20.0, ba=Vector2(-50, -60)}], [8.0, "l", "C_FIGHT", {t=-2.0, h=6.0, ja=Vector2(-50, -146), w=-24.0, ba=Vector2(-54, -56)}],
		[9, "i", "C_FIGHT", {t=28.0, h=-4.0, ja=Vector2(-78, -12), w=-6.0, ba=Vector2(40, -50), bt=Vector2(46, 6), ft=Vector2(-50, 52)}], [12, "o", "C_FIGHT", {t=32.0, h=-4.0, ja=Vector2(-46, -20), w=0.0, ba=Vector2(40, -50), bt=Vector2(46, 6), ft=Vector2(-50, 52)}], [24, "s", "C_FIGHT", {}]]},
	late = {hit=24, keys=[[3, "o", "C_FIGHT", {t=-6.0, h=8.0, ja=Vector2(-186, -70), w=24.0, ba=Vector2(-74, -20), bt=Vector2(28, 30)}], [9, "l", "C_FIGHT", {t=-12.0, h=10.0, ja=Vector2(-196, -76), w=28.0, ba=Vector2(-78, -16), bt=Vector2(28, 40)}], [11, "o", "C_FIGHT", {t=12.0, h=0.0, ja=Vector2(-164, -56), w=10.0, ba=Vector2(-50, -40), bt=Vector2(38, 16)}],
		[14, "s", "C_FIGHT", {t=-18.0, h=14.0, ja=Vector2(-204, -80), w=32.0, ba=Vector2(-84, -12), bt=Vector2(26, 50), ft=Vector2(-44, 58)}], [23.1, "l", "C_FIGHT", {t=-21.0, h=15.0, ja=Vector2(-210, -84), w=34.0, ba=Vector2(-86, -10), bt=Vector2(26, 54), ft=Vector2(-44, 60)}],
		[24, "i", "C_LUNGE", {}], [26, "o", "C_LUNGE", {t=42.0, ja=Vector2(-28, -16), w=4.0}], [31, "l", "C_LUNGE", {t=43.0, ja=Vector2(-22, -18), w=4.0}], [44, "s", "C_FIGHT", {}]]},
	back = {hit=10, keys=[[3, "o", "C_FIGHT", {t=36.0, h=-8.0, ja=Vector2(-16, -128), w=-20.0, ba=Vector2(-40, -70), fl=1.0}], [9.0, "l", "C_FIGHT", {t=46.0, h=-8.0, ja=Vector2(-14, -130), w=-20.0, ba=Vector2(-40, -70), fl=1.0}],
		[10, "i", "C_LUNGE", {t=18.0, h=0.0, ja=Vector2(-88, -4), w=-4.0, fl=1.0}], [12, "o", "C_LUNGE", {t=4.0, h=4.0, ja=Vector2(-150, -10), w=-8.0, fl=1.0}], [16, "l", "C_LUNGE", {t=2.0, h=4.0, ja=Vector2(-156, -10), w=-8.0, fl=1.0}], [30, "s", "C_FIGHT", {}]]},
	cold = {hit=30, keys=[[6, "o", "C_FIGHT", {t=10.0, h=0.0, ja=Vector2(-118, -58), w=-58.0, ba=Vector2(-84, -50), bt=Vector2(30, 24)}], [28.8, "l", "C_FIGHT", {t=-18.0, h=10.0, ja=Vector2(-98, -128), w=-40.0, ba=Vector2(-96, -12), bt=Vector2(24, 44), ft=Vector2(-40, 58)}],
		[30, "i", "C_LUNGE", {}], [32, "o", "C_LUNGE", {t=42.0, ja=Vector2(-28, -16), w=4.0}], [40, "l", "C_LUNGE", {t=43.0, ja=Vector2(-22, -18), w=4.0}], [52, "s", "C_FIGHT", {}]]},
	parry = {keys=[[2, "x", "C_FIGHT", {t=6.0, h=4.0, ja=Vector2(-64, -96), w=-34.0, ba=Vector2(-40, -70), bt=Vector2(38, 10)}], [9, "s", "C_FIGHT", {t=12.0, h=0.0, ja=Vector2(-40, -112), w=-30.0, ba=Vector2(-44, -66)}]]},
	pulled = {keys=[[4, "x", "C_LUNGE", {t=48.0, h=14.0, ja=Vector2(-84, -4), ba=Vector2(70, -30), mood="hurt"}], [22, "l", "C_LUNGE", {t=52.0, h=18.0, ja=Vector2(-78, -6), ba=Vector2(74, -30), mood="scared"}], [34, "o", "C_SAG", {t=36.0, h=30.0}], [72, "l", "C_SAG", {t=36.0, h=34.0}], [84, "s", "C_FIGHT", {}]]},
	tell = {keys=[[14, "s", "C_TELL", {}], [34, "l", "C_TELL", {t=-14.0, ja=Vector2(98, -46), ba=Vector2(-94, -12)}]]},
	snatch = {hit=10, keys=[[8.9, "l", "C_TELL", {t=-16.0, ja=Vector2(102, -48)}], [10, "i", "C_LUNGE", {t=42.0, h=-10.0, ja=Vector2(-78, -4), w=-4.0, bt=Vector2(58, 8), ft=Vector2(-68, 62), red=1.0}], [13, "l", "C_LUNGE", {t=44.0, h=-10.0, ja=Vector2(-76, -4), w=-4.0, bt=Vector2(58, 8), ft=Vector2(-68, 62), red=0.5}],
		[19, "s", "C_LUNGE", {t=24.0, h=2.0, ja=Vector2(-6, -100), w=-10.0}], [34, "s", "C_FIGHT", {}]]},
	c_hurt = {keys=[[2, "x", "C_FIGHT", {t=-28.0, h=-34.0, ba=Vector2(-44, -40), ja=Vector2(10, -40), mood="hurt"}], [12, "o", "C_FIGHT", {t=-4.0, h=-8.0, ba=Vector2(-50, -44), ja=Vector2(20, -60), mood="hurt"}], [24, "s", "C_FIGHT", {}]]},
	c_hurt2 = {keys=[[2, "x", "C_FIGHT", {t=54.0, h=42.0, ba=Vector2(-20, -60), ja=Vector2(-8, -60), mood="hurt"}], [12, "o", "C_FIGHT", {t=34.0, h=20.0, ba=Vector2(-30, -60), ja=Vector2(0, -60), mood="hurt"}], [24, "s", "C_FIGHT", {}]]},
	block = {keys=[[2, "x", "C_FIGHT", {t=-4.0, h=6.0, ja=Vector2(-58, -104), w=-30.0, ba=Vector2(-60, -74), bt=Vector2(44, 4), ft=Vector2(-48, 52)}], [9, "o", "C_FIGHT", {t=4.0, h=2.0, ja=Vector2(-50, -108), w=-30.0, ba=Vector2(-52, -70)}], [16, "s", "C_FIGHT", {}]]},
	knocked = {keys=[[3, "x", "C_FIGHT", {t=-30.0, h=-30.0, ja=Vector2(-178, -20), w=20.0, ba=Vector2(-130, -20), mood="hurt"}], [12, "i", "KNEEL", {t=24.0, h=30.0, ba=Vector2(-20, -24), ja=Vector2(-4, -12), w=0.0, mood="hurt"}], [60, "l", "KNEEL", {t=32.0, h=40.0, ba=Vector2(-18, -20), ja=Vector2(0, -10), w=0.0, mood="hurt"}], [108, "l", "KNEEL", {t=28.0, h=30.0, ba=Vector2(-18, -20), ja=Vector2(0, -10), w=0.0, mood="hurt"}], [120, "s", "C_FIGHT", {}]]},
	stunned = {keys=[[4, "x", "C_FIGHT", {t=-20.0, h=-18.0, ja=Vector2(-168, -30), w=20.0, ba=Vector2(-100, -30), mood="hurt", bt=Vector2(36, 20), ft=Vector2(-44, 40)}], [20, "s", "C_SAG", {}], [58, "l", "C_SAG", {t=36.0, h=34.0}], [70, "s", "C_FIGHT", {}]]},
	scramble = {keys=[[3, "x", "C_SAG", {t=34.0, h=-10.0, ba=Vector2(-70, -20), mood="scared"}], [11, "o", "C_FIGHT", {t=6.0, h=4.0, air=0.35, y=-14.0, bt=Vector2(48, 40), ft=Vector2(-56, 40), mood="scared"}], [17, "s", "C_SAG", {t=28.0, h=0.0, mood="hard"}], [22, "s", "C_FIGHT", {}]]},
	give_up = {keys=[[2, "x", "C_SAG", {t=-38.0, h=-40.0, ba=Vector2(-120, -20), ja=Vector2(-120, -20), bt=Vector2(50, 10)}], [18, "s", "C_SAG", {}], [34, "s", "C_YIELD", {}], [90, "l", "C_YIELD", {t=9.0, h=14.0, ba=Vector2(-146, -30)}]]},
}

static func pose(base: String, changes := {}) -> Dictionary:
	var p := NEUTRAL.duplicate()
	if base != "":
		p.merge(POSES[base], true)
	p.merge(changes, true)
	return p

static func ease_of(kind: String, u: float) -> float:
	match kind:
		"x": return 1.0 - pow(1.0 - u, 5.0)
		"o": return 1.0 - pow(1.0 - u, 3.0)
		"i": return u * u * u
		"s": return u * u * (3.0 - 2.0 * u)
	return u

static func mix(a: Dictionary, b: Dictionary, e: float) -> Dictionary:
	var o := {}
	for k in b:
		var v: Variant = b[k]
		o[k] = lerp(a[k], v, e) if (v is float or v is Vector2) and k != "fl" else v
	return o

static func at(clip: String, f: float, from: Dictionary) -> Dictionary:
	var a := from
	var fa := 0.0
	for k in CLIPS[clip].keys:
		var b := pose(k[2], k[3])
		if f <= k[0]:
			return mix(a, b, ease_of(k[1], clampf((f - fa) / (k[0] - fa), 0.0, 1.0)))
		a = b
		fa = k[0]
	return a

static func length(clip: String) -> float:
	return CLIPS[clip].keys[-1][0]
