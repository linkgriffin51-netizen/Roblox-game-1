-- Shows a small line of text about whether the sofa loaded, for a while after the
-- menu closes. (A way to see what happened without opening the Output window.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "SofaStatus"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0, 1)
label.Position = UDim2.new(0, 8, 1, -8)
label.Size = UDim2.new(0.8, 0, 0, 36)
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.BackgroundTransparency = 0.5
label.TextColor3 = Color3.new(1, 1, 1)
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextScaled = true
label.Font = Enum.Font.Gotham
label.Visible = false
label.Parent = gui

local shownAt = 0
local function refresh()
	local text = ReplicatedStorage:GetAttribute("SofaStatus")
	if text and not player:GetAttribute("InMenu") then
		label.Text = "Sofa: " .. tostring(text)
		label.Visible = true
		shownAt = os.clock()
		local mine = shownAt
		task.delay(30, function()
			if shownAt == mine then
				label.Visible = false
			end
		end)
	end
end
ReplicatedStorage:GetAttributeChangedSignal("SofaStatus"):Connect(refresh)
player:GetAttributeChangedSignal("InMenu"):Connect(refresh)
refresh()
