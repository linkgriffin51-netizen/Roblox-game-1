-- Enemy soldiers. They patrol between points on the map, and when they spot a
-- player they turn, close in to a comfortable range, and fire their rifle in
-- bursts. They can be shot and killed, and a new one appears a while later.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Combat = require(script.Parent.Combat)
local ToolFactory = require(script.Parent.ToolFactory)

local cfg = Config.Enemies
local template = ServerStorage:WaitForChild("Characters"):WaitForChild("Dummy") :: Model
local rng = Random.new()

local map = workspace:WaitForChild("GeneratedMap")
while not map:GetAttribute("Built") do
	task.wait(0.1)
end

local function readSpots(name: string): { Vector3 }
	local list = {}
	for _, value in map:WaitForChild(name):GetChildren() do
		if value:IsA("Vector3Value") then
			table.insert(list, value.Value)
		end
	end
	return list
end
local startSpots = readSpots("EnemySpots")
local patrolPoints = readSpots("PatrolPoints")

local folder = Instance.new("Folder")
folder.Name = "Enemies" -- the walk animation script looks for this folder
folder.Parent = workspace

local pathParams = {
	AgentRadius = 2,
	AgentHeight = 5,
	AgentCanJump = false,
	WaypointSpacing = 6,
}

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
local function isPlayerHumanoid(humanoid: Humanoid): boolean
	return humanoid.Parent ~= nil and Players:GetPlayerFromCharacter(humanoid.Parent) ~= nil
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function addHealthBar(head: BasePart, humanoid: Humanoid)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromScale(4, 0.9)
	gui.StudsOffset = Vector3.new(0, 1.8, 0)
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 120, 110)
	label.TextStrokeTransparency = 0.4
	label.Parent = gui

	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0, 0.55)
	back.Size = UDim2.fromScale(1, 0.4)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = gui

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = back

	local function update()
		local fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		fill.Size = UDim2.fromScale(fraction, 1)
		fill.BackgroundColor3 = Color3.fromRGB(220, 60, 50):Lerp(Color3.fromRGB(70, 200, 90), fraction)
		label.Text = "Enemy  " .. math.ceil(math.max(0, humanoid.Health))
		gui.Enabled = humanoid.Health > 0
	end
	humanoid.HealthChanged:Connect(update)
	update()
	gui.Parent = head
end

