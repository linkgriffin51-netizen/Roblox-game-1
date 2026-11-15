-- Builds the whole map out of parts: a dirty concrete floor, a central
-- warehouse, four corner buildings joined by hallways, small shacks and
-- bunkers, and cover scattered around.
local MapBuilder = {}

local WALL = 1 -- wall thickness in studs

export type Opening = { at: number, width: number, bottom: number, top: number }
export type Rect = { minX: number, maxX: number, minZ: number, maxZ: number }
export type Style = { wall: Color3, material: Enum.Material, floor: Color3, floorMaterial: Enum.Material }

-- Small random number generator with a fixed seed, so the map is the same every time.
local function newRandom(seed: number)
	local state = seed
	local rng = {}
	function rng.number(min: number, max: number): number
		state = (state * 1103515245 + 12345) % 2147483648
		return min + (state / 2147483648) * (max - min)
	end
	function rng.integer(min: number, max: number): number
		return math.min(max, math.floor(rng.number(min, max + 1)))
	end
	return rng
end

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function door(at: number): Opening
	return { at = at, width = 6, bottom = 0, top = 8 }
end
local function window(at: number): Opening
	return { at = at, width = 6, bottom = 3.5, top = 7 }
end
local function garage(at: number): Opening
	return { at = at, width = 14, bottom = 0, top = 12 }
end

-- A straight wall with door and window holes cut out of it.
-- axis "X": runs along X at z = fixed. axis "Z": runs along Z at x = fixed.
local function buildWall(parent: Instance, axis: string, fixed: number, from: number, to: number, height: number, openings: { Opening }, style: Style)
	local function solid(a: number, b: number, y0: number, y1: number)
		if b - a < 0.05 or y1 - y0 < 0.05 then
			return
		end
		local mid, length, y = (a + b) / 2, b - a, (y0 + y1) / 2
		if axis == "X" then
			makePart(parent, "Wall", Vector3.new(length, y1 - y0, WALL), CFrame.new(mid, y, fixed), style.wall, style.material)
		else
			makePart(parent, "Wall", Vector3.new(WALL, y1 - y0, length), CFrame.new(fixed, y, mid), style.wall, style.material)
		end
	end

	local sorted = table.clone(openings)
	table.sort(sorted, function(a, b)
		return a.at < b.at
	end)
	local cursor = from
	for _, opening in sorted do
		local low = math.max(from, opening.at - opening.width / 2)
		local high = math.min(to, opening.at + opening.width / 2)
		solid(cursor, low, 0, height)
		solid(low, high, 0, opening.bottom) -- below a window
		solid(low, high, math.min(opening.top, height), height) -- above the hole
		cursor = high
	end
	solid(cursor, to, 0, height)
end

local function addLamp(parent: Instance, x: number, y: number, z: number, range: number)
	local lamp = makePart(parent, "Lamp", Vector3.new(2, 0.3, 2), CFrame.new(x, y, z), Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	lamp.CanCollide = false
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 235, 200)
	light.Parent = lamp
end

type Openings = { N: { Opening }?, S: { Opening }?, E: { Opening }?, W: { Opening }? }

