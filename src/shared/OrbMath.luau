-- The maths behind the inventory orb: where each slot sits on the sphere,
-- where that lands on screen as the orb turns, and how far each slot
-- "pops out" (the closer to the middle of the orb, the more it lifts).
-- No interface code here, so the same numbers drive the game and previews.
local OrbMath = {}

OrbMath.LIFT_START = 0.68 -- slots begin to rise once they're this far round to the front (1 = dead centre)
OrbMath.LIFT_SCALE = 0.2 -- a fully lifted slot is this much bigger
OrbMath.LIFT_PUSH = 0.05 -- and sits this much further out from the orb's surface

export type Slot = {
	x: number, -- offset from the orb's centre, in pixels (right is +)
	y: number, -- offset from the orb's centre, in pixels (down is +)
	depth: number, -- 1 = facing you, 0 = on the edge, -1 = round the back
	lift: number, -- 0 = flush against the glass, 1 = fully popped out
	alpha: number, -- 0 = hidden (round the back), 1 = fully visible
	angle: number, -- direction from the centre, in degrees (for squashing the flat disc)
	squash: number, -- how much the flat disc is foreshortened (1 = round)
	scale: number, -- overall size multiplier
}

-- Evenly spread `count` points over a sphere (a "Fibonacci sphere").
function OrbMath.points(count: number): { Vector3 }
	local points = {}
	local golden = math.pi * (3 - math.sqrt(5))
	for i = 0, count - 1 do
		local y = 1 - (i + 0.5) / count * 2
		local ring = math.sqrt(1 - y * y)
		local theta = golden * i
		table.insert(points, Vector3.new(math.cos(theta) * ring, y, math.sin(theta) * ring))
	end
	return points
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Where every slot is for a given orb rotation and on-screen radius.
function OrbMath.layout(rotation: CFrame, points: { Vector3 }, radius: number): { Slot }
	local slots = {}
	for _, point in points do
		local p = rotation:VectorToWorldSpace(point) -- +Z points toward the viewer
		local depth = p.Z
		local lift = smooth((depth - OrbMath.LIFT_START) / (1 - OrbMath.LIFT_START))
		local push = radius * (1 + OrbMath.LIFT_PUSH * lift)
		table.insert(slots, {
			x = p.X * push,
			y = -p.Y * push,
			depth = depth,
			lift = lift,
			alpha = smooth((depth + 0.05) / 0.3),
			angle = math.deg(math.atan2(-p.Y, p.X)),
			squash = math.max(0.12, depth + (1 - depth) * lift),
			scale = (0.72 + 0.28 * math.max(depth, 0)) * (1 + OrbMath.LIFT_SCALE * lift),
		})
	end
	return slots
end

-- Turn the orb by a drag of (dx, dy) pixels: drag right spins it right, drag down tips it down.
function OrbMath.drag(rotation: CFrame, dx: number, dy: number, radius: number): CFrame
	local k = 1 / math.max(radius, 1)
	return CFrame.Angles(dy * k, 0, 0) * CFrame.Angles(0, dx * k, 0) * rotation
end

return OrbMath
