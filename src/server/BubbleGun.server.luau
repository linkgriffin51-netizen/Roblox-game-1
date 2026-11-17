-- The bubble gun: every player has one in their inventory from the start.
-- The server checks each shot and passes it on so everyone sees the bubbles.
-- Bubbles themselves are drawn and moved on each player's device (see BubbleGun.client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local AssetLoader = require(script.Parent.AssetLoader)
local ShotEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BubbleShot")

local cfg = Config.BubbleGun

-- Turns the model into a Tool: one part is the handle, everything else is welded to it.
local function toolFromModel(model: Instance): Tool
	local tool = Instance.new("Tool")
	tool.Name = cfg.ToolName
	tool.ToolTip = "Hold to blow bubbles"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local copy = model:Clone()
	local parts = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local handle = nil
	for _, part in parts do
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = tool
		if part.Name == "Handle" or (handle == nil and part.Name == "Body") then
			handle = part
		end
	end
	handle = handle or parts[1]
	if not handle then
		warn("[BubbleGun] The model has no parts, so the placeholder is used.")
		return nil :: any
	end
	handle.Name = "Handle"

	-- Turn the whole gun so its barrel (the wand ring is at the tip) points along the
	-- handle's forward direction (-Z). That way it's held pointing away from the player.
	local ring = nil
	for _, part in parts do
		if part.Name == "WandRing" then
			ring = part
		end
	end
	if ring then
		local hcf = handle.CFrame
		local barrel = hcf:VectorToObjectSpace(ring.Position - hcf.Position)
		if barrel.Magnitude > 0.01 then
			local turn = CFrame.lookAt(Vector3.zero, barrel.Unit).Rotation:Inverse()
			for _, part in parts do
				part.CFrame = hcf * (turn * hcf:ToObjectSpace(part.CFrame))
			end
		end
	else
		warn("[BubbleGun] No part named WandRing in the model, so the gun is held as it was imported.")
	end

	for _, part in parts do
		if part ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = handle
		end
	end
	copy:Destroy()
	return tool
end

-- Used until the model's asset ID is set: a plain green gun, so the feature still works.
local function placeholder(): Tool
	local tool = Instance.new("Tool")
	tool.Name = cfg.ToolName
	tool.ToolTip = "Hold to blow bubbles"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.2, 1, 2.2)
	handle.Color = Color3.fromRGB(44, 184, 92)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	local barrel = Instance.new("Part")
	barrel.Name = "Barrel"
	barrel.Shape = Enum.PartType.Cylinder
	barrel.Size = Vector3.new(1.4, 0.4, 0.4)
	barrel.CFrame = handle.CFrame * CFrame.new(0, 0, -1.6) * CFrame.Angles(0, math.pi / 2, 0)
	barrel.Color = Color3.fromRGB(40, 130, 240)
	barrel.CanCollide = false
	barrel.Massless = true
	barrel.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = barrel
	weld.Parent = handle
	warn("[BubbleGun] Using the placeholder gun. Set Config.Assets.BubbleGunId once the model is uploaded.")
	return tool
end

local template: Tool? = nil
task.spawn(function()
	local model = AssetLoader.bubbleGun()
	template = if model then toolFromModel(model) else nil
	if not template then
		template = placeholder()
	end
end)

-- Everyone gets one in their inventory (once; the inventory keeps it after that).
local function giveGun(player: Player)
	local inventory = player:WaitForChild("Inventory", 10)
	if not inventory or player:GetAttribute("GotBubbleGun") or not template then
		return
	end
	if inventory:FindFirstChild(cfg.ToolName) then
		return
	end
	player:SetAttribute("GotBubbleGun", true)
	template:Clone().Parent = inventory
end

local function onPlayerAdded(player: Player)
	task.spawn(function()
		while not template do
			task.wait(0.2)
		end
		giveGun(player)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- A shot: check it, then tell everyone else.
local lastShot: { [Player]: number } = {}
ShotEvent.OnServerEvent:Connect(function(player: Player, origin: any, velocity: any)
	if typeof(origin) ~= "Vector3" or typeof(velocity) ~= "Vector3" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	local tool = character and character:FindFirstChild(cfg.ToolName)
	if not humanoid or humanoid.Health <= 0 or not head or not head:IsA("BasePart") or not tool then
		return
	end
	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < cfg.FireRate * 0.6 then
		return
	end
	lastShot[player] = now
	if (origin - head.Position).Magnitude > 8 then
		origin = head.Position + head.CFrame.LookVector * 2.5
	end
	if velocity.Magnitude > cfg.Speed * 1.2 then
		velocity = velocity.Unit * cfg.Speed * 1.2
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			ShotEvent:FireClient(other, origin, velocity)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastShot[player] = nil
end)