-- A rectangular building you can walk into, with a roof and a ceiling light.
local function buildBuilding(parent: Instance, name: string, cx: number, cz: number, sizeX: number, sizeZ: number, height: number, openings: Openings, style: Style): Rect
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent

	local minX, maxX = cx - sizeX / 2, cx + sizeX / 2
	local minZ, maxZ = cz - sizeZ / 2, cz + sizeZ / 2

	buildWall(folder, "X", maxZ - WALL / 2, minX, maxX, height, openings.N or {}, style)
	buildWall(folder, "X", minZ + WALL / 2, minX, maxX, height, openings.S or {}, style)
	buildWall(folder, "Z", maxX - WALL / 2, minZ + WALL, maxZ - WALL, height, openings.E or {}, style)
	buildWall(folder, "Z", minX + WALL / 2, minZ + WALL, maxZ - WALL, height, openings.W or {}, style)

	makePart(folder, "Roof", Vector3.new(sizeX + 2, 1, sizeZ + 2), CFrame.new(cx, height + 0.5, cz), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)

	-- Thin indoor floor (just for looks, you walk on the concrete underneath).
	local floor = makePart(folder, "Floor", Vector3.new(sizeX - 2 * WALL, 0.1, sizeZ - 2 * WALL), CFrame.new(cx, 0.05, cz), style.floor, style.floorMaterial)
	floor.CanCollide = false

	addLamp(folder, cx, height - 0.15, cz, math.max(sizeX, sizeZ) * 0.9)
	return { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

-- An enclosed hallway with open ends. sideA is the wall at fixed - 5.5, sideB at fixed + 5.5.
local function buildHallway(parent: Instance, name: string, axis: string, fixed: number, from: number, to: number, sideA: { Opening }, sideB: { Opening }, style: Style): Rect
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent

	local height = 10
	local half = 6 -- half the outside width
	buildWall(folder, axis, fixed - half + WALL / 2, from, to, height, sideA, style)
	buildWall(folder, axis, fixed + half - WALL / 2, from, to, height, sideB, style)

	local mid, length = (from + to) / 2, to - from
	local roofSize = if axis == "X" then Vector3.new(length, 1, half * 2) else Vector3.new(half * 2, 1, length)
	local roofPosition = if axis == "X" then Vector3.new(mid, height + 0.5, fixed) else Vector3.new(fixed, height + 0.5, mid)
	makePart(folder, "Roof", roofSize, CFrame.new(roofPosition), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)

	local floorSize = if axis == "X" then Vector3.new(length, 0.1, half * 2 - 2 * WALL) else Vector3.new(half * 2 - 2 * WALL, 0.1, length)
	local floor = makePart(folder, "Floor", floorSize, CFrame.new(roofPosition.X, 0.05, roofPosition.Z), style.floor, style.floorMaterial)
	floor.CanCollide = false

	for _, fraction in { 0.25, 0.75 } do
		local along = from + length * fraction
		if axis == "X" then
			addLamp(folder, along, height - 0.15, fixed, 28)
		else
			addLamp(folder, fixed, height - 0.15, along, 28)
		end
	end

	if axis == "X" then
		return { minX = from, maxX = to, minZ = fixed - half, maxZ = fixed + half }
	end
	return { minX = fixed - half, maxX = fixed + half, minZ = from, maxZ = to }
end

local CONCRETE: Style = { wall = Color3.fromRGB(125, 122, 118), material = Enum.Material.Concrete, floor = Color3.fromRGB(88, 86, 84), floorMaterial = Enum.Material.Concrete }
local BRICK: Style = { wall = Color3.fromRGB(128, 82, 66), material = Enum.Material.Brick, floor = Color3.fromRGB(110, 86, 62), floorMaterial = Enum.Material.WoodPlanks }
local METAL: Style = { wall = Color3.fromRGB(92, 104, 112), material = Enum.Material.CorrodedMetal, floor = Color3.fromRGB(70, 72, 76), floorMaterial = Enum.Material.DiamondPlate }
local PLASTER: Style = { wall = Color3.fromRGB(150, 146, 132), material = Enum.Material.Concrete, floor = Color3.fromRGB(96, 100, 96), floorMaterial = Enum.Material.Slate }

MapBuilder.HALF_SIZE = 205 -- the map goes from -205 to 205 in both directions

export type MapInfo = { spawns: { Vector3 }, enemySpots: { Vector3 }, patrolPoints: { Vector3 }, buildings: { Rect } }

function MapBuilder.build(map: Instance): MapInfo
	local half = MapBuilder.HALF_SIZE
	local buildings: { Rect } = {}
	local rng = newRandom(2026)

	---------------------------------------------------------------------------
	-- Dirty concrete ground
	---------------------------------------------------------------------------
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map

	makePart(ground, "Concrete", Vector3.new(half * 2 + 10, 4, half * 2 + 10), CFrame.new(0, -2, 0), Color3.fromRGB(104, 100, 95), Enum.Material.Concrete)

	-- Stains and worn patches.
	for i = 1, 140 do
		local x, z = rng.number(-half, half), rng.number(-half, half)
		local shade = rng.integer(48, 84)
		local stain = makePart(
			ground,
			"Stain",
			Vector3.new(rng.number(5, 24), 0.04, rng.number(5, 24)),
			CFrame.new(x, 0.02 + i * 0.0002, z) * CFrame.Angles(0, rng.number(0, math.pi), 0),
			Color3.fromRGB(shade + rng.integer(0, 12), shade + rng.integer(0, 6), shade),
			if rng.number(0, 1) < 0.5 then Enum.Material.Concrete else Enum.Material.Slate
		)
		stain.Transparency = rng.number(0.25, 0.6)
		stain.CanCollide = false
		stain.CanQuery = false
		stain.CanTouch = false
		stain.CastShadow = false
	end
	-- Oil spots.
	for i = 1, 30 do
		local diameter = rng.number(3, 9)
		local spot = makePart(
			ground,
			"OilSpot",
			Vector3.new(0.04, diameter, diameter),
			CFrame.new(rng.number(-half, half), 0.06 + i * 0.0002, rng.number(-half, half)) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(28, 26, 24),
			Enum.Material.SmoothPlastic
		)
		spot.Shape = Enum.PartType.Cylinder
		spot.Transparency = rng.number(0.3, 0.6)
		spot.CanCollide = false
		spot.CanQuery = false
		spot.CanTouch = false
		spot.CastShadow = false
	end

	-- Outer walls so nobody falls off.
	local border = half + 1
	for _, side in { { "X", border }, { "X", -border }, { "Z", border }, { "Z", -border } } do
		local size = if side[1] == "X" then Vector3.new(half * 2 + 4, 18, 2) else Vector3.new(2, 18, half * 2 + 4)
		local position = if side[1] == "X" then Vector3.new(0, 9, side[2]) else Vector3.new(side[2], 9, 0)
		makePart(ground, "OuterWall", size, CFrame.new(position), Color3.fromRGB(96, 94, 90), Enum.Material.Concrete)
	end

	---------------------------------------------------------------------------
	-- Buildings
	---------------------------------------------------------------------------
	local structures = Instance.new("Folder")
	structures.Name = "Buildings"
	structures.Parent = map

	-- Central warehouse: big doors north and south (vans fit), small doors east and west.
	table.insert(
		buildings,
		buildBuilding(structures, "Warehouse", 0, 0, 70, 50, 18, {
			N = { garage(0), window(-22), window(22) },
			S = { garage(0), window(-22), window(22) },
			E = { door(0), window(-14), window(14) },
			W = { door(0), window(-14), window(14) },
		}, METAL)
	)

	-- Four corner buildings, each split into two rooms.
	local cornerStyles = { BRICK, CONCRETE, PLASTER, BRICK }
	local index = 0
	for _, signX in { 1, -1 } do
		for _, signZ in { 1, -1 } do
			index += 1
			local cx, cz = signX * 110, signZ * 110
			local style = cornerStyles[index]
			local name = (if signZ > 0 then "North" else "South") .. (if signX > 0 then "East" else "West") .. "Building"
			table.insert(
				buildings,
				buildBuilding(structures, name, cx, cz, 50, 40, 12, {
					N = { door(cx), window(cx - 14), window(cx + 14) },
					S = { door(cx), window(cx - 14), window(cx + 14) },
					E = { door(cz), window(cz - 12), window(cz + 12) },
					W = { door(cz), window(cz - 12), window(cz + 12) },
				}, style)
			)
			-- Inside wall with its own doorway.
			local inside = structures:FindFirstChild(name) :: Instance
			buildWall(inside, "Z", cx - signX * 9, cz - 19, cz + 19, 12, { door(cz + signZ * 11) }, style)
		end
	end

	-- Hallways joining the corner buildings. Each side has a gap in the middle for vans.
	for _, sign in { 1, -1 } do
		for _, segment in { { 12, 85 }, { -85, -12 } } do
			local from, to = segment[1], segment[2]
			local middle = (from + to) / 2
			local yardSide = { door(middle), window(middle - 20), window(middle + 20) }
			local outerSide = { window(middle - 20), door(middle + 8), window(middle + 24) }
			local label = if from > 0 then "A" else "B"
			-- North / south hallway (runs along X).
			table.insert(
				buildings,
				buildHallway(
					structures,
					(if sign > 0 then "North" else "South") .. "Hallway" .. label,
					"X",
					sign * 110,
					from,
					to,
					if sign > 0 then yardSide else outerSide,
					if sign > 0 then outerSide else yardSide,
					CONCRETE
				)
			)
			-- East / west hallway (runs along Z). The corner buildings are 40 deep, so these start at 90.
			local zFrom, zTo = if from > 0 then 12 else -90, if from > 0 then 90 else -12
			local zMiddle = (zFrom + zTo) / 2
			local yardSideZ = { door(zMiddle), window(zMiddle - 20), window(zMiddle + 20) }
			local outerSideZ = { window(zMiddle - 20), door(zMiddle + 8), window(zMiddle + 24) }
			table.insert(
				buildings,
				buildHallway(
					structures,
					(if sign > 0 then "East" else "West") .. "Hallway" .. label,
					"Z",
					sign * 110,
					zFrom,
					zTo,
					if sign > 0 then yardSideZ else outerSideZ,
					if sign > 0 then outerSideZ else yardSideZ,
					CONCRETE
				)
			)
		end
	end

	-- Small shacks in the yard around the warehouse.
	for _, signX in { 1, -1 } do
		for _, signZ in { 1, -1 } do
			local cx, cz = signX * 66, signZ * 56
			local name = "Shack" .. (if signZ > 0 then "N" else "S") .. (if signX > 0 then "E" else "W")
			table.insert(
				buildings,
				buildBuilding(structures, name, cx, cz, 22, 18, 10, {
					N = { window(cx) },
					S = { window(cx) },
					E = { door(cz) },
					W = { door(cz) },
				}, PLASTER)
			)
		end
	end

	-- Bunkers outside the ring of hallways.
	for _, spot in { { 0, 165, 28, 16 }, { 0, -165, 28, 16 }, { 165, 0, 16, 28 }, { -165, 0, 16, 28 } } do
		local cx, cz, sizeX, sizeZ = spot[1], spot[2], spot[3], spot[4]
		table.insert(
			buildings,
			buildBuilding(structures, "Bunker", cx, cz, sizeX, sizeZ, 9, {
				N = if sizeX > sizeZ then { door(cx - 8), window(cx + 6) } else { door(cx) },
				S = if sizeX > sizeZ then { door(cx + 8), window(cx - 6) } else { door(cx) },
				E = if sizeX > sizeZ then { window(cz) } else { door(cz - 8), window(cz + 6) },
				W = if sizeX > sizeZ then { window(cz) } else { door(cz + 8), window(cz - 6) },
			}, CONCRETE)
		)
	end

	---------------------------------------------------------------------------
	-- Spawn points (one in each corner)
	---------------------------------------------------------------------------
	local spawns: { Vector3 } = {}
	for _, signX in { 1, -1 } do
		for _, signZ in { 1, -1 } do
			local position = Vector3.new(signX * 172, 0.5, signZ * 172)
			local pad = Instance.new("SpawnLocation")
			pad.Name = "Spawn"
			pad.Anchored = true
			pad.Neutral = true
			pad.Size = Vector3.new(8, 1, 8)
			pad.CFrame = CFrame.new(position)
			pad.Color = Color3.fromRGB(60, 70, 80)
			pad.Material = Enum.Material.DiamondPlate
			pad.TopSurface = Enum.SurfaceType.Smooth
			pad.Parent = map
			table.insert(spawns, position)
		end
	end

	---------------------------------------------------------------------------
	-- Where enemies first appear
	---------------------------------------------------------------------------
	local enemySpots = {
		Vector3.new(30, 0, 50), -- yard, north-east
		Vector3.new(-30, 0, -50), -- yard, south-west
		Vector3.new(-18, 0, 4), -- inside the warehouse
		Vector3.new(120, 0, 104), -- north-east building
		Vector3.new(-120, 0, -104), -- south-west building
		Vector3.new(-48, 0, 110), -- north hallway
		Vector3.new(110, 0, -52), -- east hallway
		Vector3.new(0, 0, -150), -- outside, south
	}

	-- Places enemies walk between: every building and hallway, plus open ground.
	local patrolPoints: { Vector3 } = table.clone(enemySpots)
	for _, rect in buildings do
		table.insert(patrolPoints, Vector3.new((rect.minX + rect.maxX) / 2, 0, (rect.minZ + rect.maxZ) / 2))
	end
	for _, spot in { { 60, 0 }, { -60, 0 }, { 0, 70 }, { 0, -70 }, { 150, 150 }, { -150, 150 }, { 150, -150 }, { -150, -150 }, { 165, 60 }, { -165, -60 }, { 60, -165 }, { -60, 165 } } do
		table.insert(patrolPoints, Vector3.new(spot[1], 0, spot[2]))
	end

	---------------------------------------------------------------------------
	-- Cover
	---------------------------------------------------------------------------
	local cover = Instance.new("Folder")
	cover.Name = "Cover"
	cover.Parent = map

	local function crate(x: number, z: number, size: number, y: number?)
		makePart(cover, "Crate", Vector3.new(size, size, size), CFrame.new(x, (y or 0) + size / 2, z) * CFrame.Angles(0, rng.number(-0.3, 0.3), 0), Color3.fromRGB(150, 105, 60), Enum.Material.WoodPlanks)
	end

	-- Crates inside the warehouse (the middle lane stays clear for vans).
	for _, signX in { 1, -1 } do
		for _, signZ in { 1, -1 } do
			crate(signX * 22, signZ * 14, 6)
			crate(signX * 22, signZ * 14, 4, 6)
			crate(signX * 28, signZ * 8, 5)
			crate(signX * 15, signZ * 18, 4)
		end
	end
	-- A desk-height crate in each corner building room.
	for _, signX in { 1, -1 } do
		for _, signZ in { 1, -1 } do
			crate(signX * 124, signZ * 120, 4)
			crate(signX * 94, signZ * 100, 4)
		end
	end

	-- Areas that must stay clear: roads, doorways, spawns.
	local clear: { Rect } = {
		{ minX = -10, maxX = 10, minZ = -half, maxZ = half }, -- north-south road
		{ minX = -half, maxX = half, minZ = -9, maxZ = 9 }, -- east-west road
	}
	local function blocked(x: number, z: number, margin: number): boolean
		for _, rect in clear do
			if x > rect.minX - 2 and x < rect.maxX + 2 and z > rect.minZ - 2 and z < rect.maxZ + 2 then
				return true
			end
		end
		for _, rect in buildings do
			if x > rect.minX - margin and x < rect.maxX + margin and z > rect.minZ - margin and z < rect.maxZ + margin then
				return true
			end
		end
		for _, position in spawns do
			if math.abs(x - position.X) < 36 and math.abs(z - position.Z) < 36 then
				return true
			end
		end
		for _, position in patrolPoints do
			if math.abs(x - position.X) < 7 and math.abs(z - position.Z) < 7 then
				return true
			end
		end
		return false
	end

	local placed, attempts = 0, 0
	while placed < 120 and attempts < 8000 do
		attempts += 1
		local x, z = rng.number(-half + 8, half - 8), rng.number(-half + 8, half - 8)
		if not blocked(x, z, 9) then
			local kind = rng.integer(1, 5)
			local turn = CFrame.Angles(0, rng.integer(0, 3) * math.pi / 2 + rng.number(-0.25, 0.25), 0)
			if kind == 1 then
				crate(x, z, rng.integer(4, 6))
			elseif kind == 2 then
				-- Low barrier: crouch behind it.
				makePart(cover, "Barrier", Vector3.new(2, 4, 12), CFrame.new(x, 2, z) * turn, Color3.fromRGB(135, 132, 128), Enum.Material.Concrete)
			elseif kind == 3 then
				-- Tall slab: stand behind it.
				makePart(cover, "Slab", Vector3.new(1.5, 8, 10), CFrame.new(x, 4, z) * turn, Color3.fromRGB(112, 110, 108), Enum.Material.Concrete)
			elseif kind == 4 then
				-- Pair of barrels.
				for offset = -1, 1, 2 do
					local barrel = makePart(cover, "Barrel", Vector3.new(4.5, 3, 3), CFrame.new(x + offset * 1.7, 2.25, z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(120, 60, 40), Enum.Material.CorrodedMetal)
					barrel.Shape = Enum.PartType.Cylinder
				end
			else
				-- Sandbags.
				makePart(cover, "Sandbags", Vector3.new(3, 3.5, 9), CFrame.new(x, 1.75, z) * turn, Color3.fromRGB(150, 135, 100), Enum.Material.Sand)
			end
			placed += 1
			-- Keep cover pieces from stacking on top of each other.
			table.insert(buildings, { minX = x - 1, maxX = x + 1, minZ = z - 1, maxZ = z + 1 })
		end
	end

	return { spawns = spawns, enemySpots = enemySpots, patrolPoints = patrolPoints, buildings = buildings }
end

return MapBuilder
