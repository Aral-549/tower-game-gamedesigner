extends RefCounted
## Engine-neutral day schedule and district density.
const DISTRICTS := ["Tower Row", "Old Rail Yard", "Neon Market", "Home Stacks", "Low Docks"]
# wake hour, sleep hour (Tower Row sleeps early and is empty at night; Neon Market is a night market)
const SLEEP := {"Tower Row": [6.5, 21.5], "Neon Market": [11.0, 3.5], "Home Stacks": [7.0, 23.5],
	"Old Rail Yard": [8.0, 1.0], "Low Docks": [7.5, 0.5]}
# people per district at scale 1.0 (empty and clean ... crowded)
const DENSITY := {"Tower Row": 8, "Neon Market": 56, "Home Stacks": 20, "Old Rail Yard": 12, "Low Docks": 22}

## "home" | "work" | "hang" for in-game hour h, given this person's wake hour ws and sleep hour ss
static func activity(h: float, ws: float, ss: float) -> String:
	var t := fposmod(h - ws, 24.0)
	if t >= fposmod(ss - ws, 24.0):
		return "home"
	if t >= 5.5 and t < 6.5:
		return "hang"
	if t >= 1.5 and t < 9.5:
		return "work"
	return "hang"

static func personal_hours(district: String, rng: RandomNumberGenerator) -> Vector2:
	var b: Array = SLEEP[district]
	return Vector2(b[0] + rng.randf_range(-1.5, 1.5), b[1] + rng.randf_range(-1.0, 1.0))

static func count_for(district: String, scale := 1.0) -> int:
	return int(round(DENSITY[district] * scale))
