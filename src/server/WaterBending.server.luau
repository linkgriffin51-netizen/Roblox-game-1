-- Water bending: puts the Water Bending item in every player's inventory when
-- they first join, and passes each throw on to everyone so they all see it.
-- (The water itself is simulated on each device by the water engine.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ShotEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WaterShot")

local cfg = Config.WaterBending

-- The item: a small floating orb of water.
local function buildTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = cfg.ToolName
	tool.ToolTip = "Tap to throw a ball of water"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ManualActivationOnly = true -- the player's script handles taps
	tool.Grip = CFrame.new(0, 0, -0.6)

	local orb = Instance.new("Part")
	orb.Name = "Handle"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(0.9, 0.9, 0.9)
	orb.Color = cfg.Color
	orb.Material = Enum.Material.Glass
	orb.Transparency = 0.35
	orb.Reflectance = 0.2
	orb.CanCollide = false
	orb.CanTouch = false
	orb.Massless = true
	orb.CastShadow = false
	orb.Parent = tool

	local glow = Instance.new("PointLight")
	glow.Color = cfg.Color
	glow.Range = 6
	glow.Brightness = 0.6
	glow.Parent = orb
	return tool
end
local template = buildTool()

-- Everyone starts with it in their inventory (once; the inventory keeps it after that).
local function onPlayerAdded(player: Player)
	local inventory = player:WaitForChild("Inventory", 10)
	if inventory and not inventory:FindFirstChild(cfg.ToolName) and not player:GetAttribute("GotWaterBending") then
		player:SetAttribute("GotWaterBending", true)
		template:Clone().Parent = inventory
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- A throw: check it, then tell everyone else to show the same ball.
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
	if lastShot[player] and now - lastShot[player] < cfg.Cooldown * 0.8 then
		return
	end
	lastShot[player] = now
	-- Keep throws honest: from near the head, at about the normal speed.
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
