extends RefCounted
## Engine-neutral traffic-light phases. Cycle 32 s: x green 0-12, yellow 12-14, all red 14-16, z green 16-28,
## yellow 28-30, all red 30-32. "axis" is the axis the CARS travel along ("x" or "z").
const CYCLE := 32.0

static func light(axis: String, clock: float) -> String:
	var u := fposmod(clock, CYCLE)
	if axis == "z":
		u = fposmod(u - 16.0, CYCLE)
	if u < 12.0:
		return "G"
	if u < 14.0:
		return "Y"
	return "R"

static func time_to_green(axis: String, clock: float) -> float:
	var u := fposmod(clock, CYCLE)
	if axis == "z":
		u = fposmod(u - 16.0, CYCLE)
	return fposmod(CYCLE - u, CYCLE)

## May a pedestrian START crossing a road whose cars travel along `axis`?
static func ped_may_cross(axis: String, clock: float) -> bool:
	return light(axis, clock) == "R" and time_to_green(axis, clock) >= 5.0

## May a car (gap metres to the stop line, speed v) go on?  Yellow: only if it cannot stop and is not crawling.
static func car_may_go(axis: String, clock: float, gap: float, v: float) -> bool:
	var s := light(axis, clock)
	if s == "G":
		return true
	if s == "Y":
		return v > 3.0 and gap < v * v / 12.0 + 0.5
	return false
