-- The setting: a frutiger aero blue platform floating in the sky. 30 studs long
-- and wide, with its top at height 0. Wavy channels are carved into the top,
-- and the floor of each channel is white, like foam.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetLoader = require(script.Parent.Parent.AssetLoader)
local Config = require(ReplicatedStorage.Shared.Config)

local SIZE = 30
local HALF = SIZE / 2
local SLICE = 0.12 -- how finely the waves are cut (thin enough to look smooth)
local CARVE = 0.4 -- how deep the channels are
local ROWS = { -9, -4.5, 0, 4.5, 9 }
local GROOVE_HALF = 0.45 -- half the channel width
local WAVE_HEIGHT, WAVE_SPEED = 1.3, 0.45

local TOP_BLUE = Color3.fromRGB(70, 170, 235)
local SIDE_BLUE = Color3.fromRGB(40, 125, 215)
local FOAM_WHITE = Color3.fromRGB(245, 252, 255)


-- Where the wave channels run: z of channel number k at a given x.
local function channelZ(k: number, x: number): number
	return ROWS[k] + WAVE_HEIGHT * math.sin(x * WAVE_SPEED + k * 1.1)
end

local CHANNEL_TOP = 1.25 -- half-width where a channel starts to dip
local CHANNEL_FLOOR = 0.3 -- half-width of its flat white bottom

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far into a channel a point is: 0 = on the surface, 1 = at the bottom.
local function depthAt(x: number, z: number): number
	local best = 0
	for k = 1, #ROWS do
		local slope = WAVE_HEIGHT * WAVE_SPEED * math.cos(x * WAVE_SPEED + k * 1.1)
		local d = math.abs(z - channelZ(k, x)) / math.sqrt(1 + slope * slope)
		best = math.max(best, smooth((CHANNEL_TOP - d) / (CHANNEL_TOP - CHANNEL_FLOOR)))
	end
	return best
end

