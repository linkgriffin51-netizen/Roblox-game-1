-- The Skyway: a glossy white tunnel that swerves through the open sky, with
-- grass underfoot, glass walls, open windows onto the clouds, and bubbles
-- drifting everywhere.
return function(Kit, Worlds, parent: Instance, _terrain: Terrain?)
	local world = Worlds.get("Skyway")
	local O = world.Origin
	local folder = Kit.folder(parent, "Skyway")
	local rng = Kit.random(37)

	local WHITE = Color3.fromRGB(250, 252, 255)
	local GRASS = Color3.fromRGB(120, 205, 90)
	local GLASS = Color3.fromRGB(170, 230, 255)
	local BUBBLES = { Color3.fromRGB(170, 235, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 255, 220), Color3.fromRGB(255, 215, 240) }

	local LENGTH, STEP, WIDTH, HEIGHT = 600, 10, 26, 13
	-- The middle line of the tunnel: an S-curve that straightens out at both ends
	-- so it meets the start room and the garden squarely.
	local function ease(t: number): number
		t = math.clamp(t, 0, 1)
		return t * t * (3 - 2 * t)
	end
	local function center(z: number): Vector3
		local straighten = ease(z / 70) * ease((LENGTH - z) / 70)
		return O + Vector3.new(40 * math.sin(z / 300 * math.pi * 2) * straighten, 0, z)
	end
	local function glossy(part: BasePart): BasePart
		part.Reflectance = 0.12
		return part
	end
	local function glass(part: BasePart, transparency: number): BasePart
		part.Material = Enum.Material.Glass
		part.Transparency = transparency
		part.CastShadow = false
		return part
	end

	---------------------------------------------------------------------------
	-- The tunnel, one short piece at a time along an S-shaped line
	---------------------------------------------------------------------------
	local tunnel = Kit.folder(folder, "Tunnel")
	local segments = LENGTH / STEP
	for i = 0, segments - 1 do
		local a, b = center(i * STEP), center((i + 1) * STEP)
		local length = (b - a).Magnitude + 0.8 -- small overlap so there are no gaps on the bends
		local frame = CFrame.lookAt((a + b) / 2, b)

		Kit.part(tunnel, "Grass", Vector3.new(WIDTH, 1, length), frame * CFrame.new(0, -0.5, 0), GRASS, Enum.Material.Grass)
		-- Roof: every other piece is a skylight.
		local roof = Kit.part(tunnel, "Roof", Vector3.new(WIDTH, 1, length), frame * CFrame.new(0, HEIGHT + 0.5, 0), WHITE)
		if i % 2 == 0 then
			glass(roof, 0.55).Color = GLASS
		else
			glossy(roof)
		end

		for _, side in { -1, 1 } do
			local x = side * (WIDTH / 2 - 0.5)
			glossy(Kit.part(tunnel, "LowWall", Vector3.new(1, 3, length), frame * CFrame.new(x, 1.5, 0), WHITE))
			-- Every fourth window is left open to the sky.
			if i % 4 ~= 2 then
				glass(Kit.part(tunnel, "Window", Vector3.new(0.4, HEIGHT - 3, length), frame * CFrame.new(x, 3 + (HEIGHT - 3) / 2, 0), GLASS), 0.7)
			end
		end

		-- A white rib at the start of each piece.
		local rib = CFrame.lookAt(a, b)
		for _, side in { -1, 1 } do
			glossy(Kit.part(tunnel, "RibPost", Vector3.new(1.6, HEIGHT + 1, 1.6), rib * CFrame.new(side * (WIDTH / 2 - 0.5), (HEIGHT + 1) / 2, 0), WHITE))
		end
		glossy(Kit.part(tunnel, "RibBeam", Vector3.new(WIDTH + 0.6, 1.4, 1.6), rib * CFrame.new(0, HEIGHT + 0.7, 0), WHITE))

		-- Round shrubs along the edges.
		if i % 5 == 3 then
			local side = if (i // 5) % 2 == 0 then -1 else 1
			Kit.ball(tunnel, "Shrub", 4.5, (frame * CFrame.new(side * 9, 1.6, 0)).Position, Color3.fromRGB(90, 180, 80), Enum.Material.Grass)
		end
	end

	---------------------------------------------------------------------------
	-- Bubbles: small ones drifting inside, giant ones out in the sky
	---------------------------------------------------------------------------
	local bubbles = Kit.folder(folder, "Bubbles")
	local function bubble(position: Vector3, diameter: number)
		local ball = Kit.ball(bubbles, "Bubble", diameter, position, rng.pick(BUBBLES), Enum.Material.Glass)
		ball.Transparency = 0.45
		ball.Reflectance = 0.25
		ball.CastShadow = false
		Kit.ghost(ball)
	end
	for _ = 1, 60 do
		local z = rng.number(5, LENGTH - 5)
		bubble(center(z) + Vector3.new(rng.number(-9, 9), rng.number(3.5, 11), 0), rng.number(1.2, 3.5))
	end
	for _ = 1, 45 do
		local z = rng.number(-80, LENGTH + 80)
		local side = if rng.number(0, 1) < 0.5 then -1 else 1
		bubble(center(z) + Vector3.new(side * rng.number(35, 150), rng.number(-60, 70), 0), rng.number(6, 34))
	end

	---------------------------------------------------------------------------
	-- Start: a small glass room with the door home
	---------------------------------------------------------------------------
	local startRoom = Kit.folder(folder, "Start")
	Kit.part(startRoom, "Grass", Vector3.new(WIDTH, 1, 30), CFrame.new(O + Vector3.new(0, -0.5, -15)), GRASS, Enum.Material.Grass)
	glossy(Kit.part(startRoom, "Roof", Vector3.new(WIDTH, 1, 30), CFrame.new(O + Vector3.new(0, HEIGHT + 0.5, -15)), WHITE))
	glossy(Kit.part(startRoom, "BackWall", Vector3.new(WIDTH, HEIGHT, 1), CFrame.new(O + Vector3.new(0, HEIGHT / 2, -30.5)), WHITE))
	for _, side in { -1, 1 } do
		glossy(Kit.part(startRoom, "LowWall", Vector3.new(1, 3, 30), CFrame.new(O + Vector3.new(side * 12.5, 1.5, -15)), WHITE))
		glass(Kit.part(startRoom, "Window", Vector3.new(0.4, HEIGHT - 3, 30), CFrame.new(O + Vector3.new(side * 12.5, 3 + (HEIGHT - 3) / 2, -15)), GLASS), 0.7)
	end
	Kit.portal(folder, CFrame.lookAt(O + Vector3.new(0, 0, -27), O), "Meadow", Worlds.get("Meadow").DoorColor)

	---------------------------------------------------------------------------
	-- End: an open garden in the sky
	---------------------------------------------------------------------------
	local garden = Kit.folder(folder, "Garden")
	local G = O + Vector3.new(0, 0, LENGTH + 24)
	Kit.part(garden, "Grass", Vector3.new(48, 1, 48), CFrame.new(G + Vector3.new(0, -0.5, 0)), GRASS, Enum.Material.Grass)
	for _, wall in { { 0, 24.5, 50, 1 }, { 24.5, 0, 1, 48 }, { -24.5, 0, 1, 48 } } do
		glossy(Kit.part(garden, "LowWall", Vector3.new(wall[3], 3, wall[4]), CFrame.new(G + Vector3.new(wall[1], 1.5, wall[2])), WHITE))
	end
	for _, side in { -1, 1 } do
		glossy(Kit.part(garden, "LowWall", Vector3.new(11.5, 3, 1), CFrame.new(G + Vector3.new(side * 18.75, 1.5, -24.5)), WHITE))
	end
	-- A tree in the middle, with a round bench beneath it.
	Kit.pillar(garden, "Trunk", 12, 2.2, G, WHITE)
	Kit.ball(garden, "Canopy", 18, G + Vector3.new(0, 16, 0), Color3.fromRGB(255, 214, 232))
	glossy(Kit.pillar(garden, "RoundBench", 1.6, 10, G, WHITE))
	Kit.portal(folder, CFrame.lookAt(G + Vector3.new(0, 0, 19), G), "BloomingLine", Worlds.get("BloomingLine").DoorColor)

	return { arrival = CFrame.lookAt(O + Vector3.new(0, 3, -14), O + Vector3.new(0, 3, 10)) }
end
