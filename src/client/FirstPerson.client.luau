-- First-person view: the camera bobs up and down as you walk (more when
-- sprinting, less when crouched).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local cfg = Config.Camera
local player = Players.LocalPlayer

local bobPhase = 0
local bobAmount = 0

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not camera or not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	camera.FieldOfView = cfg.FieldOfView
	if cfg.FirstPerson then
		UserInputService.MouseIconEnabled = false -- no cursor in the middle of the view
	end

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air and humanoid.SeatPart == nil and humanoid.Health > 0
	local target = if grounded and speed > 1 then math.clamp(speed / Config.Movement.WalkSpeed, 0, 1.7) else 0
	bobAmount += (target - bobAmount) * math.min(1, dt * 8)
	bobPhase = (bobPhase + dt * speed * cfg.BobFrequency) % (math.pi * 2)

	-- One dip per footstep, and a gentle side-to-side sway over two steps.
	-- (Only moves the camera, never turns it.)
	local dip = (math.abs(math.sin(bobPhase)) - 0.5) * cfg.BobHeight * bobAmount
	local side = math.cos(bobPhase) * cfg.BobSway * bobAmount
	camera.CFrame = camera.CFrame * CFrame.new(side, dip, 0)
end

-- Runs right after Roblox positions the camera each frame.
RunService:BindToRenderStep("FirstPersonView", Enum.RenderPriority.Camera.Value + 1, update)
