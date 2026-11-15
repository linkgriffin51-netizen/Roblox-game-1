-- Game settings. Change numbers here to tune the game.
local Config = {}

Config.Player = {
	MaxHealth = 100,
	HealthRegen = false, -- no automatic healing; use the Med Kit
	SpawnProtection = 3, -- seconds of force field after spawning
	RespawnTime = 3, -- seconds after dying
	ForceR6 = true, -- classic blocky avatars; the walk animations only work on these
}

Config.Movement = {
	WalkSpeed = 16,
	SprintSpeed = 26, -- hold Shift
	CrouchSpeed = 8, -- press C to crouch / stand
	CrouchDrop = 1.2, -- how many studs lower you get when crouched
	-- Walk cycles from the animation pack: "Walk1", "Walk2", "Walk3", "Walk4".
	WalkAnimation = "Walk3",
	SprintAnimation = "Walk4",
	WalkAnimationSpeed = 1, -- 1 = normal, higher = faster steps
	SprintAnimationSpeed = 1.25,
}

Config.Camera = {
	FirstPerson = true, -- set to false to go back to the zoomable third-person camera
	FieldOfView = 80, -- how wide you can see (Roblox's default is 70)
	BobHeight = 0.35, -- how far the view dips with each step (studs)
	BobSway = 0.08, -- how far the view sways side to side
	BobFrequency = 0.4, -- higher = quicker steps
	GunBob = 0.6, -- how much extra the gun bobs compared with the view
	GunSway = 1, -- how much the gun lags behind when you turn
}

Config.Rifle = {
	ToolName = "Rifle",
	Damage = 18, -- 100 health, so 6 body shots to eliminate
	HeadshotMultiplier = 1.5, -- headshots do 27 (4 shots)
	FireCooldown = 0.11, -- seconds between shots; hold the mouse button to keep firing
	MagSize = 30,
	ReloadTime = 2, -- seconds
	Range = 500, -- studs
	TracerColor = Color3.fromRGB(255, 220, 90),
	TracerLifetime = 0.05, -- seconds the bullet line stays visible
}

Config.Grapple = {
	ToolName = "Grapple",
	Range = 160, -- how far the hook can reach
	PullSpeed = 95, -- studs per second
	StopDistance = 6, -- lets go when you're this close to the hook
	MaxTime = 3, -- seconds before it lets go on its own
	Cooldown = 2.5, -- seconds between uses
}

Config.MedKit = {
	ToolName = "Med Kit",
	HealAmount = 60, -- one use per life
}

-- Enemy soldiers that patrol the map and shoot at players.
Config.Enemies = {
	Health = 100,
	RespawnTime = 12, -- seconds after an enemy dies before a new one appears
	PatrolSpeed = 10,
	ChaseSpeed = 14,
	SightRange = 130, -- how far they can spot you
	FieldOfView = 140, -- degrees in front of them they can see
	HearingRange = 25, -- they notice you this close even from behind
	PreferredRange = 45, -- they stop walking toward you once this close
	ReactionTime = 0.7, -- seconds after spotting you before they start shooting
	LoseTargetAfter = 5, -- seconds out of sight before they give up and patrol again
	-- Their rifle. With these numbers one enemy takes roughly 10-15 seconds of
	-- you standing in the open to bring you from 100 to 0.
	Damage = 8,
	HeadshotMultiplier = 1.5,
	FireCooldown = 0.3, -- seconds between shots in a burst
	BurstSize = 4, -- shots per burst
	BurstPause = 1.0, -- seconds between bursts
	Spread = 0.035, -- how inaccurate they are (bigger = misses more at long range)
	MagSize = 24,
	ReloadTime = 2.5,
}

-- Aura every player wears. Options (in ReplicatedStorage > Auras):
-- "Aura_RedHeartFire", "Aura_BlazingPinkHeart". Set to nil for no aura.
Config.DefaultAura = "Aura_RedHeartFire"

-- Vans parked next to every spawn point.
Config.Vehicle = {
	MaxSpeed = 60, -- studs per second going forward
	ReverseSpeed = 20,
	Acceleration = 30, -- how fast it speeds up
	Braking = 90, -- how fast it slows when you press the opposite direction
	Coasting = 25, -- how fast it slows when you let go
	TurnRate = 1.6, -- how sharp it turns
	ClickDistance = 20, -- how close you must be to click and get in
	PromptDistance = 12, -- how close you must be to see the "Drive" prompt (E / Square)
	SpawnOffset = 16, -- how far from the spawn pad the van parks
}

-- When the game starts, everything you left in Workspace is removed, so
-- Workspace can be used as a place to look at assets while editing.
-- Anything inside a Workspace folder named "Keep" stays in the game.
Config.Workspace = {
	CleanOnStart = true,
	KeepFolderName = "Keep",
}

return Config
