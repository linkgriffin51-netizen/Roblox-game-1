-- Leaderboard (Kills, Deaths, Courses) and spawn protection.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local function addStat(player: Player, statName: string, amount: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(statName)
	if stat and stat:IsA("IntValue") then
		stat.Value += amount
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		addStat(player, "Deaths", 1)
		local attackerId = humanoid:GetAttribute("LastAttacker")
		local attacker = attackerId and Players:GetPlayerByUserId(attackerId)
		if attacker and attacker ~= player then
			addStat(attacker, "Kills", 1)
		end
	end)
end

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats" -- this exact name makes Roblox show the scoreboard
	for _, name in { "Kills", "Deaths", "Courses" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = leaderstats
	end
	leaderstats.Parent = player

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- Shorter spawn force field on every SpawnLocation, including ones added later.
local function setupSpawn(instance: Instance)
	if instance:IsA("SpawnLocation") then
		instance.Duration = Config.SpawnProtection
	end
end
for _, instance in workspace:GetDescendants() do
	setupSpawn(instance)
end
workspace.DescendantAdded:Connect(setupSpawn)
