--[[
	Water engine
	============
	Realistic water for Roblox, in two parts:

	  * Surfaces: lakes, ponds, pools. Rolling waves, ripples that spread and
	    bounce off the shore, shallow-to-deep colour, foam, reflections.
	  * Liquid: water you can pour, spray and splash. Drops flow together as
	    one liquid and are drawn as a single smooth surface, not balls.

	HOW TO USE IT IN A GAME
	  1. Put this folder in ReplicatedStorage (any game).
	  2. On the server, make water with Water.createSurface / Water.createEmitter
	     (or tag your own parts, see below).
	  3. In a LocalScript: require(ReplicatedStorage.<path>.Water).start()
	  4. Published games: Creator Dashboard > your experience > turn on
	     "Enable Mesh / Image APIs". Without it the water is drawn in simple
	     mode (drops as little balls, lakes as flat sheets). See Water.onFallback.

	TAGGING YOUR OWN PARTS (no code needed on the server)
	  Surface: an anchored part tagged "WaterSurface". Its top face is the water
	    level. Attributes (all optional): Shape ("Box" or "Circle"),
	    WaveHeight, WaveLength, WaveSpeed, Choppiness (0-1), ShallowColor,
	    DeepColor, WaterTransparency, WaterReflectance, ShoreFade (bool).
	  Liquid: an unrotated part tagged "WaterEmitter". Its box is where the
	    liquid can go. Put Attachments named "Nozzle" inside it; each one pours
	    out of its front (LookVector). Attributes: Rate (drops per second per
	    nozzle), Speed, Spread (degrees), Color, Enabled (set false to stop).
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MeshUtil = require(script.MeshUtil)
local Settings = require(script.Settings)
local Surface = require(script.Surface)
local Liquid = require(script.Liquid)

local Water = {}
Water.Settings = Settings
Water.SURFACE_TAG = "WaterSurface"
Water.EMITTER_TAG = "WaterEmitter"

local SIMULATE_DISTANCE = 180 -- liquid further than this from the camera pauses

-------------------------------------------------------------------------------
-- Making water (server or client)
-------------------------------------------------------------------------------
export type SurfaceOptions = {
	parent: Instance,
	name: string?,
	top: CFrame, -- middle of the water's surface
	size: Vector3, -- X = width, Y = depth (used for swimming), Z = length
	shape: string?, -- "Box" (default) or "Circle" (fits inside the X/Z size)
	waveHeight: number?, -- studs (0.25 = a calm pond, 1.5 = rough sea)
	waveLength: number?, -- studs between the biggest wave crests
	waveSpeed: number?, -- 1 = natural
	choppiness: number?, -- 0 = smooth rolling, 1 = sharp crests
	shallowColor: Color3?,
	deepColor: Color3?,
	transparency: number?,
	reflectance: number?,
	shoreFade: boolean?, -- calmer, lighter, foamy water near the edges
}

function Water.createSurface(options: SurfaceOptions): Part
	local part = Instance.new("Part")
	part.Name = options.name or "Water"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = options.size
	part.CFrame = options.top * CFrame.new(0, -options.size.Y / 2, 0)
	local attributes = {
		Shape = options.shape,
		WaveHeight = options.waveHeight,
		WaveLength = options.waveLength,
		WaveSpeed = options.waveSpeed,
		Choppiness = options.choppiness,
		ShallowColor = options.shallowColor,
		DeepColor = options.deepColor,
		WaterTransparency = options.transparency,
		WaterReflectance = options.reflectance,
		ShoreFade = options.shoreFade,
	}
	for name, value in attributes do
		part:SetAttribute(name, value)
	end
	part:AddTag(Water.SURFACE_TAG)
	part.Parent = options.parent
	return part
end

export type EmitterOptions = {
	parent: Instance,
	name: string?,
	center: Vector3, -- middle of the box the liquid can move in
	size: Vector3, -- size of that box (drops that leave it vanish)
	nozzles: { CFrame }, -- where liquid comes out, pointing the way it flows
	rate: number?, -- drops per second from each nozzle
	speed: number?, -- studs per second as it leaves
	spread: number?, -- degrees
	color: Color3?,
	enabled: boolean?,
}

function Water.createEmitter(options: EmitterOptions): Part
	local part = Instance.new("Part")
	part.Name = options.name or "Liquid"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = options.size
	part.CFrame = CFrame.new(options.center)
	for _, nozzle in options.nozzles do
		local attachment = Instance.new("Attachment")
		attachment.Name = "Nozzle"
		attachment.CFrame = part.CFrame:ToObjectSpace(nozzle)
		attachment.Parent = part
	end
	part:SetAttribute("Rate", options.rate)
	part:SetAttribute("Speed", options.speed)
	part:SetAttribute("Spread", options.spread)
	part:SetAttribute("Color", options.color)
	part:SetAttribute("Enabled", if options.enabled == nil then true else options.enabled)
	part:AddTag(Water.EMITTER_TAG)
	part.Parent = options.parent
	return part
end

-- Server only: fills the space under a surface with Roblox terrain water so
-- players can swim in it. The terrain water itself is made invisible, so you
-- only see the engine's surface. (This changes how ALL terrain water looks.)
function Water.makeSwimmable(surface: BasePart, terrain: Terrain)
	local level = surface.Position.Y + surface.Size.Y / 2
	local depth = surface.Size.Y
	local middle = Vector3.new(surface.Position.X, level - depth / 2, surface.Position.Z)
	if surface:GetAttribute("Shape") == "Circle" then
		local radius = math.min(surface.Size.X, surface.Size.Z) / 2
		terrain:FillCylinder(CFrame.new(middle), depth, radius, Enum.Material.Water)
	else
		terrain:FillBlock(CFrame.new(middle) * surface.CFrame.Rotation, Vector3.new(surface.Size.X, depth, surface.Size.Z), Enum.Material.Water)
	end
	terrain.WaterTransparency = 1
	terrain.WaterReflectance = 0
	terrain.WaterWaveSize = 0
	terrain.WaterWaveSpeed = 0
	local deep = surface:GetAttribute("DeepColor")
	if typeof(deep) == "Color3" then
		terrain.WaterColor = deep -- the tint you see while underwater
	end
end

-------------------------------------------------------------------------------
-- Running (client only)
-------------------------------------------------------------------------------
local surfaces: { [BasePart]: any } = {}
local bodies: { [any]: any } = {} -- emitter part (or a temporary key) -> Liquid
local visuals: Folder? = nil
local params: RaycastParams? = nil
local tier = nil
local started = false

local function surfaceAt(position: Vector3): any?
	for _, surface in surfaces do
		if surface:contains(position) then
			return surface
		end
	end
	return nil
end

-- Called for every moving drop: did it just fall into a lake?
local function hitWater(from: Vector3, to: Vector3, speed: number): boolean
	if to.Y >= from.Y then
		return false
	end
	for _, surface in surfaces do
		if surface:contains(to) then
			local level = surface:levelAt(to)
			if from.Y >= level - 0.1 and to.Y < level then
				surface:ripple(to, math.min(speed * 0.012, 0.35))
				return true
			end
		end
	end
	return false
end

-- Something went wrong building or updating water: note why (switches all
-- water to simple mode) and carry on.
local function failed(what: string, problem: any)
	local reason = what .. ": " .. tostring(problem)
	warn("[Water] " .. reason)
	MeshUtil.noteFallback(reason)
end

local function newBody(center: Vector3, size: Vector3, color: Color3?, source: BasePart?, cohesion: number?, grip: number?)
	local options = {
		cohesion = cohesion,
		grip = grip,
		center = center,
		size = size,
		color = color,
		tier = tier,
		settings = Settings,
		parent = visuals :: Folder,
		params = params :: RaycastParams,
		hitWater = hitWater,
		source = source,
	}
	local ok, result = pcall(Liquid.new, options)
	if ok then
		return result
	end
	failed("making liquid", result)
	return Liquid.new(options) -- simple mode now, so no meshes are tried
end

local function addSurface(part: Instance)
	if not part:IsA("BasePart") or surfaces[part] or not part:IsDescendantOf(workspace) then
		return
	end
	local ok, result = pcall(Surface.new, part, tier, visuals)
	if not ok then
		failed("making a water surface", result)
		ok, result = pcall(Surface.new, part, tier, visuals) -- simple mode now
	end
	if ok then
		surfaces[part] = result
	end
end

local function removeSurface(part: Instance)
	local surface = surfaces[part :: BasePart]
	if surface then
		surface:destroy()
		surfaces[part :: BasePart] = nil
	end
end

local function addEmitter(part: Instance)
	if not part:IsA("BasePart") or bodies[part] or not part:IsDescendantOf(workspace) then
		return
	end
	local color = part:GetAttribute("Color")
	local body = newBody(part.Position, part.Size, if typeof(color) == "Color3" then color else nil, part)
	local function addNozzle(child: Instance)
		if child:IsA("Attachment") and child.Name == "Nozzle" then
			body:addNozzle(child)
		end
	end
	for _, child in part:GetChildren() do
		addNozzle(child)
	end
	part.ChildAdded:Connect(addNozzle)
	bodies[part] = body
end

local function removeEmitter(part: Instance)
	local body = bodies[part]
	if body then
		body:destroy()
		bodies[part] = nil
	end
end

-- Splash some liquid into the world (a bucket thrown, someone jumping in...).
-- `velocity` is the average direction and speed; drops scatter around it.
function Water.splash(position: Vector3, velocity: Vector3?, amount: number?, color: Color3?)
	if not started then
		return
	end
	local body = nil
	for _, candidate in bodies do
		if candidate:contains(position) then
			body = candidate
			break
		end
	end
	if not body then
		body = newBody(position + Vector3.new(0, 4, 0), Vector3.new(24, 20, 24), color, nil)
		bodies[body] = body
	end
	local base = velocity or Vector3.new(0, 14, 0)
	local count = math.floor((amount or 30) * tier.EmitScale + 0.5)
	for _ = 1, count do
		local scatter = Vector3.new(math.random() - 0.5, math.random() * 0.5, math.random() - 0.5) * (base.Magnitude * 0.9 + 4)
		local offset = Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5) * 1.2
		body:add(position + offset, base + scatter)
	end
end

-- Throw a ball of liquid: exactly `amount` drops (on every device, up to the
-- quality's limit) packed into a sphere, all moving at `velocity`. `radius` is
-- the ball's size for 40 drops; it grows with the number of drops so they
-- aren't squashed together. `cohesion` (default 1) is how strongly the water
-- pulls back together; `grip` (default 1) is how quickly it stops sliding on
-- floors. A ball needs about 90 drops to land as one connected splash. After that the engine's physics takes over
-- (it holds together in flight, falls, splashes and spreads, and ripples any
-- lake it lands in). Used for water bending.
local MAX_LAUNCHED = 6 -- most thrown balls alive at once (each is its own mesh)
local launched: { any } = {}
function Water.launch(position: Vector3, velocity: Vector3, amount: number?, radius: number?, color: Color3?, cohesion: number?, grip: number?)
	if not started then
		return nil
	end
	-- Trace roughly where it will fly, so its box can hold the whole trip.
	local gravity = Vector3.new(0, -Settings.Gravity, 0)
	local low, high = position, position
	local point, speed = position, velocity
	for _ = 1, 40 do -- up to 4 seconds, in tenths of a second
		local nextPoint = point + speed * 0.1 + gravity * 0.005
		local hit = workspace:Raycast(point, nextPoint - point, params :: RaycastParams)
		point = if hit then hit.Position else nextPoint
		low, high = low:Min(point), high:Max(point)
		if hit then
			break
		end
		speed += gravity * 0.1
	end
	local pad = Vector3.new(14, 10, 14) -- room for the splash to spread
	local size = (high - low + pad * 2):Min(Vector3.new(500, 300, 500))
	local body = newBody((low + high) / 2, size, color, nil, cohesion, grip)
	bodies[body] = body

	-- Too many at once? Let the oldest one go.
	table.insert(launched, body)
	while #launched > MAX_LAUNCHED do
		local oldest = table.remove(launched, 1)
		if bodies[oldest] then
			oldest:destroy()
			bodies[oldest] = nil
		end
	end

	local count = math.min(tier.MaxParticles, math.max(8, math.floor(amount or 90)))
	local ballRadius = (radius or 1.1) * (count / 40) ^ (1 / 3)
	for _ = 1, count do
		local offset
		repeat
			offset = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
		until offset.Magnitude <= 1
		body:add(position + offset * ballRadius, velocity + offset * 0.6)
	end
	return body
end

-- Called once (with Roblox's reason) if meshes can't be made and the water is
-- being drawn in simple mode. In a published game the usual reason is that
-- "Enable Mesh / Image APIs" is switched off.
function Water.onFallback(callback: (reason: string) -> ())
	MeshUtil.onFallback = callback
	if MeshUtil.fallbackReason then
		task.spawn(callback, MeshUtil.fallbackReason)
	end
end

-- Make rings on whatever lake is at `position`.
function Water.ripple(position: Vector3, strength: number?)
	local surface = surfaceAt(position)
	if surface then
		surface:ripple(position, strength or 0.4)
	end
end

-- Water level at `position`, or nil if there's no surface there.
function Water.levelAt(position: Vector3): number?
	local surface = surfaceAt(position)
	return if surface then surface:levelAt(position) else nil
end

-- People wading and swimming push ripples ahead of them; jumping in splashes.
local wakeClock = 0
local lastSplash: { [Model]: number } = {}
local function wakes(dt: number)
	wakeClock += dt
	if wakeClock < 0.08 then
		return
	end
	local elapsed = wakeClock
	wakeClock = 0
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then
			local position = root.Position
			local surface = surfaceAt(position)
			if surface then
				local level = surface:levelAt(position)
				local feet = position.Y - 3
				if feet < level + 0.3 and position.Y > level - 3.5 then
					local velocity = root.AssemblyLinearVelocity
					local flat = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
					if flat > 1 then
						surface:ripple(Vector3.new(position.X, level, position.Z), math.min(flat * 0.006, 0.25) * Settings.WakeStrength * elapsed / 0.08)
					end
					if velocity.Y < -22 and (now - (lastSplash[character] or 0)) > 1 then
						lastSplash[character] = now
						surface:ripple(Vector3.new(position.X, level, position.Z), 1.2)
						Water.splash(Vector3.new(position.X, level + 0.4, position.Z), Vector3.new(0, math.min(-velocity.Y * 0.35, 22), 0), 36)
					end
				end
			end
		end
	end
end

function Water.start()
	if started then
		return
	end
	assert(RunService:IsClient(), "Water.start() goes in a LocalScript")
	started = true
	tier = Settings.tier()

	local folder = Instance.new("Folder")
	folder.Name = "WaterVisuals"
	folder.Parent = workspace
	visuals = folder

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { folder }
	rayParams.IgnoreWater = true
	params = rayParams

	-- The update loop starts first, so water always moves even if setting up
	-- the lakes and fountains below takes a while or goes wrong.
	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 1 / 15)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position

		for part, surface in surfaces do
			if not part.Parent then
				removeSurface(part)
			elseif (part.Position - eye).Magnitude - part.Size.Magnitude / 2 < Settings.SurfaceUpdateDistance then
				local ok, problem = pcall(surface.update, surface, dt, eye)
				if not ok then
					failed("updating a water surface", problem)
					surface:toSimple(visuals :: Folder)
				end
			end
		end

		wakes(dt)

		for key, body in bodies do
			local near = (body.center - eye).Magnitude - body.half.Magnitude < SIMULATE_DISTANCE
			if typeof(key) == "Instance" and not key.Parent then
				removeEmitter(key)
			elseif near or body:count() > 0 and not body.source then
				local ok, keep = pcall(body.update, body, dt)
				if not ok then
					failed("updating liquid", keep)
					body:toSimple(visuals :: Folder)
				elseif not keep then
					body:destroy()
					bodies[key] = nil
				end
			else
				body:idle()
			end
		end
	end)

	CollectionService:GetInstanceAddedSignal(Water.SURFACE_TAG):Connect(addSurface)
	CollectionService:GetInstanceRemovedSignal(Water.SURFACE_TAG):Connect(removeSurface)
	for _, part in CollectionService:GetTagged(Water.SURFACE_TAG) do
		addSurface(part)
	end
	CollectionService:GetInstanceAddedSignal(Water.EMITTER_TAG):Connect(addEmitter)
	CollectionService:GetInstanceRemovedSignal(Water.EMITTER_TAG):Connect(removeEmitter)
	for _, part in CollectionService:GetTagged(Water.EMITTER_TAG) do
		addEmitter(part)
	end
end

return Water
