-- Starts the water engine on this device: moving lake surfaces, the fountain,
-- the pouring spout and thrown water. See src/shared/Water/init.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Water = require(ReplicatedStorage.Shared.Water)

local player = Players.LocalPlayer

-- If Roblox won't let the engine build its smooth water, it draws simple water
-- instead. Tell the game's owner why (on screen, since phones have no Output).
local function isOwner(): boolean
	if RunService:IsStudio() then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

local function showNotice(reason: string)
	if not isOwner() then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "WaterNotice"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	local box = Instance.new("TextLabel")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 8)
	box.Size = UDim2.new(0.8, 0, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = Color3.fromRGB(10, 60, 130)
	box.BackgroundTransparency = 0.2
	box.TextColor3 = Color3.new(1, 1, 1)
	box.TextWrapped = true
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 14
	box.Text = "Only you can see this: water is in simple mode because Roblox wouldn't make water meshes ("
		.. reason
		.. "). For the full water, turn on 'Enable Mesh / Image APIs' in the Creator Dashboard (your experience's settings), then republish."
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	padding.Parent = box
	box.Parent = gui
	-- Wait until the start menu has gone, show it for a while, then fade.
	while player:GetAttribute("InMenu") == true do
		task.wait(0.5)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	task.wait(15)
	local fade = TweenService:Create(box, TweenInfo.new(1.5), { BackgroundTransparency = 1, TextTransparency = 1 })
	fade:Play()
	fade.Completed:Wait()
	gui:Destroy()
end

Water.onFallback(showNotice)
Water.Settings.Quality = Config.Water.Quality
Water.start()
