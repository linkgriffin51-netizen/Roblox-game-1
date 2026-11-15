-- Builds the arena when the game starts: cover to fight around, spawn points,
-- and two parkour courses over lava.
--
-- Tip: to keep the map so you can edit it by hand, press Play, copy the
-- "GeneratedMap" folder from Workspace, press Stop, then paste it into Workspace.
-- This script skips building if a "GeneratedMap" folder already exists.
local Players = game:GetService("Players")

if workspace:FindFirstChild("GeneratedMap") then
	return
end

local map = Instance.new("Folder")
map.Name = "GeneratedMap"
map.Parent = workspace

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function addLabel(part: BasePart, text: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, 5, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 150
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	gui.Parent = part
end

local function addStat(player: Player, statName: string, amount: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(statName)
	if stat and stat:IsA("IntValue") then
		stat.Value += amount
	end
end

local function makeLava(part: BasePart)
	part.Touched:Connect(function(hit)
		local humanoid = hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = 0
		end
	end)
end

-- Ground (only if the place doesn't already have the default Baseplate).
if not workspace:FindFirstChild("Baseplate") then
	makePart(map, "Ground", Vector3.new(512, 4, 512), CFrame.new(0, -2, 0), Color3.fromRGB(90, 140, 80), Enum.Material.Grass)
end

-------------------------------------------------------------------------------
-- Arena cover
-------------------------------------------------------------------------------
local arena = Instance.new("Folder")
arena.Name = "Arena"
arena.Parent = map

local coverTypes = {
	{ name = "Crate", size = Vector3.new(6, 6, 6), color = Color3.fromRGB(160, 110, 60), material = Enum.Material.WoodPlanks },
	{ name = "Wall", size = Vector3.new(2, 8, 16), color = Color3.fromRGB(130, 130, 140), material = Enum.Material.Concrete },
	{ name = "LowWall", size = Vector3.new(2, 4, 12), color = Color3.fromRGB(110, 110, 120), material = Enum.Material.Concrete },
	{ name = "Tower", size = Vector3.new(10, 14, 10), color = Color3.fromRGB(80, 90, 110), material = Enum.Material.Brick },
}

local CORNERS = { Vector3.new(95, 0, 95), Vector3.new(-95, 0, 95), Vector3.new(95, 0, -95), Vector3.new(-95, 0, -95) }

-- Keep the middle and the corner spawns (where the vans park) clear of cover.
local function isClearArea(x: number, z: number): boolean
	if math.abs(x) < 20 and math.abs(z) < 20 then
		return true
	end
	for _, corner in CORNERS do
		if (Vector3.new(x, 0, z) - corner).Magnitude < 32 then
			return true
		end
	end
	return false
end

local rng = Random.new(2026) -- fixed seed = same layout every time
local placed = 0
while placed < 40 do
	local x = rng:NextNumber(-110, 110)
	local z = rng:NextNumber(-110, 110)
	if not isClearArea(x, z) then
		local kind = coverTypes[rng:NextInteger(1, #coverTypes)]
		if kind.name ~= "Tower" or rng:NextNumber() < 0.4 then
			local angle = math.rad(rng:NextInteger(0, 3) * 90 + rng:NextNumber(-15, 15))
			local cframe = CFrame.new(x, kind.size.Y / 2, z) * CFrame.Angles(0, angle, 0)
			makePart(arena, kind.name, kind.size, cframe, kind.color, kind.material)
			placed += 1
		end
	end
end

-- Spawn points in the four corners.
for _, corner in CORNERS do
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CornerSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(corner + Vector3.new(0, 0.5, 0))
	spawn.Color = Color3.fromRGB(70, 160, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = arena
end

-------------------------------------------------------------------------------
-- Parkour courses
-------------------------------------------------------------------------------
type CourseSettings = {
	Name: string,
	X: number, -- which side of the map
	StartZ: number,
	Steps: number,
	MinGap: number, -- studs between platform edges
	MaxGap: number,
	MaxRise: number, -- how much higher each platform can be
	NarrowChance: number, -- 0 to 1, chance of a thin beam instead of a square
	Color: Color3,
	Seed: number,
}

local finishCooldown: { [Player]: number } = {}

local function buildCourse(settings: CourseSettings)
	local folder = Instance.new("Folder")
	folder.Name = settings.Name
	folder.Parent = map

	local courseRng = Random.new(settings.Seed)
	local centerX = settings.X

	-- Start pad: a 2-stud-tall block so it sits above the lava.
	local startPad = makePart(folder, "Start", Vector3.new(12, 2, 12), CFrame.new(centerX, 1, settings.StartZ), Color3.fromRGB(60, 200, 90), Enum.Material.Neon)
	addLabel(startPad, settings.Name, Color3.new(1, 1, 1))

	local z = settings.StartZ
	local top = 2 -- height of the surface you're standing on
	local prevHalf = 6
	local sway = 0

	for i = 1, settings.Steps do
		local rise = courseRng:NextInteger(0, settings.MaxRise)
		-- Big height jumps get a shorter gap so they're always possible.
		local maxGap = if rise >= 2 then math.min(settings.MaxGap, 5) else settings.MaxGap
		local gap = courseRng:NextNumber(settings.MinGap, maxGap)
		local narrow = courseRng:NextNumber() < settings.NarrowChance
		local size = if narrow then Vector3.new(2, 1, 8) else Vector3.new(6, 1, 6)
		local half = size.Z / 2

		sway = math.clamp(sway + courseRng:NextNumber(-2, 2), -4, 4)
		z += prevHalf + gap + half
		top += rise

		makePart(folder, "Platform" .. i, size, CFrame.new(centerX + sway, top - 0.5, z), settings.Color)
		prevHalf = half
	end

	-- Finish pad.
	z += prevHalf + settings.MinGap + 6
	local finish = makePart(folder, "Finish", Vector3.new(12, 1, 12), CFrame.new(centerX, top - 0.5, z), Color3.fromRGB(255, 200, 40), Enum.Material.Neon)
	addLabel(finish, "FINISH!", Color3.fromRGB(255, 220, 90))

	finish.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not player or not humanoid or humanoid.Health <= 0 then
			return
		end
		local now = os.clock()
		if finishCooldown[player] and now - finishCooldown[player] < 5 then
			return
		end
		finishCooldown[player] = now
		addStat(player, "Courses", 1)
		-- Send them back to the arena so they have to run it again for another point.
		task.wait(1)
		if character.Parent then
			character:PivotTo(CFrame.new(0, 5, 0))
		end
	end)

	-- Lava floor under the whole course, between the start and finish pads.
	local lavaStart = settings.StartZ + 6
	local lavaEnd = z - 6
	local lava = makePart(
		folder,
		"Lava",
		Vector3.new(24, 1, lavaEnd - lavaStart),
		CFrame.new(centerX, 0.5, (lavaStart + lavaEnd) / 2),
		Color3.fromRGB(255, 70, 20),
		Enum.Material.Neon
	)
	makeLava(lava)
end

buildCourse({
	Name = "Easy Course",
	X = 150,
	StartZ = -100,
	Steps = 12,
	MinGap = 2.5,
	MaxGap = 5,
	MaxRise = 2,
	NarrowChance = 0,
	Color = Color3.fromRGB(90, 200, 255),
	Seed = 1,
})

buildCourse({
	Name = "Hard Course",
	X = -150,
	StartZ = -100,
	Steps = 16,
	MinGap = 4,
	MaxGap = 6.5,
	MaxRise = 1,
	NarrowChance = 0.4,
	Color = Color3.fromRGB(200, 90, 255),
	Seed = 7,
})

Players.PlayerRemoving:Connect(function(player)
	finishCooldown[player] = nil
end)

-- Tell other scripts (like Vehicles) that the map is ready.
map:SetAttribute("Built", true)
