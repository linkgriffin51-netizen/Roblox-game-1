-- Puts an aura on every player, every time they spawn.
-- An aura model is shaped like a character (Head, UpperTorso, LeftHand, ...).
-- We copy the effects from each of its parts onto the player's matching body part.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Auras = ReplicatedStorage:WaitForChild("Auras")

local AURA_TAG = "FromAura" -- marks copied effects so we can remove them later

local function removeAura(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:GetAttribute(AURA_TAG) then
			descendant:Destroy()
		end
	end
end

local function applyAura(character: Model, auraName: string)
	local aura = Auras:FindFirstChild(auraName)
	if not aura then
		warn("Aura not found: " .. auraName)
		return
	end
	removeAura(character)
	for _, auraPart in aura:GetChildren() do
		local bodyPart = character:FindFirstChild(auraPart.Name)
		if auraPart:IsA("BasePart") and bodyPart and bodyPart:IsA("BasePart") then
			for _, effect in auraPart:GetChildren() do
				local copy = effect:Clone()
				copy:SetAttribute(AURA_TAG, true)
				copy.Parent = bodyPart
			end
		end
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local auraName = Config.DefaultAura
	if not auraName then
		return
	end
	-- Wait for the avatar to finish loading, because loading can swap out body parts.
	local start = os.clock()
	while not player:HasAppearanceLoaded() and os.clock() - start < 5 do
		task.wait(0.1)
	end
	if character.Parent then
		applyAura(character, auraName)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
