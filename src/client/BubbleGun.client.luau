-- Bubble gun, on your own device: hold to keep blowing bubbles, let go to stop.
-- Each bubble shoots out, slows, drifts upward, wobbles, then pops (on its own
-- or when it touches something). Bubbles from other players are drawn here too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ShotEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BubbleShot")

local cfg = Config.BubbleGun
local player = Players.LocalPlayer
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "BubbleGunBubbles"
folder.Parent = workspace

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

type Bubble = {
	part: Part,
	pos: Vector3,
	vel: Vector3,
	age: number,
	life: number,
	size: number,
	phase: number,
	sway: number,
	dir: Vector3, -- this bubble's own way of spreading out in the cloud
	popAt: number?,
}
local bubbles: { Bubble } = {}

local function spawn(origin: Vector3, velocity: Vector3)
	if #bubbles >= cfg.MaxBubbles then
		local oldest = table.remove(bubbles, 1)
		if oldest then
			oldest.part:Destroy()
		end
	end
	local size = rng:NextNumber(cfg.SizeMin, cfg.SizeMax)
	local part = Instance.new("Part")
	part.Name = "Bubble"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(size, size, size)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Glass
	part.Color = Color3.fromRGB(190, 240, 255)
	part.Transparency = 0.45
	part.Reflectance = 0.35
	part.Parent = folder
	table.insert(bubbles, {
		part = part,
		pos = origin,
		vel = velocity,
		age = 0,
		life = cfg.Life * rng:NextNumber(0.8, 1.2),
		size = size,
		phase = rng:NextNumber(0, math.pi * 2),
		sway = rng:NextNumber(0.4, 0.9),
		dir = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit,
		popAt = nil,
	})
end

-- The pop: the bubble swells a little and fades out in a fifth of a second.
local function pop(bubble: Bubble, now: number)
	if not bubble.popAt then
		bubble.popAt = now
	end
end

local function update(dt: number)
	local now = os.clock()
	local character = player.Character
	params.FilterDescendantsInstances = { folder, character or folder }
	local index = 1
	while index <= #bubbles do
		local b = bubbles[index]
		if b.popAt then
			local t = (now - b.popAt) / 0.2
			if t >= 1 then
				b.part:Destroy()
				table.remove(bubbles, index)
				continue
			end
			b.part.Size = Vector3.new(b.size, b.size, b.size) * (1 + 0.5 * t)
			b.part.Transparency = 0.45 + 0.55 * t
		else
			b.age += dt
			-- Shot out, slowing down, then rising in a cloud: each bubble drifts a little
			-- further out from the cloud's middle the longer it floats, and sways.
			local sway = Vector3.new(math.sin(b.age * b.sway + b.phase), 0, math.cos(b.age * b.sway * 0.8 + b.phase)) * 0.9
			local spreadOut = b.dir * (cfg.Billow * b.age)
			local target = Vector3.new(0, cfg.Rise, 0) + sway + spreadOut
			b.vel = b.vel:Lerp(target, 1 - math.exp(-cfg.Drag * dt))
			local nextPos = b.pos + b.vel * dt
			local hit = workspace:Raycast(b.pos, nextPos - b.pos, params)
			if hit then
				b.pos = hit.Position
				pop(b, now)
			else
				b.pos = nextPos
			end
			if b.age >= b.life then
				pop(b, now)
			end
		end
		-- Wobble: the bubble's shape bulges a little as it floats.
		local wobble = if b.popAt then 0 else math.sin(b.age * 7 + b.phase) * 0.04 * b.size
		b.part.CFrame = CFrame.new(b.pos + Vector3.new(wobble, 0, -wobble))
		index += 1
	end
end
RunService.Heartbeat:Connect(update)

-- Blowing: one bubble per shot, leaving the gun in the direction you look.
local function blow()
	local camera = workspace.CurrentCamera
	local tool = player.Character and player.Character:FindFirstChild(cfg.ToolName)
	local handle = tool and tool:FindFirstChild("Handle")
	if not camera or not handle or not handle:IsA("BasePart") then
		return
	end
	local look = camera.CFrame.LookVector
	local jitter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * cfg.Spread
	local direction = (look + jitter).Unit
	-- Out of the tip of the gun: the ring at the front of the model, if it's there.
	local tip = tool:FindFirstChild("WandRing", true)
	local origin = if tip and tip:IsA("BasePart") then tip.Position else handle.Position + look * 2.2
	local velocity = direction * cfg.Speed
	spawn(origin, velocity)
	ShotEvent:FireServer(origin, velocity)
end

local firing = false
local hooked: { [Tool]: boolean } = {}

local function hook(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= cfg.ToolName or hooked[tool] then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		firing = true
		task.spawn(function()
			while firing and tool.Parent == player.Character do
				blow()
				task.wait(cfg.FireRate)
			end
		end)
	end)
	tool.Deactivated:Connect(function()
		firing = false
	end)
end

local function onCharacter(character: Model)
	firing = false
	character.ChildAdded:Connect(hook)
	for _, child in character:GetChildren() do
		hook(child)
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end
local backpack = player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(hook)
for _, child in backpack:GetChildren() do
	hook(child)
end

-- Other players' bubbles.
ShotEvent.OnClientEvent:Connect(function(origin: Vector3, velocity: Vector3)
	spawn(origin, velocity)
end)
