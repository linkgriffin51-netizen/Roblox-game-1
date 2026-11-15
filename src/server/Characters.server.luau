-- Spawns players. Everyone gets a classic blocky (R6) version of their avatar,
-- because the walk animations and crouching are made for that body type.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Crouch = require(ReplicatedStorage.Shared.Crouch)
local CrouchEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Crouch")

local cfg = Config.Player

Players.CharacterAutoLoads = false -- we spawn characters ourselves
Players.RespawnTime = cfg.RespawnTime

-- Wait for the map so there are spawn points.
local map = workspace:WaitForChild("GeneratedMap")
while not map:GetAttribute("Built") do
	task.wait(0.1)
end

local spawnPads: { SpawnLocation } = {}
for _, descendant in map:GetDescendants() do
	if descendant:IsA("SpawnLocation") then
		table.insert(spawnPads, descendant)
	end
end

local spawnCount: { [Player]: number } = {}
local useStandardAvatars = not cfg.ForceR6

local function buildClassicCharacter(player: Player): Model?
	local description: HumanoidDescription? = nil
	pcall(function()
		description = Players:GetHumanoidDescriptionFromUserId(player.UserId)
	end)
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description or Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	end)
	if not ok or typeof(result) ~= "Instance" then
		warn("[Characters] Could not build a classic avatar:", result)
		return nil
	end
	local character = result :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not character:FindFirstChild("HumanoidRootPart") or not character:FindFirstChild("Animate") then
		warn("[Characters] Classic avatar came back incomplete, using standard avatars instead.")
		character:Destroy()
		return nil
	end
	return character
end

local spawnCharacter: (player: Player) -> ()

local function setupCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.MaxHealth = cfg.MaxHealth
	humanoid.Health = cfg.MaxHealth
	humanoid.WalkSpeed = Config.Movement.WalkSpeed

	if not cfg.HealthRegen then
		local regen = character:FindFirstChild("Health")
		if regen and regen:IsA("BaseScript") then
			regen:Destroy()
		end
		-- The regen script can be added a moment after spawning.
		character.ChildAdded:Connect(function(child)
			if child.Name == "Health" and child:IsA("BaseScript") then
				task.defer(child.Destroy, child)
			end
		end)
	end

	Crouch.remember(character)
	character:SetAttribute("Crouching", false)

	local mySpawn = spawnCount[player]
	local function respawnLater()
		task.wait(cfg.RespawnTime)
		if player.Parent and spawnCount[player] == mySpawn then
			spawnCharacter(player)
		end
	end
	humanoid.Died:Connect(respawnLater)
	-- Also respawn if the character is removed some other way (like falling out of the world).
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil and humanoid.Health > 0 then
			respawnLater()
		end
	end)
end

function spawnCharacter(player: Player)
	spawnCount[player] = (spawnCount[player] or 0) + 1
	local mySpawn = spawnCount[player]

	local old = player.Character
	if old then
		old:Destroy()
	end

	local character = if useStandardAvatars then nil else buildClassicCharacter(player)
	if not player.Parent or spawnCount[player] ~= mySpawn then
		if character then
			character:Destroy()
		end
		return
	end

	if not character then
		-- Fallback: the normal Roblox avatar. (Custom walk cycles and crouch need classic avatars.)
		useStandardAvatars = true
		player:LoadCharacter()
		local loaded = player.Character
		if loaded then
			setupCharacter(player, loaded)
		end
		return
	end

	character.Name = player.Name
	local pad = spawnPads[math.random(1, #spawnPads)]
	character:PivotTo(CFrame.new(pad.Position + Vector3.new(0, 5, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))

	local shield = Instance.new("ForceField")
	shield.Parent = character
	Debris:AddItem(shield, cfg.SpawnProtection)

	player.Character = character
	character.Parent = workspace
	setupCharacter(player, character)
end

local function onPlayerAdded(player: Player)
	if Config.Camera.FirstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	end
	spawnCharacter(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	spawnCount[player] = nil
end)

-- Crouching: the player's own script crouches instantly; we repeat it here so
-- everyone else sees it and so bullets hit the crouched body.
CrouchEvent.OnServerEvent:Connect(function(player: Player, crouched: any)
	local character = player.Character
	if typeof(crouched) ~= "boolean" or not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	character:SetAttribute("Crouching", crouched)
	Crouch.apply(character, crouched, Config.Movement.CrouchDrop)
end)
