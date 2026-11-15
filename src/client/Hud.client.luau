-- On-screen display: health bar (bottom left), ammo / tool status (bottom
-- right), and a controls reminder that fades away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)
local player = Players.LocalPlayer

-- Hide Roblox's own health bar; we draw our own.
task.spawn(function()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Hud"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.Parent = player:WaitForChild("PlayerGui")

-- Health bar
local healthBack = Instance.new("Frame")
healthBack.AnchorPoint = Vector2.new(0, 1)
healthBack.Position = UDim2.new(0, 24, 1, -24)
healthBack.Size = UDim2.fromOffset(280, 30)
healthBack.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
healthBack.BackgroundTransparency = 0.2
healthBack.BorderSizePixel = 0
healthBack.Parent = screenGui

local healthFill = Instance.new("Frame")
healthFill.Position = UDim2.fromOffset(3, 3)
healthFill.Size = UDim2.new(1, -6, 1, -6)
healthFill.BackgroundColor3 = Color3.fromRGB(70, 200, 90)
healthFill.BorderSizePixel = 0
healthFill.Parent = healthBack

local healthText = Instance.new("TextLabel")
healthText.Size = UDim2.fromScale(1, 1)
healthText.BackgroundTransparency = 1
healthText.Font = Enum.Font.GothamBold
healthText.TextSize = 16
healthText.TextColor3 = Color3.new(1, 1, 1)
healthText.TextStrokeTransparency = 0.5
healthText.ZIndex = 2
healthText.Parent = healthBack

-- Ammo / tool status
local statusLabel = Instance.new("TextLabel")
statusLabel.AnchorPoint = Vector2.new(1, 1)
statusLabel.Position = UDim2.new(1, -30, 1, -24)
statusLabel.Size = UDim2.fromOffset(260, 44)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.GothamBold
statusLabel.TextSize = 30
statusLabel.TextXAlignment = Enum.TextXAlignment.Right
statusLabel.TextColor3 = Color3.new(1, 1, 1)
statusLabel.TextStrokeTransparency = 0.3
statusLabel.Text = ""
statusLabel.Parent = screenGui

-- Controls reminder
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.new(0.5, 0, 0, 12)
hint.Size = UDim2.fromOffset(760, 26)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamMedium
hint.TextSize = 16
hint.TextColor3 = Color3.new(1, 1, 1)
hint.TextStrokeTransparency = 0.5
hint.Text = "Shift: sprint   C: crouch   1 / 2 / 3: rifle, grapple, med kit   R: reload   Space: let go of grapple"
hint.Parent = screenGui
task.delay(20, function()
	for step = 1, 20 do
		hint.TextTransparency = step / 20
		hint.TextStrokeTransparency = 0.5 + step / 40
		task.wait(0.05)
	end
	hint.Visible = false
end)

local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 80, 80)
local AMBER = Color3.fromRGB(255, 200, 80)

RunService.RenderStepped:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	-- Health
	local health = if humanoid then math.max(0, humanoid.Health) else 0
	local maxHealth = if humanoid then humanoid.MaxHealth else Config.Player.MaxHealth
	local fraction = math.clamp(health / maxHealth, 0, 1)
	healthFill.Size = UDim2.new(fraction, -6 * fraction, 1, -6)
	healthFill.BackgroundColor3 = Color3.fromRGB(220, 60, 50):Lerp(Color3.fromRGB(70, 200, 90), fraction)
	healthText.Text = math.ceil(health) .. " / " .. math.floor(maxHealth)

	-- Whatever is in your hand
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not tool then
		statusLabel.Text = ""
	elseif tool.Name == Config.Rifle.ToolName then
		if tool:GetAttribute("Reloading") then
			statusLabel.Text = "Reloading..."
			statusLabel.TextColor3 = AMBER
		else
			local ammo = tool:GetAttribute("Ammo") or 0
			statusLabel.Text = ammo .. " / " .. Config.Rifle.MagSize
			statusLabel.TextColor3 = if ammo == 0 then RED else WHITE
		end
	elseif tool.Name == Config.Grapple.ToolName then
		local wait = (player:GetAttribute("GrappleReadyAt") or 0) - os.clock()
		if wait > 0 then
			statusLabel.Text = string.format("Grapple %.1fs", wait)
			statusLabel.TextColor3 = AMBER
		else
			statusLabel.Text = "Grapple ready"
			statusLabel.TextColor3 = WHITE
		end
	elseif tool.Name == Config.MedKit.ToolName then
		statusLabel.Text = "Med Kit: click to heal"
		statusLabel.TextColor3 = WHITE
	else
		statusLabel.Text = tool.Name
		statusLabel.TextColor3 = WHITE
	end
end)
