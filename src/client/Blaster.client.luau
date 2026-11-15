-- Player-side blaster controls: click to shoot, R to reload, ammo counter on screen.
-- The server checks every shot, so this script only sends where you aimed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireEvent = Remotes:WaitForChild("Fire")
local ReloadEvent = Remotes:WaitForChild("Reload")

local cfg = Config.Blaster
local player = Players.LocalPlayer
local mouse = player:GetMouse()

-- Ammo counter in the bottom-right corner.
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BlasterHud"
screenGui.ResetOnSpawn = false
screenGui.Enabled = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local ammoLabel = Instance.new("TextLabel")
ammoLabel.AnchorPoint = Vector2.new(1, 1)
ammoLabel.Position = UDim2.new(1, -30, 1, -30)
ammoLabel.Size = UDim2.fromOffset(220, 60)
ammoLabel.BackgroundTransparency = 1
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextScaled = true
ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
ammoLabel.TextColor3 = Color3.new(1, 1, 1)
ammoLabel.TextStrokeTransparency = 0.3
ammoLabel.Parent = screenGui

local equippedTool: Tool? = nil
local hookedTools = setmetatable({}, { __mode = "k" }) :: { [Tool]: boolean }

local function updateAmmo()
	if not equippedTool then
		return
	end
	if equippedTool:GetAttribute("Reloading") then
		ammoLabel.Text = "Reloading..."
		ammoLabel.TextColor3 = Color3.fromRGB(255, 200, 80)
	else
		local ammo = equippedTool:GetAttribute("Ammo") or 0
		ammoLabel.Text = ammo .. " / " .. cfg.MagSize
		ammoLabel.TextColor3 = if ammo == 0 then Color3.fromRGB(255, 80, 80) else Color3.new(1, 1, 1)
	end
end

local function hookTool(child: Instance)
	if not child:IsA("Tool") or child.Name ~= cfg.ToolName or hookedTools[child] then
		return
	end
	local tool = child :: Tool
	hookedTools[tool] = true

	tool.Activated:Connect(function()
		FireEvent:FireServer(mouse.Hit.Position)
	end)
	tool.Equipped:Connect(function()
		equippedTool = tool
		mouse.Icon = "rbxasset://textures/GunCursor.png"
		screenGui.Enabled = true
		updateAmmo()
	end)
	tool.Unequipped:Connect(function()
		if equippedTool == tool then
			equippedTool = nil
		end
		mouse.Icon = ""
		screenGui.Enabled = false
	end)
	tool:GetAttributeChangedSignal("Ammo"):Connect(updateAmmo)
	tool:GetAttributeChangedSignal("Reloading"):Connect(updateAmmo)
end

local function onCharacterAdded(character: Model)
	mouse.TargetFilter = character -- don't aim at yourself
	equippedTool = nil
	mouse.Icon = ""
	screenGui.Enabled = false

	local backpack = player:WaitForChild("Backpack")
	backpack.ChildAdded:Connect(hookTool)
	for _, child in backpack:GetChildren() do
		hookTool(child)
	end
	character.ChildAdded:Connect(hookTool)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.R and equippedTool then
		ReloadEvent:FireServer()
	end
end)
