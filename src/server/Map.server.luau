-- Clears out Workspace, builds the setting (a gray platform in the sky), and
-- brings players back to it if they fall off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Worlds = require(ReplicatedStorage.Shared.Worlds)
local Kit = require(script.Parent.worlds.Kit)
local AssetLoader = require(script.Parent.AssetLoader)
local TravelEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Travel")

-- The 3D inventory orb is loaded by its Toolbox ID. A copy left in Workspace (or
-- one in the place) is rescued here, before Workspace is cleared.
AssetLoader.startOrb()
local orbModel = Kit.findImported({ workspace }, "inventoryorb")
if orbModel and orbModel.Parent == workspace then
	orbModel.Parent = ReplicatedStorage
end

-- Workspace is treated as a place to look at assets while editing.
-- Nothing left there makes it into the running game, except the "Keep" folder.
if Config.Workspace.CleanOnStart then
	for _, child in workspace:GetChildren() do
		local isCharacter = Players:GetPlayerFromCharacter(child) ~= nil
		-- Keep: terrain, the camera, the Keep folder, characters, and anything our
		-- own scripts made at start-up (marked "Runtime"; scripts start in any order).
		local keep = child:IsA("Terrain")
			or child:IsA("Camera")
			or child.Name == Config.Workspace.KeepFolderName
			or isCharacter
			or child:GetAttribute("Runtime") == true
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
	workspace.Terrain:Clear()
end

local map = Instance.new("Folder")
map.Name = "GeneratedMap"
map.Parent = workspace

-- Soft clouds in the sky.
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Cover = 0.62
clouds.Density = 0.6
clouds.Color = Color3.fromRGB(255, 255, 255)
clouds.Parent = workspace.Terrain

-------------------------------------------------------------------------------
-- Build the platform
-------------------------------------------------------------------------------
type WorldInfo = { arrival: CFrame }
local built: { [string]: WorldInfo } = {}
for _, world in Worlds.List do
	local build = require(script.Parent.worlds:FindFirstChild(world.Name))
	built[world.Name] = build(Kit, Worlds, map, workspace.Terrain)
end

-- New players appear on the platform.
local start = built[Worlds.StartWorld]
local pad = Instance.new("SpawnLocation")
pad.Name = "Spawn"
pad.Anchored = true
pad.Neutral = true
pad.Transparency = 1
pad.CanCollide = false
pad.CanQuery = false
pad.Duration = 0
pad.Size = Vector3.new(6, 1, 6)
pad.CFrame = start.arrival * CFrame.new(0, -3.5, 0)
pad.Parent = map

-- Tell the other scripts the map is ready.
map:SetAttribute("Built", true)

-------------------------------------------------------------------------------
-- Falling off
-------------------------------------------------------------------------------
-- Fall off the platform and you wake up back on it (the screen fades to white).
local returning: { [Player]: boolean } = {}

local function bringBack(player: Player, info: WorldInfo)
	if returning[player] then
		return
	end
	returning[player] = true
	TravelEvent:FireClient(player, Worlds.StartWorld)
	task.wait(0.45)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(info.arrival)
	end
	task.wait(1)
	returning[player] = nil
end

Players.PlayerRemoving:Connect(function(player)
	returning[player] = nil
end)

while true do
	task.wait(0.25)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and not returning[player] then
			local world = Worlds.nearest(root.Position)
			if root.Position.Y - world.Origin.Y < -70 then
				task.spawn(bringBack, player, built[world.Name])
			end
		end
	end
end
