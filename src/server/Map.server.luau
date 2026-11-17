-- Clears out Workspace, builds the dream worlds, and makes the glowing
-- doorways carry you between them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Worlds = require(ReplicatedStorage.Shared.Worlds)
local Kit = require(script.Parent.worlds.Kit)
local AssetLoader = require(script.Parent.AssetLoader)
local TravelEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Travel")

-- The imported dandelion model. It belongs in ReplicatedStorage, but if it was
-- left in Workspace after importing, rescue it before Workspace is cleared.
local ServerStorage = game:GetService("ServerStorage")
-- Your uploaded model first (by ID); otherwise a copy that's in the place.
local dandelionModel = AssetLoader.dandelions() or Kit.findImported({ ReplicatedStorage, ServerStorage, workspace }, "dandelion")
if dandelionModel and dandelionModel.Parent == workspace then
	dandelionModel.Parent = ServerStorage
end
-- Same for the 3D inventory orb (players' devices need it, so it goes to ReplicatedStorage).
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

-- Soft clouds in every sky.
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Cover = 0.62
clouds.Density = 0.6
clouds.Color = Color3.fromRGB(255, 255, 255)
clouds.Parent = workspace.Terrain
pcall(function()
	workspace.Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(112, 190, 84))
end)

-------------------------------------------------------------------------------
-- Build every world
-------------------------------------------------------------------------------
type WorldInfo = { arrival: CFrame, wrap: number? }
local assets = {
	dandelions = if dandelionModel then Kit.dandelionVariants(dandelionModel) else nil,
}
if not assets.dandelions then
	-- Say what was found, so it's clear whether the model is missing or has the wrong parts.
	local _, seen = Kit.findImported({ ReplicatedStorage, ServerStorage, workspace }, "~~none~~")
	warn("[Flowers] Dandelion model not used (found: " .. (if dandelionModel then dandelionModel:GetFullName() .. ", but no Dandelion*_Leaves / _Stems parts inside it" else "nothing matching 'dandelion'") .. "). Items seen: " .. table.concat(seen, ", "))
end

local built: { [string]: WorldInfo } = {}
for _, world in Worlds.List do
	local build = require(script.Parent.worlds:FindFirstChild(world.Name))
	built[world.Name] = build(Kit, Worlds, map, workspace.Terrain, assets)
end

-- New players appear in the starting world.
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

-------------------------------------------------------------------------------
-- Travelling between worlds
-------------------------------------------------------------------------------
local travelling: { [Player]: boolean } = {}

local function travel(player: Player, destination: string)
	local info = built[destination]
	if not info or travelling[player] then
		return
	end
	travelling[player] = true
	TravelEvent:FireClient(player, destination) -- the screen fades to white
	task.wait(0.45)
	-- Ask Roblox to load the area around the destination before we move there.
	pcall(function()
		player:RequestStreamAroundAsync(info.arrival.Position, 3)
	end)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(info.arrival)
	end
	task.wait(1) -- so you don't bounce straight back through a door
	travelling[player] = nil
end

for _, door in map:GetDescendants() do
	local destination = door:GetAttribute("Destination")
	if door:IsA("BasePart") and typeof(destination) == "string" then
		door.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			local humanoid = hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid")
			if player and humanoid and humanoid.Health > 0 then
				travel(player, destination)
			end
		end)
	end
end

Players.PlayerRemoving:Connect(function(player)
	travelling[player] = nil
end)

-- Tell the other scripts the map is ready.
map:SetAttribute("Built", true)

-------------------------------------------------------------------------------
-- Keeping players inside the dream
-------------------------------------------------------------------------------
-- * Fall off a world and you wake up back at its entrance.
-- * The Meadow loops: walk far enough and you quietly come back round the other side.
while true do
	task.wait(0.25)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and not travelling[player] then
			local world = Worlds.nearest(root.Position)
			local info = built[world.Name]
			local offset = root.Position - world.Origin
			if offset.Y < -70 then
				task.spawn(travel, player, world.Name)
			elseif info.wrap then
				local shiftX = if offset.X > info.wrap then -2 * info.wrap elseif offset.X < -info.wrap then 2 * info.wrap else 0
				local shiftZ = if offset.Z > info.wrap then -2 * info.wrap elseif offset.Z < -info.wrap then 2 * info.wrap else 0
				if shiftX ~= 0 or shiftZ ~= 0 then
					character:PivotTo(character:GetPivot() + Vector3.new(shiftX, 0, shiftZ))
				end
			end
		end
	end
end
