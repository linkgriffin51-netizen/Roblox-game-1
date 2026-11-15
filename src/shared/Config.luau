-- Game settings. Change numbers here to tune the game.
local Config = {}

Config.Blaster = {
	ToolName = "Blaster",
	Damage = 25, -- 100 health, so 4 body shots to eliminate
	HeadshotMultiplier = 2, -- headshots do 50
	FireCooldown = 0.2, -- seconds between shots
	MagSize = 12,
	ReloadTime = 1.5, -- seconds
	Range = 400, -- studs
	TracerColor = Color3.fromRGB(255, 220, 90),
	TracerLifetime = 0.06, -- seconds the bullet line stays visible
}

Config.SpawnProtection = 3 -- seconds of force field after spawning

-- Aura every player wears. Options (in ReplicatedStorage > Auras):
-- "Aura_RedHeartFire", "Aura_BlazingPinkHeart". Set to nil for no aura.
Config.DefaultAura = "Aura_RedHeartFire"

return Config
