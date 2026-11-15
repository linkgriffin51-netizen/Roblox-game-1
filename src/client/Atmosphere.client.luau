-- Gives each world its own light, colour and fog, shows the world's name when
-- you arrive, and fades the screen to white while you pass through a doorway.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Worlds = require(ReplicatedStorage.Shared.Worlds)
local TravelEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Travel")

local player = Players.LocalPlayer

-- Nothing can hurt you here, so hide Roblox's health bar.
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end) then
			break
		end
		task.wait(0.5)
	end
end)

-------------------------------------------------------------------------------
-- Picture effects (only on your screen)
-------------------------------------------------------------------------------
local function effect(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local instance = Instance.new(className)
	instance.Name = name
	instance.Parent = Lighting
	return instance
end
local colorCorrection = effect("ColorCorrectionEffect", "DreamColor")
local bloom = effect("BloomEffect", "DreamBloom")
bloom.Size = 30
bloom.Threshold = 0.9
-- Roblox's Atmosphere overrides fog settings, so remove any that came with the place.
for _, child in Lighting:GetChildren() do
	if child:IsA("Atmosphere") then
		child:Destroy()
	end
end

local function applyTheme(theme: Worlds.Theme, seconds: number)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(Lighting, info, {
		ClockTime = theme.ClockTime,
		Brightness = theme.Brightness,
		Ambient = theme.Ambient,
		OutdoorAmbient = theme.OutdoorAmbient,
		FogColor = theme.FogColor,
		FogStart = theme.FogStart,
		FogEnd = theme.FogEnd,
	}):Play()
	TweenService:Create(colorCorrection, info, {
		TintColor = theme.Tint,
		Saturation = theme.Saturation,
		Contrast = theme.Contrast,
	}):Play()
	TweenService:Create(bloom, info, { Intensity = theme.Bloom }):Play()
end

-------------------------------------------------------------------------------
-- On-screen text and the white fade
-------------------------------------------------------------------------------
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Dream"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 10
screenGui.Parent = player:WaitForChild("PlayerGui")

local fade = Instance.new("Frame")
fade.Size = UDim2.fromScale(1, 1)
fade.BackgroundColor3 = Color3.new(1, 1, 1)
fade.BackgroundTransparency = 1
fade.BorderSizePixel = 0
fade.Parent = screenGui

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.42)
title.Size = UDim2.new(1, 0, 0, 60)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Garamond
title.TextSize = 54
title.TextColor3 = Color3.new(1, 1, 1)
title.TextStrokeColor3 = Color3.fromRGB(90, 110, 140)
title.TextTransparency = 1
title.TextStrokeTransparency = 1
title.Text = ""
title.ZIndex = 2
title.Parent = screenGui

local subtitle = Instance.new("TextLabel")
subtitle.AnchorPoint = Vector2.new(0.5, 0.5)
subtitle.Position = UDim2.fromScale(0.5, 0.5)
subtitle.Size = UDim2.new(1, 0, 0, 30)
subtitle.BackgroundTransparency = 1
subtitle.Font = Enum.Font.Garamond
subtitle.TextSize = 24
subtitle.TextColor3 = Color3.new(1, 1, 1)
subtitle.TextStrokeColor3 = Color3.fromRGB(90, 110, 140)
subtitle.TextTransparency = 1
subtitle.TextStrokeTransparency = 1
subtitle.Text = ""
subtitle.ZIndex = 2
subtitle.Parent = screenGui

local titleVersion = 0
local function showTitle(world: Worlds.World)
	titleVersion += 1
	local myVersion = titleVersion
	title.Text = world.Title
	subtitle.Text = world.Subtitle
	local fadeIn = TweenInfo.new(1.5, Enum.EasingStyle.Sine)
	local fadeOut = TweenInfo.new(2.5, Enum.EasingStyle.Sine)
	for _, label in { title, subtitle } do
		TweenService:Create(label, fadeIn, { TextTransparency = 0, TextStrokeTransparency = 0.6 }):Play()
	end
	task.delay(5, function()
		if titleVersion == myVersion then
			for _, label in { title, subtitle } do
				TweenService:Create(label, fadeOut, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
	end)
end

-- Stepping through a doorway: fade to white, then back once we've arrived.
TravelEvent.OnClientEvent:Connect(function()
	TweenService:Create(fade, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
	task.wait(1.1)
	TweenService:Create(fade, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
end)

-------------------------------------------------------------------------------
-- Notice which world we're in
-------------------------------------------------------------------------------
local currentWorld: Worlds.World? = nil
while true do
	local camera = workspace.CurrentCamera
	local character = player.Character
	if camera and character and character:FindFirstChild("HumanoidRootPart") then
		local world = Worlds.nearest(camera.CFrame.Position)
		if world ~= currentWorld then
			-- The very first time, switch instantly; after that, blend.
			applyTheme(world.Theme, if currentWorld then 1.2 else 0)
			currentWorld = world
			showTitle(world)
		end
	end
	task.wait(0.2)
end
