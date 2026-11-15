-- Parks a van next to every spawn point. To get in, put your tool away, then
-- click the van, or press E / Square (controller) at the "Drive" prompt.
-- Controls: W/S or Up/Down to drive, A/D or Left/Right to steer, Space to get out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local cfg = Config.Vehicle
local VanTemplate = ServerStorage:WaitForChild("Vehicles"):WaitForChild("Van") :: Model

type Car = {
	model: Model,
	chassis: Part,
	seat: VehicleSeat,
	linear: LinearVelocity,
	angular: AngularVelocity,
	speed: number,
}
local cars: { Car } = {}

-- Bounding box of every part in a model, in world space (the van model isn't rotated).
local function getBounds(model: Model): (Vector3, Vector3)
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local half = part.Size / 2
			for _, corner in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
				local world = part.CFrame:PointToWorldSpace(half * corner)
				minV = minV:Min(world)
				maxV = maxV:Max(world)
			end
		end
	end
	return minV, maxV
end

local function holdingTool(character: Model): boolean
	return character:FindFirstChildOfClass("Tool") ~= nil
end

local function buildVan(targetPosition: Vector3, forward: Vector3): Car
	local model = VanTemplate:Clone()
	model.Name = "Van"
	local minV, maxV = getBounds(model)
	local center = (minV + maxV) / 2
	local size = maxV - minV

	-- Invisible box that does all the physics and collisions. The van model faces +Z.
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Transparency = 1
	chassis.CanQuery = false -- bullets hit the van's visible parts instead
	chassis.Size = Vector3.new(size.X - 0.5, 5, size.Z - 0.5)
	local chassisPosition = Vector3.new(center.X, minV.Y + 2.5, center.Z)
	chassis.CFrame = CFrame.lookAt(chassisPosition, chassisPosition + Vector3.zAxis)
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0, 0, 100, 1)
	chassis.Anchored = true
	chassis.Parent = model

	-- Driver's seat, behind the steering wheel.
	local steering = model:FindFirstChild("steering_ok", true)
	local seatPosition = if steering and steering:IsA("BasePart")
		then steering.Position + Vector3.new(0, -1.6, -1.9)
		else center + Vector3.new(2, -1, 3)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.CFrame = CFrame.lookAt(seatPosition, seatPosition + Vector3.zAxis)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false -- no getting in by bumping into it; you have to click
	seat.HeadsUpDisplay = false
	seat.Anchored = true
	seat.Parent = model

	-- Glue every visible part to the chassis.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= chassis then
			part.CanCollide = false
			part.CanTouch = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = part
			weld.Parent = chassis
		end
	end

	-- Movers: one for driving forward/back, one for turning (also keeps it upright).
	local attachment = Instance.new("Attachment")
	attachment.Parent = chassis

	local linear = Instance.new("LinearVelocity")
	linear.Attachment0 = attachment
	linear.RelativeTo = Enum.ActuatorRelativeTo.World
	linear.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane -- leaves up/down to gravity
	linear.PrimaryTangentAxis = Vector3.xAxis
	linear.SecondaryTangentAxis = Vector3.zAxis
	linear.PlaneVelocity = Vector2.zero
	linear.Parent = chassis

	local angular = Instance.new("AngularVelocity")
	angular.Attachment0 = attachment
	angular.RelativeTo = Enum.ActuatorRelativeTo.World
	angular.AngularVelocity = Vector3.zero
	angular.Parent = chassis

	-- Get in by clicking.
	local clicker = Instance.new("ClickDetector")
	clicker.MaxActivationDistance = cfg.ClickDistance
	clicker.Parent = model

	-- Move it to its parking spot.
	model.PrimaryPart = chassis
	local parkedPosition = targetPosition + Vector3.new(0, 2.55, 0)
	model:PivotTo(CFrame.lookAt(parkedPosition, parkedPosition + forward))
	model.Parent = workspace

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	local mass = chassis.AssemblyMass
	linear.MaxForce = mass * 400
	angular.MaxTorque = mass * 4000

	local car: Car = {
		model = model,
		chassis = chassis,
		seat = seat,
		linear = linear,
		angular = angular,
		speed = 0,
	}

	-- Or by pressing the prompt button (E on keyboard, Square / X on a controller).
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DrivePrompt"
	prompt.ActionText = "Drive"
	prompt.ObjectText = "Van"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = cfg.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = chassis
	CollectionService:AddTag(prompt, "DrivePrompt") -- the player's script hides it while holding a tool

	local function tryEnter(player: Player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			return
		end
		if seat.Occupant or holdingTool(character) then
			return
		end
		seat:Sit(humanoid)
	end
	clicker.MouseClick:Connect(tryEnter)
	prompt.Triggered:Connect(tryEnter)

	local lastOccupant: Humanoid? = nil
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		if occupant then
			local player = Players:GetPlayerFromCharacter(occupant.Parent)
			if player then
				chassis:SetNetworkOwner(player) -- smooth driving for the driver
			end
		else
			chassis:SetNetworkOwner(nil)
			-- Put the driver beside the driver's door instead of on the roof.
			local leaving = lastOccupant
			if leaving and leaving.Parent and leaving.Health > 0 then
				task.wait(0.1)
				local exitPosition = seat.CFrame * CFrame.new(-4.5, 0.5, 0)
				leaving.Parent:PivotTo(CFrame.lookAt(exitPosition.Position, exitPosition.Position + chassis.CFrame.LookVector))
			end
		end
		lastOccupant = occupant
	end)

	return car