-- One smooth mesh for the whole carved top (and the platform's sides). Returns
-- true if it worked. Needs "Enable Mesh / Image APIs" in published games.
local function carvedMesh(folder: Instance, O: Vector3): boolean
	local AssetService = game:GetService("AssetService")
	local STEP = 0.25
	local N = math.floor(SIZE / STEP + 0.5)
	local DROP = 0.7 -- how far the sides reach down
	local SHIFT = DROP / 2 -- keeps the mesh centred on its own middle

	local okMesh, mesh = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not okMesh or not mesh then
		warn("[Platform] Couldn't make a mesh, using the blocky floor instead: " .. tostring(mesh))
		return false
	end

	local ok, err = pcall(function()
		local function top(i: number, j: number)
			local x, z = -HALF + i * SIZE / N, -HALF + j * SIZE / N
			local d = depthAt(x, z)
			return Vector3.new(x, -CARVE * d + SHIFT, z), d, x, z
		end

		local verts, norms, cols = {}, {}, {}
		local stride = N + 1
		for j = 0, N do
			for i = 0, N do
				local pos, d, x, z = top(i, j)
				local e = 0.05
				local hx = (depthAt(x + e, z) - depthAt(x - e, z)) / (2 * e) * -CARVE
				local hz = (depthAt(x, z + e) - depthAt(x, z - e)) / (2 * e) * -CARVE
				local n = Vector3.new(-hx, 1, -hz).Unit
				local index = j * stride + i + 1
				verts[index] = mesh:AddVertex(pos)
				norms[index] = mesh:AddNormal(n)
				cols[index] = mesh:AddColor(TOP_BLUE:Lerp(FOAM_WHITE, smooth(d * 1.15)), 1)
			end
		end
		for j = 0, N - 1 do
			for i = 0, N - 1 do
				local a = j * stride + i + 1
				local b, c, d = a + 1, a + stride, a + stride + 1
				for _, tri in { { a, c, b }, { b, c, d } } do
					local f = mesh:AddTriangle(verts[tri[1]], verts[tri[2]], verts[tri[3]])
					mesh:SetFaceNormals(f, { norms[tri[1]], norms[tri[2]], norms[tri[3]] })
					mesh:SetFaceColors(f, { cols[tri[1]], cols[tri[2]], cols[tri[3]] })
				end
			end
		end

		-- Sides: walls from the top edge down, seen from outside.
		local sideColor = mesh:AddColor(SIDE_BLUE, 1)
		local function wall(pa: Vector3, pb: Vector3, outward: Vector3)
			local na = mesh:AddNormal(outward)
			local lowA = Vector3.new(pa.X, SHIFT - DROP, pa.Z)
			local lowB = Vector3.new(pb.X, SHIFT - DROP, pb.Z)
			local va, vb = mesh:AddVertex(pa), mesh:AddVertex(pb)
			local la, lb = mesh:AddVertex(lowA), mesh:AddVertex(lowB)
			for _, tri in { { va, lb, la }, { va, vb, lb }, { va, la, lb }, { va, lb, vb } } do
				local f = mesh:AddTriangle(tri[1], tri[2], tri[3])
				mesh:SetFaceNormals(f, { na, na, na })
				mesh:SetFaceColors(f, { sideColor, sideColor, sideColor })
			end
		end
		for i = 0, N - 1 do
			wall((top(i, 0)), (top(i + 1, 0)), Vector3.new(0, 0, -1))
			wall((top(i, N)), (top(i + 1, N)), Vector3.new(0, 0, 1))
			wall((top(0, i)), (top(0, i + 1)), Vector3.new(-1, 0, 0))
			wall((top(N, i)), (top(N, i + 1)), Vector3.new(1, 0, 0))
		end

		-- An invisible corner-to-corner triangle so the mesh's box is centred.
		local half = Vector3.new(HALF, DROP / 2, HALF)
		local b1, b2, b3 = mesh:AddVertex(-half), mesh:AddVertex(half), mesh:AddVertex(half)
		mesh:AddTriangle(b1, b2, b3)
	end)
	if not ok then
		warn("[Platform] Couldn't build the smooth floor, using the blocky floor instead: " .. tostring(err))
		return false
	end

	local done, part, partErr = false, nil :: MeshPart?, nil :: any
	task.spawn(function()
		local okPart, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
		end)
		if okPart then
			part = result
		else
			partErr = result
		end
		done = true
	end)
	local startedAt = os.clock()
	while not done and os.clock() - startedAt < 8 do
		task.wait()
	end
	if not part then
		warn("[Platform] Couldn't make the floor mesh, using the blocky floor instead: " .. tostring(partErr or "timed out"))
		return false
	end
	part.Name = "CarvedFloor"
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(O + Vector3.new(0, -DROP / 2, 0)) -- the mesh sits half a drop above its middle
	part.Parent = folder
	return true
end

