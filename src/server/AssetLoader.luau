-- Loads your uploaded 3D models by asset ID (from Toolbox > My Models), so they
-- don't have to be put into the place by hand. Falls back to nil when no ID is
-- set, and the game then looks for a copy in the place instead.
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local AssetLoader = {}

-- The most recent loading problem, in words (shown on screen for the sofa).
AssetLoader.lastError = nil :: string?

-- Returns the model inside an asset (the thing you uploaded), or nil.
local function load(id: number, label: string): Instance?
	local ok, container = pcall(function()
		return InsertService:LoadAsset(id)
	end)
	if not ok or typeof(container) ~= "Instance" then
		warn("[Assets] Couldn't load " .. label .. " (asset " .. tostring(id) .. "): " .. tostring(container))
		AssetLoader.lastError = tostring(container)
		return nil
	end
	local model = container:FindFirstChildWhichIsA("Model") or container:FindFirstChildWhichIsA("Folder")
	if not model and #container:GetChildren() > 0 then
		-- An import that is just loose parts (e.g. a single mesh): wrap them in a model.
		model = Instance.new("Model")
		for _, child in container:GetChildren() do
			child.Parent = model
		end
	end
	if model then
		model.Parent = nil
	end
	container:Destroy()
	-- Models only supply looks. Any script hidden inside one is removed, so a
	-- tampered model can't run code in the game.
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("BaseScript") or d:IsA("ModuleScript") then
				warn("[Assets] Removed a script (" .. d:GetFullName() .. ") from " .. label)
				d:Destroy()
			end
		end
	end
	if not model then
		warn("[Assets] Asset " .. tostring(id) .. " (" .. label .. ") has no model inside it")
	end
	return model
end

-- The sofa model (yields while it loads). nil if no ID is set or it fails.
function AssetLoader.sofa(): Instance?
	local id = Config.Assets.SofaId
	return id and load(id, "Sofa") or nil
end

local bubbleGun: Instance? = nil
local bubbleGunLoaded = false

-- The bubble gun model, loaded once (yields while it loads). nil if no ID is set.
function AssetLoader.bubbleGun(): Instance?
	if not bubbleGunLoaded then
		bubbleGunLoaded = true
		local id = Config.Assets.BubbleGunId
		if id then
			bubbleGun = load(id, "Bubble Gun")
		end
	end
	return bubbleGun
end

-- Loads the inventory orb in the background and places it in ReplicatedStorage,
-- where every player's inventory looks for it. Nothing waits on this.
function AssetLoader.startOrb()
	local id = Config.Assets.InventoryOrbId
	if not id then
		return
	end
	task.spawn(function()
		local model = load(id, "InventoryOrb")
		if model and not ReplicatedStorage:FindFirstChild("InventoryOrb") then
			model.Name = "InventoryOrb"
			model.Parent = ReplicatedStorage
		end
	end)
end

return AssetLoader
