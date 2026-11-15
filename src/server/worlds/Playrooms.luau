-- The Playrooms: a huge, empty indoor play space. Checkered floor, a climbing
-- tower with two slides, a ball pit, soft shapes, and a long corridor of
-- arches that ends in a quiet room.
return function(Kit, Worlds, parent: Instance, _terrain: Terrain?)
	local world = Worlds.get("Playrooms")
	local O = world.Origin
	local folder = Kit.folder(parent, "Playrooms")
	local rng = Kit.random(23)

	local CREAM = Color3.fromRGB(246, 238, 214)
	local MINT = Color3.fromRGB(190, 226, 212)
	local WALL = Color3.fromRGB(250, 240, 190)
	local WHITE = Color3.fromRGB(250, 250, 250)
	local PASTELS = {
		Color3.fromRGB(255, 180, 190), -- pink
		Color3.fromRGB(255, 226, 150), -- yellow
		Color3.fromRGB(170, 214, 255), -- blue
		Color3.fromRGB(190, 236, 180), -- green
		Color3.fromRGB(214, 190, 255), -- lilac
	}
	local function at(x: number, y: number, z: number): Vector3
		return O + Vector3.new(x, y, z)
	end

	local HALF, HEIGHT = 70, 44

	---------------------------------------------------------------------------
	-- Main hall
	---------------------------------------------------------------------------
	local hall = Kit.folder(folder, "Hall")
	Kit.part(hall, "Base", Vector3.new(HALF * 2 + 4, 2, HALF * 2 + 4), CFrame.new(at(0, -1.2, 0)), CREAM)
	for ix = 0, 13 do
		for iz = 0, 13 do
			local color = if (ix + iz) % 2 == 0 then CREAM else MINT
			Kit.part(hall, "Tile", Vector3.new(10, 0.4, 10), CFrame.new(at(-HALF + 5 + ix * 10, -0.2, -HALF + 5 + iz * 10)), color)
		end
	end
	Kit.part(hall, "Ceiling", Vector3.new(HALF * 2 + 4, 2, HALF * 2 + 4), CFrame.new(at(0, HEIGHT + 1, 0)), WHITE)
	for ix = -1, 1 do
		for iz = -1, 1 do
			local panel = Kit.part(hall, "CeilingLight", Vector3.new(16, 0.4, 16), CFrame.new(at(ix * 44, HEIGHT - 0.2, iz * 44)), Color3.fromRGB(255, 250, 235), Enum.Material.Neon)
			Kit.light(panel, 60, 1)
		end
	end

	-- Walls. The east wall has a doorway into the corridor (at z = 30).
	Kit.part(hall, "WallNorth", Vector3.new(HALF * 2 + 4, HEIGHT, 2), CFrame.new(at(0, HEIGHT / 2, HALF + 1)), WALL)
	Kit.part(hall, "WallSouth", Vector3.new(HALF * 2 + 4, HEIGHT, 2), CFrame.new(at(0, HEIGHT / 2, -HALF - 1)), WALL)
	Kit.part(hall, "WallWest", Vector3.new(2, HEIGHT, HALF * 2), CFrame.new(at(-HALF - 1, HEIGHT / 2, 0)), WALL)
	Kit.part(hall, "WallEastA", Vector3.new(2, HEIGHT, 95), CFrame.new(at(HALF + 1, HEIGHT / 2, -22.5)), WALL)
	Kit.part(hall, "WallEastB", Vector3.new(2, HEIGHT, 35), CFrame.new(at(HALF + 1, HEIGHT / 2, 52.5)), WALL)
	Kit.part(hall, "WallEastTop", Vector3.new(2, HEIGHT - 12, 10), CFrame.new(at(HALF + 1, 12 + (HEIGHT - 12) / 2, 30)), WALL)
	-- A coloured stripe running round the room at head height.
	for _, stripe in { { 0, HALF - 0.1, HALF * 2, 0.3 }, { 0, -HALF + 0.1, HALF * 2, 0.3 }, { -HALF + 0.1, 0, 0.3, HALF * 2 } } do
		Kit.ghost(Kit.part(hall, "Stripe", Vector3.new(stripe[3], 2, stripe[4]), CFrame.new(at(stripe[1], 7, stripe[2])), PASTELS[3]))
	end

	---------------------------------------------------------------------------
	-- Climbing tower with two slides
	---------------------------------------------------------------------------
	local tower = Kit.folder(folder, "Tower")
	-- Level one: 16 studs up.
	Kit.stairs(tower, at(-25, 0, -22.4), Vector3.new(0, 0, 1), 16, 8, PASTELS[2])
	Kit.part(tower, "PlatformOne", Vector3.new(20, 1, 20), CFrame.new(at(-25, 15.5, 10)), PASTELS[3])
	for _, corner in { { -33, 2 }, { -17, 2 }, { -33, 18 }, { -17, 18 } } do
		Kit.pillar(tower, "Column", 15, 2, at(corner[1], 0, corner[2]), WHITE)
	end
	-- Short slide, heading east.
	Kit.slide(tower, at(-15, 16, 12), at(-1.6, 0.3, 12), 7, PASTELS[2])

	-- Level two: 30 studs up, reached by more stairs from level one.
	for i = 1, 14 do
		local center = at(-29, 16 + i - 0.5, 20 + (i - 0.5) * 1.4)
		Kit.part(tower, "Step", Vector3.new(8, 1, 1.4), CFrame.new(center), PASTELS[4])
	end
	Kit.part(tower, "PlatformTwo", Vector3.new(18, 1, 18), CFrame.new(at(-26, 29.5, 48.6)), PASTELS[1])
	for _, corner in { { -33, 41.5 }, { -19, 41.5 }, { -33, 55.5 }, { -19, 55.5 } } do
		Kit.pillar(tower, "Column", 29, 2, at(corner[1], 0, corner[2]), WHITE)
	end
	-- Long slide, heading east.
	Kit.slide(tower, at(-17, 30, 50), at(8.2, 0.3, 50), 7, PASTELS[1])
	-- Railings so you don't walk off the back.
	Kit.part(tower, "Rail", Vector3.new(0.6, 3, 18), CFrame.new(at(-35, 31.5, 48.6)), WHITE)
	Kit.part(tower, "Rail", Vector3.new(18, 3, 0.6), CFrame.new(at(-26, 31.5, 57.6)), WHITE)
	Kit.part(tower, "Rail", Vector3.new(0.6, 3, 20), CFrame.new(at(-35, 17.5, 10)), WHITE)

	---------------------------------------------------------------------------
	-- Ball pit
	---------------------------------------------------------------------------
	local pit = Kit.folder(folder, "BallPit")
	local px, pz = 38, -30
	for _, wall in { { 0, 15, 32, 1.5 }, { 0, -15, 32, 1.5 }, { 15, 0, 1.5, 30 }, { -15, 0, 1.5, 30 } } do
		Kit.part(pit, "Rim", Vector3.new(wall[3], 3.5, wall[4]), CFrame.new(at(px + wall[1], 1.75, pz + wall[2])), PASTELS[5])
	end
	for _ = 1, 110 do
		local ball = Kit.ball(pit, "Ball", rng.number(1.8, 2.6), at(px + rng.number(-12, 12), rng.number(1.5, 7), pz + rng.number(-12, 12)), rng.pick(PASTELS))
		ball.Anchored = false -- these roll around when you wade through them
	end

	---------------------------------------------------------------------------
	-- Soft shapes scattered about
	---------------------------------------------------------------------------
	local shapes = Kit.folder(folder, "Shapes")
	Kit.part(shapes, "Cube", Vector3.new(8, 8, 8), CFrame.new(at(30, 4, 20)) * CFrame.Angles(0, 0.5, 0), PASTELS[4])
	Kit.part(shapes, "Cube", Vector3.new(5, 5, 5), CFrame.new(at(34, 10.5, 21)) * CFrame.Angles(0, 1.1, 0), PASTELS[2])
	Kit.ball(shapes, "BigBall", 12, at(-50, 6, -40), PASTELS[1])
	Kit.ball(shapes, "BigBall", 7, at(-42, 3.5, -50), PASTELS[3])
	Kit.pillar(shapes, "Drum", 5, 12, at(50, 0, 55), PASTELS[3])
	Kit.pillar(shapes, "Drum", 9, 7, at(58, 0, 46), PASTELS[5])
	Kit.pillar(shapes, "Drum", 3, 9, at(8, 0, -8), PASTELS[1])
	-- An arch to walk under.
	for _, side in { -5, 5 } do
		Kit.part(shapes, "ArchLeg", Vector3.new(3, 12, 3), CFrame.new(at(side, 6, 28)), PASTELS[5])
	end
	Kit.part(shapes, "ArchTop", Vector3.new(13, 3, 3), CFrame.new(at(0, 13.5, 28)), PASTELS[5])

	---------------------------------------------------------------------------
	-- Corridor of arches, and the quiet room at its end
	---------------------------------------------------------------------------
	local corridor = Kit.folder(folder, "Corridor")
	local startX, endX = HALF + 2, HALF + 122
	local length = endX - startX
	local midX = (startX + endX) / 2
	Kit.part(corridor, "Floor", Vector3.new(length, 1, 10), CFrame.new(at(midX, -0.5, 30)), Color3.fromRGB(196, 170, 150), Enum.Material.Fabric)
	Kit.part(corridor, "Ceiling", Vector3.new(length, 1, 12), CFrame.new(at(midX, 12.5, 30)), WHITE)
	Kit.part(corridor, "WallA", Vector3.new(length, 12, 1), CFrame.new(at(midX, 6, 35.5)), WALL)
	Kit.part(corridor, "WallB", Vector3.new(length, 12, 1), CFrame.new(at(midX, 6, 24.5)), WALL)
	for i = 0, 9 do
		local x = startX + 6 + i * 12
		local color = PASTELS[i % #PASTELS + 1]
		for _, side in { 25.6, 34.4 } do
			Kit.part(corridor, "ArchPost", Vector3.new(1.4, 12, 1.2), CFrame.new(at(x, 6, side)), color)
		end
		Kit.part(corridor, "ArchTop", Vector3.new(1.4, 1.6, 10), CFrame.new(at(x, 11.2, 30)), color)
		if i % 2 == 0 then
			local lamp = Kit.part(corridor, "Lamp", Vector3.new(3, 0.3, 3), CFrame.new(at(x + 6, 11.8, 30)), Color3.fromRGB(255, 244, 214), Enum.Material.Neon)
			Kit.light(lamp, 24, 0.9)
		end
	end

	local room = Kit.folder(folder, "QuietRoom")
	local rx = endX + 16 -- middle of the room
	Kit.part(room, "Floor", Vector3.new(32, 1, 32), CFrame.new(at(rx, -0.5, 30)), Color3.fromRGB(196, 170, 150), Enum.Material.Fabric)
	Kit.part(room, "Ceiling", Vector3.new(32, 1, 32), CFrame.new(at(rx, 16.5, 30)), WHITE)
	Kit.part(room, "WallEast", Vector3.new(1, 16, 32), CFrame.new(at(rx + 16.5, 8, 30)), WALL)
	Kit.part(room, "WallNorth", Vector3.new(34, 16, 1), CFrame.new(at(rx, 8, 46.5)), WALL)
	Kit.part(room, "WallSouth", Vector3.new(34, 16, 1), CFrame.new(at(rx, 8, 13.5)), WALL)
	Kit.part(room, "WallWestA", Vector3.new(1, 16, 10.5), CFrame.new(at(rx - 16.5, 8, 19.25)), WALL)
	Kit.part(room, "WallWestB", Vector3.new(1, 16, 10.5), CFrame.new(at(rx - 16.5, 8, 40.75)), WALL)
	Kit.part(room, "WallWestTop", Vector3.new(1, 4, 11), CFrame.new(at(rx - 16.5, 14, 30)), WALL)
	-- A window of plain light, and one chair facing it.
	local window = Kit.part(room, "Window", Vector3.new(12, 8, 0.4), CFrame.new(at(rx, 8, 45.8)), Color3.fromRGB(255, 252, 240), Enum.Material.Neon)
	Kit.light(window, 40, 1.4)
	Kit.part(room, "ChairSeat", Vector3.new(3, 0.5, 3), CFrame.new(at(rx, 2, 34)), WHITE)
	Kit.part(room, "ChairBack", Vector3.new(3, 3.5, 0.5), CFrame.new(at(rx, 4, 32.75)), WHITE)
	for _, leg in { { -1.2, -1.2 }, { 1.2, -1.2 }, { -1.2, 1.2 }, { 1.2, 1.2 } } do
		Kit.part(room, "ChairLeg", Vector3.new(0.4, 1.8, 0.4), CFrame.new(at(rx + leg[1], 0.9, 34 + leg[2])), WHITE)
	end

	---------------------------------------------------------------------------
	-- Doors
	---------------------------------------------------------------------------
	Kit.portal(folder, CFrame.lookAt(at(0, 0, -66), at(0, 0, 0)), "Meadow", Worlds.get("Meadow").DoorColor)
	Kit.portal(folder, CFrame.lookAt(at(rx + 13, 0, 22), at(rx, 0, 22)), "Skyway", Worlds.get("Skyway").DoorColor)

	return { arrival = CFrame.lookAt(at(0, 3, -54), at(0, 3, 0)) }
end
