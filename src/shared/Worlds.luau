-- The setting: right now one small gray platform floating in the sky.
-- Each entry says where a place is, what it's called, and how the light and
-- air look while you're in it. (More places can be added later; see the README.)
local Worlds = {}

export type Theme = {
	ClockTime: number, -- time of day (0-24)
	Brightness: number,
	Ambient: Color3, -- colour of shadows indoors
	OutdoorAmbient: Color3, -- colour of shadows outdoors
	FogColor: Color3,
	FogStart: number,
	FogEnd: number, -- things further than this fade away completely
	Tint: Color3, -- colour wash over the whole picture
	Saturation: number, -- -1 = grey, 0 = normal, 1 = very colourful
	Contrast: number,
	Bloom: number, -- how much bright things glow
}

export type World = {
	Name: string,
	Title: string, -- shown on screen when you arrive
	Subtitle: string,
	Origin: Vector3,
	Theme: Theme,
}

Worlds.List = {
	{
		Name = "Platform",
		Title = "the platform",
		Subtitle = "a little blue place in the sky",
		Origin = Vector3.new(0, 0, 0),
		Theme = {
			ClockTime = 13,
			Brightness = 1.6,
			Ambient = Color3.fromRGB(105, 115, 130),
			OutdoorAmbient = Color3.fromRGB(115, 125, 140),
			FogColor = Color3.fromRGB(200, 226, 250),
			FogStart = 400,
			FogEnd = 4000,
			Tint = Color3.fromRGB(255, 255, 255),
			Saturation = 0.1,
			Contrast = 0,
			Bloom = 0.12,
		},
	},
} :: { World }

Worlds.StartWorld = "Platform"

function Worlds.get(name: string): World?
	for _, world in Worlds.List do
		if world.Name == name then
			return world
		end
	end
	return nil
end

-- Which place a position is in (the nearest one, ignoring height).
function Worlds.nearest(position: Vector3): World
	local best, bestDistance = Worlds.List[1], math.huge
	for _, world in Worlds.List do
		local offset = position - world.Origin
		local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if distance < bestDistance then
			best, bestDistance = world, distance
		end
	end
	return best
end

return Worlds
