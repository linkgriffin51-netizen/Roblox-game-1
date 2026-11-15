-- Plays the custom walk cycles on every classic (R6) character you can see,
-- players and enemies alike.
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

-- Arm held out in front, for characters without Roblox's normal animations (enemies).
local HOLD_ARM = CFrame.Angles(0, 0, math.rad(90))

local function update(character: Model, dt: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end
	local state = getState(character)
	-- Players have Roblox's "Animate" script underneath ours; enemies don't,
	-- so for them we set every joint ourselves, starting from a plain standing pose.
	local hasBaseAnimations = character:FindFirstChild("Animate") ~= nil
	local holdingTool = character:FindFirstChildOfClass("Tool") ~= nil

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local moving = humanoid.Health > 0
		and speed > 1.5
		and math.abs(velocity.Y) < 12
		and humanoid.SeatPart == nil
		and not AIRBORNE[humanoid:GetState()]

	local step = dt / BLEND_TIME
	state.weight = if moving then math.min(1, state.weight + step) else math.max(0, state.weight - step)

	local sprinting = speed > (cfg.WalkSpeed + cfg.SprintSpeed) / 2
	local clip = clips[if sprinting then cfg.SprintAnimation else cfg.WalkAnimation]
	local time = 0
	if clip and clip.length > 0 and state.weight > 0 then
		-- Step faster when moving faster, slower when crouch-walking.
		local baseSpeed = if sprinting then cfg.SprintSpeed else cfg.WalkSpeed
		local rate = math.clamp(speed / baseSpeed, 0.4, 1.6) * (if sprinting then cfg.SprintAnimationSpeed else cfg.WalkAnimationSpeed)
		state.phase = (state.phase + dt * rate / clip.length) % 1
		time = state.phase * clip.length
	end

	if hasBaseAnimations and state.weight <= 0 then
		return -- standing still: Roblox's own idle animation is fine
	end

	for partName, motor in state.motors do
		if partName == "Right Arm" and holdingTool then
			if not hasBaseAnimations and humanoid.Health > 0 then
				motor.Transform = HOLD_ARM
			end
			-- (players: Roblox already holds the arm out)
		else
			local base = if hasBaseAnimations then motor.Transform else CFrame.identity
			local pose = if clip and state.weight > 0 then KeyframeAnimation.sample(clip, partName, time) else nil
			motor.Transform = if pose then base:Lerp(pose, state.weight) else base
		end
	end
end

-- Stepped runs right after Roblox applies its own animations, so our pose wins.
RunService.Stepped:Connect(function(_, dt)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character.Parent then
			update(character, dt)
		end
	end
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		for _, enemy in enemies:GetChildren() do
			if enemy:IsA("Model") then
				update(enemy, dt)
			end
		end
	end
end)
