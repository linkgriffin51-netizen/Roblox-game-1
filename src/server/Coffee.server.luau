-- The iced coffee: gives everyone a cup, handles sips, and turns a throw into
-- a real flying cup that pops its lid when it lands and pours out its coffee.
-- (The drops and puddles are drawn by each player's own device; see Coffee.client.)
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CoffeeCup = require(ReplicatedStorage.Shared.CoffeeCup)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DrinkEvent = Remotes:WaitForChild("CoffeeDrink")
local ThrowEvent = Remotes:WaitForChild("CoffeeThrow")

local cfg = Config.Coffee
local SIP = 1 / cfg.Sips

local thrownFolder = Instance.new("Folder")
thrownFolder.Name = "ThrownCoffee"
thrownFolder:SetAttribute("Runtime", true) -- so the start-up Workspace clean-up keeps it
thrownFolder.Parent = workspace

-------------------------------------------------------------------------------
-- The cup in your hand
-------------------------------------------------------------------------------
local function buildTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = cfg.ToolName
	tool.ToolTip = "Tap to sip. Hold, aim, let go to throw."
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ManualActivationOnly = true -- the player's script decides between sipping and throwing
	tool.Grip = CFrame.new(0, -0.15, 0.25)

	local cup = CoffeeCup.build(1)
	for _, child in cup:GetChildren() do
		child.Parent = tool
	end
	cup:Destroy()
	local root = tool:FindFirstChild("Root") :: BasePart
	root.Name = "Handle"
	tool:SetAttribute("Fill", 1)
	return tool
end
local toolTemplate = buildTool()

local function giveCup(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character
	if not backpack or not character then
		return
	end
	local inventory = player:FindFirstChild("Inventory")
	if backpack:FindFirstChild(cfg.ToolName) or character:FindFirstChild(cfg.ToolName) or (inventory and inventory:FindFirstChild(cfg.ToolName)) then
		return -- already has one somewhere (hotbar, hand or inventory)
	end
	toolTemplate:Clone().Parent = backpack
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(function()
			player:WaitForChild("Backpack", 5)
			giveCup(player)
		end)
	end)
	if player.Character then
		task.defer(giveCup, player)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

local function getEquippedCup(player: Player): (Tool?, Model?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChild(cfg.ToolName)
	if character and humanoid and humanoid.Health > 0 and tool and tool:IsA("Tool") then
		return tool, character
	end
	return nil, nil
end

-------------------------------------------------------------------------------
-- Sipping
-------------------------------------------------------------------------------
DrinkEvent.OnServerEvent:Connect(function(player: Player)
	local tool, character = getEquippedCup(player)
	if not tool or not character or character:GetAttribute("Drinking") then
		return
	end
	local fill = tool:GetAttribute("Fill") or 0
	if fill <= 0.001 then
		return
	end
	-- Everyone else sees your arm lift the cup (see WalkAnimation.client).
	character:SetAttribute("Drinking", true)
	task.delay(0.9, function()
		if tool.Parent then
			local newFill = math.max(0, (tool:GetAttribute("Fill") or 0) - SIP)
			tool:SetAttribute("Fill", newFill)
			CoffeeCup.setFill(tool, newFill)
		end
	end)
	task.delay(1.6, function()
		character:SetAttribute("Drinking", nil)
	end)
end)

-------------------------------------------------------------------------------
-- Throwing
-------------------------------------------------------------------------------
type Flying = {
	model: Model,
	root: BasePart,
	fill: number,
	poppedAt: number?,
	emptyAt: number?,
	lastSent: number,
}
local flying: { Flying } = {}

local BOUNCY_CUP = PhysicalProperties.new(0.5, 0.4, 0.45, 1, 1)
local BOUNCY_LID = PhysicalProperties.new(0.3, 0.3, 0.65, 1, 1)

local function popLid(entry: Flying)
	if entry.poppedAt then
		return
	end
	entry.poppedAt = os.clock()
	local model = entry.model
	model:SetAttribute("Popped", true)

	-- The lid comes off and flies up, spinning.
	local root = entry.root
	local lid = model:FindFirstChild("Lid")
	local lidWeld = root:FindFirstChild("LidWeld")
	if lidWeld then
		lidWeld:Destroy()
	end
	if lid and lid:IsA("BasePart") then
		local up = root.CFrame.UpVector
		lid.AssemblyLinearVelocity = root.AssemblyLinearVelocity * 0.4
			+ up * 10
			+ Vector3.new(math.random(-50, 50) / 10, 14, math.random(-50, 50) / 10)
		lid.AssemblyAngularVelocity = Vector3.new(math.random(-15, 15), math.random(-15, 15), math.random(-15, 15))
	end

	-- A big splash straight away; the rest pours out over time.
	entry.fill = math.max(0, entry.fill - cfg.SplashOnLanding)
	model:SetAttribute("Fill", entry.fill)
	CoffeeCup.setFill(model, entry.fill)
end

ThrowEvent.OnServerEvent:Connect(function(player: Player, origin: any, velocity: any)
	if typeof(origin) ~= "Vector3" or typeof(velocity) ~= "Vector3" then
		return
	end
	local tool, character = getEquippedCup(player)
	local head = character and character:FindFirstChild("Head")
	if not tool or not character or not head or not head:IsA("BasePart") then
		return
	end
	-- Sanity checks so nobody can launch cups from across the map.
	if (origin - head.Position).Magnitude > 8 then
		origin = head.Position + head.CFrame.LookVector * 2
	end
	if velocity.Magnitude > cfg.ThrowSpeed * 1.2 then
		velocity = velocity.Unit * cfg.ThrowSpeed * 1.2
	end

	local fill = tool:GetAttribute("Fill") or 1
	tool:Destroy()
	task.delay(cfg.RefillTime, giveCup, player)

	-- Build the flying cup.
	local model = CoffeeCup.build(fill)
	model.Name = "ThrownCoffee"
	model:SetAttribute("Fill", fill)
	model:SetAttribute("Popped", false)
	local root = model.PrimaryPart :: BasePart
	local cup = model:FindFirstChild("Cup") :: BasePart
	local lid = model:FindFirstChild("Lid") :: BasePart
	cup.CanCollide = true
	cup.CanTouch = true
	cup.Massless = false
	cup.CustomPhysicalProperties = BOUNCY_CUP
	lid.CanCollide = true
	lid.CustomPhysicalProperties = BOUNCY_LID
	model:PivotTo(CFrame.lookAt(origin, origin + velocity) * CFrame.Angles(math.rad(-70), 0, 0))
	model.Parent = thrownFolder
	root:SetNetworkOwner(nil) -- the server keeps the physics, so everyone sees the same landing
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-3, 3), math.random(-6, 6))

	local entry: Flying = { model = model, root = root, fill = fill, lastSent = 0 }
	table.insert(flying, entry)

	-- The first time it hits anything (other than the thrower), the lid pops.
	local launchedAt = os.clock()
	local connection
	connection = cup.Touched:Connect(function(hit)
		if os.clock() - launchedAt < 0.05 or hit:IsDescendantOf(character) or hit:IsDescendantOf(model) then
			return
		end
		connection:Disconnect()
		popLid(entry)
	end)
	-- If it somehow never touches anything, pop anyway.
	task.delay(4, function()
		if model.Parent then
			popLid(entry)
		end
	end)

	-- Keep the number of cups lying around under control.
	while #flying > 12 do
		local oldest = table.remove(flying, 1)
		if oldest then
			oldest.model:Destroy()
		end
	end
end)