-- Pick a start spot that isn't right next to a player.
local function pickSpawnSpot(preferred: Vector3?): Vector3
	local function farFromPlayers(spot: Vector3): boolean
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - spot).Magnitude < 60 then
				return false
			end
		end
		return true
	end
	if preferred and farFromPlayers(preferred) then
		return preferred
	end
	for _ = 1, 10 do
		local spot = startSpots[rng:NextInteger(1, #startSpots)]
		if farFromPlayers(spot) then
			return spot
		end
	end
	return startSpots[rng:NextInteger(1, #startSpots)]
end

-------------------------------------------------------------------------------
-- One enemy's brain
-------------------------------------------------------------------------------
local function runBrain(npc: Model, humanoid: Humanoid, root: BasePart, head: BasePart, rifle: Tool)
	local handle = rifle:FindFirstChild("Handle") :: BasePart
	local ammo = cfg.MagSize
	local burstLeft = cfg.BurstSize
	local nextShotAt = 0
	local alertedBy: Model? = nil -- set when a player shoots this enemy

	local function alive(): boolean
		return humanoid.Health > 0 and npc.Parent ~= nil
	end

	-- Getting shot makes them turn toward the shooter, even from behind.
	humanoid:GetAttributeChangedSignal("LastAttacker"):Connect(function()
		local attacker = Players:GetPlayerByUserId(humanoid:GetAttribute("LastAttacker") or 0)
		if attacker and attacker.Character then
			alertedBy = attacker.Character
		end
	end)

	local function aimPart(character: Model): BasePart?
		local part = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
		return if part and part:IsA("BasePart") then part else nil
	end

	-- Is there a clear line from this enemy's eyes to the player's head or body?
	local function canSee(character: Model): boolean
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { folder }
		for _, partName in { "Head", "Torso", "UpperTorso" } do
			local part = character:FindFirstChild(partName)
			if part and part:IsA("BasePart") then
				local result = workspace:Raycast(head.Position, part.Position - head.Position, params)
				if not result or result.Instance:IsDescendantOf(character) then
					return true
				end
			end
		end
		return false
	end

	local function findTarget(): Model?
		local best, bestDistance = nil, math.huge
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local theirHumanoid = character and character:FindFirstChildOfClass("Humanoid")
			local theirRoot = character and character:FindFirstChild("HumanoidRootPart")
			if character and theirHumanoid and theirHumanoid.Health > 0 and theirRoot and theirRoot:IsA("BasePart") and not character:FindFirstChildOfClass("ForceField") then
				local offset = theirRoot.Position - root.Position
				local distance = offset.Magnitude
				if distance <= cfg.SightRange and distance < bestDistance then
					local facing = flat(root.CFrame.LookVector)
					local direction = flat(offset)
					local inView = distance <= cfg.HearingRange
						or character == alertedBy
						or (direction.Magnitude > 0 and facing.Unit:Dot(direction.Unit) >= math.cos(math.rad(cfg.FieldOfView / 2)))
					if inView and canSee(character) then
						best, bestDistance = character, distance
					end
				end
			end
		end
		return best
	end

	local function face(position: Vector3)
		local direction = flat(position - root.Position)
		if direction.Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
		end
	end

	local function tryShoot(target: Model)
		local now = os.clock()
		if now < nextShotAt then
			return
		end
		if ammo <= 0 then
			rifle:SetAttribute("Reloading", true)
			nextShotAt = now + cfg.ReloadTime
			ammo = cfg.MagSize
			burstLeft = cfg.BurstSize
			task.delay(cfg.ReloadTime, function()
				if rifle.Parent then
					rifle:SetAttribute("Reloading", false)
				end
			end)
			return
		end
		local part = aimPart(target)
		if not part then
			return
		end
		local distance = (part.Position - head.Position).Magnitude
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * distance * cfg.Spread
		Combat.fire(head.Position, part.Position + spread, {
			damage = cfg.Damage,
			headshotMultiplier = cfg.HeadshotMultiplier,
			range = cfg.SightRange + 30,
			ignore = { folder }, -- bullets pass through other enemies
			tracerFrom = handle.Position + handle.CFrame.LookVector * 2.5,
			attackerId = -1,
			canDamage = isPlayerHumanoid, -- enemies only hurt players
		})
		ammo -= 1
		burstLeft -= 1
		if burstLeft <= 0 then
			burstLeft = cfg.BurstSize
			nextShotAt = now + cfg.BurstPause
		else
			nextShotAt = now + cfg.FireCooldown
		end
	end

	local function engage(target: Model)
		humanoid.WalkSpeed = cfg.ChaseSpeed
		local spottedAt = os.clock()
		local lastSeenAt = os.clock()
		local lastSeenPosition: Vector3? = nil
		while alive() do
			local theirHumanoid = target:FindFirstChildOfClass("Humanoid")
			local theirRoot = target:FindFirstChild("HumanoidRootPart")
			if not target.Parent or not theirHumanoid or theirHumanoid.Health <= 0 or not theirRoot or not theirRoot:IsA("BasePart") then
				break
			end
			local now = os.clock()
			local distance = (theirRoot.Position - root.Position).Magnitude
			if distance <= cfg.SightRange and canSee(target) then
				lastSeenAt = now
				lastSeenPosition = theirRoot.Position
				if distance > cfg.PreferredRange then
					humanoid:MoveTo(theirRoot.Position)
				else
					humanoid:MoveTo(root.Position) -- stop and hold position
					face(theirRoot.Position)
				end
				if now - spottedAt >= cfg.ReactionTime then
					tryShoot(target)
				end
			else
				if now - lastSeenAt > cfg.LoseTargetAfter then
					break
				end
				-- Go check where they were last seen.
				if lastSeenPosition then
					humanoid:MoveTo(lastSeenPosition)
				end
			end
			task.wait(0.1)
		end
		if alertedBy == target then
			alertedBy = nil
		end
		if alive() then
			humanoid:MoveTo(root.Position)
		end
	end

	-- Walk to a random patrol point. Returns early if a player is spotted.
	local function patrol(): Model?
		humanoid.WalkSpeed = cfg.PatrolSpeed
		local destination = patrolPoints[rng:NextInteger(1, #patrolPoints)]
		local path = PathfindingService:CreatePath(pathParams)
		local ok = pcall(function()
			path:ComputeAsync(root.Position, destination)
		end)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			task.wait(0.5)
			return findTarget()
		end
		for index, waypoint in path:GetWaypoints() do
			if index > 1 then
				humanoid:MoveTo(waypoint.Position)
				local startedAt = os.clock()
				while alive() do
					local target = findTarget()
					if target then
						return target
					end
					if flat(waypoint.Position - root.Position).Magnitude < 2.5 then
						break
					end
					if os.clock() - startedAt > 3 then
						return nil -- stuck; pick somewhere else
					end
					task.wait(0.15)
				end
				if not alive() then
					return nil
				end
			end
		end
		-- Look around for a moment at the destination.
		local lookUntil = os.clock() + rng:NextNumber(1, 3)
		humanoid:MoveTo(root.Position)
		while alive() and os.clock() < lookUntil do
			local target = findTarget()
			if target then
				return target
			end
			task.wait(0.2)
		end
		return nil
	end

	while alive() do
		local target = findTarget() or patrol()
		if target and alive() then
			engage(target)
		end
		task.wait(0.1)
	end
end

-------------------------------------------------------------------------------
-- Spawning
-------------------------------------------------------------------------------
local function spawnEnemy(preferredSpot: Vector3?)
	local npc = template:Clone()
	npc.Name = "Enemy"
	local humanoid = npc:FindFirstChildOfClass("Humanoid")
	local root = npc:FindFirstChild("HumanoidRootPart")
	local head = npc:FindFirstChild("Head")
	if not humanoid or not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
		warn("[Enemies] The Dummy model is missing parts")
		return
	end

	humanoid.MaxHealth = cfg.Health
	humanoid.Health = cfg.Health
	humanoid.WalkSpeed = cfg.PatrolSpeed
	humanoid.BreakJointsOnDeath = true -- fall apart when killed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- we draw our own bar
	root.Anchored = false
	npc.PrimaryPart = root

	local spot = pickSpawnSpot(preferredSpot)
	-- The middle of a classic character is 3 studs above the ground.
	npc:PivotTo(CFrame.new(spot + Vector3.new(0, 3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	addHealthBar(head, humanoid)
	npc.Parent = folder
	root:SetNetworkOwner(nil) -- the server moves enemies, not a nearby player

	local rifle = ToolFactory.buildRifle()
	rifle.Parent = npc
	humanoid:EquipTool(rifle)

	humanoid.Died:Connect(function()
		rifle:Destroy() -- so nobody can pick it up
		-- Credit the kill to the player who landed the last shot.
		local killer = Players:GetPlayerByUserId(humanoid:GetAttribute("LastAttacker") or 0)
		local stats = killer and killer:FindFirstChild("leaderstats")
		local kills = stats and stats:FindFirstChild("Kills")
		if kills and kills:IsA("IntValue") then
			kills.Value += 1
		end
		task.wait(cfg.RespawnTime)
		npc:Destroy()
		spawnEnemy(nil)
	end)

	task.spawn(runBrain, npc, humanoid, root, head, rifle)
end

for _, spot in startSpots do
	spawnEnemy(spot)
end
