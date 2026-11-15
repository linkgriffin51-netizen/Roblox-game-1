-- Hands the Rifle, Grapple and Med Kit to every player when they spawn, and
-- handles shooting, reloading, grappling and healing.
-- All hit detection happens here on the server so players can't cheat damage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Combat = require(script.Parent.Combat)
local ToolFactory = require(script.Parent.ToolFactory)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireEvent = Remotes:WaitForChild("Fire")
local ReloadEvent = Remotes:WaitForChild("Reload")
local GrappleEvent = Remotes:WaitForChild("Grapple")

local rifleCfg = Config.Rifle
local grappleCfg = Config.Grapple
local medCfg = Config.MedKit

local rifleTemplate = ToolFactory.buildRifle()
local grappleTemplate = ToolFactory.buildGrapple()
local medKitTemplate = ToolFactory.buildMedKit()

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
local function getEquipped(player: Player, toolName: string): (Tool?, Model?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local tool = character:FindFirstChild(toolName)
	if not humanoid or humanoid.Health <= 0 or not tool or not tool:IsA("Tool") then
		return nil, nil, nil
	end
	return tool, character, humanoid
end

-------------------------------------------------------------------------------
-- Med Kit
-------------------------------------------------------------------------------
local function setupMedKit(tool: Tool)
	local used = false
	tool.Activated:Connect(function()
		local character = tool.Parent
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if used or not humanoid or humanoid.Health <= 0 then
			return
		end
		if humanoid.Health >= humanoid.MaxHealth then
			return -- already at full health, don't waste it
		end
		used = true
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + medCfg.HealAmount)
		tool:Destroy()
	end)
end

-------------------------------------------------------------------------------
-- Loadout: give everyone their tools each time they spawn
-------------------------------------------------------------------------------
local function giveLoadout(player: Player)
	local backpack = player:WaitForChild("Backpack", 5)
	if not backpack then
		return
	end
	for _, item in backpack:GetChildren() do
		if item:IsA("Tool") then
			item:Destroy()
		end
	end
	rifleTemplate:Clone().Parent = backpack
	grappleTemplate:Clone().Parent = backpack
	local medKit = medKitTemplate:Clone()
	setupMedKit(medKit)
	medKit.Parent = backpack
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(giveLoadout, player)
	end)
	if player.Character then
		task.defer(giveLoadout, player)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-------------------------------------------------------------------------------
-- Rifle
-------------------------------------------------------------------------------
local lastShot: { [Player]: number } = {}

local function reload(tool: Tool)
	if tool:GetAttribute("Reloading") or tool:GetAttribute("Ammo") >= rifleCfg.MagSize then
		return
	end
	tool:SetAttribute("Reloading", true)
	task.wait(rifleCfg.ReloadTime)
	if tool.Parent then
		tool:SetAttribute("Ammo", rifleCfg.MagSize)
		tool:SetAttribute("Reloading", false)
	end
end

FireEvent.OnServerEvent:Connect(function(player: Player, target: any)
	if typeof(target) ~= "Vector3" then
		return
	end
	local tool, character = getEquipped(player, rifleCfg.ToolName)
	if not tool or not character then
		return
	end
	local head = character:FindFirstChild("Head")
	local handle = tool:FindFirstChild("Handle")
	if not head or not head:IsA("BasePart") or not handle or not handle:IsA("BasePart") then
		return
	end

	-- Server-side fire rate and ammo checks. (A little slack for network timing.)
	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < rifleCfg.FireCooldown * 0.8 then
		return
	end
	if tool:GetAttribute("Reloading") then
		return
	end
	local ammo = tool:GetAttribute("Ammo") or 0
	if ammo <= 0 then
		task.spawn(reload, tool)
		return
	end
	lastShot[player] = now
	tool:SetAttribute("Ammo", ammo - 1)

	-- Raycast from the player's head toward where they aimed.
	Combat.fire(head.Position, target, {
		damage = rifleCfg.Damage,
		headshotMultiplier = rifleCfg.HeadshotMultiplier,
		range = rifleCfg.Range,
		ignore = { character },
		tracerFrom = handle.Position + handle.CFrame.LookVector * 2.5,
		attackerId = player.UserId,
	})

	if ammo - 1 <= 0 then
		task.spawn(reload, tool)
	end
end)

ReloadEvent.OnServerEvent:Connect(function(player: Player)
	local tool = getEquipped(player, rifleCfg.ToolName)
	if tool then
		reload(tool)
	end
end)

-------------------------------------------------------------------------------
-- Grapple: the player's own script does the pulling (so it feels instant).
-- Here we check the request and draw the rope so everyone can see it.
-------------------------------------------------------------------------------
local ropes: { [Player]: { Instance } } = {}

local function removeRope(player: Player)
	local parts = ropes[player]
	if parts then
		for _, part in parts do
			part:Destroy()
		end
		ropes[player] = nil
	end
end

GrappleEvent.OnServerEvent:Connect(function(player: Player, active: any, target: any)
	removeRope(player)
	if active ~= true or typeof(target) ~= "Vector3" then
		return
	end
	local tool, character = getEquipped(player, grappleCfg.ToolName)
	local handle = tool and tool:FindFirstChild("Handle")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not tool or not handle or not handle:IsA("BasePart") or not root or not root:IsA("BasePart") then
		return
	end
	if (target - root.Position).Magnitude > grappleCfg.Range + 20 then
		return
	end

	local hookPoint = Instance.new("Attachment")
	hookPoint.Name = "GrappleHook"
	hookPoint.WorldPosition = target
	hookPoint.Parent = workspace.Terrain

	local handPoint = Instance.new("Attachment")
	handPoint.Name = "GrappleStart"
	handPoint.Position = Vector3.new(0, 0.05, -1.3)
	handPoint.Parent = handle

	local rope = Instance.new("Beam")
	rope.Attachment0 = handPoint
	rope.Attachment1 = hookPoint
	rope.Width0 = 0.18
	rope.Width1 = 0.18
	rope.FaceCamera = true
	rope.Segments = 1
	rope.Color = ColorSequence.new(Color3.fromRGB(40, 40, 40))
	rope.Transparency = NumberSequence.new(0)
	rope.Parent = handle

	local parts = { hookPoint, handPoint, rope }
	ropes[player] = parts
	-- Safety: never leave a rope hanging around.
	task.delay(grappleCfg.MaxTime + 1, function()
		if ropes[player] == parts then
			removeRope(player)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	lastShot[player] = nil
	removeRope(player)
end)
