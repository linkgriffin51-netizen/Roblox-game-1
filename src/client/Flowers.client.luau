-- Makes the dandelion stems sway gently in the breeze, and bend away from
-- anyone walking through them, then spring back.
-- This runs only on your own device, so it costs the server nothing, and it only
-- animates flowers near your camera.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local cfg = Config.Flowers

local TAG = "SwayStem"
local WIND = math.rad(cfg.WindAngle)
local PUSH = math.rad(cfg.PushAngle)

type Stem = {
	part: BasePart,
	root: CFrame, -- the base of the plant, where the stems bend from
	offset: CFrame, -- the stems' resting position relative to the root
	phase: number, -- so neighbouring flowers don't all sway in step
	bendX: number, -- current bend (radians, sideways in world X / Z)
	bendZ: number,
	speedX: number,
	speedZ: number,
}

local stems: { [BasePart]: Stem } = {}
local nearby: { Stem } = {}

local function add(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local root = part:GetAttribute("SwayRoot")
	local offset = part:GetAttribute("SwayOffset")
	if typeof(root) ~= "CFrame" or typeof(offset) ~= "CFrame" then
		return
	end
	stems[part] = {
		part = part,
		root = root,
		offset = offset,
		phase = (root.X * 0.37 + root.Z * 0.61) % (math.pi * 2),
		bendX = 0,
		bendZ = 0,
		speedX = 0,
		speedZ = 0,
	}
end

local function remove(part: Instance)
	stems[part :: BasePart] = nil
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, part in CollectionService:GetTagged(TAG) do
	add(part)
end

-- Every half second, work out which flowers are close enough to bother animating.
task.spawn(function()
	while true do
		local camera = workspace.CurrentCamera
		local list = {}
		if camera then
			local eye = camera.CFrame.Position
			local range = cfg.UpdateDistance
			for _, stem in stems do
				if (stem.root.Position - eye).Magnitude < range then
					table.insert(list, stem)
				end
			end
		end
		nearby = list
		task.wait(0.5)
	end
end)

local parts: { BasePart } = {}
local frames: { CFrame } = {}

RunService.Heartbeat:Connect(function(dt)
	if #nearby == 0 then
		return
	end
	dt = math.min(dt, 1 / 20) -- keep the springs steady if the game hitches

	-- Where everyone's feet are.
	local walkers: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(walkers, root.Position)
		end
	end

	local time = os.clock()
	table.clear(parts)
	table.clear(frames)
	for _, stem in nearby do
		if stem.part.Parent then
			local base = stem.root.Position

			-- Bend away from anyone standing in the flowers.
			local targetX, targetZ = 0, 0
			for _, position in walkers do
				local dx, dz = base.X - position.X, base.Z - position.Z
				local distance = math.sqrt(dx * dx + dz * dz)
				if distance < cfg.PushRadius and math.abs(position.Y - base.Y) < 7 then
					local strength = 1 - distance / cfg.PushRadius
					if distance > 0.01 then
						targetX += dx / distance * strength * PUSH
						targetZ += dz / distance * strength * PUSH
					end
				end
			end

			-- A springy stem: it leans toward the target, overshoots a little, and settles.
			stem.speedX += ((targetX - stem.bendX) * cfg.Stiffness - stem.speedX * cfg.Damping) * dt
			stem.speedZ += ((targetZ - stem.bendZ) * cfg.Stiffness - stem.speedZ * cfg.Damping) * dt
			stem.bendX += stem.speedX * dt
			stem.bendZ += stem.speedZ * dt

			-- The breeze, on top.
			local windX = math.sin(time * cfg.WindSpeed + stem.phase) * WIND
			local windZ = math.sin(time * cfg.WindSpeed * 0.8 + stem.phase * 1.7) * WIND * 0.6

			-- Tip the stems toward (leanX, leanZ) by turning them about their root.
			local leanX, leanZ = stem.bendX + windX, stem.bendZ + windZ
			local angle = math.sqrt(leanX * leanX + leanZ * leanZ)
			local frame = stem.root
			if angle > 1e-4 then
				local axis = Vector3.new(leanZ, 0, -leanX) / angle
				frame = CFrame.new(base) * CFrame.fromAxisAngle(axis, angle) * stem.root.Rotation
			end
			table.insert(parts, stem.part)
			table.insert(frames, frame * stem.offset)
		end
	end
	-- Moving them all in one call is much faster than one at a time.
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)
