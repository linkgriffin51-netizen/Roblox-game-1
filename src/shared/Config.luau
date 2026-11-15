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
	FirstPerson = true, -- set to false for the zoomable third-person camera
	FieldOfView = 80, -- how wide you can see (Roblox's default is 70)
	BobHeight = 0.35, -- how far the view dips with each step (studs)
	BobSway = 0.08, -- how far the view sways side to side
	BobFrequency = 0.4, -- higher = quicker steps
}

-- When the game starts, everything you left in Workspace is removed, so
-- Workspace can be used as a place to look at assets while editing.
-- Anything inside a Workspace folder named "Keep" stays in the game.
Config.Workspace = {
	CleanOnStart = true,
	KeepFolderName = "Keep",
}

return Config
