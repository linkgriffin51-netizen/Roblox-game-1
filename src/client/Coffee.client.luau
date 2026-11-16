-- The iced coffee, on your own device:
--   * Tap the screen (or click): the cup lifts to your face and you take a sip.
--   * Hold: an arc shows where it will land. Look around to aim, let go to throw.
--   * Coffee spilling out of thrown cups: drops fly, land, and spread into puddles.
-- Drops and puddles are drawn only on each player's own device, so they cost
-- the server and the network nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CoffeeCup = require(ReplicatedStorage.Shared.CoffeeCup)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DrinkEvent = Remotes:WaitForChild("CoffeeDrink")
local ThrowEvent = Remotes:WaitForChild("CoffeeThrow")

local cfg = Config.Coffee
local player = Players.LocalPlayer
local GRAVITY = Vector3.new(0, -workspace.Gravity, 0)
local COFFEE = Color3.fromRGB(122, 80, 48)
local PUDDLE = Color3.fromRGB(104, 66, 38)

-- Everything this script draws lives here (only on this device).
local fx = Instance.new("Folder")
fx.Name = "CoffeeEffects"
fx.Parent = workspace

local function ghostPart(name: string, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function equippedCup(): Tool?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChild(cfg.ToolName)
	if humanoid and humanoid.Health > 0 and tool and tool:IsA("Tool") then
		return tool
	end
	return nil
end

-- A surface's "flat" orientation: X axis along the surface normal (for flat cylinders).
local function flatOn(position: Vector3, normal: Vector3): CFrame
	local helper = if math.abs(normal.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local side = normal:Cross(helper).Unit
	return CFrame.fromMatrix(position, normal, side)
end

-- The finger (or mouse button) currently held down, if any.
type Press = { inputType: Enum.UserInputType, input: InputObject, startedAt: number, startPosition: Vector3, aiming: boolean }
local currentPress: Press? = nil

-------------------------------------------------------------------------------
-- Throw maths (shared by the aiming arc and the real throw)
-------------------------------------------------------------------------------
local function throwStart(): (Vector3?, Vector3?)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not camera or not head or not head:IsA("BasePart") then
		return nil, nil
	end
	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector
	local origin = head.Position + look * 2 + right * 0.5 + Vector3.new(0, -0.3, 0)
	local velocity = (look + Vector3.new(0, cfg.ThrowLift, 0)).Unit * cfg.ThrowSpeed
	return origin, velocity
end

local arcParams = RaycastParams.new()
arcParams.FilterType = Enum.RaycastFilterType.Exclude

-------------------------------------------------------------------------------
-- Aiming arc
-------------------------------------------------------------------------------
local DOTS, STEP = 36, 0.06
local dots: { Part } = {}
for i = 1, DOTS do
	local dot = ghostPart("ArcDot", Color3.fromRGB(255, 246, 230))
	dot.Shape = Enum.PartType.Ball
	local size = 0.32 - 0.18 * (i / DOTS)
	dot.Size = Vector3.new(size, size, size)
	dot.Material = Enum.Material.Neon
	dot.Transparency = 1
	dot.Parent = fx
	dots[i] = dot
end
local ring = ghostPart("LandingRing", Color3.fromRGB(255, 246, 230))
ring.Shape = Enum.PartType.Cylinder
ring.Size = Vector3.new(0.06, 2.6, 2.6)
ring.Material = Enum.Material.Neon
ring.Transparency = 1
ring.Parent = fx

local function hideArc()
	for _, dot in dots do
		dot.Transparency = 1
	end
	ring.Transparency = 1
end

local function drawArc()
	local origin, velocity = throwStart()
	if not origin or not velocity then
		hideArc()
		return
	end
	arcParams.FilterDescendantsInstances = if player.Character then { player.Character :: Instance, fx } else { fx }
	local position, speed = origin, velocity
	local hit: RaycastResult? = nil
	local visible = 0
	for i = 1, DOTS do
		local nextPosition = position + speed * STEP + GRAVITY * (0.5 * STEP * STEP)
		hit = workspace:Raycast(position, nextPosition - position, arcParams)
		if hit then
			break
		end
		position = nextPosition
		speed += GRAVITY * STEP
		dots[i].CFrame = CFrame.new(position)
		dots[i].Transparency = 0.15 + 0.5 * (i / DOTS)
		visible = i
	end
	for i = visible + 1, DOTS do
		dots[i].Transparency = 1
	end
	if hit then
		ring.CFrame = flatOn(hit.Position + hit.Normal * 0.06, hit.Normal)
		ring.Transparency = 0.35
	else
		ring.Transparency = 1
	end
end

-------------------------------------------------------------------------------
-- The cup in front of your camera (first person), and the sip animation
-------------------------------------------------------------------------------
type ViewPart = { part: BasePart, offset: CFrame }
local viewModel: Model? = nil
local viewParts: { ViewPart } = {}
local viewTool: Tool? = nil
local viewFill = -1

local HOLD = CFrame.new(0.7, -0.78, -1.7) * CFrame.Angles(0, math.rad(-12), 0)
local SIP = CFrame.new(0.05, -0.3, -0.95) * CFrame.Angles(math.rad(62), 0, 0)
local AIM = CFrame.new(0.95, -0.42, -1.25) * CFrame.Angles(math.rad(-28), 0, math.rad(-12))

local sipStartedAt: number? = nil
local aimBlend = 0

local function setToolHidden(tool: Tool, hidden: boolean)
	for _, descendant in tool:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function clearView()
	if viewTool and viewTool.Parent then
		setToolHidden(viewTool, false)
	end
	if viewModel then
		viewModel:Destroy()
	end
	viewModel, viewTool, viewParts, viewFill = nil, nil, {}, -1
end

local function buildView(tool: Tool)
	clearView()
	local handle = tool:FindFirstChild("Handle")
	local camera = workspace.CurrentCamera
	if not handle or not handle:IsA("BasePart") or not camera then
		return
	end
	local model = Instance.new("Model")
	model.Name = "CoffeeView"
	for _, original in tool:GetDescendants() do
		if original:IsA("BasePart") and original ~= handle then
			local copy = original:Clone()
			for _, child in copy:GetChildren() do
				if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false
			copy.CanTouch = false
			copy.CastShadow = false
			copy.Parent = model
			table.insert(viewParts, { part = copy, offset = handle.CFrame:ToObjectSpace(original.CFrame) })
		end
	end
	model.Parent = camera -- only you can see things inside the camera
	viewModel, viewTool, viewFill = model, tool, tool:GetAttribute("Fill") or 1
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function updateView(dt: number)
	local camera = workspace.CurrentCamera
	local tool = equippedCup()
	if not Config.Camera.FirstPerson or not camera or not tool then
		clearView()
		return
	end
	-- Rebuild when you pick it up, or when a sip changes how full it looks.
	local fill = tool:GetAttribute("Fill") or 1
	if tool ~= viewTool or math.abs(fill - viewFill) > 0.001 then
		buildView(tool)
	end
	setToolHidden(tool, true) -- the copy in front of the camera is what you see

	-- Sip: lift (0.4s), sip (0.8s), lower (0.4s).
	local sipBlend = 0
	local wobble = CFrame.identity
	if sipStartedAt then
		local t = os.clock() - sipStartedAt
		if t > 1.6 then
			sipStartedAt = nil
		elseif t < 0.4 then
			sipBlend = ease(t / 0.4)
		elseif t < 1.2 then
			sipBlend = 1
			wobble = CFrame.Angles(math.sin((t - 0.4) * 9) * 0.03, 0, 0)
		else
			sipBlend = 1 - ease((t - 1.2) / 0.4)
		end
	end
	local aiming = currentPress ~= nil and currentPress.aiming
	aimBlend += ((if aiming then 1 else 0) - aimBlend) * math.min(1, dt * 12)

	local pose = HOLD:Lerp(SIP, sipBlend):Lerp(AIM, aimBlend) * wobble
	local base = camera.CFrame * pose
	for _, entry in viewParts do
		entry.part.CFrame = base * entry.offset
	end
end

-------------------------------------------------------------------------------
-- Tap to sip, hold to aim, release to throw
-------------------------------------------------------------------------------

local function sip()
	local tool = equippedCup()
	if not tool or sipStartedAt or (tool:GetAttribute("Fill") or 0) <= 0.001 then
		return
	end
	sipStartedAt = os.clock()
	DrinkEvent:FireServer()
end

local function throw()
	local origin, velocity = throwStart()
	if origin and velocity and equippedCup() then
		ThrowEvent:FireServer(origin, velocity)
		clearView()
	end
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	-- gameProcessed = the touch was on a button (jump, thumbstick, hotbar) or chat.
	if gameProcessed or currentPress or not isPress(input) or not equippedCup() then
		return
	end
	currentPress = {
		inputType = input.UserInputType,
		input = input,
		startedAt = os.clock(),
		startPosition = input.Position,
		aiming = false,
	}
end)

UserInputService.InputEnded:Connect(function(input)
	local press = currentPress
	if not press then
		return
	end
	local same = if input.UserInputType == Enum.UserInputType.Touch then input == press.input else input.UserInputType == press.inputType
	if not same then
		return
	end
	currentPress = nil
	hideArc()
	if press.aiming then
		throw()
	elseif (input.Position - press.startPosition).Magnitude < 25 then
		sip() -- a quick tap that didn't drag the camera around
	end
end)

-------------------------------------------------------------------------------
-- Spilled coffee: drops and puddles
-------------------------------------------------------------------------------
type Drop = { part: Part, position: Vector3, velocity: Vector3, age: number, startAt: number, cup: Model?, splash: boolean }
local drops: { Drop } = {}
local dropPool: { Part } = {}

type Puddle = { part: Part, position: Vector3, normal: Vector3, size: number, target: number, stretch: number, bornAt: number }
local puddles: { Puddle } = {}

local dropParams = RaycastParams.new()
dropParams.FilterType = Enum.RaycastFilterType.Exclude
-- The server's folder of thrown cups. Found in the background, so nothing in
-- this script ever waits on it (it used to, and that froze hold-to-throw).
local thrownFolder: Instance? = nil

local function refreshDropFilter()
	local ignore: { Instance } = { fx }
	if thrownFolder then
		table.insert(ignore, thrownFolder)
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	dropParams.FilterDescendantsInstances = ignore
end

local function getDropPart(): Part
	local part = table.remove(dropPool)
	if part then
		return part
	end
	part = ghostPart("Drop", COFFEE)
	part.Size = Vector3.new(0.22, 0.22, 0.42)
	part.Reflectance = 0.2
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function releaseDrop(drop: Drop)
	drop.part.Parent = nil
	table.insert(dropPool, drop.part)
end

local function placePuddle(puddle: Puddle)
	local size = puddle.size
	puddle.part.Size = Vector3.new(0.04, size, size * puddle.stretch)
	puddle.part.CFrame = flatOn(puddle.position + puddle.normal * 0.025, puddle.normal)
end

local function addToPuddle(position: Vector3, normal: Vector3, splash: boolean)
	local now = os.clock()
	-- Join a nearby puddle on the same surface if there is one.
	for _, puddle in puddles do
		if puddle.normal:Dot(normal) > 0.9 and (puddle.position - position).Magnitude < puddle.target * 0.5 + 0.4 then
			local area = puddle.target * puddle.target + (if splash then 0.5 else 0.3)
			puddle.target = math.min(cfg.MaxPuddleSize, math.sqrt(area))
			puddle.position = puddle.position:Lerp(position, 0.12) -- spreads toward the new drop
			puddle.bornAt = now
			return
		end
	end
	if #puddles >= cfg.MaxPuddles then
		local oldest = table.remove(puddles, 1)
		if oldest then
			oldest.part:Destroy()
		end
	end
	local part = ghostPart("CoffeePuddle", PUDDLE)
	part.Shape = Enum.PartType.Cylinder
	part.Transparency = 0.12
	part.Reflectance = 0.25
	part.Parent = fx
	local puddle: Puddle = {
		part = part,
		position = position,
		normal = normal,
		size = 0.2,
		target = math.random(55, 85) / 100,
		stretch = math.random(80, 120) / 100, -- slightly oval, not perfectly round
		bornAt = now,
	}
	placePuddle(puddle)
	table.insert(puddles, puddle)
end

local function randomDirection(): Vector3
	local direction
	repeat
		direction = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
	until direction.Magnitude > 0.05 and direction.Magnitude <= 1
	return direction.Unit
end

-- Some coffee left a thrown cup: make `amount` (share of a full cup) worth of drops.
local carry: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function spill(cup: Model, amount: number)
	local count = amount * cfg.DropsPerCup + (carry[cup] or 0)
	local whole = math.floor(count)
	carry[cup] = count - whole
	local splash = amount >= 0.2
	local now = os.clock()
	for _ = 1, whole do
		if #drops >= cfg.MaxDrops then
			break
		end
		table.insert(drops, {
			part = getDropPart(),
			position = Vector3.zero,
			velocity = Vector3.zero,
			age = 0,
			-- Spread pouring drops over the next tenth of a second so the stream looks smooth.
			startAt = now + (if splash then math.random() * 0.05 else math.random() * 0.1),
			cup = cup,
			splash = splash,
		})
	end
end

local function watchCup(cup: Instance)
	if not cup:IsA("Model") then
		return
	end
	local lastFill = cup:GetAttribute("Fill") or 1
	cup:GetAttributeChangedSignal("Fill"):Connect(function()
		local fill = cup:GetAttribute("Fill") or 0
		if fill < lastFill then
			spill(cup, lastFill - fill)
		end
		lastFill = fill
	end)
end
task.spawn(function()
	local folder = workspace:WaitForChild("ThrownCoffee")
	thrownFolder = folder
	folder.ChildAdded:Connect(watchCup)
	for _, cup in folder:GetChildren() do
		watchCup(cup)
	end
end)

local function launchDrop(drop: Drop): boolean
	local cup = drop.cup
	local root = cup and cup.PrimaryPart
	if not root then
		return false
	end
	local up = root.CFrame.UpVector
	local inherited = root.AssemblyLinearVelocity * 0.4
	drop.position = (root.CFrame * CoffeeCup.MOUTH) + randomDirection() * 0.15
	if drop.splash then
		-- A burst out of the top as the lid pops.
		drop.velocity = inherited + (up * 0.5 + Vector3.yAxis * 0.8 + randomDirection() * 0.9).Unit * (8 + math.random() * 9)
	else
		-- A pour out of the mouth, wherever it's pointing.
		drop.velocity = inherited + up * (3 + math.random() * 3) + randomDirection() * 1.4
	end
	drop.part.Parent = fx
	return true
end

-------------------------------------------------------------------------------
-- Every frame
-------------------------------------------------------------------------------
local filterRefreshedAt = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	dt = math.min(dt, 1 / 20)

	-- Holding long enough turns a tap into aiming.
	local press = currentPress
	if press then
		if not equippedCup() then
			currentPress = nil
			hideArc()
		elseif not press.aiming and now - press.startedAt >= cfg.HoldTime then
			press.aiming = true
		end
		if press.aiming then
			drawArc()
		end
	end

	if now - filterRefreshedAt > 0.5 then
		filterRefreshedAt = now
		refreshDropFilter()
	end

	-- Drops: fall, and turn into puddles where they land.
	local movedParts, movedFrames = {}, {}
	for index = #drops, 1, -1 do
		local drop = drops[index]
		if now >= drop.startAt then
			local keep = true
			if drop.age == 0 and not launchDrop(drop) then
				keep = false
			else
				drop.age += dt
				drop.velocity += GRAVITY * dt
				local nextPosition = drop.position + drop.velocity * dt
				local hit = workspace:Raycast(drop.position, nextPosition - drop.position, dropParams)
				if hit then
					addToPuddle(hit.Position, hit.Normal, drop.splash)
					keep = false
				elseif drop.age > 4 then
					keep = false
				else
					drop.position = nextPosition
					table.insert(movedParts, drop.part)
					table.insert(movedFrames, CFrame.lookAt(nextPosition, nextPosition + drop.velocity))
				end
			end
			if not keep then
				releaseDrop(drop)
				table.remove(drops, index)
			end
		end
	end
	if #movedParts > 0 then
		workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- Puddles: spread out smoothly, then dry up.
	for index = #puddles, 1, -1 do
		local puddle = puddles[index]
		local age = now - puddle.bornAt
		if puddle.size < puddle.target - 0.01 then
			puddle.size += (puddle.target - puddle.size) * math.min(1, dt * 4)
			placePuddle(puddle)
		end
		if age > cfg.PuddleLifetime then
			local fade = (age - cfg.PuddleLifetime) / 3
			if fade >= 1 then
				puddle.part:Destroy()
				table.remove(puddles, index)
			else
				puddle.part.Transparency = 0.12 + 0.88 * fade
			end
		end
	end
end)

-- After the camera has been placed (and bobbed), draw the cup in front of it.
RunService:BindToRenderStep("CoffeeView", Enum.RenderPriority.Camera.Value + 2, updateView)

player.CharacterAdded:Connect(function()
	currentPress = nil
	sipStartedAt = nil
	hideArc()
	clearView()
end)
