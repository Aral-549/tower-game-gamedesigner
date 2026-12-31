class_name Moves
## Every pose and clip. Key = [frame, ease, base pose or "", changes]. Frames are 60 per second.
## Angles are degrees; a limb at 0 hangs down and negative swings it forward.
## Eases: x snap, o fast start, i slow start, s smooth, l even.

const NEUTRAL := {t=11.0, h=8.0, bt=Vector2(14, 6), ft=Vector2(-12, 14), bf=0.0, ff=0.0, ba=Vector2(44, -16), ja=Vector2(-12, -24),
	x=0.0, y=0.0, r=0.0, sx=1.0, sy=1.0, air=0.0, heat=0.2, hs="open", fist=0, mood="calm", front=0, trail="",
	ca=0.0, g1=0.0, g2=0.0, fr=0.0, cf=1.0, kf=1}

const POSES := {
	NEUTRAL = {},
	READY = {t=14.0, h=4.0, bt=Vector2(36, 2), ft=Vector2(-38, 44), bf=20.0, ba=Vector2(-50, -84), ja=Vector2(36, -62), hs="fist", fist=1, heat=0.45, mood="hard"},
	BLOCK = {t=4.0, h=10.0, bt=Vector2(40, 4), ft=Vector2(-46, 50), bf=22.0, ba=Vector2(-34, -52), ja=Vector2(-48, -134), hs="tap", fist=1, heat=0.5, mood="hard"},
	COIL = {t=40.0, h=-16.0, bt=Vector2(20, 60), ft=Vector2(-70, 80), bf=34.0, ba=Vector2(80, -20), ja=Vector2(58, -30), hs="fist", heat=1.0, mood="hard"},
	PUNCH = {t=34.0, h=8.0, bt=Vector2(48, 4), ft=Vector2(-58, 62), bf=34.0, ba=Vector2(72, -34), ja=Vector2(-84, -6), hs="fist", fist=1, heat=1.0, mood="shout"},
	VAULT = {air=1.0, t=10.0, h=-14.0, bt=Vector2(-30, 84), ft=Vector2(-84, 104), bf=60.0, ff=20.0, ba=Vector2(70, -50), ja=Vector2(-186, 6), heat=1.0, mood="hard"},
	LAND = {t=34.0, h=-10.0, bt=Vector2(40, 30), ft=Vector2(-60, 66), bf=40.0, ba=Vector2(76, -20), ja=Vector2(64, -40), fist=1, heat=0.8, mood="hard"},
	DOWN = {air=1.0, y=168.0, r=-90.0, t=-4.0, h=-10.0, bt=Vector2(6, 12), ft=Vector2(-14, 26), bf=-10.0, ff=-20.0, ba=Vector2(-150, -16), ja=Vector2(-14, -10), heat=0.0, mood="closed"},
	KNEEL = {t=34.0, h=30.0, bt=Vector2(8, 82), ft=Vector2(-86, 86), bf=62.0, ba=Vector2(-30, -20), ja=Vector2(-30, -10), hs="fist", fist=1, heat=0.1, mood="closed"},
	ROAR = {t=-16.0, h=-20.0, bt=Vector2(30, 6), ft=Vector2(-34, 34), bf=10.0, ba=Vector2(62, -50), ja=Vector2(66, -64), hs="fist", fist=1, heat=1.0, mood="shout"},
	TAP = {t=12.0, h=20.0, bt=Vector2(10, 16), ft=Vector2(-16, 26), ba=Vector2(28, -86), ja=Vector2(-4, -50), hs="tap", front=1, heat=0.4, mood="closed"},
	# Porter
	P_READY = {t=4.0, h=0.0, bt=Vector2(14, 4), ft=Vector2(-14, 10), ba=Vector2(-26, -46), ja=Vector2(-6, -56), mood="angry"},
	P_BROKEN = {t=32.0, h=44.0, bt=Vector2(20, 60), ft=Vector2(-66, 84), bf=40.0, ba=Vector2(-28, 4), ja=Vector2(-20, 2), mood="dead"},
	# Matron, the boss of the floor
	# ja and ba are (direction, reach) for her; ca = crook angle (0 upright, 90 hook forward, -90 iron foot forward); g1, g2 = grips
	M_CALM = {t=2.0, h=0.0, bt=Vector2(-9, 6), ft=Vector2(7, 6), ja=Vector2(-43, 0.85), ba=Vector2(29, 0.61), fr=1.0, ca=2.0, g1=-70.0, g2=30.0, mood="angry"},
	M_FIGHT = {t=12.0, h=2.0, bt=Vector2(30, 20), ft=Vector2(-32, 34), bf=22.0, ja=Vector2(-58, 0.7), ca=44.0, g1=110.0, g2=-10.0, mood="angry"},
	M_LUNGE = {t=34.0, h=8.0, bt=Vector2(50, 22), ft=Vector2(-62, 58), bf=36.0, ja=Vector2(-78, 0.97), ca=100.0, g1=70.0, g2=-30.0, mood="angry"},
	M_LOW = {t=40.0, h=4.0, bt=Vector2(26, 96), ft=Vector2(-84, 86), bf=54.0, ja=Vector2(-34, 0.9), ca=97.0, g1=90.0, g2=0.0, mood="angry"},
	M_WILD = {t=34.0, h=6.0, bt=Vector2(34, 40), ft=Vector2(-50, 62), bf=36.0, ja=Vector2(30, 0.9), ba=Vector2(-62, 0.8), fr=1.0, ca=-112.0, g1=60.0, g2=0.0, mood="angry"},
	M_BROKEN = {t=36.0, h=40.0, bt=Vector2(8, 88), ft=Vector2(-78, 84), bf=62.0, ja=Vector2(-74, 0.8), ba=Vector2(-10, 0.95), fr=1.0, ca=14.0, g1=-20.0, g2=60.0, mood="dead"},
}