-- Sets the sofa on the far edge (the +Z side, in front of where players arrive),
-- facing the middle with its back to the edge. Works out which way the model
-- faces from where its tall back cushions are.
local function placeSofa(model: Model, folder: Instance, O: Vector3)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = true
			if d:IsA("MeshPart") then
				d.CollisionFidelity = Enum.CollisionFidelity.Box
			end
		end
	end
	-- Scale to the width in Config.
	print(("[Sofa] loaded with %d parts"):format(#model:GetDescendants()))
	local cf, size = model:GetBoundingBox()
	local width = math.max(size.X, size.Z)
	model:ScaleTo(model:GetScale() * Config.Assets.SofaWidth / width)
	cf, size = model:GetBoundingBox()

	-- The long side is the width; the other is depth. The back is the end where
	-- the highest parts are.
	local depthAxis = if size.X >= size.Z then cf.LookVector else cf.RightVector
	local top = cf.Position.Y + size.Y / 2
	local sum, count = 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Position.Y + d.Size.Y / 2 > top - size.Y * 0.2 then
			sum += (d.Position - cf.Position):Dot(depthAxis)
			count += 1
		end
	end
	local backDir = depthAxis * (if sum >= 0 then 1 else -1)
	backDir = Vector3.new(backDir.X, 0, backDir.Z).Unit
	local angle = math.atan2(backDir:Cross(Vector3.zAxis).Y, backDir:Dot(Vector3.zAxis))
	model:PivotTo(CFrame.Angles(0, angle, 0) * model:GetPivot())

	cf, size = model:GetBoundingBox()
	local target = Vector3.new(O.X, O.Y + size.Y / 2 - 0.05, O.Z + HALF - size.Z / 2 - 0.6)
	model:PivotTo(model:GetPivot() + (target - cf.Position))
	model.Parent = folder
	print(("[Sofa] placed, %.1f x %.1f x %.1f studs"):format(size.X, size.Y, size.Z))
end

return function(Kit, Worlds, parent: Instance, _terrain: Terrain?)
	local world = Worlds.get("Platform")
	local O = world.Origin
	local folder = Kit.folder(parent, "Platform")

	-- The floor you walk on is one flat, invisible surface at height 0, so the
	-- carved channels are only for looking at and nobody gets caught in them.
	local floor = Kit.part(folder, "Floor", Vector3.new(SIZE, 1, SIZE), CFrame.new(O + Vector3.new(0, -0.5, 0)), FOAM_WHITE)
	floor.Transparency = 1
	floor.CanCollide = true
	floor.CastShadow = false

	-- The visible carved floor: one smooth mesh, or (if meshes aren't allowed)
	-- a floor cut from thin blocks.
	local smoothDone = carvedMesh(folder, O)
	if smoothDone then
		-- A solid block under the mesh so there are never gaps below it.
		Kit.part(folder, "Base", Vector3.new(SIZE, 1.5, SIZE), CFrame.new(O + Vector3.new(0, -0.62 - 0.75, 0)), SIDE_BLUE, Enum.Material.SmoothPlastic)
	else
		-- Underneath: a deeper blue block, with a white layer on top that shows
		-- through the carved channels.
		-- The white layer is 0.1 thick and sits on top of the blue block, with no
		-- two faces sharing the same plane (that makes the screen flicker white).
		Kit.part(folder, "Base", Vector3.new(SIZE, 1.5, SIZE), CFrame.new(O + Vector3.new(0, -CARVE - 0.1 - 0.75, 0)), SIDE_BLUE, Enum.Material.SmoothPlastic)
		Kit.part(folder, "Foam", Vector3.new(SIZE, 0.1, SIZE), CFrame.new(O + Vector3.new(0, -CARVE - 0.05, 0)), FOAM_WHITE, Enum.Material.SmoothPlastic)

		-- The blue top layer, cut into thin slices so the channels can curve.
		local slices = math.floor(SIZE / SLICE)
		for i = 0, slices - 1 do
			local x = -HALF + (i + 0.5) * SLICE
			local cuts = {}
			for r, row in ROWS do
				table.insert(cuts, row + WAVE_HEIGHT * math.sin(x * WAVE_SPEED + r * 1.1))
			end
			local z0 = -HALF
			for index = 1, #cuts + 1 do
				local z1 = if cuts[index] then cuts[index] - GROOVE_HALF else HALF
				if z1 - z0 > 0.05 then
					Kit.part(
						folder,
						"Top",
						Vector3.new(SLICE, CARVE, z1 - z0),
						CFrame.new(O + Vector3.new(x, -CARVE / 2, (z0 + z1) / 2)),
						TOP_BLUE,
						Enum.Material.SmoothPlastic
					)
				end
				if cuts[index] then
					z0 = cuts[index] + GROOVE_HALF
				end
			end
		end
	end

	-- The sofa loads from its Toolbox ID in the background (once an ID is set).
	task.spawn(function()
		local function status(text: string)
			print("[Sofa] " .. text)
			ReplicatedStorage:SetAttribute("SofaStatus", text)
		end
		status("loading asset " .. tostring(Config.Assets.SofaId) .. "...")
		local sofa = AssetLoader.sofa()
		if not sofa then
			status("did not load: " .. tostring(AssetLoader.lastError or "the asset has nothing usable inside"))
			warn("[Sofa] the asset didn't load (see the [Assets] message above), so there is no sofa")
			return
		end
		if not sofa:IsA("Model") then
			-- A folder of parts: turn it into a model so it can be moved and scaled.
			local wrapper = Instance.new("Model")
			for _, child in sofa:GetChildren() do
				child.Parent = wrapper
			end
			sofa:Destroy()
			sofa = wrapper
		end
		local ok, err = pcall(placeSofa, sofa, folder, O)
		if not ok then
			warn("[Sofa] couldn't place it: " .. tostring(err))
			status("couldn't place it: " .. tostring(err))
			sofa:Destroy()
		else
			status("placed OK")
		end
	end)

	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") and part ~= floor then
			part.CanCollide = false
		end
	end

	return {
		arrival = CFrame.lookAt(O + Vector3.new(0, 3, 0), O + Vector3.new(0, 3, 10)),
	}
end
