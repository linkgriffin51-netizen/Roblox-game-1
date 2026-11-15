-- Plays the custom walk cycles on every classic (R6) character you can see.
-- The animations are raw keyframes, so instead of asking Roblox to play them
-- we move the joints ourselves each frame, on top of the normal animations.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local KeyframeAnimation = require(ReplicatedStorage.Shared.KeyframeAnimation)

local cfg = Config.Movement
local BLEND_TIME = 0.15 -- seconds to fade the walk in and out

local clips: { [string]: KeyframeAnimation.Clip } = {}
for _, sequence in ReplicatedStorage:WaitForChild("Animations"):GetChildren() do
	if sequence:IsA("KeyframeSequence") then
		clips[sequence.Name] = KeyframeAnimation.load(sequence)
	end
end

type State = { motors: { [string]: Motor6D }, phase: number, weight: number }
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local AIRBORNE = {
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Dead] = true,
	[Enum.HumanoidStateType.Physics] = true,
}

local function getState(character: Model): State
	local state = states[character]
	if not state then
		state = { motors = {}, phase = 0, weight = 0 }
		states[character] = state
	end
	if next(state.motors) == nil then
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("Motor6D") and descendant.Part1 then
				state.motors[descendant.Part1.Name] = descendant
			end
		end
	end
	return state
end

local function update(character: Model, dt: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end
	local state = getState(character)

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local moving = humanoid.Health > 0
		and speed > 1.5
		and math.abs(velocity.Y) < 12
		and humanoid.SeatPart == nil
		and not AIRBORNE[humanoid:GetState()]

	local step = dt / BLEND_TIME
	state.weight = if moving then math.min(1, state.weight + step) else math.max(0, state.weight - step)
	if state.weight <= 0 then
		return -- standing still: Roblox's own idle animation is fine
	end

	local sprinting = speed > (cfg.WalkSpeed + cfg.SprintSpeed) / 2
	local clip = clips[if sprinting then cfg.SprintAnimation else cfg.WalkAnimation]
	if not clip or clip.length <= 0 then
		return
	end

	-- Step faster when moving faster, slower when crouch-walking.
	local baseSpeed = if sprinting then cfg.SprintSpeed else cfg.WalkSpeed
	local rate = math.clamp(speed / baseSpeed, 0.4, 1.6) * (if sprinting then cfg.SprintAnimationSpeed else cfg.WalkAnimationSpeed)
	state.phase = (state.phase + dt * rate / clip.length) % 1
	local time = state.phase * clip.length

	local holdingTool = character:FindFirstChildOfClass("Tool") ~= nil
	for partName, motor in state.motors do
		-- Leave the arm that's holding something (like the coffee) alone.
		if not (holdingTool and partName == "Right Arm") then
			local pose = KeyframeAnimation.sample(clip, partName, time)
			if pose then
				motor.Transform = motor.Transform:Lerp(pose, state.weight)
			end
		end
	end
end

-- Taking a sip: raise the cup arm up toward the face.
local DRINK_RAISE = math.rad(50)
local drinkBlend: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function updateDrinking(character: Model, dt: number)
	local target = if character:GetAttribute("Drinking") then 1 else 0
	local blend = drinkBlend[character] or 0
	blend += (target - blend) * math.min(1, dt * 8)
	drinkBlend[character] = blend
	if blend < 0.01 then
		return
	end
	local motor = getState(character).motors["Right Arm"]
	if motor then
		motor.Transform = motor.Transform * CFrame.Angles(0, 0, DRINK_RAISE * blend)
	end
end

-- Stepped runs right after Roblox applies its own animations, so our pose wins.
RunService.Stepped:Connect(function(_, dt)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character.Parent then
			update(character, dt)
			updateDrinking(character, dt)
		end
	end
end)
