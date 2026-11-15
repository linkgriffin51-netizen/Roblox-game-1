-- Builds the Rifle, Grapple and Med Kit, hands them to every player when they
-- spawn, and handles shooting, reloading, grappling and healing.
-- All hit detection happens here on the server so players can't cheat damage.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireEvent = Remotes:WaitForChild("Fire")
local ReloadEvent = Remotes:WaitForChild("Reload")
local GrappleEvent = Remotes:WaitForChild("Grapple")

local rifleCfg = Config.Rifle
local grappleCfg = Config.Grapple
local medCfg = Config.MedKit

-------------------------------------------------------------------------------
-- Building the tools out of parts
-------------------------------------------------------------------------------
local function newTool(name: string, tip: string, handleSize: Vector3, color: Color3, material: Enum.Material): (Tool, Part)
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = tip
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = handleSize
	handle.Color = color
	handle.Material = material
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	return tool, handle
end

-- Adds a decorative part welded to the handle. Offset is relative to the handle.
local function addPiece(tool: Tool, handle: Part, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Size = size
	piece.Color = color
	piece.Material = material
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Massless = true
	if shape then
		piece.Shape = shape
	end
	piece.CFrame = handle.CFrame * offset
	piece.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = piece
	weld.Parent = handle
	return piece
end

local DARK = Color3.fromRGB(38, 40, 44)
local STEEL = Color3.fromRGB(80, 84, 90)

-- The front of every tool points along -Z of its handle.
local function buildRifle(): Tool
	local tool, handle = newTool(rifleCfg.ToolName, "Hold click to shoot, R to reload", Vector3.new(0.35, 0.55, 2.2), DARK, Enum.Material.Metal)
	addPiece(tool, handle, "Barrel", Vector3.new(0.18, 0.18, 1.6), CFrame.new(0, 0.1, -1.9), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "Handguard", Vector3.new(0.4, 0.4, 0.9), CFrame.new(0, 0, -1.4), Color3.fromRGB(96, 70, 44), Enum.Material.Wood)
	addPiece(tool, handle, "Stock", Vector3.new(0.3, 0.6, 1.1), CFrame.new(0, -0.12, 1.6) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(96, 70, 44), Enum.Material.Wood)
	addPiece(tool, handle, "Magazine", Vector3.new(0.25, 0.9, 0.4), CFrame.new(0, -0.65, -0.35) * CFrame.Angles(math.rad(12), 0, 0), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "Grip", Vector3.new(0.28, 0.6, 0.3), CFrame.new(0, -0.5, 0.55) * CFrame.Angles(math.rad(-15), 0, 0), DARK, Enum.Material.Plastic)
	addPiece(tool, handle, "Sight", Vector3.new(0.1, 0.2, 0.3), CFrame.new(0, 0.38, -0.6), DARK, Enum.Material.Metal)
	tool.Grip = CFrame.new(0, -0.45, 0.55)
	tool:SetAttribute("Ammo", rifleCfg.MagSize)
	tool:SetAttribute("Reloading", false)
	return tool
end

local function buildGrapple(): Tool
	local tool, handle = newTool(grappleCfg.ToolName, "Click a surface to pull yourself to it", Vector3.new(0.4, 0.5, 1.2), Color3.fromRGB(200, 120, 30), Enum.Material.Metal)
	addPiece(tool, handle, "Tube", Vector3.new(0.3, 0.3, 0.8), CFrame.new(0, 0.05, -0.9), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "HookLeft", Vector3.new(0.1, 0.1, 0.5), CFrame.new(-0.2, 0.05, -1.45) * CFrame.Angles(0, math.rad(-35), 0), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "HookRight", Vector3.new(0.1, 0.1, 0.5), CFrame.new(0.2, 0.05, -1.45) * CFrame.Angles(0, math.rad(35), 0), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "Grip", Vector3.new(0.3, 0.6, 0.3), CFrame.new(0, -0.5, 0.3), DARK, Enum.Material.Plastic)
	tool.Grip = CFrame.new(0, -0.45, 0.3)
	return tool
end

local function buildMedKit(): Tool
	local tool, handle = newTool(medCfg.ToolName, "Click to heal (one use)", Vector3.new(1.4, 1, 0.6), Color3.fromRGB(235, 235, 235), Enum.Material.SmoothPlastic)
	local red = Color3.fromRGB(210, 40, 40)
	for _, side in { -1, 1 } do
		addPiece(tool, handle, "CrossA", Vector3.new(0.7, 0.2, 0.05), CFrame.new(0, 0, side * 0.31), red, Enum.Material.SmoothPlastic)
		addPiece(tool, handle, "CrossB", Vector3.new(0.2, 0.7, 0.05), CFrame.new(0, 0, side * 0.31), red, Enum.Material.SmoothPlastic)
	end
	addPiece(tool, handle, "Strap", Vector3.new(0.6, 0.12, 0.2), CFrame.new(0, 0.56, 0), DARK, Enum.Material.Fabric)
	tool.Grip = CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(90), 0)
	return tool
end

local rifleTemplate = buildRifle()
local grappleTemplate = buildGrapple()
local medKitTemplate = buildMedKit()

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

local function showTracer(from: Vector3, to: Vector3)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end
	local tracer = Instance.new("Part")
	tracer.Name = "Tracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = rifleCfg.TracerColor
	tracer.Size = Vector3.new(0.1, 0.1, distance)
	tracer.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, rifleCfg.TracerLifetime)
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
	local origin = head.Position
	local offset = target - origin
	if offset.Magnitude < 0.01 then
		return
	end
	local direction = offset.Unit * rifleCfg.Range

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local result = workspace:Raycast(origin, direction, params)
	local hitPosition = if result then result.Position else origin + direction

	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			local damage = rifleCfg.Damage
			if result.Instance.Name == "Head" then
				damage *= rifleCfg.HeadshotMultiplier
			end
			-- Remember who hit them last so the Stats script can award the kill.
			humanoid:SetAttribute("LastAttacker", player.UserId)
			humanoid:TakeDamage(damage) -- TakeDamage respects spawn force fields
		end
	end

	showTracer(handle.Position + handle.CFrame.LookVector * 2.5, hitPosition)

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
