-- Building blocks for building places.
local Kit = {}

-- Small random number generator with a fixed seed, so each world is the same every time.
function Kit.random(seed: number)
	local state = seed
	local rng = {}
	function rng.number(min: number, max: number): number
		state = (state * 1103515245 + 12345) % 2147483648
		return min + (state / 2147483648) * (max - min)
	end
	function rng.integer(min: number, max: number): number
		return math.min(max, math.floor(rng.number(min, max + 1)))
	end
	function rng.pick(list: { any }): any
		return list[rng.integer(1, #list)]
	end
	return rng
end

function Kit.folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function Kit.part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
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

function Kit.ball(parent: Instance, name: string, diameter: number, position: Vector3, color: Color3, material: Enum.Material?): Part
	local ball = Kit.part(parent, name, Vector3.new(diameter, diameter, diameter), CFrame.new(position), color, material)
	ball.Shape = Enum.PartType.Ball
	return ball
end

-- An upright cylinder. `base` is the middle of its bottom face.
function Kit.pillar(parent: Instance, name: string, height: number, diameter: number, base: Vector3, color: Color3, material: Enum.Material?): Part
	local pillar = Kit.part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material
	)
	pillar.Shape = Enum.PartType.Cylinder
	return pillar
end

-- Things you can see but walk straight through.
function Kit.ghost(part: BasePart): BasePart
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

function Kit.light(part: BasePart, range: number, brightness: number, color: Color3?)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color or Color3.fromRGB(255, 244, 220)
	light.Parent = part
end

-- A flight of steps. `start` is the middle of the front edge of the first step
-- at floor level; the stairs climb in `direction`.
function Kit.stairs(parent: Instance, start: Vector3, direction: Vector3, steps: number, width: number, color: Color3, material: Enum.Material?)
	local rise, depth = 1, 1.4
	local forward = direction.Unit
	for i = 1, steps do
		local center = start + forward * ((i - 0.5) * depth) + Vector3.new(0, i * rise / 2, 0)
		Kit.part(parent, "Step", Vector3.new(width, i * rise, depth), CFrame.lookAt(center, center + forward), color, material)
	end
	return start + forward * (steps * depth) + Vector3.new(0, steps * rise, 0) -- top edge
end

-- A slide: a steep, slippery ramp from `top` to `bottom` with rails.
function Kit.slide(parent: Instance, top: Vector3, bottom: Vector3, width: number, color: Color3)
	local length = (bottom - top).Magnitude
	local frame = CFrame.lookAt((top + bottom) / 2, bottom)
	local ramp = Kit.part(parent, "Slide", Vector3.new(width, 1, length), frame * CFrame.new(0, -0.5, 0), color)
	ramp.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1) -- no friction
	for _, side in { -1, 1 } do
		Kit.part(parent, "SlideRail", Vector3.new(0.6, 2.4, length), frame * CFrame.new(side * (width / 2 + 0.3), 0.7, 0), Color3.new(1, 1, 1))
	end
end

-- A glowing doorway to another world. `cframe` is the middle of its doorstep.
function Kit.portal(parent: Instance, cframe: CFrame, destination: string, glow: Color3)
	local folder = Kit.folder(parent, "DoorTo" .. destination)
	local white = Color3.fromRGB(250, 250, 250)
	for _, side in { -1, 1 } do
		Kit.part(folder, "Post", Vector3.new(1, 10, 1), cframe * CFrame.new(side * 3.5, 5, 0), white)
	end
	Kit.part(folder, "Lintel", Vector3.new(8, 1, 1), cframe * CFrame.new(0, 9.5, 0), white)
	Kit.part(folder, "Doorstep", Vector3.new(8, 0.4, 3), cframe * CFrame.new(0, 0.2, 0), white)

	local door = Kit.part(folder, "Glow", Vector3.new(6, 9, 0.4), cframe * CFrame.new(0, 4.5, 0), glow, Enum.Material.Neon)
	door.Transparency = 0.25
	door.CanCollide = false
	door:SetAttribute("Destination", destination) -- the Map script makes this teleport you
	Kit.light(door, 22, 1.5, glow)
end

-------------------------------------------------------------------------------
-- Imported models
-------------------------------------------------------------------------------
-- Finds an imported model by name, searching everywhere under the given roots
-- (so it still works if Studio put it in a folder, or added a suffix). Case
-- doesn't matter. Returns nil and the names it did see if nothing matches.
function Kit.findImported(roots: { Instance }, wanted: string): (Instance?, { string })
	local seen = {}
	local needle = string.lower(wanted)
	for _, root in roots do
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("Model") or descendant:IsA("Folder") then
				local name = string.lower(descendant.Name)
				if name == needle or string.find(name, needle, 1, true) then
					return descendant, seen
				end
				if #seen < 12 then
					table.insert(seen, descendant:GetFullName())
				end
			end
		end
	end
	return nil, seen
end

return Kit
