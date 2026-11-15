-- Sprinting and crouching.
--   Phone / tablet: tap the on-screen Run and Crouch buttons (both are on/off switches).
--   Keyboard: hold Shift to sprint, press C to crouch or stand back up.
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
}
local CROUCH_KEYS = {
	[Enum.KeyCode.C] = true,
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

-------------------------------------------------------------------------------
-- Touch buttons (only shown on phones and tablets)
-------------------------------------------------------------------------------
local sprintButton: TextButton? = nil
local crouchButton: TextButton? = nil
local ON_COLOR = Color3.fromRGB(255, 255, 255)
local OFF_COLOR = Color3.fromRGB(40, 44, 52)

local function refreshButtons()
	for button, on in { [sprintButton :: any] = sprinting, [crouchButton :: any] = crouched } do
		button.BackgroundColor3 = if on then ON_COLOR else OFF_COLOR
		button.BackgroundTransparency = if on then 0.25 else 0.5
		button.TextColor3 = if on then Color3.fromRGB(40, 44, 52) else Color3.new(1, 1, 1)
	end
end

if UserInputService.TouchEnabled then
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchControls"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Roblox's jump button sits in the bottom-right corner and is bigger on
	-- tablets, so our buttons are placed around it for each screen size.
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(800, 400)
	local isPhone = math.min(viewport.X, viewport.Y) < 500
	local size = if isPhone then 58 else 80

	local function makeButton(text: string, position: UDim2): TextButton
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = position
		button.Size = UDim2.fromOffset(size, size)
		button.Text = text
		button.Font = Enum.Font.GothamMedium
		button.TextSize = if isPhone then 13 else 16
		button.AutoButtonColor = false
		button.BorderSizePixel = 0
		button.Active = true -- so touching it doesn't also turn the camera
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = button
		button.Parent = gui
		return button
	end

	-- Run goes above the jump button, Crouch to its left.
	local run = makeButton("Run", if isPhone then UDim2.new(1, -31, 1, -100) else UDim2.new(1, -70, 1, -225))
	local crouch = makeButton("Crouch", if isPhone then UDim2.new(1, -105, 1, -26) else UDim2.new(1, -185, 1, -100))
	sprintButton, crouchButton = run, crouch

	run.Activated:Connect(function()
		sprinting = not sprinting
		refreshSpeed()
		refreshButtons()
	end)
	crouch.Activated:Connect(function()
		setCrouched(not crouched)
		refreshButtons()
	end)
	refreshButtons()

	-- Running switches itself off when you stop moving, so you don't have to tap it again.
	task.spawn(function()
		local stillFor = 0
		while true do
			local _, humanoid = getHumanoid()
			if sprinting and humanoid and humanoid.MoveDirection.Magnitude < 0.1 then
				stillFor += 0.1
				if stillFor > 0.4 then
					sprinting = false
					refreshSpeed()
					refreshButtons()
				end
			else
				stillFor = 0
			end
			task.wait(0.1)
		end
	end)
end

local function onCharacterAdded(character: Model)
	crouched = false
	sprinting = false
	if sprintButton then
		refreshButtons()
	end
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
