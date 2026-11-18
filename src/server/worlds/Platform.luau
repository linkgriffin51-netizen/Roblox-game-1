-- The setting: a frutiger aero blue platform floating in the sky. 30 studs long
-- and wide, with its top at height 0. Wavy channels are carved into the top,
-- and the floor of each channel is white, like foam.
local SIZE = 30
local HALF = SIZE / 2
local SLICE = 0.5 -- how finely the waves are cut
local CARVE = 0.4 -- how deep the channels are
local ROWS = { -9, -4.5, 0, 4.5, 9 }
local GROOVE_HALF = 0.45 -- half the channel width
local WAVE_HEIGHT, WAVE_SPEED = 1.3, 0.45

local TOP_BLUE = Color3.fromRGB(70, 170, 235)
local SIDE_BLUE = Color3.fromRGB(40, 125, 215)
local FOAM_WHITE = Color3.fromRGB(245, 252, 255)

return function(Kit, Worlds, parent: Instance, _terrain: Terrain?)
	local world = Worlds.get("Platform")
	local O = world.Origin
	local folder = Kit.folder(parent, "Platform")

	-- Underneath: a deeper blue block, with a white layer on top that shows
	-- through the carved channels.
	-- The white layer is 0.1 thick and sits on top of the blue block, with no
	-- two faces sharing the same plane (that makes the screen flicker white).
	Kit.part(folder, "Base", Vector3.new(SIZE, 1.5, SIZE), CFrame.new(O + Vector3.new(0, -CARVE - 0.1 - 0.75, 0)), SIDE_BLUE, Enum.Material.SmoothPlastic)
	Kit.part(folder, "Foam", Vector3.new(SIZE, 0.1, SIZE), CFrame.new(O + Vector3.new(0, -CARVE - 0.05, 0)), FOAM_WHITE, Enum.Material.SmoothPlastic)

	-- The floor you walk on is one flat, invisible surface at height 0, so the
	-- carved channels are only for looking at and nobody gets caught in them.
	local floor = Kit.part(folder, "Floor", Vector3.new(SIZE, 1, SIZE), CFrame.new(O + Vector3.new(0, -0.5, 0)), FOAM_WHITE)
	floor.Transparency = 1
	floor.CanCollide = true
	floor.CastShadow = false

	-- The blue top layer, cut into thin slices so the channels can curve.
	local slices = math.floor(SIZE / SLICE)
	for i = 0, slices - 1 do
		local x = -HALF + (i + 0.5) * SLICE
		local cuts = {}
		for r, row in ROWS do
			table.insert(cuts, row + WAVE_HEIGHT * math.sin(x * WAVE_SPEED + r * 1.1))
		end
		local z0 = -HALF
		for index = 1, #cuts + 1 do
			local z1 = if cuts[index] then cuts[index] - GROOVE_HALF else HALF
			if z1 - z0 > 0.05 then
				Kit.part(
					folder,
					"Top",
					Vector3.new(SLICE, CARVE, z1 - z0),
					CFrame.new(O + Vector3.new(x, -CARVE / 2, (z0 + z1) / 2)),
					TOP_BLUE,
					Enum.Material.SmoothPlastic
				)
			end
			if cuts[index] then
				z0 = cuts[index] + GROOVE_HALF
			end
		end
	end

	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") and part ~= floor then
			part.CanCollide = false
		end
	end

	return {
		arrival = CFrame.lookAt(O + Vector3.new(0, 3, 0), O + Vector3.new(0, 3, 10)),
	}
end
