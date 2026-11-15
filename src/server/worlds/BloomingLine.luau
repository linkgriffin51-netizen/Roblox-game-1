-- The Blooming Line: a quiet station at golden hour. A train waits at the
-- platform with its doors open, and inside the carriages a meadow has grown.
return function(Kit, Worlds, parent: Instance, _terrain: Terrain?, assets: any?)
	local world = Worlds.get("BloomingLine")
	local O = world.Origin
	local folder = Kit.folder(parent, "BloomingLine")
	local rng = Kit.random(53)

	local BODY = Color3.fromRGB(240, 232, 214)
	local TRIM = Color3.fromRGB(70, 150, 140)
	local GLASS = Color3.fromRGB(200, 230, 235)
	local STONE = Color3.fromRGB(226, 220, 208)
	local METAL = Color3.fromRGB(80, 82, 88)
	local SEAT = Color3.fromRGB(236, 170, 180)
	local BLOOMS = {
		Color3.fromRGB(255, 150, 190),
		Color3.fromRGB(255, 226, 110),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(190, 150, 255),
		Color3.fromRGB(255, 120, 110),
		Color3.fromRGB(150, 200, 255),
	}
	local function at(x: number, y: number, z: number): Vector3
		return O + Vector3.new(x, y, z)
	end

	local FLOOR = 3 -- height of the platform and the train floor
	local TRACK_Z = -4 -- the track runs along X at this Z

	---------------------------------------------------------------------------
	-- Ground, track and platform
	---------------------------------------------------------------------------
	local ground = Kit.folder(folder, "Ground")
	Kit.part(ground, "Field", Vector3.new(1400, 2, 1000), CFrame.new(at(0, -1.2, 0)), Color3.fromRGB(150, 170, 90), Enum.Material.Grass)
	Kit.part(ground, "Gravel", Vector3.new(1400, 2, 22), CFrame.new(at(0, -1, TRACK_Z)), Color3.fromRGB(130, 120, 110), Enum.Material.Slate)
	for _, offset in { -3, 3 } do
		Kit.part(ground, "Rail", Vector3.new(1400, 0.6, 0.6), CFrame.new(at(0, 0.5, TRACK_Z + offset)), METAL, Enum.Material.Metal)
	end
	for i = -70, 70 do
		Kit.ghost(Kit.part(ground, "Sleeper", Vector3.new(1.4, 0.3, 9), CFrame.new(at(i * 10, 0.15, TRACK_Z)), Color3.fromRGB(96, 76, 60), Enum.Material.Wood))
	end

	local platform = Kit.folder(folder, "Platform")
	Kit.part(platform, "Slab", Vector3.new(300, FLOOR, 30), CFrame.new(at(0, FLOOR / 2, 18)), STONE, Enum.Material.Concrete)
	Kit.ghost(Kit.part(platform, "SafetyLine", Vector3.new(300, 0.06, 1), CFrame.new(at(0, FLOOR + 0.03, 5)), Color3.fromRGB(250, 210, 80)))
	Kit.part(platform, "BackWall", Vector3.new(300, 5, 1), CFrame.new(at(0, FLOOR + 2.5, 33.5)), STONE, Enum.Material.Concrete)
	-- Steps down to the field at each end.
	for _, side in { -1, 1 } do
		for i = 1, 3 do
			Kit.part(platform, "EndStep", Vector3.new(1.5, FLOOR - i * 0.75, 30), CFrame.new(at(side * (150 + (i - 0.5) * 1.5), (FLOOR - i * 0.75) / 2, 18)), STONE, Enum.Material.Concrete)
		end
	end
	-- Shelter.
	Kit.part(platform, "ShelterRoof", Vector3.new(120, 1, 16), CFrame.new(at(0, FLOOR + 14.5, 24)), TRIM, Enum.Material.Metal)
	for _, x in { -56, -28, 28, 56 } do
		Kit.pillar(platform, "ShelterPost", 14, 1.2, at(x, FLOOR, 31), Color3.fromRGB(250, 250, 250), Enum.Material.Metal)
	end
	-- Benches and lamps.
	for _, x in { -84, -42, 42, 84 } do
		Kit.part(platform, "BenchSeat", Vector3.new(8, 0.6, 2.4), CFrame.new(at(x, FLOOR + 1.8, 30)), Color3.fromRGB(250, 250, 250))
		Kit.part(platform, "BenchBack", Vector3.new(8, 2.4, 0.5), CFrame.new(at(x, FLOOR + 3, 31.2)), Color3.fromRGB(250, 250, 250))
		for _, leg in { -3.4, 3.4 } do
			Kit.part(platform, "BenchLeg", Vector3.new(0.6, 1.6, 2.2), CFrame.new(at(x + leg, FLOOR + 0.8, 30)), Color3.fromRGB(250, 250, 250))
		end
	end
	for _, x in { -130, -100, 100, 130 } do
		Kit.pillar(platform, "LampPost", 12, 0.7, at(x, FLOOR, 28), METAL, Enum.Material.Metal)
		local bulb = Kit.ball(platform, "LampBulb", 2, at(x, FLOOR + 12.6, 28), Color3.fromRGB(255, 232, 190), Enum.Material.Neon)
		Kit.light(bulb, 28, 1.3, Color3.fromRGB(255, 220, 170))
	end

	---------------------------------------------------------------------------
	-- Flowers
	---------------------------------------------------------------------------
	-- Real dandelions if the imported model is in ReplicatedStorage, otherwise simple ones.
	local dandelions = assets and assets.dandelions
	local dandelionScale = 1
	if dandelions then
		local tallest = 0
		for _, variant in dandelions do
			tallest = math.max(tallest, variant.height)
		end
		dandelionScale = 1 / tallest -- multiplied by the height we want in studs
	end
	-- Variants A and B are in full bloom; C is a younger plant, so it shows up less.
	local function pickDandelion()
		if #dandelions >= 3 and rng.number(0, 1) < 0.2 then
			return dandelions[3]
		end
		return dandelions[rng.integer(1, math.min(2, #dandelions))]
	end

	local function flower(parentFolder: Instance, base: Vector3)
		if dandelions then
			-- 2.6 to 4.2 studs tall: dreamily oversized, about waist height.
			local scale = dandelionScale * rng.number(2.6, 4.2)
			Kit.dandelion(parentFolder, pickDandelion(), base, rng.number(0, math.pi * 2), scale)
			return
		end
		local height = rng.number(0.8, 3.4)
		Kit.ghost(Kit.pillar(parentFolder, "Stem", height, 0.22, base, Color3.fromRGB(80, 160, 70))).CastShadow = false
		local bloom = Kit.ghost(Kit.ball(parentFolder, "Bloom", rng.number(0.7, 1.5), base + Vector3.new(0, height + 0.3, 0), rng.pick(BLOOMS)))
		bloom.CastShadow = false
		local heart = Kit.ghost(Kit.ball(parentFolder, "Heart", 0.4, base + Vector3.new(0, height + 0.75, 0), Color3.fromRGB(255, 236, 150)))
		heart.CastShadow = false
	end
	local perCarriage = if dandelions then 22 else 40
	local perDoor = if dandelions then 3 else 6

	---------------------------------------------------------------------------
	-- The train: four carriages
	---------------------------------------------------------------------------
	local CAR_LENGTH, CAR_WIDTH, CAR_HEIGHT = 56, 12, 11
	local nearZ, farZ = TRACK_Z + CAR_WIDTH / 2, TRACK_Z - CAR_WIDTH / 2 -- near = platform side

	local function carriage(index: number, cx: number, isFirst: boolean, isLast: boolean)
		local car = Kit.folder(folder, "Carriage" .. index)
		local x0, x1 = cx - CAR_LENGTH / 2, cx + CAR_LENGTH / 2

		Kit.part(car, "Floor", Vector3.new(CAR_LENGTH, 1, CAR_WIDTH), CFrame.new(at(cx, FLOOR - 0.5, TRACK_Z)), Color3.fromRGB(110, 190, 90), Enum.Material.Grass)
		Kit.part(car, "Underbody", Vector3.new(CAR_LENGTH - 6, 1.4, CAR_WIDTH - 3), CFrame.new(at(cx, FLOOR - 1.7, TRACK_Z)), METAL, Enum.Material.Metal)
		Kit.part(car, "Roof", Vector3.new(CAR_LENGTH, 1, CAR_WIDTH + 0.4), CFrame.new(at(cx, FLOOR + CAR_HEIGHT + 0.5, TRACK_Z)), BODY)
		Kit.part(car, "RoofCap", Vector3.new(CAR_LENGTH - 2, 0.8, CAR_WIDTH - 4), CFrame.new(at(cx, FLOOR + CAR_HEIGHT + 1.4, TRACK_Z)), BODY)
		for _, wheelX in { x0 + 8, x0 + 14, x1 - 14, x1 - 8 } do
			for _, offset in { -3, 3 } do
				local wheel = Kit.part(car, "Wheel", Vector3.new(0.8, 2.2, 2.2), CFrame.new(at(wheelX, 1.6, TRACK_Z + offset)) * CFrame.Angles(0, math.pi / 2, 0), METAL, Enum.Material.Metal)
				wheel.Shape = Enum.PartType.Cylinder
			end
		end

		-- A side wall: solid below and above, with windows between pillars.
		-- `doors` are X positions (middle of each doorway).
		local function sideWall(z: number, doors: { number })
			local function isDoor(x: number): boolean
				for _, doorX in doors do
					if math.abs(x - doorX) < 3 then
						return true
					end
				end
				return false
			end
			-- Walk along the wall in 1-stud slices, grouping them into runs.
			local runStart, runIsDoor = x0, isDoor(x0 + 0.5)
			local function finish(runEnd: number)
				local length, mid = runEnd - runStart, (runStart + runEnd) / 2
				if length <= 0 then
					return
				end
				if runIsDoor then
					Kit.part(car, "DoorTop", Vector3.new(length, 2, 0.6), CFrame.new(at(mid, FLOOR + CAR_HEIGHT - 1, z)), BODY)
				else
					Kit.part(car, "WallLower", Vector3.new(length, 3.5, 0.6), CFrame.new(at(mid, FLOOR + 1.75, z)), BODY)
					Kit.part(car, "WallUpper", Vector3.new(length, 2, 0.6), CFrame.new(at(mid, FLOOR + CAR_HEIGHT - 1, z)), BODY)
					Kit.ghost(Kit.part(car, "Stripe", Vector3.new(length, 0.8, 0.1), CFrame.new(at(mid, FLOOR + 2.6, z + (if z > TRACK_Z then 0.35 else -0.35))), TRIM))
					local pane = Kit.part(car, "Window", Vector3.new(length, CAR_HEIGHT - 5.5, 0.3), CFrame.new(at(mid, FLOOR + 3.5 + (CAR_HEIGHT - 5.5) / 2, z)), GLASS, Enum.Material.Glass)
					pane.Transparency = 0.7
					pane.CastShadow = false
					-- Pillars between the windows.
					local posts = math.max(1, math.floor(length / 9))
					for p = 0, posts do
						Kit.part(car, "Pillar", Vector3.new(1, CAR_HEIGHT, 0.7), CFrame.new(at(runStart + 0.5 + (length - 1) * p / posts, FLOOR + CAR_HEIGHT / 2, z)), BODY)
					end
				end
			end
			for slice = 1, CAR_LENGTH - 1 do
				local x = x0 + slice
				local door = isDoor(x + 0.5)
				if door ~= runIsDoor then
					finish(x)
					runStart, runIsDoor = x, door
				end
			end
			finish(x1)
		end
		sideWall(nearZ - 0.3, { cx - 16, cx + 16 }) -- platform side: two open doorways
		sideWall(farZ + 0.3, {}) -- far side: all windows

		-- End walls, with a walk-through opening unless it's the very front of the train.
		local function endWall(x: number, open: boolean)
			if open then
				for _, side in { -1, 1 } do
					Kit.part(car, "EndWall", Vector3.new(0.6, CAR_HEIGHT, 3.4), CFrame.new(at(x, FLOOR + CAR_HEIGHT / 2, TRACK_Z + side * (CAR_WIDTH / 2 - 1.7))), BODY)
				end
				Kit.part(car, "EndTop", Vector3.new(0.6, 2, CAR_WIDTH - 6.8), CFrame.new(at(x, FLOOR + CAR_HEIGHT - 1, TRACK_Z)), BODY)
			else
				Kit.part(car, "EndWall", Vector3.new(0.6, CAR_HEIGHT, CAR_WIDTH), CFrame.new(at(x, FLOOR + CAR_HEIGHT / 2, TRACK_Z)), BODY)
			end
		end
		endWall(x0 + 0.3, not isFirst)
		endWall(x1 - 0.3, not isLast)
		-- Walkway to the next carriage.
		if not isLast then
			Kit.part(car, "Walkway", Vector3.new(4.4, 1, 5.2), CFrame.new(at(x1 + 2, FLOOR - 0.5, TRACK_Z)), METAL, Enum.Material.DiamondPlate)
			for _, side in { -1, 1 } do
				Kit.part(car, "WalkwaySide", Vector3.new(4, 9, 0.4), CFrame.new(at(x1 + 2, FLOOR + 4.5, TRACK_Z + side * 2.8)), Color3.fromRGB(60, 60, 64), Enum.Material.Fabric)
			end
			Kit.part(car, "WalkwayTop", Vector3.new(4, 0.4, 6), CFrame.new(at(x1 + 2, FLOOR + 9.2, TRACK_Z)), Color3.fromRGB(60, 60, 64), Enum.Material.Fabric)
		end

		-- Seats along the far wall.
		for _, seatX in { cx - 18, cx, cx + 18 } do
			Kit.part(car, "Seat", Vector3.new(10, 1, 2.4), CFrame.new(at(seatX, FLOOR + 1.5, farZ + 1.9)), SEAT, Enum.Material.Fabric)
			Kit.part(car, "SeatBack", Vector3.new(10, 2.2, 0.6), CFrame.new(at(seatX, FLOOR + 2.6, farZ + 0.9)), SEAT, Enum.Material.Fabric)
			Kit.part(car, "SeatBase", Vector3.new(9, 1, 1.6), CFrame.new(at(seatX, FLOOR + 0.5, farZ + 1.7)), BODY)
		end

		-- Warm ceiling lights.
		for _, lampX in { cx - 14, cx + 14 } do
			local lamp = Kit.ghost(Kit.part(car, "Lamp", Vector3.new(6, 0.3, 2), CFrame.new(at(lampX, FLOOR + CAR_HEIGHT - 0.2, TRACK_Z)), Color3.fromRGB(255, 232, 190), Enum.Material.Neon))
			Kit.light(lamp, 26, 1, Color3.fromRGB(255, 224, 180))
		end

		-- The meadow growing inside.
		local flowers = Kit.folder(car, "Flowers")
		for _ = 1, perCarriage do
			flower(flowers, at(cx + rng.number(-25, 25), FLOOR, TRACK_Z + rng.number(-4, 4.4)))
		end
		-- A few spilling out of the doors onto the platform.
		for _, doorX in { cx - 16, cx + 16 } do
			for _ = 1, perDoor do
				flower(flowers, at(doorX + rng.number(-4, 4), FLOOR, nearZ + rng.number(1.6, 7)))
			end
		end
	end

	local carCenters = { -90, -30, 30, 90 }
	for index, cx in carCenters do
		carriage(index, cx, index == 1, index == #carCenters)
	end
	-- Fill the small gap between the train and the platform edge.
	Kit.part(platform, "GapFiller", Vector3.new(240, 0.4, 1.2), CFrame.new(at(0, FLOOR - 0.2, nearZ + 0.5)), STONE, Enum.Material.Concrete)

	---------------------------------------------------------------------------
	-- Doors
	---------------------------------------------------------------------------
	Kit.portal(folder, CFrame.lookAt(at(0, FLOOR, 31), at(0, FLOOR, 0)), "Meadow", Worlds.get("Meadow").DoorColor)
	-- At the far end of the last carriage.
	Kit.portal(folder, CFrame.lookAt(at(114, FLOOR, TRACK_Z), at(90, FLOOR, TRACK_Z)), "Playrooms", Worlds.get("Playrooms").DoorColor)

	return { arrival = CFrame.lookAt(at(0, FLOOR + 3, 20), at(0, FLOOR + 3, 0)) }
end
