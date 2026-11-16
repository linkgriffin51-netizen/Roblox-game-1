-- Moves items between the hotbar (Roblox's Backpack) and the inventory
-- (a folder kept on the player, so it survives respawning).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MoveEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("InventoryMove")

local cfg = Config.Inventory

local function onPlayerAdded(player: Player)
	local inventory = Instance.new("Folder")
	inventory.Name = "Inventory"
	inventory.Parent = player
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	if not player:FindFirstChild("Inventory") then
		onPlayerAdded(player)
	end
end

local function countTools(container: Instance?): number
	local count = 0
	if container then
		for _, child in container:GetChildren() do
			if child:IsA("Tool") then
				count += 1
			end
		end
	end
	return count
end

MoveEvent.OnServerEvent:Connect(function(player: Player, tool: any, destination: any)
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local inventory = player:FindFirstChild("Inventory")
	local character = player.Character
	if not backpack or not inventory then
		return
	end
	-- Only your own items, from your own hotbar, hand or inventory.
	local inHotbar = tool.Parent == backpack or (character ~= nil and tool.Parent == character)
	local inInventory = tool.Parent == inventory

	if destination == "Inventory" and inHotbar then
		if countTools(inventory) < cfg.Capacity then
			tool.Parent = inventory -- also takes it out of your hand
		end
	elseif destination == "Hotbar" and inInventory then
		local inHand = if character then countTools(character) else 0
		if countTools(backpack) + inHand < cfg.HotbarSlots then
			tool.Parent = backpack
		end
	end
end)
