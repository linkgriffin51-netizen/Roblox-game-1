extends RefCounted
# Where the hot spring is and how its ground is shaped (shared by field.gd, which flattens the
# plateau into the mountainside and lowers its own coarse ground under the pool, and
# hot_spring.gd, which lays the fine ground, the pool, the rocks, the water and the steam).

const CENTER := Vector2(2.0, -282.0)   # middle of the pool (x, z): at the end of the stone path
const FLAT_R := 20.0          # the plateau is perfectly flat out to here...
const BLEND_R := 31.0         # ...and blends back into the mountainside by here
const PATCH_R := 19.5         # the spring's own fine ground covers this far
const DROP_R := 13.0          # under this the field's coarse ground is dropped out of sight
const DROP := 4.0
const POOL_R := 6.6           # where the bowl comes back up to the plateau
const POOL_DEPTH := 1.9       # deepest point below the plateau (about waist deep)
const WATER_BELOW := 0.3      # the water sits this far below the plateau
const RIM_R := 7.3            # the ring of rocks

static var plateau_y := 40.0  # set by field.gd from the mountainside's height at CENTER


static func _smooth(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func distance(x: float, z: float) -> float:
	return Vector2(x, z).distance_to(CENTER)


# The spring's own ground: flat plateau with the bowl of the pool dug into it.
static func ground_at(x: float, z: float) -> float:
	var r := distance(x, z)
	return plateau_y - POOL_DEPTH * (1.0 - _smooth(POOL_R * 0.3, POOL_R, r))


static func water_y() -> float:
	return plateau_y - WATER_BELOW


# Is (x, z) water? (the water reaches out to where the bowl rises above it)
static func is_water(x: float, z: float) -> bool:
	return ground_at(x, z) < water_y()
