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

-- Aura models are built for the newer 15-part body. On classic 6-part
-- characters, each effect goes on the closest matching part instead.
local CLASSIC_PART = {
	UpperTorso = "Torso",
	LeftLowerArm = "Left Arm",
	RightLowerArm = "Right Arm",
	LeftLowerLeg = "Left Leg",
	RightLowerLeg = "Right Leg",
}

local function applyAura(character: Model, auraName: string)
	local aura = Auras:FindFirstChild(auraName)
	if not aura then
		warn("Aura not found: " .. auraName)
		return
	end
	removeAura(character)
	for _, auraPart in aura:GetChildren() do
		local bodyPart = character:FindFirstChild(auraPart.Name)
		if not bodyPart and CLASSIC_PART[auraPart.Name] then
			bodyPart = character:FindFirstChild(CLASSIC_PART[auraPart.Name])
		end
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
	-- Give the character a moment to finish loading into the world.
	local start = os.clock()
	while (not character:IsDescendantOf(workspace) or not character:FindFirstChild("Head")) and os.clock() - start < 5 do
		task.wait(0.1)
	end
	task.wait(0.5)
	if character:IsDescendantOf(workspace) and player.Character == character then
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
