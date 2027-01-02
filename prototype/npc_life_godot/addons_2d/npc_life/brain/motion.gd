extends RefCounted
## Engine-neutral motion helpers shared by ground cars, flyers, trains and walkers.

## Speed a car may use: brake for a stop gap (m, to the line/obstacle minus margin) with comfortable decel.
static func car_target(vmax: float, gap: float, brk := 6.0) -> float:
	return minf(vmax, sqrt(2.0 * brk * maxf(gap, 0.0)))

## Smooth accel/decel toward a target speed.
static func approach(v: float, target: float, accel: float, decel: float, dt: float) -> float:
	return minf(v + accel * dt, target) if v < target else maxf(v - decel * dt, target)

## Flight speed profile along a path of length `total` at arc position `s`: ramps up after take-off, ramps
## down before landing. Never above vmax.
static func flight_speed(s: float, total: float, vmax: float, accel: float) -> float:
	var v_start := sqrt(2.0 * accel * s * 0.6) + 1.2
	var v_end := sqrt(2.0 * accel * 0.8 * maxf(total - s, 0.0)) + 0.15
	return minf(vmax, minf(v_start, v_end))

## Bank angle (rad) from yaw rate and ground speed (coordinated turn), clamped.
static func bank(yaw_rate: float, speed: float, max_bank := 0.5) -> float:
	return clampf(atan(yaw_rate * speed / 9.8) * 1.2, -max_bank, max_bank)

## Turn `yaw` toward `target` at most `rate` rad/s.
static func turn_toward(yaw: float, target: float, rate: float, dt: float) -> float:
	return yaw + clampf(wrapf(target - yaw, -PI, PI), -rate * dt, rate * dt)

## Walk/run clip time scale so feet match ground speed (clip speeds measured from the CC0 clips).
const WALK_V := 0.98
const JOG_V := 4.67
static func foot_scale(v: float) -> float:
	if v <= WALK_V:
		return 1.0
	if v <= 1.8:
		return v / WALK_V
	var t := clampf((v - 1.8) / 2.8, 0.0, 1.0)
	return v / lerpf(1.8, JOG_V, t)
