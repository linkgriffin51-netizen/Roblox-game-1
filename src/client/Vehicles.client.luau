-- Hides the van "Drive" prompt while you're holding a tool or already driving,
-- so the Square button reloads instead of getting you into a van.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer

while true do
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local canEnter = character ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and humanoid.SeatPart == nil
		and character:FindFirstChildOfClass("Tool") == nil
	for _, prompt in CollectionService:GetTagged("DrivePrompt") do
		if prompt:IsA("ProximityPrompt") then
			prompt.Enabled = canEnter
		end
	end
	task.wait(0.2)
end
