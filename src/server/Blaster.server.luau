-- Creates the Blaster tool, gives it to everyone, and handles shooting.
-- All hit detection happens here on the server so players can't cheat damage.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireEvent = Remotes:WaitForChild("Fire")
local ReloadEvent = Remotes:WaitForChild("Reload")

local cfg = Config.Blaster

-- Build the tool once and put it in StarterPack.
-- Roblox copies everything in StarterPack into each player's backpack when they spawn.
local function buildBlaster(): Tool
	local tool = Instance.new("Tool")
	tool.Name = cfg.ToolName
	tool.ToolTip = "Click to shoot, R to reload"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Ammo", cfg.MagSize)
	tool:SetAttribute("Reloading", false)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.6, 2)
	handle.Color = Color3.fromRGB(45, 45, 55)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	-- Glowing stripe so it looks like a sci-fi blaster.
	local stripe = Instance.new("Part")
	stripe.Name = "Stripe"
	stripe.Size = Vector3.new(0.45, 0.15, 1.6)
	stripe.Color = cfg.TracerColor
	stripe.Material = Enum.Material.Neon
	stripe.CanCollide = false
	stripe.CanQuery = false
	stripe.Massless = true
	stripe.CFrame = handle.CFrame * CFrame.new(0, 0.2, 0)
	stripe.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = stripe
	weld.Parent = handle

	tool.Grip = CFrame.new(0, -0.1, 0.4)
	return tool
end

buildBlaster().Parent = StarterPack

local lastShot: { [Player]: number } = {}

local function getEquippedBlaster(player: Player): (Tool?, Model?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local tool = character:FindFirstChild(cfg.ToolName)
	if not humanoid or humanoid.Health <= 0 or not tool or not tool:IsA("Tool") then
		return nil, nil
	end
	return tool, character
end

local function reload(tool: Tool)
	if tool:GetAttribute("Reloading") or tool:GetAttribute("Ammo") >= cfg.MagSize then
		return
	end
	tool:SetAttribute("Reloading", true)
	task.wait(cfg.ReloadTime)
	if tool.Parent then
		tool:SetAttribute("Ammo", cfg.MagSize)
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
	tracer.Color = cfg.TracerColor
	tracer.Size = Vector3.new(0.12, 0.12, distance)
	tracer.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, cfg.TracerLifetime)
end

FireEvent.OnServerEvent:Connect(function(player: Player, target: any)
	if typeof(target) ~= "Vector3" then
		return
	end
	local tool, character = getEquippedBlaster(player)
	if not tool or not character then
		return
	end
	local head = character:FindFirstChild("Head")
	local handle = tool:FindFirstChild("Handle")
	if not head or not handle then
		return
	end

	-- Server-side fire rate and ammo checks.
	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < cfg.FireCooldown then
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

	-- Raycast from the player's head toward where they clicked.
	local origin = head.Position
	local offset = target - origin
	if offset.Magnitude < 0.01 then
		return
	end
	local direction = offset.Unit * cfg.Range

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local result = workspace:Raycast(origin, direction, params)
	local hitPosition = if result then result.Position else origin + direction

	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			local damage = cfg.Damage
			if result.Instance.Name == "Head" then
				damage *= cfg.HeadshotMultiplier
			end
			-- Remember who hit them last so the Stats script can award the kill.
			humanoid:SetAttribute("LastAttacker", player.UserId)
			humanoid:TakeDamage(damage) -- TakeDamage respects spawn force fields
		end
	end

	showTracer(handle.Position, hitPosition)

	if ammo - 1 <= 0 then
		task.spawn(reload, tool)
	end
end)

ReloadEvent.OnServerEvent:Connect(function(player: Player)
	local tool = getEquippedBlaster(player)
	if tool then
		reload(tool)
	end
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	lastShot[player] = nil
end)