-------------------------------------------------------------------------------
-- Pouring: the more a cup is tipped over, the faster coffee runs out
-------------------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	for index = #flying, 1, -1 do
		local entry = flying[index]
		local model = entry.model
		if not model.Parent then
			table.remove(flying, index)
		elseif entry.poppedAt then
			if entry.fill > 0 then
				-- 0 when upright, 1 on its side, 2 upside down.
				local tipped = 1 - entry.root.CFrame.UpVector.Y
				local rate = cfg.PourRate * math.clamp(tipped, 0, 1.5)
				-- After a few seconds, whatever's left dribbles out anyway.
				if now - entry.poppedAt > 3 then
					rate = math.max(rate, 0.35)
				end
				entry.fill = math.max(0, entry.fill - rate * dt)
				-- Tell players about 10 times a second (their devices draw the drops).
				if now - entry.lastSent > 0.1 or entry.fill == 0 then
					entry.lastSent = now
					model:SetAttribute("Fill", entry.fill)
					CoffeeCup.setFill(model, entry.fill)
				end
			elseif not entry.emptyAt then
				entry.emptyAt = now
			elseif now - entry.emptyAt > cfg.CleanupTime then
				-- Fade out, then remove.
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and part.Transparency < 1 then
						part.Transparency = math.min(1, part.Transparency + 0.5)
					end
				end
				Debris:AddItem(model, 1)
				table.remove(flying, index)
			end
		end
	end
end)
