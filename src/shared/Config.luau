-- Game settings. Change numbers here to tune the game.
local Config = {}

Config.Player = {
	MaxHealth = 100,
	RespawnTime = 2, -- seconds after resetting your character
	ForceR6 = true, -- classic blocky avatars; the walk animations only work on these
	MaxSlopeAngle = 45, -- anything steeper than this (like the slides) makes you slide down
}

Config.Movement = {
	WalkSpeed = 16,
	SprintSpeed = 26, -- hold Shift, or tap Run on a phone
	CrouchSpeed = 8, -- press C, or tap Crouch on a phone
	CrouchDrop = 1.2, -- how many studs lower you get when crouched
	-- Walk cycles from the animation pack: "Walk1", "Walk2", "Walk3", "Walk4".
	WalkAnimation = "Walk3",
	SprintAnimation = "Walk4",
	WalkAnimationSpeed = 1, -- 1 = normal, higher = faster steps
	SprintAnimationSpeed = 1.25,
}

Config.Camera = {
	FirstPerson = true, -- set to false for the zoomable third-person camera
	FieldOfView = 80, -- how wide you can see (Roblox's default is 70)
	BobHeight = 0.35, -- how far the view dips with each step (studs)
	BobSway = 0.08, -- how far the view sways side to side
	BobFrequency = 0.4, -- higher = quicker steps
}

-- How the dandelions in the train move.
Config.Flowers = {
	WindAngle = 3, -- degrees the stems sway in the breeze
	WindSpeed = 1.1, -- how quickly they sway
	PushRadius = 3.2, -- how close you have to walk for a stem to bend away
	PushAngle = 24, -- how far (degrees) a stem bends when you walk right through it
	Stiffness = 40, -- how quickly a bent stem springs back
	Damping = 6, -- lower = wobbles more before settling
	UpdateDistance = 70, -- only animate flowers this close to the camera (saves battery)
}

-- Phones and tablets get lighter graphics so the game runs smoothly.
Config.Mobile = {
	SimpleGlass = true, -- swap shiny glass for plain see-through panels
	Bloom = 0.5, -- glow strength compared with computers (1 = same)
	FogEnd = 0.8, -- how far you can see compared with computers (1 = same)
}

-- When the game starts, everything you left in Workspace is removed, so
-- Workspace can be used as a place to look at assets while editing.
-- Anything inside a Workspace folder named "Keep" stays in the game.
Config.Workspace = {
	CleanOnStart = true,
	KeepFolderName = "Keep",
}

return Config
