-- The Meadow: a grassy plain that never ends, with doors standing in the
-- grass, a row of street lamps, pale trees, a staircase to nowhere, a fountain
-- and a pond you can swim in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Water = require(ReplicatedStorage.Shared.Water)

return function(Kit, Worlds, parent: Instance, terrain: Terrain?)
	local world = Worlds.get("Meadow")
	local O = world.Origin
	local folder = Kit.folder(parent, "Meadow")
	-- Half the width of the flat hub area, in studs.
	local HUB = 130
	local rng = Kit.random(11)
	local WHITE = Color3.fromRGB(248, 248, 250)

	-- Real grass (Roblox terrain). The top of the ground is at height 0.
	if terrain then
		terrain:FillBlock(CFrame.new(O + Vector3.new(0, -10, 0)), Vector3.new(1300, 20, 1300), Enum.Material.Grass)
		-- The hub (the area around the spawn and doors) gets a flat green floor instead of grass.
		terrain:FillBlock(CFrame.new(O + Vector3.new(0, -10, 0)), Vector3.new(HUB * 2, 20, HUB * 2), Enum.Material.Air)
		-- A ring of low hills around the middle.
		for i = 1, 10 do
			local angle = i / 10 * math.pi * 2
			local distance = 290 + (i % 3) * 18
			terrain:FillBall(O + Vector3.new(math.cos(angle) * distance, -75, math.sin(angle) * distance), 90, Enum.Material.Grass)
		end
	end

	-- A flat green floor for the hub, sitting exactly on the old grass height.
	Kit.part(folder, "HubFloor", Vector3.new(HUB * 2, 2, HUB * 2), CFrame.new(O + Vector3.new(0, -1, 0)), Color3.fromRGB(104, 178, 74), Enum.Material.SmoothPlastic)

	-- Doors to the other worlds, in an arc facing where you arrive.
	local arrival = O + Vector3.new(0, 0, 0)
	local doors = {
		{ "Playrooms", Vector3.new(-30, 0, 34) },
		{ "Skyway", Vector3.new(0, 0, 46) },
		{ "BloomingLine", Vector3.new(30, 0, 34) },
	}
	for _, door in doors do
		local position = O + door[2]
		Kit.portal(folder, CFrame.lookAt(position, Vector3.new(arrival.X, position.Y, arrival.Z)), door[1], Worlds.get(door[1]).DoorColor)
	end

	-- Street lamps marching off into the distance.
	for i = 0, 5 do
		local base = O + Vector3.new(50 + i * 26, 0, -24)
		Kit.pillar(folder, "LampPost", 14, 0.8, base, Color3.fromRGB(70, 74, 82), Enum.Material.Metal)
		local bulb = Kit.ball(folder, "LampBulb", 2.2, base + Vector3.new(0, 14.6, 0), Color3.fromRGB(255, 246, 210), Enum.Material.Neon)
		Kit.light(bulb, 26, 1.2)
	end

	-- A bench facing nothing in particular.
	local bench = O + Vector3.new(16, 0, -22)
	Kit.part(folder, "BenchSeat", Vector3.new(8, 0.6, 2.4), CFrame.new(bench + Vector3.new(0, 1.8, 0)), WHITE)
	Kit.part(folder, "BenchBack", Vector3.new(8, 2.4, 0.5), CFrame.new(bench + Vector3.new(0, 3, 1.2)), WHITE)
	for _, side in { -3.4, 3.4 } do
		Kit.part(folder, "BenchLeg", Vector3.new(0.6, 1.6, 2.2), CFrame.new(bench + Vector3.new(side, 0.8, 0)), WHITE)
	end

	-- Stairs that climb to a door frame with nothing behind it.
	local stairsStart = O + Vector3.new(-90, 0, -70)
	local top = Kit.stairs(folder, stairsStart, Vector3.new(0, 0, 1), 30, 8, WHITE)
	Kit.part(folder, "Landing", Vector3.new(12, 1, 12), CFrame.new(top + Vector3.new(0, -0.5, 6)), WHITE)
	Kit.pillar(folder, "LandingSupport", top.Y - 1, 3, Vector3.new(top.X, O.Y, top.Z + 6), WHITE)
	for _, side in { -3.5, 3.5 } do
		Kit.part(folder, "EmptyDoorPost", Vector3.new(1, 10, 1), CFrame.new(top + Vector3.new(side, 5, 10)), WHITE)
	end
	Kit.part(folder, "EmptyDoorLintel", Vector3.new(8, 1, 1), CFrame.new(top + Vector3.new(0, 9.5, 10)), WHITE)

	-- Pale trees with soft round tops.
	local canopyColors = { Color3.fromRGB(255, 214, 228), Color3.fromRGB(255, 250, 240), Color3.fromRGB(204, 236, 190), Color3.fromRGB(214, 226, 255) }
	local placed = 0
	while placed < 16 do
		local angle, distance = rng.number(0, math.pi * 2), rng.number(70, 185)
		local x, z = math.cos(angle) * distance, math.sin(angle) * distance
		-- Keep clear of the doors, lamps and stairs.
		local nearDoors = z > 10 and math.abs(x) < 60
		local nearLamps = math.abs(z + 24) < 14 and x > 30
		local nearStairs = math.abs(x + 90) < 16 and z > -80 and z < 0
		if not nearDoors and not nearLamps and not nearStairs then
			local base = O + Vector3.new(x, 0, z)
			local height = rng.number(12, 18)
			Kit.pillar(folder, "Trunk", height, 1.8, base, WHITE)
			Kit.ball(folder, "Canopy", rng.number(13, 20), base + Vector3.new(0, height + 4, 0), rng.pick(canopyColors))
			placed += 1
		end
	end

	-- Huge soft spheres hanging in the sky.
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2 + 0.4
		local sphere = Kit.ball(
			folder,
			"SkySphere",
			rng.number(30, 70),
			O + Vector3.new(math.cos(angle) * rng.number(160, 330), rng.number(130, 230), math.sin(angle) * rng.number(160, 330)),
			rng.pick(canopyColors)
		)
		Kit.ghost(sphere)
		sphere.CastShadow = false
	end

	-- A white fountain: a jet shooting up from the middle, four little spouts
	-- arcing into the basin. The water moves on each player's own device.
	local fountain = O + Vector3.new(24, 0, 6)
	Kit.pillar(folder, "FountainFloor", 0.6, 15.4, fountain, WHITE)
	local segments = 22
	for i = 1, segments do
		local angle = i / segments * math.pi * 2
		local position = fountain + Vector3.new(math.cos(angle) * 7.25, 1, math.sin(angle) * 7.25)
		Kit.part(folder, "FountainRim", Vector3.new(2.3, 2, 0.9), CFrame.lookAt(position, Vector3.new(fountain.X, position.Y, fountain.Z)), WHITE)
	end
	Kit.pillar(folder, "FountainColumn", 3.6, 1.4, fountain + Vector3.new(0, 0.6, 0), WHITE)
	Kit.pillar(folder, "FountainBowl", 0.4, 4.6, fountain + Vector3.new(0, 4.2, 0), WHITE)
	Kit.ball(folder, "FountainSpout", 0.9, fountain + Vector3.new(0, 4.8, 0), WHITE)
	Water.createSurface({
		parent = folder,
		name = "FountainWater",
		top = CFrame.new(fountain + Vector3.new(0, 1.6, 0)),
		size = Vector3.new(13.6, 1, 13.6),
		shape = "Circle",
		waveHeight = 0.05,
		waveLength = 4,
		shallowColor = Color3.fromRGB(160, 222, 230),
		deepColor = Color3.fromRGB(70, 150, 182),
		shoreFade = true,
	})
	local jet = fountain + Vector3.new(0, 5.2, 0)
	Water.createEmitter({
		parent = folder,
		name = "FountainJet",
		center = fountain + Vector3.new(0, 5, 0),
		size = Vector3.new(17, 12, 17),
		nozzles = { CFrame.new(jet) * CFrame.Angles(math.pi / 2, 0, 0) }, -- pointing straight up
		rate = 40,
		speed = 17,
		spread = 3,
	})
	local spouts = {}
	for i = 0, 3 do
		local angle = i / 4 * math.pi * 2 + math.pi / 4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local position = fountain + Vector3.new(0, 4.55, 0) + out * 2.2
		table.insert(spouts, CFrame.lookAt(position, position + out + Vector3.new(0, 0.35, 0)))
	end
	Water.createEmitter({
		parent = folder,
		name = "FountainSpouts",
		center = fountain + Vector3.new(0, 4, 0),
		size = Vector3.new(16, 10, 16),
		nozzles = spouts,
		rate = 14,
		speed = 6,
		spread = 4,
	})

	-- A round pond you can wade and swim in, with a spout pouring into it.
	local pond = O + Vector3.new(-34, 0, -30)
	local pondLevel = -0.8
	local pondWater = Water.createSurface({
		parent = folder,
		name = "PondWater",
		top = CFrame.new(pond + Vector3.new(0, pondLevel, 0)),
		size = Vector3.new(24, 5, 24),
		shape = "Circle",
		waveHeight = 0.18,
		waveLength = 9,
		shallowColor = Color3.fromRGB(132, 206, 200),
		deepColor = Color3.fromRGB(22, 82, 104),
		shoreFade = true,
	})
	if terrain then
		-- Scoop out the grass, then fill the hole with (invisible) swimmable water.
		terrain:FillCylinder(CFrame.new(pond + Vector3.new(0, 0.25, 0)), 2.5, 13, Enum.Material.Air)
		Water.makeSwimmable(pondWater, terrain)
	end
	local spoutBase = pond + Vector3.new(13.4, 0, 0)
	Kit.pillar(folder, "PondSpoutColumn", 4.8, 1.8, spoutBase, WHITE)
	Kit.part(folder, "PondSpoutPipe", Vector3.new(1.6, 0.6, 0.6), CFrame.new(spoutBase + Vector3.new(-1.3, 4.1, 0)), WHITE)
	local mouth = spoutBase + Vector3.new(-2.15, 4.1, 0)
	Water.createEmitter({
		parent = folder,
		name = "PondSpout",
		center = pond + Vector3.new(10, 2, 0),
		size = Vector3.new(12, 12, 8),
		nozzles = { CFrame.lookAt(mouth, mouth + Vector3.new(-1, -0.1, 0)) },
		rate = 35,
		speed = 5,
		spread = 2,
	})

	return {
		arrival = CFrame.lookAt(arrival + Vector3.new(0, 3, 0), arrival + Vector3.new(0, 3, 10)),
		wrap = 500, -- walk this far from the middle and you quietly loop back round
	}
end
