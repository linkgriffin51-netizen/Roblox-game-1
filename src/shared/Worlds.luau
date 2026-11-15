-- The list of dream worlds: where each one sits, what it's called, and how
-- the light and air look while you're inside it.
-- The worlds are built far apart so you can never see one from another.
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
	DoorColor: Color3, -- glow of doorways that lead here
	Theme: Theme,
}

Worlds.List = {
	{
		Name = "Meadow",
		Title = "the meadow",
		Subtitle = "it goes on for as long as you do",
		Origin = Vector3.new(0, 0, 0),
		DoorColor = Color3.fromRGB(170, 255, 170),
		Theme = {
			ClockTime = 13.5,
			Brightness = 2.6,
			Ambient = Color3.fromRGB(150, 160, 170),
			OutdoorAmbient = Color3.fromRGB(170, 185, 200),
			FogColor = Color3.fromRGB(214, 232, 250),
			FogStart = 60,
			FogEnd = 420,
			Tint = Color3.fromRGB(255, 255, 255),
			Saturation = 0.2,
			Contrast = 0.05,
			Bloom = 0.6,
		},
	},
	{
		Name = "Playrooms",
		Title = "the playrooms",
		Subtitle = "everyone else has already gone home",
		Origin = Vector3.new(3000, 0, 0),
		DoorColor = Color3.fromRGB(255, 236, 150),
		Theme = {
			ClockTime = 12,
			Brightness = 1.2,
			Ambient = Color3.fromRGB(190, 180, 160),
			OutdoorAmbient = Color3.fromRGB(190, 180, 160),
			FogColor = Color3.fromRGB(250, 240, 205),
			FogStart = 40,
			FogEnd = 320,
			Tint = Color3.fromRGB(255, 248, 232),
			Saturation = -0.05,
			Contrast = 0,
			Bloom = 0.9,
		},
	},
	{
		Name = "Skyway",
		Title = "the skyway",
		Subtitle = "fresh air, forever",
		Origin = Vector3.new(-3000, 300, 0),
		DoorColor = Color3.fromRGB(150, 235, 255),
		Theme = {
			ClockTime = 11,
			Brightness = 3,
			Ambient = Color3.fromRGB(170, 190, 205),
			OutdoorAmbient = Color3.fromRGB(190, 210, 225),
			FogColor = Color3.fromRGB(190, 225, 255),
			FogStart = 300,
			FogEnd = 2500,
			Tint = Color3.fromRGB(240, 252, 255),
			Saturation = 0.3,
			Contrast = 0.08,
			Bloom = 1,
		},
	},
	{
		Name = "BloomingLine",
		Title = "the blooming line",
		Subtitle = "this train does not depart",
		Origin = Vector3.new(0, 0, 3000),
		DoorColor = Color3.fromRGB(255, 180, 215),
		Theme = {
			ClockTime = 17.4,
			Brightness = 2.2,
			Ambient = Color3.fromRGB(170, 140, 130),
			OutdoorAmbient = Color3.fromRGB(190, 160, 150),
			FogColor = Color3.fromRGB(255, 214, 180),
			FogStart = 40,
			FogEnd = 380,
			Tint = Color3.fromRGB(255, 240, 226),
			Saturation = 0.15,
			Contrast = 0.05,
			Bloom = 0.8,
		},
	},
} :: { World }

Worlds.StartWorld = "Meadow"

function Worlds.get(name: string): World?
	for _, world in Worlds.List do
		if world.Name == name then
			return world
		end
	end
	return nil
end

-- Which world a position is in (the nearest one, ignoring height).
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
