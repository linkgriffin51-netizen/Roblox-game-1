-- Water engine settings. Change numbers here to tune how the water looks and
-- how much work it does. Every game that uses the engine can change these
-- before calling Water.start().
local UserInputService = game:GetService("UserInputService")

local Settings = {}

-- "Auto" picks Low on phones and tablets and Medium on computers.
-- Set it to "Low", "Medium" or "High" to force one.
Settings.Quality = "Auto"

-- Gravity for liquid, in studs per second squared. Real-world gravity at
-- Roblox's usual scale (1 stud is about 28 cm) is about 35. Roblox characters
-- use 196, which makes water look like it's falling far too fast.
Settings.Gravity = 50

-- Lakes and ponds further than this from the camera stop moving (saves battery).
Settings.SurfaceUpdateDistance = 260

-- How strongly people walking or swimming through water make ripples.
Settings.WakeStrength = 1

-- If liquid looks inside out (you can see through the near side but not the
-- far side), set this to true.
Settings.FlipLiquidFaces = false

export type Tier = {
	SurfaceCell: number, -- studs between points on a lake's surface (smaller = smoother, slower)
	SurfaceMaxPoints: number, -- most points in one surface
	SurfaceRate: number, -- surface updates per second
	MaxParticles: number, -- most liquid drops alive in one body of liquid
	EmitScale: number, -- fountains and pours make this share of their drops
	LiquidCell: number, -- studs per cell when building the liquid's surface
	LiquidMeshRate: number, -- times per second the liquid's surface is rebuilt
	Glass: boolean, -- glass material (shinier, bends what's behind it, costs more)
	Foam: boolean, -- white crests and shore foam
}

Settings.Tiers = {
	Low = {
		SurfaceCell = 2,
		SurfaceMaxPoints = 1200,
		SurfaceRate = 20,
		MaxParticles = 110,
		EmitScale = 0.45,
		LiquidCell = 0.55,
		LiquidMeshRate = 15,
		Glass = false,
		Foam = false,
	},
	Medium = {
		SurfaceCell = 1.25,
		SurfaceMaxPoints = 3000,
		SurfaceRate = 30,
		MaxParticles = 180,
		EmitScale = 0.75,
		LiquidCell = 0.42,
		LiquidMeshRate = 24,
		Glass = true,
		Foam = true,
	},
	High = {
		SurfaceCell = 0.9,
		SurfaceMaxPoints = 6000,
		SurfaceRate = 60,
		MaxParticles = 260,
		EmitScale = 1,
		LiquidCell = 0.35,
		LiquidMeshRate = 30,
		Glass = true,
		Foam = true,
	},
} :: { [string]: Tier }

function Settings.isMobile(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Settings.tier(): Tier
	local name = Settings.Quality
	if name == "Auto" then
		name = if Settings.isMobile() then "Low" else "Medium"
	end
	return Settings.Tiers[name] or Settings.Tiers.Medium
end

return Settings
