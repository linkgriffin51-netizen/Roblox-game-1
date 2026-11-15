-- Hold Shift (or L2 on a controller) to sprint.
-- Press C (or Circle / B on a controller) to crouch or stand back up.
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

local SPRINT_KEYS = {
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
	[Enum.KeyCode.ButtonL2] = true, -- left trigger
}
local CROUCH_KEYS = {
	[Enum.KeyCode.C] = true,
	[Enum.KeyCode.ButtonB] = true, -- Circle on PlayStation, B on Xbox
}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return -- typing in chat, or using a menu
	end
	if SPRINT_KEYS[input.KeyCode] then
		sprinting = true
		refreshSpeed()
	elseif CROUCH_KEYS[input.KeyCode] then
		setCrouched(not crouched)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if SPRINT_KEYS[input.KeyCode] then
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
