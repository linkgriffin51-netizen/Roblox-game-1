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

-- Hotbar (bottom of the screen) and inventory (the glass button, top right).
-- Items in the inventory are kept when you respawn.
Config.Inventory = {
	HotbarSlots = 6, -- most items in the hotbar at once
	Capacity = 24, -- most items in the inventory
}

-- The iced coffee in everyone's hotbar.
--   Tap (or click): take a sip.
--   Hold, look where you want it to go, then let go: throw it.
Config.Coffee = {
	ToolName = "Coffee",
	Sips = 4, -- sips in a full cup
	HoldTime = 0.25, -- seconds you must hold before it switches from sipping to aiming
	ThrowSpeed = 55, -- studs per second when it leaves your hand
	ThrowLift = 0.35, -- how much the throw angles upward, on top of where you look
	RefillTime = 5, -- seconds after throwing before you get a new cup
	-- Spilling
	SplashOnLanding = 0.35, -- share of the coffee that splashes out the moment the lid pops
	PourRate = 1.1, -- how fast it pours out when the cup is on its side (cups per second)
	DropsPerCup = 40, -- how many drops a full cup makes (fewer = lighter on phones)
	MaxDrops = 120, -- most drops in the air at once, per player
	MaxPuddles = 50, -- oldest puddles fade out beyond this
	PuddleLifetime = 40, -- seconds before a puddle dries up
	MaxPuddleSize = 7, -- studs across
	CleanupTime = 15, -- seconds after a cup is empty before the cup and lid fade away
}

-- Phones and tablets get lighter graphics so the game runs smoothly.
Config.Mobile = {
	SimpleGlass = true, -- swap shiny glass for plain see-through panels
	Bloom = 0.5, -- glow strength compared with computers (1 = same)
	FogEnd = 0.8, -- how far you can see compared with computers (1 = same)
}

-- Sounds, loaded by Roblox audio asset ID (upload the file at create.roblox.com
-- > Creations > Audio, then paste the number). nil = that sound stays silent.
Config.Sounds = {
	GlassTinkId = nil, -- the soft glass tink when an inventory slot settles back onto the orb
	GlassTinkVolume = 0.15, -- keep it gentle
	MusicId = 1837453419, -- "Aquatic Dream", looped all the time
	MusicVolume = 0.4, -- 0 to 1; lower it if the music is too loud next to other sounds
}

-- Your uploaded 3D models, loaded by ID from Toolbox > My Models. Paste the
-- number from each model's page in place of nil. Leave nil to use a copy that's
-- in the place instead (see the README).
Config.Assets = {
	InventoryOrbId = 136586208372378,
	BubbleGunId = 96956888808298,
	SofaId = 138950485671493, -- the water-texture sofa on the platform's far edge (fill in after uploading)
	SofaWidth = 9, -- how wide it is in studs
}

-- Bubble blowing gun: starts in your inventory. Hold to keep blowing bubbles.
Config.BubbleGun = {
	ToolName = "Bubble Gun",
	FireRate = 0.22, -- seconds between bubbles while holding
	Speed = 13, -- studs per second as a bubble leaves the tip (kept gentle so they form a cloud)
	Spread = 0.3, -- how far off-aim each bubble may go (0 = exactly where you look)
	Rise = 1.5, -- how fast the cloud drifts upward once the bubbles have slowed
	Drag = 2.2, -- how quickly they slow down after leaving the gun
	Billow = 0.35, -- how fast the cloud spreads out sideways while it rises (studs per second)
	SizeMin = 0.6, -- bubble diameter, studs
	SizeMax = 1.5,
	Life = 5.5, -- seconds before a bubble floats away and pops on its own
	MaxBubbles = 90, -- most bubbles on screen at once (per player's device)
}

-- Water bending: an item every player starts with in their inventory.
-- Hold it and tap (or click) to throw a ball of water.
Config.WaterBending = {
	ToolName = "Water Bending",
	Speed = 70, -- studs per second as the ball leaves your hand
	Lift = 0.08, -- aims a touch above where you look, so it carries further
	-- How the splash behaves (tested: these land as one flat, connected splash
	-- most of the time instead of a trail of beads).
	Drops = 90, -- drops in each ball, on every device (fewer than about 90 breaks into beads)
	BallSize = 1.1, -- radius of a 40-drop ball, in studs (bigger balls grow to fit their drops)
	Cohesion = 0.85, -- how much the water pulls back together (1 = like the fountain; much lower shatters into droplets)
	Grip = 6, -- how quickly it stops sliding once it lands (1 = like the fountain; higher = stops nearer where it hits)
	Cooldown = 0.35, -- seconds between throws
	Color = Color3.fromRGB(150, 212, 236),
}

-- The water engine (src/shared/Water). "Auto" = Low on phones, Medium on
-- computers. Other choices: "Low", "Medium", "High".
-- More water settings are in src/shared/Water/Settings.luau.
Config.Water = {
	Quality = "Auto",
}

-- When the game starts, everything you left in Workspace is removed, so
-- Workspace can be used as a place to look at assets while editing.
-- Anything inside a Workspace folder named "Keep" stays in the game.
Config.Workspace = {
	CleanOnStart = true,
	KeepFolderName = "Keep",
}

return Config
