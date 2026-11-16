-- Water bending, on your own device:
--   * With the Water Bending item held, tap the screen (or click) to throw a
--     ball of water where you're looking. The water engine does the rest.
--   * A small swirling orb of water floats in the corner of your view while
--     it's held, and flicks forward when you throw.
--   * Other players' throws arrive from the server and are shown here too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Water = require(ReplicatedStorage.Shared.Water)
local ShotEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WaterShot")

local cfg = Config.WaterBending
local player = Players.LocalPlayer

local function heldItem(): Tool?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChild(cfg.ToolName)
	if humanoid and humanoid.Health > 0 and tool and tool:IsA("Tool") then
		return tool
	end
	return nil
end

-------------------------------------------------------------------------------
-- Throwing
-------------------------------------------------------------------------------
local lastThrow = 0
local throwKick = 0 -- for the orb's little flick forward

local function throw()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not camera or not head or not head:IsA("BasePart") or not heldItem() then
		return
	end
	local now = os.clock()
	if now - lastThrow < cfg.Cooldown then
		return
	end
	lastThrow = now
	throwKick = 1

	local look = camera.CFrame.LookVector
	local origin = head.Position + look * 2.5 + camera.CFrame.RightVector * 0.6 - Vector3.new(0, 0.4, 0)
	local velocity = (look + Vector3.new(0, cfg.Lift, 0)).Unit * cfg.Speed
	-- Show it straight away here, and ask the server to show everyone else.
	Water.launch(origin, velocity, cfg.Drops, cfg.BallSize, cfg.Color, cfg.Cohesion, cfg.Grip)
	ShotEvent:FireServer(origin, velocity)
end

ShotEvent.OnClientEvent:Connect(function(origin: Vector3, velocity: Vector3)
	Water.launch(origin, velocity, cfg.Drops, cfg.BallSize, cfg.Color, cfg.Cohesion, cfg.Grip)
end)

-- A quick tap (not a drag to look around) throws. Taps on buttons don't count.
local press: { input: InputObject, startedAt: number, startPosition: Vector3 }? = nil
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or player:GetAttribute("InMenu") or not heldItem() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		press = { input = input, startedAt = os.clock(), startPosition = input.Position }
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local current = press
	if not current then
		return
	end
	local same = if input.UserInputType == Enum.UserInputType.Touch
		then input == current.input
		else input.UserInputType == current.input.UserInputType
	if not same then
		return
	end
	press = nil
	if os.clock() - current.startedAt < 0.35 and (input.Position - current.startPosition).Magnitude < 25 then
		throw()
	end
end)

-------------------------------------------------------------------------------
-- The orb in front of your camera
-------------------------------------------------------------------------------
local orb = Instance.new("Part")
orb.Name = "WaterOrbView"
orb.Shape = Enum.PartType.Ball
orb.Size = Vector3.new(0.55, 0.55, 0.55)
orb.Color = cfg.Color
orb.Material = Enum.Material.Glass
orb.Transparency = 1
orb.Reflectance = 0.25
orb.Anchored = true
orb.CanCollide = false
orb.CanQuery = false
orb.CanTouch = false
orb.CastShadow = false
local core = orb:Clone()
core.Name = "WaterOrbCore"
core.Size = Vector3.new(0.3, 0.3, 0.3)
core.Material = Enum.Material.Neon
core.Color = Color3.fromRGB(200, 240, 255)

local shown = false
RunService:BindToRenderStep("WaterOrbView", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local camera = workspace.CurrentCamera
	local tool = heldItem()
	local show = camera ~= nil and tool ~= nil and Config.Camera.FirstPerson
	if show ~= shown then
		shown = show
		orb.Parent = if show then camera else nil
		core.Parent = if show then camera else nil
		orb.Transparency = if show then 0.35 else 1
		core.Transparency = if show then 0.5 else 1
	end
	if tool then
		-- Hide the one in your character's hand from your own view.
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if Config.Camera.FirstPerson then 1 else 0
			end
		end
	end
	if not show or not camera then
		return
	end
	local t = os.clock()
	throwKick = math.max(0, throwKick - dt * 5)
	-- Floats in the lower right, bobbing and wobbling, and flicks forward on a throw.
	local position = CFrame.new(0.75 - throwKick * 0.3, -0.6 + math.sin(t * 2.2) * 0.04 + throwKick * 0.2, -1.6 - throwKick * 0.9)
	local spin = CFrame.Angles(t * 1.3, t * 2.1, t * 0.7)
	orb.CFrame = camera.CFrame * position * spin
	local wobble = 1 + math.sin(t * 7) * 0.06
	orb.Size = Vector3.new(0.55 * wobble, 0.55 * wobble, 0.55 * wobble) * (1 - throwKick * 0.5)
	core.CFrame = orb.CFrame
end)
