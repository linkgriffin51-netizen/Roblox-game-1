-- First-person view:
--   * a copy of the item in your hand, drawn in front of the camera so you can see it
--   * the view bobs up and down as you walk (more when sprinting, less when crouched)
--   * the gun sways when you turn, kicks when you shoot, and tilts down while reloading
-- Other players still see the real item in your character's hand.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local cfg = Config.Camera
if not cfg.FirstPerson then
	return
end

local player = Players.LocalPlayer

-- Where each item sits on screen: right, down, forward (negative = in front).
local HOLD_OFFSETS: { [string]: CFrame } = {
	[Config.Rifle.ToolName] = CFrame.new(0.75, -0.75, -2.0),
	[Config.Grapple.ToolName] = CFrame.new(0.7, -0.7, -1.4),
	[Config.MedKit.ToolName] = CFrame.new(0.55, -0.8, -1.5),
}
local DEFAULT_OFFSET = CFrame.new(0.7, -0.7, -1.5)

type ViewPart = { part: BasePart, offset: CFrame }
local viewModel: Model? = nil
local viewParts: { ViewPart } = {}
local viewTool: Tool? = nil

local bobPhase = 0
local bobAmount = 0
local sway = CFrame.identity
local lastCameraRotation: CFrame? = nil
local reloadBlend = 0

local function setLocalTransparency(tool: Tool, value: number)
	for _, descendant in tool:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = value
		end
	end
end

local function clearViewModel()
	if viewTool and viewTool.Parent then
		setLocalTransparency(viewTool, 0)
	end
	if viewModel then
		viewModel:Destroy()
	end
	viewModel = nil
	viewParts = {}
	viewTool = nil
end

-- Copy the look of the tool (parts only, no scripts or welds) into a model we move ourselves.
local function buildViewModel(tool: Tool)
	clearViewModel()
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "ViewModel"
	for _, original in tool:GetDescendants() do
		if original:IsA("BasePart") then
			local copy = original:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false -- so aiming rays go straight through it
			copy.CanTouch = false
			copy.CastShadow = false
			copy.Massless = true
			copy.Parent = model
			table.insert(viewParts, { part = copy, offset = handle.CFrame:ToObjectSpace(original.CFrame) })
		end
	end
	model.Parent = workspace.CurrentCamera -- only you can see things inside the camera
	viewModel = model
	viewTool = tool
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not camera or not character or not humanoid or not root or not root:IsA("BasePart") then
		clearViewModel()
		return
	end
	camera.FieldOfView = cfg.FieldOfView
	UserInputService.MouseIconEnabled = false -- the HUD draws its own crosshair

	---------------------------------------------------------------------------
	-- Walking bob
	---------------------------------------------------------------------------
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air and humanoid.SeatPart == nil and humanoid.Health > 0
	local target = if grounded and speed > 1 then math.clamp(speed / Config.Movement.WalkSpeed, 0, 1.7) else 0
	bobAmount += (target - bobAmount) * math.min(1, dt * 8)
	bobPhase = (bobPhase + dt * speed * cfg.BobFrequency) % (math.pi * 2)

	-- One dip per footstep, and a gentle side-to-side sway over two steps.
	local dip = (math.abs(math.sin(bobPhase)) - 0.5) * cfg.BobHeight * bobAmount
	local side = math.cos(bobPhase) * cfg.BobSway * bobAmount
	-- (Only moves the camera, never turns it, so it can't mess with your aim.)
	camera.CFrame = camera.CFrame * CFrame.new(side, dip, 0)

	---------------------------------------------------------------------------
	-- Item in your hand
	---------------------------------------------------------------------------
	local tool = character:FindFirstChildOfClass("Tool")
	if humanoid.Health <= 0 or not tool then
		clearViewModel()
		lastCameraRotation = camera.CFrame.Rotation
		return
	end
	if tool ~= viewTool then
		buildViewModel(tool)
	end
	setLocalTransparency(tool, 1) -- hide the real one from your own view

	-- Sway: the gun lags slightly behind when you turn.
	local rotation = camera.CFrame.Rotation
	if lastCameraRotation then
		local turned = lastCameraRotation:ToObjectSpace(rotation)
		local pitch, yaw = turned:ToOrientation()
		local limit = 0.12
		local targetSway = CFrame.Angles(
			math.clamp(-pitch * cfg.GunSway, -limit, limit),
			math.clamp(-yaw * cfg.GunSway, -limit, limit),
			0
		)
		sway = sway:Lerp(targetSway, math.min(1, dt * 10))
	end
	lastCameraRotation = rotation

	-- Kick back for a moment after each shot.
	local sinceShot = os.clock() - (player:GetAttribute("LastShotAt") or 0)
	local kick = if sinceShot < 0.08 then 1 - sinceShot / 0.08 else 0
	local kickOffset = CFrame.new(0, 0, 0.15 * kick) * CFrame.Angles(0.05 * kick, 0, 0)

	-- Tilt down while reloading.
	local reloading = tool:GetAttribute("Reloading") == true
	reloadBlend += ((if reloading then 1 else 0) - reloadBlend) * math.min(1, dt * 10)
	local reloadOffset = CFrame.new(0, -0.25 * reloadBlend, 0) * CFrame.Angles(-0.6 * reloadBlend, 0.35 * reloadBlend, 0)

	-- The gun bobs a little on top of the view's bob.
	local gunBob = CFrame.new(side * cfg.GunBob, dip * cfg.GunBob, 0)

	local hold = HOLD_OFFSETS[tool.Name] or DEFAULT_OFFSET
	local base = camera.CFrame * hold * gunBob * sway * reloadOffset * kickOffset
	for _, entry in viewParts do
		entry.part.CFrame = base * entry.offset
	end
end

-- Runs right after Roblox positions the camera each frame.
RunService:BindToRenderStep("FirstPersonView", Enum.RenderPriority.Camera.Value + 1, update)

-- Your own aura gets in the way in first person, so hide it for you only.
-- (Everyone else still sees it.)
local function hideOwnAura(character: Model)
	local function check(descendant: Instance)
		if descendant:GetAttribute("FromAura") then
			if descendant:IsA("ParticleEmitter") or descendant:IsA("Beam") or descendant:IsA("Light") then
				descendant.Enabled = false
			end
			for _, inner in descendant:GetDescendants() do
				if inner:IsA("ParticleEmitter") or inner:IsA("Beam") or inner:IsA("Light") then
					inner.Enabled = false
				end
			end
		end
	end
	character.DescendantAdded:Connect(check)
	for _, descendant in character:GetDescendants() do
		check(descendant)
	end
end

player.CharacterAdded:Connect(function(character)
	clearViewModel()
	hideOwnAura(character)
end)
if player.Character then
	hideOwnAura(player.Character)
end
