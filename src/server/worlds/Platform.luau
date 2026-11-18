-- The setting: a frutiger aero bedroom floating in the sky (no walls), loaded by
-- its Toolbox ID. If it can't be loaded, a plain gray platform is used instead.
local AssetLoader = require(script.Parent.Parent.AssetLoader)

local function grayPlatform(Kit, folder: Instance, O: Vector3)
	local SIZE, THICKNESS = 30, 2
	Kit.part(
		folder,
		"Platform",
		Vector3.new(SIZE, THICKNESS, SIZE),
		CFrame.new(O + Vector3.new(0, -THICKNESS / 2, 0)),
		Color3.fromRGB(128, 130, 136),
		Enum.Material.Concrete
	)
	return CFrame.lookAt(O + Vector3.new(0, 3, 0), O + Vector3.new(0, 3, 10))
end

-- Sets the bedroom down with its floor at height 0, centred on O. Returns where
-- the player should appear, or nil if something is wrong with the model.
local function placeBedroom(model: Instance, folder: Instance, O: Vector3): CFrame?
	if not model:IsA("Model") then
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	local cf, size = model:GetBoundingBox()
	-- Centre on O (keeping its rotation), bottom at height 0 for now.
	model:PivotTo(model:GetPivot() * (cf:Inverse() * CFrame.new(O + Vector3.new(0, size.Y / 2, 0))))
	model.Parent = folder
	print(("[Bedroom] loaded, %.0f x %.0f x %.0f studs"):format(size.X, size.Y, size.Z))

	-- Find the floor: the lowest upward-facing surface across a grid of points.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local hits = {}
	local floorY = math.huge
	local steps = 7
	for i = 0, steps do
		for j = 0, steps do
			local x = O.X + (i / steps - 0.5) * size.X * 0.8
			local z = O.Z + (j / steps - 0.5) * size.Z * 0.8
			local hit = workspace:Raycast(Vector3.new(x, O.Y + size.Y + 50, z), Vector3.new(0, -(size.Y + 100), 0), params)
			if hit and hit.Normal.Y > 0.9 then
				table.insert(hits, hit.Position)
				floorY = math.min(floorY, hit.Position.Y)
			end
		end
	end
	if #hits == 0 then
		return CFrame.lookAt(O + Vector3.new(0, size.Y + 3, 0), O + Vector3.new(0, size.Y + 3, 10))
	end
	model:PivotTo(model:GetPivot() + Vector3.new(0, O.Y - floorY, 0))

	-- Stand on a bare patch of floor as near the middle as possible.
	local best, bestDist = nil, math.huge
	for _, p in hits do
		if math.abs(p.Y - floorY) < 0.5 then
			local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(O.X, 0, O.Z)).Magnitude
			if d < bestDist then
				best, bestDist = p, d
			end
		end
	end
	local spot = (best or Vector3.new(O.X, floorY, O.Z)) + Vector3.new(0, O.Y - floorY, 0)
	return CFrame.lookAt(spot + Vector3.new(0, 3, 0), spot + Vector3.new(0, 3, 10))
end

return function(Kit, Worlds, parent: Instance, _terrain: Terrain?)
	local world = Worlds.get("Platform")
	local O = world.Origin
	local folder = Kit.folder(parent, "Platform")

	local arrival: CFrame? = nil
	local model = AssetLoader.bedroom()
	if model then
		local ok, result = pcall(placeBedroom, model, folder, O)
		if ok then
			arrival = result
		else
			warn("[Bedroom] couldn't set it up: " .. tostring(result))
		end
	end
	if not arrival then
		if model then
			model:Destroy()
		end
		arrival = grayPlatform(Kit, folder, O)
	end
	return { arrival = arrival }
end