const CLIPS := {
	# Matron: one flowing chain. Each hit ends where the next one starts.
	m_down = {hit=12, keys=[[8, "o", "M_FIGHT", {t=-12.0, h=4.0, ja=Vector2(-178, 0.8), ca=-66.0, g1=170.0, g2=70.0, ft=Vector2(-40, 50)}], [12, "x", "M_LUNGE", {x=60.0, ca=104.0, trail="hook"}], [17, "l", "M_LUNGE", {x=66.0, t=37.0, ca=112.0, ja=Vector2(-70, 0.96)}], [30, "s", "M_FIGHT", {x=66.0}]]},
	m_up = {hit=9, keys=[[5, "o", "M_FIGHT", {t=30.0, h=2.0, ja=Vector2(-20, 0.75), ca=36.0, g1=0.0, g2=-110.0}], [9, "x", "M_LUNGE", {t=4.0, h=-4.0, x=44.0, ja=Vector2(-88, 0.92), ca=-112.0, g1=30.0, g2=-80.0, trail="foot"}], [14, "l", "M_LUNGE", {t=0.0, h=-6.0, x=48.0, ja=Vector2(-94, 0.92), ca=-120.0, g1=30.0, g2=-80.0}], [26, "s", "M_FIGHT", {x=48.0}]]},
	m_spin = {hit=13, keys=[[4, "o", "M_FIGHT", {t=20.0, ja=Vector2(-30, 0.6), ca=70.0}], [8, "l", "M_FIGHT", {sx=-1.0, t=16.0, ja=Vector2(-60, 0.8), ca=78.0, x=20.0}], [13, "x", "M_LUNGE", {t=24.0, x=60.0, ja=Vector2(-90, 0.98), ca=88.0, trail="hook"}], [18, "l", "M_LUNGE", {t=28.0, x=66.0, ja=Vector2(-84, 0.98), ca=96.0}], [30, "s", "M_FIGHT", {x=66.0}]]},
	m_jab = {hit=8, keys=[[5, "o", "M_FIGHT", {t=2.0, ja=Vector2(-20, 0.45), ca=-86.0, g1=-120.0, g2=0.0}], [8, "x", "M_LUNGE", {t=26.0, x=40.0, ja=Vector2(-86, 0.98), ca=-88.0, g1=-120.0, g2=-20.0, trail="foot"}], [11, "l", "M_LUNGE", {t=26.0, x=42.0, ja=Vector2(-86, 0.98), ca=-88.0, g1=-120.0, g2=-20.0}], [20, "s", "M_FIGHT", {x=42.0, ca=-60.0}]]},
	m_late = {hit=34, keys=[[8, "o", "M_FIGHT", {t=-16.0, h=6.0, ja=Vector2(-184, 0.92), ca=-74.0, g1=100.0, g2=0.0, ft=Vector2(-58, 74), ff=-8.0}], [30, "l", "M_FIGHT", {t=-21.0, h=8.0, ja=Vector2(-190, 0.95), ca=-86.0, g1=100.0, g2=0.0, ft=Vector2(-66, 84), ff=-12.0}], [34, "x", "M_LUNGE", {t=48.0, h=16.0, x=110.0, ja=Vector2(-62, 0.98), ca=112.0, g1=100.0, g2=0.0, sy=0.95, trail="hook"}], [48, "l", "M_LUNGE", {t=50.0, h=16.0, x=114.0, ja=Vector2(-58, 0.98), ca=116.0, g1=100.0, g2=0.0}], [66, "s", "M_FIGHT", {x=114.0}]]},
	m_leap = {hit=44, arc=[0.0, 0.45, 0.85], keys=[[10, "o", "M_LOW", {t=46.0, h=10.0, ja=Vector2(10, 0.7), ca=-40.0, g1=40.0, g2=-60.0, sy=0.94}], [26, "o", "M_FIGHT", {air=1.0, y=-400.0, t=-14.0, h=20.0, ja=Vector2(-182, 0.9), ca=-70.0, g1=100.0, g2=0.0, bt=Vector2(6, 96), ft=Vector2(-74, 104), bf=50.0, ff=18.0, sy=1.05}], [38, "l", "M_FIGHT", {air=1.0, y=-370.0, t=-22.0, h=26.0, ja=Vector2(-192, 0.95), ca=-92.0, g1=100.0, g2=0.0, bt=Vector2(0, 104), ft=Vector2(-84, 112), bf=50.0, ff=22.0}],
		[44, "x", "M_LOW", {t=56.0, h=0.0, ja=Vector2(-52, 0.98), ca=112.0, g1=180.0, g2=80.0, sy=0.92, trail="hook"}], [58, "l", "M_LOW", {t=58.0, h=-6.0, ja=Vector2(-50, 0.98), ca=113.0, g1=180.0, g2=80.0}], [74, "s", "M_FIGHT", {}]]},
	m_taps = {hit=12, hit2=30, keys=[[8, "o", "M_CALM", {ja=Vector2(-58, 0.78), h=6.0}], [12, "x", "M_CALM", {h=12.0, t=4.0}], [18, "l", "M_CALM", {h=12.0, t=4.0}], [26, "o", "M_CALM", {ja=Vector2(-58, 0.78), h=8.0}], [30, "x", "M_CALM", {h=16.0, t=6.0}], [42, "l", "M_CALM", {h=16.0, t=6.0}]]},
	m_thrust = {hit=18, keys=[[8, "o", "M_FIGHT", {t=-10.0, h=6.0, ja=Vector2(48, 0.55), ca=-90.0, g1=-150.0, g2=-20.0, bt=Vector2(20, 60), ft=Vector2(-30, 70)}], [14, "l", "M_FIGHT", {t=-14.0, h=8.0, x=-20.0, ja=Vector2(56, 0.6), ca=-90.0, g1=-150.0, g2=-20.0, bt=Vector2(20, 66), ft=Vector2(-30, 76)}], [18, "x", "M_LUNGE", {t=40.0, x=420.0, ja=Vector2(-82, 0.99), ca=-92.0, g1=-150.0, g2=-40.0, sx=1.06, trail="foot"}], [46, "l", "M_LUNGE", {t=42.0, x=426.0, ja=Vector2(-80, 0.99), ca=-92.0, g1=-150.0, g2=-40.0}], [60, "s", "M_FIGHT", {x=426.0}]]},
	m_pinned = {keys=[[2, "x", "M_LUNGE", {t=52.0, h=30.0, ja=Vector2(-52, 0.99), ca=-66.0, g1=-150.0, g2=-40.0}], [26, "l", "M_LUNGE", {t=54.0, h=26.0, ja=Vector2(-50, 0.99), ca=-66.0, g1=-150.0, g2=-40.0}], [40, "s", "M_FIGHT", {}]]},
	m_sweep = {hit=15, keys=[[6, "o", "M_LOW", {t=30.0, ja=Vector2(10, 0.7), ca=70.0}], [10, "l", "M_LOW", {sx=-1.0, t=34.0, ca=92.0, cf=-1.0}], [15, "x", "M_LOW", {x=70.0, t=46.0, ca=99.0, cf=-1.0, trail="hook"}], [24, "l", "M_LOW", {x=78.0, t=48.0, ca=99.0, cf=-1.0}], [40, "s", "M_FIGHT", {x=78.0}]]},
	m_hook = {hit=10, hit2=26, keys=[[6, "o", "M_FIGHT", {t=-4.0, ja=Vector2(-120, 0.7), ca=40.0, g1=80.0, g2=-20.0}], [10, "x", "M_LUNGE", {t=36.0, ca=98.0, g1=90.0, g2=-10.0, x=50.0, trail="hook"}], [18, "o", "M_FIGHT", {t=2.0, h=4.0, ja=Vector2(-70, 0.55), ca=88.0, g1=90.0, g2=-10.0, x=10.0, ft=Vector2(-50, 60)}], [26, "x", "M_LUNGE", {t=-26.0, h=-16.0, ja=Vector2(-196, 0.9), ca=-84.0, g1=90.0, g2=-10.0, x=10.0, trail="hook"}], [40, "l", "M_LUNGE", {t=-28.0, h=-18.0, ja=Vector2(-200, 0.9), ca=-92.0, g1=90.0, g2=-10.0, x=10.0}], [56, "s", "M_CALM", {x=10.0}]]},
	m_glide = {keys=[[4, "o", "M_FIGHT", {t=16.0, bt=Vector2(-20, 50), ft=Vector2(-40, 70)}], [18, "o", "M_FIGHT", {t=-8.0, h=6.0, x=-360.0, y=-16.0, bt=Vector2(-34, 10), ft=Vector2(-14, 12), bf=-14.0, ff=16.0, ja=Vector2(-40, 0.8), ca=20.0, g1=40.0}], [28, "s", "M_FIGHT", {x=-400.0}]]},
	m_guard = {keys=[[2, "x", "M_FIGHT", {t=-2.0, h=6.0, ja=Vector2(-80, 0.74), ca=-6.0, g1=-150.0, g2=25.0}], [10, "l", "M_FIGHT", {t=-7.0, h=6.0, ja=Vector2(-78, 0.68), ca=-10.0, g1=-150.0, g2=25.0, x=-8.0}], [20, "s", "M_FIGHT", {t=2.0, h=6.0, ja=Vector2(-74, 0.74), ca=6.0, g1=-155.0, g2=20.0, x=-8.0}]]},
	m_guard_high = {keys=[[2, "x", "M_FIGHT", {t=-6.0, h=-6.0, ja=Vector2(-112, 0.82), ca=66.0, g1=70.0, g2=-90.0}], [10, "l", "M_FIGHT", {t=-10.0, h=-8.0, ja=Vector2(-118, 0.84), ca=62.0, g1=70.0, g2=-90.0, x=-8.0}], [20, "s", "M_FIGHT", {t=2.0, h=6.0, ja=Vector2(-74, 0.74), ca=6.0, g1=-155.0, g2=20.0, x=-8.0}]]},
	m_guard_low = {keys=[[2, "x", "M_FIGHT", {t=22.0, h=2.0, ja=Vector2(-70, 0.98), ca=-34.0, g1=-60.0, g2=90.0, bt=Vector2(38, 40), ft=Vector2(-46, 52)}], [10, "l", "M_FIGHT", {t=20.0, h=2.0, ja=Vector2(-68, 0.95), ca=-38.0, g1=-60.0, g2=90.0, bt=Vector2(38, 40), ft=Vector2(-46, 52), x=-8.0}], [20, "s", "M_FIGHT", {t=2.0, h=6.0, ja=Vector2(-74, 0.74), ca=6.0, g1=-155.0, g2=20.0, x=-8.0}]]},
	m_guard2 = {keys=[[2, "x", "M_FIGHT", {t=10.0, h=2.0, ja=Vector2(-60, 0.8), ca=58.0, g1=40.0, g2=-90.0, x=-8.0}], [10, "l", "M_FIGHT", {t=8.0, h=2.0, ja=Vector2(-58, 0.76), ca=60.0, g1=40.0, g2=-90.0, x=-14.0}], [20, "s", "M_FIGHT", {x=-14.0}]]},
	# v2 part D: more ways to hit. Part C: the arm.
	elbow = {hit=9, keys=[[5, "o", "COIL", {t=46.0, h=-26.0, ja=Vector2(40, -120), ba=Vector2(70, -30)}], [9, "x", "PUNCH", {t=30.0, h=-6.0, ja=Vector2(-78, -128), ba=Vector2(84, -30), bt=Vector2(62, 10), ft=Vector2(-70, 40), sx=1.08, trail="jfist"}], [18, "l", "PUNCH", {t=28.0, h=-6.0, ja=Vector2(-74, -130), ba=Vector2(84, -30), bt=Vector2(58, 14), ft=Vector2(-66, 44)}], [28, "s", "READY", {}]]},
	rake = {hit=7, keys=[[4, "o", "READY", {t=20.0, ja=Vector2(-150, -40), fist=0}], [7, "x", "READY", {t=-16.0, h=2.0, ja=Vector2(-46, -10), fist=0, air=0.4, y=-26.0, bt=Vector2(-20, 30), ft=Vector2(-70, 40), heat=0.6, trail="jfist"}], [16, "o", "LAND", {t=10.0, ja=Vector2(-10, -20), fist=0}], [26, "s", "READY", {}]]},
	drop = {hit=2, keys=[[2, "x", "COIL", {t=58.0, h=-10.0, ja=Vector2(-40, 0), ba=Vector2(120, -20), bt=Vector2(70, 40), ft=Vector2(-80, 90), fist=0, sy=0.88, sx=1.08, mood="shout", trail="jfist"}], [16, "l", "COIL", {t=60.0, h=-8.0, ja=Vector2(-38, 0), ba=Vector2(116, -20), bt=Vector2(70, 40), ft=Vector2(-80, 90), fist=0, mood="hard"}], [32, "s", "READY", {}]]},
	answer = {hit=5, keys=[[2, "o", "READY", {sx=-1.0, t=10.0, ja=Vector2(-60, -60)}], [5, "x", "PUNCH", {t=16.0, h=-4.0, ja=Vector2(-104, -6), ba=Vector2(70, -60), sx=1.08, trail="jfist"}], [15, "l", "PUNCH", {t=20.0, ja=Vector2(-112, -8), ba=Vector2(70, -60)}], [26, "s", "READY", {}]]},
	hook = {keys=[[6, "o", "COIL", {t=-4.0, h=6.0, ja=Vector2(20, -100), ba=Vector2(-50, -50), heat=0.8}], [8, "x", "PUNCH", {t=8.0, h=0.0, ja=Vector2(-92, -4), ba=Vector2(60, -40), heat=0.7, mood="hard"}], [16, "l", "PUNCH", {t=4.0, h=0.0, ja=Vector2(-94, -2), ba=Vector2(56, -40), heat=0.7, mood="hard"}], [19, "x", "COIL", {t=58.0, h=-30.0, ja=Vector2(-98, -2), ba=Vector2(70, -20), bt=Vector2(64, 14), ft=Vector2(-46, 96), mood="hard"}], [28, "l", "COIL", {t=52.0, h=-26.0, ja=Vector2(-96, -4), ba=Vector2(76, -20), bt=Vector2(62, 16), ft=Vector2(-50, 90), mood="hard"}], [38, "s", "READY", {}]]},
	hook_miss = {keys=[[14, "l", "PUNCH", {t=-6.0, h=0.0, ja=Vector2(-92, -6), ba=Vector2(50, -40)}], [22, "s", "READY", {}]]},
	pulse = {hit=14, keys=[[9, "o", "COIL", {t=-6.0, h=10.0, ja=Vector2(60, -110), ba=Vector2(-60, -40), fist=1, heat=0.7}], [12, "l", "COIL", {t=-8.0, h=10.0, ja=Vector2(64, -112), ba=Vector2(-60, -40), fist=1, heat=0.7}], [14, "x", "PUNCH", {t=12.0, h=0.0, ja=Vector2(-96, -4), ba=Vector2(60, -30), fist=0, heat=0.7, mood="hard"}], [30, "l", "PUNCH", {t=8.0, h=0.0, ja=Vector2(-98, -4), ba=Vector2(56, -30), fist=0, heat=0.4, mood="hard"}], [40, "s", "READY", {}]]},
	double = {hit=8, keys=[[8, "x", "READY", {t=-6.0, h=-14.0, ba=Vector2(-168, -10), ja=Vector2(30, -50), hs="tap"}], [10, "x", "COIL", {t=30.0, h=-14.0, y=0.0, ja=Vector2(50, -60), ba=Vector2(-100, -20), bt=Vector2(60, 20), ft=Vector2(-60, 40)}], [18, "l", "COIL", {t=26.0, h=-12.0, ja=Vector2(50, -60), ba=Vector2(-90, -20), bt=Vector2(58, 20), ft=Vector2(-60, 40)}], [26, "s", "READY", {}]]},
	# v2: turn a blow aside, give ground, gather, turn it back
	m_turn = {keys=[[3, "x", "M_FIGHT", {t=18.0, h=0.0, ja=Vector2(-40, 0.86), ca=74.0, g1=50.0, g2=-80.0, ft=Vector2(-44, 40), trail="foot"}], [11, "l", "M_FIGHT", {t=20.0, h=0.0, ja=Vector2(-36, 0.86), ca=82.0, g1=50.0, g2=-80.0, ft=Vector2(-44, 40)}], [22, "s", "M_FIGHT", {t=2.0, h=6.0, ja=Vector2(-80, 0.72), ca=6.0, g1=-155.0, g2=20.0}]]},
	m_slide = {keys=[[3, "x", "M_FIGHT", {t=-12.0, h=10.0, ja=Vector2(-88, 0.64), ca=-14.0, g1=-150.0, g2=25.0, bt=Vector2(-26, 34), ft=Vector2(-56, 70)}], [14, "o", "M_FIGHT", {t=10.0, h=4.0, ja=Vector2(-84, 0.7), ca=0.0, g1=-150.0, g2=25.0, bt=Vector2(44, 40), ft=Vector2(-58, 62)}], [24, "s", "M_FIGHT", {t=2.0, h=6.0, ja=Vector2(-80, 0.72), ca=6.0, g1=-155.0, g2=20.0}]]},
	m_glint = {keys=[[9, "o", "M_FIGHT", {t=-8.0, h=12.0, ja=Vector2(-30, 0.5), ca=-36.0, g1=90.0, g2=-40.0, bt=Vector2(28, 50), ft=Vector2(-44, 62)}], [40, "l", "M_FIGHT", {t=-10.0, h=12.0, ja=Vector2(-26, 0.5), ca=-40.0, g1=90.0, g2=-40.0, bt=Vector2(28, 52), ft=Vector2(-44, 64)}]]},
	m_parry = {keys=[[3, "x", "M_LUNGE", {t=14.0, h=2.0, ja=Vector2(-96, 0.92), ca=36.0, g1=90.0, g2=-40.0, trail="hook"}], [10, "l", "M_LUNGE", {t=16.0, h=2.0, ja=Vector2(-100, 0.92), ca=42.0, g1=90.0, g2=-40.0}], [20, "s", "M_FIGHT", {}]]},
	m_seized = {keys=[[3, "x", "M_BROKEN", {t=14.0, h=-26.0, ja=Vector2(-20, 0.9), ba=Vector2(-60, 0.8), ca=60.0}], [900, "l", "M_BROKEN", {t=20.0, h=-14.0, ja=Vector2(-14, 0.9), ba=Vector2(-46, 0.8), ca=66.0}]]},
	m_struck = {keys=[[2, "x", "M_BROKEN", {t=-22.0, h=-46.0, ja=Vector2(-6, 0.95), ba=Vector2(-90, 0.95), ca=70.0, y=-26.0}], [16, "l", "M_BROKEN", {t=-26.0, h=-50.0, ja=Vector2(-2, 0.95), ba=Vector2(-96, 0.95), ca=74.0, y=-30.0}], [30, "i", "M_BROKEN", {t=40.0, h=50.0}], [900, "l", "M_BROKEN", {t=42.0, h=52.0}]]},
	m_off = {keys=[[26, "s", "M_BROKEN", {t=24.0, h=54.0, ja=Vector2(-20, 0.95), ba=Vector2(4, 0.95), ca=84.0}], [900, "l", "M_BROKEN", {t=28.0, h=60.0, ja=Vector2(-18, 0.95), ba=Vector2(6, 0.95), ca=86.0}]]},
	m_hit = {keys=[[2, "x", "M_FIGHT", {t=-16.0, h=-24.0, x=-22.0, ja=Vector2(-30, 0.8), ca=20.0, ft=Vector2(-44, 30)}], [10, "o", "M_FIGHT", {t=-4.0, h=-10.0, x=-40.0}], [18, "s", "M_FIGHT", {x=-40.0}]]},
	m_bounced = {keys=[[2, "x", "M_FIGHT", {t=-26.0, h=-16.0, ja=Vector2(-170, 0.9), ca=-50.0, x=-30.0, ft=Vector2(-50, 40)}], [14, "o", "M_FIGHT", {t=-14.0, ja=Vector2(-150, 0.85), ca=-30.0, x=-50.0}], [24, "s", "M_FIGHT", {x=-50.0}]]},
	m_broken = {keys=[[3, "x", "M_FIGHT", {t=-34.0, h=-40.0, ja=Vector2(-160, 0.9), ca=-30.0, ba=Vector2(-130, 0.9), fr=1.0, x=-30.0}], [18, "i", "M_BROKEN", {x=-50.0}], [900, "l", "M_BROKEN", {x=-50.0}]]},
	m_tear = {hit=52, keys=[[30, "s", "M_BROKEN", {t=52.0, h=54.0}], [46, "s", "M_BROKEN", {t=60.0, h=60.0, ba=Vector2(-30, 0.5), sy=0.95}], [52, "x", "M_WILD", {t=-20.0, h=-34.0, ja=Vector2(60, 0.95), ba=Vector2(-128, 0.98), ca=-70.0, ft=Vector2(-34, 30), sy=1.06}], [84, "l", "M_WILD", {t=-24.0, h=-38.0, ja=Vector2(64, 0.95), ba=Vector2(-134, 0.98), ca=-66.0, ft=Vector2(-34, 30)}], [98, "s", "M_WILD", {}]]},
	m_kick = {hit=11, keys=[[4, "o", "M_WILD", {t=20.0, ft=Vector2(-60, 100)}], [7, "l", "M_WILD", {sx=-1.0, t=10.0, ft=Vector2(-70, 110), bt=Vector2(6, 14), bf=0.0}], [11, "x", "M_WILD", {t=-34.0, h=20.0, x=60.0, ft=Vector2(-102, 6), ff=-78.0, bt=Vector2(-6, 12), bf=0.0, ja=Vector2(70, 0.9), ba=Vector2(40, 0.8), ca=-60.0, trail="kick"}], [16, "l", "M_WILD", {t=-36.0, h=22.0, x=64.0, ft=Vector2(-98, 8), ff=-74.0, bt=Vector2(-6, 12), bf=0.0, ja=Vector2(74, 0.9), ba=Vector2(44, 0.8), ca=-58.0}], [28, "s", "M_WILD", {x=64.0}]]},
	m_heel = {hit=12, keys=[[8, "o", "M_WILD", {air=1.0, y=-90.0, t=-18.0, h=16.0, x=30.0, ft=Vector2(-150, 10), ff=-120.0, bt=Vector2(10, 70), bf=40.0, ja=Vector2(60, 0.9), ba=Vector2(50, 0.8), ca=-60.0}], [12, "x", "M_WILD", {t=22.0, x=76.0, ft=Vector2(-66, 10), ff=-24.0, bt=Vector2(34, 60), bf=50.0, trail="kick"}], [18, "l", "M_WILD", {t=26.0, x=80.0, ft=Vector2(-60, 24), ff=-14.0, bt=Vector2(34, 60), bf=50.0}], [30, "s", "M_WILD", {x=80.0}]]},
	m_whirl = {hit=8, hit2=16, keys=[[8, "l", "M_FIGHT", {t=20.0, x=50.0, ja=Vector2(-92, 0.86), ca=100.0, g1=30.0, g2=-40.0, trail="hook"}], [16, "l", "M_FIGHT", {t=26.0, x=100.0, ja=Vector2(-86, 0.9), ca=280.0, g1=30.0, g2=-40.0, trail="foot"}], [24, "o", "M_LUNGE", {t=30.0, x=130.0, ca=460.0, g1=60.0, g2=0.0, trail="hook"}], [38, "s", "M_WILD", {x=130.0, ca=248.0}]]},
	m_held = {keys=[[2, "x", "M_BROKEN", {t=8.0, h=-40.0, x=6.0, ja=Vector2(-10, 0.95), ca=80.0}], [900, "l", "M_BROKEN", {t=8.0, h=-40.0, x=6.0, ja=Vector2(-10, 0.95), ca=80.0}]]},
	m_die = {keys=[[3, "x", "M_BROKEN", {t=-34.0, h=-50.0, ja=Vector2(-120, 0.95), ba=Vector2(-110, 0.95), ca=-40.0, x=-70.0}], [30, "o", "M_BROKEN", {t=-20.0, h=-34.0, ja=Vector2(-30, 0.95), ba=Vector2(-14, 0.95), ca=-60.0, x=-96.0}], [900, "l", "M_BROKEN", {t=-20.0, h=-34.0, ja=Vector2(-30, 0.95), ba=Vector2(-14, 0.95), ca=-60.0, x=-96.0}]]},
	light1 = {hit=6, keys=[[4, "o", "READY", {t=0.0, ba=Vector2(24, -122), ja=Vector2(50, -50), x=8.0}],
		[6, "x", "PUNCH", {ba=Vector2(-86, -3), ja=Vector2(58, -46), x=62.0, heat=0.5, trail="fist"}], [12, "l", "PUNCH", {t=37.0, ba=Vector2(-84, -4), ja=Vector2(58, -46), x=70.0, heat=0.5}], [22, "s", "READY", {x=70.0}]]},
	light2 = {hit=9, keys=[[6, "o", "READY", {t=36.0, h=-14.0, ja=Vector2(76, -50), ba=Vector2(-40, -60), x=16.0, heat=0.8}],
		[9, "x", "READY", {t=-10.0, h=-8.0, ja=Vector2(-122, -14), ba=Vector2(56, -40), bt=Vector2(44, 6), ft=Vector2(-30, 26), x=74.0, heat=1.0, mood="shout", trail="jfist"}],
		[16, "l", "READY", {t=-14.0, h=-10.0, ja=Vector2(-130, -14), ba=Vector2(60, -40), bt=Vector2(44, 6), ft=Vector2(-30, 26), x=80.0, heat=0.9, mood="shout"}], [28, "s", "READY", {x=80.0}]]},
	light3 = {hit=15, keys=[[4, "o", "COIL", {x=10.0}],
		[11, "o", "COIL", {air=1.0, y=-90.0, t=-22.0, h=-8.0, ja=Vector2(-214, -30), ba=Vector2(-70, -30), bt=Vector2(40, 60), ft=Vector2(-50, 90), fist=1, x=60.0, sy=1.06, mood="shout"}],
		[15, "x", "COIL", {t=50.0, h=0.0, ja=Vector2(-46, -4), ba=Vector2(80, -30), bt=Vector2(58, 10), fist=1, x=110.0, sy=0.93, sx=1.05, mood="shout", trail="jfist"}],
		[26, "l", "COIL", {t=52.0, h=2.0, ja=Vector2(-44, -4), ba=Vector2(80, -30), bt=Vector2(58, 10), fist=1, x=112.0, mood="shout"}], [42, "s", "READY", {x=112.0}]]},
	heavy = {hit=33, keys=[[12, "o", "COIL", {t=-8.0, h=16.0, bt=Vector2(34, 40), ft=Vector2(-60, 60), ja=Vector2(82, -96), ba=Vector2(-78, -6), hs="open", fist=1, x=-24.0}],
		[30, "l", "COIL", {t=-14.0, h=18.0, bt=Vector2(38, 44), ft=Vector2(-60, 60), ja=Vector2(92, -104), ba=Vector2(-82, -4), hs="open", fist=1, x=-34.0}],
		[33, "x", "PUNCH", {x=210.0, sx=1.12, sy=0.94, trail="jfist"}], [46, "o", "PUNCH", {t=38.0, x=232.0}], [66, "s", "READY", {x=232.0}]]},
	guard = {keys=[[4, "x", "BLOCK", {}], [400, "l", "BLOCK", {}]]},
	guard_hit = {keys=[[2, "x", "BLOCK", {t=-10.0, h=20.0, x=-26.0, sx=0.95}], [14, "o", "BLOCK", {x=-40.0}], [400, "l", "BLOCK", {x=-40.0}]]},
	deflect_a = {hit=2, keys=[[2, "x", "BLOCK", {t=18.0, h=6.0, ja=Vector2(-104, -44), ba=Vector2(50, -60), heat=1.0, x=16.0, mood="shout", trail="jfist"}], [11, "l", "BLOCK", {t=20.0, ja=Vector2(-110, -40), ba=Vector2(52, -60), heat=1.0, x=18.0, mood="shout"}], [19, "s", "BLOCK", {x=18.0}], [400, "l", "BLOCK", {x=18.0}]]},
	deflect_b = {hit=2, keys=[[2, "x", "BLOCK", {t=26.0, h=0.0, ja=Vector2(-30, -20), ba=Vector2(60, -50), heat=1.0, x=12.0, mood="shout", trail="jfist"}], [11, "l", "BLOCK", {t=28.0, ja=Vector2(-22, -20), ba=Vector2(62, -50), heat=1.0, x=14.0, mood="shout"}], [19, "s", "BLOCK", {x=14.0}], [400, "l", "BLOCK", {x=14.0}]]},
	step = {keys=[[3, "o", "COIL", {heat=0.6, ja=Vector2(84, -24)}], [11, "o", "COIL", {t=56.0, h=-30.0, bt=Vector2(74, 14), bf=60.0, ft=Vector2(-74, 60), ja=Vector2(98, -10), ba=Vector2(90, -20), x=300.0, sx=1.1, sy=0.92, heat=0.6}],
		[18, "o", "LAND", {x=340.0}], [30, "s", "READY", {x=340.0}]]},
	step_back = {keys=[[4, "o", "COIL", {t=2.0, h=6.0, heat=0.5}], [12, "o", "READY", {t=-8.0, h=8.0, air=0.6, y=-20.0, x=-200.0, ft=Vector2(-60, 50)}], [18, "o", "LAND", {x=-250.0, t=20.0}], [26, "s", "READY", {x=-250.0}]]},
	grab = {hit=9, keys=[[5, "o", "COIL", {t=10.0, h=6.0, ja=Vector2(70, -60)}], [9, "x", "PUNCH", {t=20.0, h=0.0, ja=Vector2(-118, -8), fist=0, x=60.0, trail="jfist"}], [60, "l", "PUNCH", {t=16.0, h=-4.0, ja=Vector2(-124, -8), fist=1, x=62.0}]]},
	counter = {hit=8, keys=[[5, "o", "LAND", {ja=Vector2(-190, -20)}], [8, "x", "COIL", {t=48.0, h=-4.0, ja=Vector2(-38, -6), bt=Vector2(50, 16), x=60.0, mood="shout", trail="jfist"}], [36, "l", "COIL", {t=50.0, h=-6.0, ja=Vector2(-36, -6), bt=Vector2(50, 16), x=62.0, mood="shout"}], [50, "s", "READY", {x=62.0}]]},
	hurt = {keys=[[2, "x", "READY", {t=-28.0, h=-34.0, ba=Vector2(-70, -40), ja=Vector2(40, -30), hs="open", x=-24.0, mood="shout"}], [18, "o", "READY", {t=-20.0, h=-20.0, ba=Vector2(-60, -50), ja=Vector2(30, -30), hs="open", x=-60.0, mood="shout"}], [30, "s", "READY", {x=-60.0}]]},
	fall = {keys=[[3, "x", "DOWN", {r=-34.0, y=0.0, x=-60.0, bt=Vector2(-10, 40), ft=Vector2(-50, 50), ja=Vector2(-50, -20), mood="shout"}], [18, "l", "DOWN", {r=-78.0, y=70.0, x=-260.0, bt=Vector2(-20, 30), ft=Vector2(-50, 40), ja=Vector2(-60, -20)}],
		[22, "i", "DOWN", {x=-300.0, sy=0.94}], [28, "o", "DOWN", {x=-340.0, y=146.0, r=-84.0}], [34, "i", "DOWN", {x=-370.0}], [900, "l", "DOWN", {x=-370.0}]]},
	revive1 = {hit=112, keys=[[26, "l", "DOWN", {}], [30, "o", "DOWN", {fist=1, heat=0.3, ja=Vector2(-24, -30)}], [44, "l", "DOWN", {fist=1, heat=0.3, ja=Vector2(-24, -30)}],
		[62, "s", "KNEEL", {x=60.0}], [92, "l", "KNEEL", {x=60.0, t=38.0, heat=0.5}], [106, "o", "KNEEL", {x=60.0, t=48.0, h=40.0, heat=0.9, mood="hard"}],
		[112, "x", "ROAR", {x=70.0, sy=1.07, sx=0.97}], [150, "l", "ROAR", {x=70.0, t=-19.0}], [166, "s", "READY", {x=70.0, heat=1.0}]]},
	revive2 = {hit=66, keys=[[8, "l", "DOWN", {}], [14, "x", "DOWN", {r=-60.0, y=120.0, ja=Vector2(-60, 20), fist=1, heat=0.6, mood="hard"}], [30, "s", "KNEEL", {x=50.0, t=54.0, h=60.0, ba=Vector2(-10, 6), ja=Vector2(-52, 10), heat=0.6}],
		[48, "l", "KNEEL", {x=50.0, t=58.0, h=66.0, ba=Vector2(-10, 6), ja=Vector2(-56, 10), heat=0.8}], [60, "o", "COIL", {x=56.0, t=30.0, h=30.0, ja=Vector2(-205, -30), fist=1}],
		[66, "x", "COIL", {x=70.0, t=62.0, h=24.0, ja=Vector2(-30, 0), fist=1, mood="shout", trail="jfist"}], [92, "l", "COIL", {x=70.0, t=60.0, h=20.0, ja=Vector2(-30, 0), fist=1}], [112, "s", "READY", {x=70.0, t=30.0, h=14.0, ja=Vector2(10, -20), ba=Vector2(20, -30), heat=1.0}]]},
	rip = {hit=10, hit2=46, keys=[[6, "o", "COIL", {t=2.0, h=6.0, ja=Vector2(86, -80)}], [10, "x", "PUNCH", {fist=0, x=44.0, trail="jfist"}], [40, "l", "PUNCH", {fist=1, t=40.0, h=2.0, x=48.0}],
		[46, "x", "ROAR", {t=-22.0, ja=Vector2(-30, -118), fist=1, x=-20.0, trail="jfist"}], [84, "l", "ROAR", {t=-24.0, ja=Vector2(-32, -122), fist=1, x=-26.0, mood="hard"}], [104, "s", "NEUTRAL", {x=-26.0}]]},
	uppercut = {hit=13, keys=[[9, "o", "COIL", {t=52.0, ja=Vector2(74, -30), fist=1}], [13, "x", "PUNCH", {air=1.0, y=-60.0, t=-12.0, h=-24.0, ja=Vector2(-172, -4), bt=Vector2(26, 20), ft=Vector2(-70, 96), x=70.0, sy=1.12, sx=0.94, trail="jfist"}],
		[34, "o", "PUNCH", {air=1.0, y=-250.0, t=-16.0, h=-30.0, ja=Vector2(-178, -4), bt=Vector2(20, 30), ft=Vector2(-70, 100), x=110.0}], [60, "i", "LAND", {x=130.0}], [76, "s", "READY", {x=130.0}]]},
	final = {hit=56, keys=[[20, "s", "COIL", {t=-10.0, h=18.0, bt=Vector2(44, 40), ft=Vector2(-66, 70), ja=Vector2(94, -100), ba=Vector2(-80, -6), hs="open", fist=1, x=-40.0}],
		[52, "l", "COIL", {t=-20.0, h=22.0, bt=Vector2(50, 46), ft=Vector2(-66, 70), ja=Vector2(108, -108), ba=Vector2(-84, -4), hs="open", fist=1, x=-60.0}],
		[56, "x", "PUNCH", {x=340.0, sx=1.2, sy=0.9, trail="jfist"}], [70, "o", "PUNCH", {t=40.0, x=380.0}], [120, "l", "PUNCH", {t=42.0, x=390.0, mood="hard"}], [150, "s", "NEUTRAL", {x=390.0}]]},
	two_taps = {hit=26, hit2=40, keys=[[18, "s", "TAP", {}], [22, "o", "TAP", {ba=Vector2(20, -104)}], [26, "x", "TAP", {heat=0.7}], [35, "o", "TAP", {ba=Vector2(20, -102)}], [40, "x", "TAP", {heat=0.9}], [110, "l", "TAP", {h=14.0, heat=0.7, mood="calm"}], [140, "s", "NEUTRAL", {}]]},

	p_swing = {hit=34, keys=[[22, "s", "P_READY", {t=-20.0, h=-10.0, ja=Vector2(-215, -24)}], [30, "l", "P_READY", {t=-24.0, h=-12.0, ja=Vector2(-222, -24)}], [34, "x", "P_READY", {t=30.0, h=10.0, ja=Vector2(-72, -6), bt=Vector2(34, 8), ft=Vector2(-34, 30), x=80.0, trail="jfist"}],
		[48, "l", "P_READY", {t=32.0, h=12.0, ja=Vector2(-68, -6), bt=Vector2(34, 8), ft=Vector2(-34, 30), x=84.0}], [64, "s", "P_READY", {x=84.0}]]},
	p_jab = {hit=12, keys=[[8, "o", "P_READY", {t=-14.0, ba=Vector2(50, -100)}], [12, "x", "P_READY", {t=24.0, ba=Vector2(-84, -4), x=26.0, trail="fist"}], [18, "l", "P_READY", {t=25.0, ba=Vector2(-82, -4), x=28.0}], [28, "s", "P_READY", {x=28.0}]]},
	p_hook = {hit=12, keys=[[8, "o", "P_READY", {t=22.0, ja=Vector2(70, -40)}], [12, "x", "P_READY", {t=-4.0, ja=Vector2(-100, -14), x=24.0, trail="jfist"}], [18, "l", "P_READY", {t=-6.0, ja=Vector2(-106, -14), x=26.0}], [28, "s", "P_READY", {x=26.0}]]},
	p_thrust = {hit=40, keys=[[20, "s", "P_READY", {t=-18.0, ja=Vector2(76, -112), bt=Vector2(26, 40), ft=Vector2(-40, 60)}], [36, "l", "P_READY", {t=-24.0, ja=Vector2(84, -118), bt=Vector2(30, 44), ft=Vector2(-40, 60)}],
		[40, "x", "P_READY", {t=40.0, h=16.0, ja=Vector2(-88, -2), bt=Vector2(50, 6), bf=30.0, ft=Vector2(-50, 56), x=330.0, sx=1.1, trail="jfist"}], [72, "l", "P_READY", {t=42.0, h=18.0, ja=Vector2(-86, -2), bt=Vector2(50, 6), bf=30.0, ft=Vector2(-50, 56), x=336.0}], [90, "s", "P_READY", {x=336.0}]]},
	p_hit = {keys=[[2, "x", "P_READY", {t=-28.0, h=-34.0, ba=Vector2(-60, -30), ja=Vector2(-50, -30), x=-30.0}], [16, "o", "P_READY", {t=-14.0, h=-14.0, x=-56.0}], [26, "s", "P_READY", {x=-56.0}]]},
	p_hit_up = {keys=[[2, "x", "P_READY", {t=-36.0, h=-52.0, ba=Vector2(-110, -30), ja=Vector2(-120, -20), x=-20.0, sy=1.08}], [16, "o", "P_READY", {t=-24.0, h=-30.0, ba=Vector2(-70, -30), ja=Vector2(-80, -20), x=-50.0}], [30, "s", "P_READY", {x=-50.0}]]},
	p_hit_down = {keys=[[2, "x", "P_BROKEN", {t=60.0, h=70.0, x=10.0, sy=0.78, sx=1.14, mood="angry"}], [14, "o", "P_BROKEN", {t=40.0, h=50.0, x=-10.0, mood="angry"}], [36, "s", "P_READY", {x=-20.0}]]},
	p_blown = {keys=[[3, "x", "P_READY", {air=1.0, r=-40.0, t=-20.0, h=-30.0, y=-40.0, x=-120.0, ba=Vector2(-100, -10), ja=Vector2(-90, -10), bt=Vector2(-40, 20), ft=Vector2(-70, 20)}], [16, "l", "P_READY", {air=1.0, r=-66.0, t=-20.0, h=-30.0, y=-10.0, x=-420.0, ba=Vector2(-100, -10), ja=Vector2(-90, -10), bt=Vector2(-40, 20), ft=Vector2(-70, 20)}],
		[24, "o", "P_BROKEN", {x=-540.0, mood="angry"}], [44, "o", "P_BROKEN", {x=-580.0, mood="angry"}], [66, "s", "P_READY", {x=-580.0}]]},
	p_bounced = {keys=[[2, "x", "P_READY", {t=-30.0, h=-20.0, ja=Vector2(-190, -20), ba=Vector2(40, -30), x=-20.0}], [16, "o", "P_READY", {t=-16.0, ja=Vector2(-150, -30), x=-34.0}], [24, "s", "P_READY", {x=-34.0}]]},
	p_broken = {keys=[[3, "x", "P_READY", {t=-34.0, h=-40.0, ja=Vector2(-200, -20), ba=Vector2(-160, -20), x=-30.0, mood="dead"}], [26, "s", "P_BROKEN", {x=-40.0}], [900, "l", "P_BROKEN", {x=-40.0}]]},
	p_pierced = {keys=[[2, "x", "P_READY", {t=-20.0, h=-40.0, ba=Vector2(40, -20), ja=Vector2(50, -20), x=16.0, mood="dead"}], [900, "l", "P_READY", {t=-20.0, h=-40.0, ba=Vector2(40, -20), ja=Vector2(50, -20), x=16.0, mood="dead"}]]},
	p_floated = {keys=[[4, "x", "P_READY", {air=1.0, r=-50.0, y=-190.0, x=-60.0, t=-20.0, h=-40.0, ba=Vector2(30, 10), ja=Vector2(20, 10), bt=Vector2(-30, 20), ft=Vector2(-60, 30), mood="dead"}], [60, "o", "P_READY", {air=1.0, r=-86.0, y=-270.0, x=-150.0, t=-20.0, h=-40.0, ba=Vector2(60, 10), ja=Vector2(50, 10), bt=Vector2(-20, 20), ft=Vector2(-50, 30), mood="dead"}],
		[900, "l", "P_READY", {air=1.0, r=-120.0, y=-60.0, x=-200.0, t=-20.0, h=-40.0, ba=Vector2(60, 10), ja=Vector2(50, 10), bt=Vector2(-20, 20), ft=Vector2(-50, 30), mood="dead"}]]},
}

static func pose(base: String, changes := {}) -> Dictionary:
	var p := NEUTRAL.duplicate()
	if base != "": p.merge(POSES[base], true)
	p.merge(changes, true)
	return p

static func ease_of(kind: String, u: float) -> float:
	match kind:
		"x": return 1.0 - pow(1.0 - u, 5.0)
		"o": return 1.0 - pow(1.0 - u, 3.0)
		"i": return u * u * u
		"s": return u * u * (3.0 - 2.0 * u)
	return u