end

local function moveToward(current: number, target: number, maxStep: number): number
	if current < target then
		return math.min(current + maxStep, target)
	end
	return math.max(current - maxStep, target)
end

local function updateCar(car: Car, dt: number)
	local seat = car.seat
	local driving = seat.Occupant ~= nil
	local throttle = if driving then seat.ThrottleFloat else 0
	local steer = if driving then seat.SteerFloat else 0

	local look = car.chassis.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis

	local speed = car.speed
	if throttle > 0 then
		local rate = if speed < 0 then cfg.Braking else cfg.Acceleration
		speed = moveToward(speed, cfg.MaxSpeed * throttle, rate * dt)
	elseif throttle < 0 then
		local rate = if speed > 0 then cfg.Braking else cfg.Acceleration
		speed = moveToward(speed, cfg.ReverseSpeed * throttle, rate * dt)
	else
		speed = moveToward(speed, 0, cfg.Coasting * dt)
	end

	-- If we hit a wall, don't keep pretending we're going fast.
	local actual = car.chassis.AssemblyLinearVelocity:Dot(flat)
	speed = math.clamp(speed, actual - 8, actual + 8)
	car.speed = speed

	car.linear.PlaneVelocity = Vector2.new(flat.X * speed, flat.Z * speed)
	-- You can only turn while moving, and steering flips when reversing (like a real car).
	local turnFactor = math.clamp(speed / 15, -1, 1)
	car.angular.AngularVelocity = Vector3.new(0, -steer * cfg.TurnRate * turnFactor, 0)
end

-- Wait for the map so we know where all the spawn points are.
local mapFolder = workspace:WaitForChild("GeneratedMap", 10)
if mapFolder and not mapFolder:GetAttribute("Built") then
	local start = os.clock()
	while not mapFolder:GetAttribute("Built") and os.clock() - start < 10 do
		task.wait(0.1)
	end
end

for _, spawnPoint in workspace:GetDescendants() do
	if spawnPoint:IsA("SpawnLocation") then
		local position = spawnPoint.Position
		local toCenter = Vector3.new(-position.X, 0, -position.Z)
		-- Park toward the middle of the map, side-on to the spawn pad.
		local side = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.xAxis
		local ground = Vector3.new(position.X, position.Y - spawnPoint.Size.Y / 2, position.Z)
		local parkSpot = ground + side * cfg.SpawnOffset
		local forward = side:Cross(Vector3.yAxis)
		table.insert(cars, buildVan(parkSpot, forward))
	end
end

RunService.Heartbeat:Connect(function(dt)
	for _, car in cars do
		if car.model.Parent then
			updateCar(car, dt)
		end
	end
end)
