-- Clears out Workspace, then builds the map.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapBuilder = require(script.Parent.MapBuilder)

-- Workspace is treated as a place to look at assets while editing.
-- Nothing left there makes it into the running game, except the "Keep" folder.
if Config.Workspace.CleanOnStart then
	for _, child in workspace:GetChildren() do
		local isCharacter = Players:GetPlayerFromCharacter(child) ~= nil
		local keep = child:IsA("Terrain") or child:IsA("Camera") or child.Name == Config.Workspace.KeepFolderName or isCharacter
		if not keep then
			-- Switch off any scripts first so nothing inside keeps running.
			for _, descendant in child:GetDescendants() do
				if descendant:IsA("BaseScript") then
					descendant.Enabled = false
				end
			end
			child:Destroy()
		end
	end
end

local map = Instance.new("Folder")
map.Name = "GeneratedMap"
map.Parent = workspace

local info = MapBuilder.build(map)

for _, pad in map:GetChildren() do
	if pad:IsA("SpawnLocation") then
		pad.Duration = Config.Player.SpawnProtection
	end
end

-- Share the dummy positions with the Dummies script.
local spots = Instance.new("Folder")
spots.Name = "DummySpots"
for _, position in info.dummySpots do
	local value = Instance.new("Vector3Value")
	value.Value = position
	value.Parent = spots
end
spots.Parent = map

-- Tell the other scripts the map is ready.
map:SetAttribute("Built", true)
