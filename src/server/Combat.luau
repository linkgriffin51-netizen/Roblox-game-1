-- Shared shooting code for players and enemies: one raycast, damage, and a
-- bullet tracer everyone can see.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Combat = {}

export type ShotOptions = {
	damage: number,
	headshotMultiplier: number,
	range: number,
	ignore: { Instance }, -- things the bullet passes through (the shooter, allies)
	tracerFrom: Vector3?, -- where the tracer line starts (the gun's muzzle)
	attackerId: number, -- player's UserId, or -1 for enemies
	canDamage: ((humanoid: Humanoid) -> boolean)?, -- who this shot is allowed to hurt
}

local function showTracer(from: Vector3, to: Vector3)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end
	local tracer = Instance.new("Part")
	tracer.Name = "Tracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Config.Rifle.TracerColor
	tracer.Size = Vector3.new(0.1, 0.1, distance)
	tracer.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, Config.Rifle.TracerLifetime)
end

-- Fires one bullet from `origin` toward `target`. Returns the humanoid that was hit, if any.
function Combat.fire(origin: Vector3, target: Vector3, options: ShotOptions): Humanoid?
	local offset = target - origin
	if offset.Magnitude < 0.01 then
		return nil
	end
	local direction = offset.Unit * options.range

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = options.ignore

	local result = workspace:Raycast(origin, direction, params)
	local hitPosition = if result then result.Position else origin + direction
	local hitHumanoid: Humanoid? = nil

	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and (options.canDamage == nil or options.canDamage(humanoid)) then
			local damage = options.damage
			if result.Instance.Name == "Head" then
				damage *= options.headshotMultiplier
			end
			-- Remember who hit them last so kills can be credited.
			humanoid:SetAttribute("LastAttacker", options.attackerId)
			humanoid:TakeDamage(damage) -- TakeDamage respects spawn force fields
			hitHumanoid = humanoid
		end
	end

	showTracer(options.tracerFrom or origin, hitPosition)
	return hitHumanoid
end

return Combat
