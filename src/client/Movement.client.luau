-- Hold Shift to sprint. Press C to crouch or stand back up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Crouch = require(ReplicatedStorage.Shared.Crouch)
local CrouchEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Crouch")

local cfg = Config.Movement
local player = Players.LocalPlayer

local sprinting = false
local crouched = false

local function getHumanoid(): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		return character, humanoid
	end
	return nil, nil
end

local function refreshSpeed()
	local _, humanoid = getHumanoid()
	if not humanoid then
		return
	end
	if crouched then
		humanoid.WalkSpeed = cfg.CrouchSpeed
	elseif sprinting then
		humanoid.WalkSpeed = cfg.SprintSpeed
	else
		humanoid.WalkSpeed = cfg.WalkSpeed
	end
end

local function setCrouched(value: boolean)
	local character, humanoid = getHumanoid()
	if not character or not humanoid or not Crouch.isSupported(character) then
		return
	end
	crouched = value
	Crouch.apply(character, crouched, cfg.CrouchDrop) -- instant for you
	CrouchEvent:FireServer(crouched) -- so everyone else sees it
	humanoid.CameraOffset = if crouched then Vector3.new(0, -cfg.CrouchDrop, 0) else Vector3.zero
	refreshSpeed()
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return -- typing in chat
	end
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		sprinting = true
		refreshSpeed()
	elseif input.KeyCode == Enum.KeyCode.C then
		setCrouched(not crouched)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		sprinting = false
		refreshSpeed()
	end
end)

local function onCharacterAdded(character: Model)
	crouched = false
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		Crouch.remember(character)
		refreshSpeed()
	end
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end
