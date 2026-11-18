extends RefCounted
# The shape of the moat round the house, shared by the ground (which is dug out),
# the water and the bridge. The moat follows a rounded square ring: its middle line is
# CENTER studs from the house's middle (measured the "squircle" way, so it keeps the
# house's soft square shape).

const CENTER := 35.0         # middle line of the moat
const SQUARENESS := 4.0      # 2 = circle, higher = squarer
const GROUND := -0.35        # the field's height
const BED := -3.35           # the bottom of the moat (about chest deep)
const BANK_TOP := 6.5        # banks start dipping this far from the middle line...
const BANK_FOOT := 1.5       # ...and reach the bottom here (gentle enough to walk out)
const WATER_Y := -1.0        # the water's resting level
const WATER_EDGE := 5.05     # where the water meets the banks
const BRIDGE_HALF := 3.5     # the bridge's half-width (across the -Z side)


static func _smooth(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# How far a point is from the moat's middle line (0 = middle of the water).
static func distance(x: float, z: float) -> float:
	var r := pow(pow(absf(x), SQUARENESS) + pow(absf(z), SQUARENESS), 1.0 / SQUARENESS)
	return absf(r - CENTER)


# Ground height, with the moat dug out.
static func ground_at(x: float, z: float) -> float:
	return GROUND + (BED - GROUND) * _smooth(BANK_TOP, BANK_FOOT, distance(x, z))


# True if the point is over water.
static func is_water(x: float, z: float) -> bool:
	return distance(x, z) < WATER_EDGE
