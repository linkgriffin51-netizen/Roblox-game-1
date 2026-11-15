-- Builds the iced coffee cup out of parts: a clear plastic cup, the coffee
-- inside, a black sleeve, and a domed lid with foam and cinnamon on top.
-- Used for the cup in your hand, the one thrown through the air, and the
-- copy drawn in front of your camera.
local CoffeeCup = {}

-- Sizes in studs. The cup's middle is at (0, 0, 0) and its top points along +Y.
CoffeeCup.HEIGHT = 1.5
CoffeeCup.MOUTH = Vector3.new(0, 0.66, 0) -- where coffee pours out once the lid is off

local CLEAR = Color3.fromRGB(235, 240, 242)
local LATTE = Color3.fromRGB(196, 170, 136)
local SLEEVE = Color3.fromRGB(32, 33, 36)
local FOAM = Color3.fromRGB(236, 226, 206)
local CINNAMON = Color3.fromRGB(128, 82, 48)

local LIQUID_BOTTOM, LIQUID_FULL = -0.7, 1.25

-- Cylinders in Roblox lie along their X axis; this stands them up.
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local function part(model: Model, name: string, shape: Enum.PartType?, size: Vector3, offset: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = offset
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart, name: string?)
	local w = Instance.new("WeldConstraint")
	w.Name = name or "Weld"
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function liquidOffset(fill: number): (Vector3, CFrame)
	local height = math.max(0.02, LIQUID_FULL * fill)
	return Vector3.new(height, 0.86, 0.86), CFrame.new(0, LIQUID_BOTTOM + height / 2, 0) * UPRIGHT
end

-- Returns a Model whose PrimaryPart is "Root", an invisible block at the cup's middle.
function CoffeeCup.build(fill: number): Model
	local model = Instance.new("Model")
	model.Name = "Coffee"

	local root = part(model, "Root", nil, Vector3.new(0.9, CoffeeCup.HEIGHT, 0.9), CFrame.new(), CLEAR)
	root.Transparency = 1
	root.Massless = false
	model.PrimaryPart = root

	-- The clear cup (this is also what bumps into things when thrown).
	local cup = part(model, "Cup", Enum.PartType.Cylinder, Vector3.new(1.4, 0.96, 0.96), CFrame.new(0, -0.05, 0) * UPRIGHT, CLEAR)
	cup.Transparency = 0.55
	cup.Reflectance = 0.08
	weld(root, cup)

	-- The coffee inside. It uses an old-style Weld so its height can change.
	local size, offset = liquidOffset(fill)
	local liquid = part(model, "Liquid", Enum.PartType.Cylinder, size, offset, LATTE)
	liquid.CastShadow = false
	local liquidWeld = Instance.new("Weld")
	liquidWeld.Name = "LiquidWeld"
	liquidWeld.Part0 = root
	liquidWeld.Part1 = liquid
	liquidWeld.C0 = offset
	liquidWeld.Parent = liquid
	liquid.Transparency = if fill <= 0.001 then 1 else 0

	local sleeve = part(model, "Sleeve", Enum.PartType.Cylinder, Vector3.new(0.5, 1.0, 1.0), CFrame.new(0, -0.15, 0) * UPRIGHT, SLEEVE)
	sleeve.Material = Enum.Material.Cardboard
	weld(root, sleeve)

	-- The lid: a clear rim (it rolls when it pops off), a foam dome, and cinnamon.
	local rim = part(model, "Lid", Enum.PartType.Cylinder, Vector3.new(0.14, 1.06, 1.06), CFrame.new(0, 0.7, 0) * UPRIGHT, CLEAR)
	rim.Transparency = 0.45
	rim.Massless = false
	weld(root, rim, "LidWeld")
	local foam = part(model, "Foam", nil, Vector3.new(0.92, 0.34, 0.92), CFrame.new(0, 0.74, 0), FOAM)
	local dome = Instance.new("SpecialMesh")
	dome.MeshType = Enum.MeshType.Sphere
	dome.Parent = foam
	weld(rim, foam)
	for i, spot in { { 0.12, 0.2 }, { -0.18, 0.05 }, { 0.05, -0.22 }, { 0.24, -0.06 }, { -0.08, 0.27 }, { -0.25, -0.15 } } do
		local speck = part(model, "Cinnamon" .. i, nil, Vector3.new(0.12, 0.05, 0.1), CFrame.new(spot[1], 0.89 - (spot[1] ^ 2 + spot[2] ^ 2) * 0.5, spot[2]) * CFrame.Angles(0, i, 0), CINNAMON)
		speck.CastShadow = false
		weld(rim, speck)
	end
	return model
end

-- Changes how full the cup looks (0 = empty, 1 = full).
function CoffeeCup.setFill(model: Instance, fill: number)
	local liquid = model:FindFirstChild("Liquid")
	local liquidWeld = liquid and liquid:FindFirstChild("LiquidWeld")
	if liquid and liquid:IsA("BasePart") and liquidWeld and liquidWeld:IsA("Weld") then
		local size, offset = liquidOffset(fill)
		liquid.Size = size
		liquidWeld.C0 = offset
		liquid.Transparency = if fill <= 0.001 then 1 else 0
	end
end

return CoffeeCup
