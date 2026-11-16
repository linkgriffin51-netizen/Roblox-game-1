-- The dreamy out-of-focus world behind the inventory: the whole scene goes
-- soft like a camera lens focused on something very close, and every light
-- in view (lamps, glowing doorways, neon panels, bubbles, the sun) becomes a
-- soft "bokeh" disc in its own colour, right where that light is.
-- Nothing is drawn that isn't in the world itself.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Bokeh = {}
Bokeh.__index = Bokeh

local MAX_DISCS = 36 -- most light discs at once (keeps phones smooth)
local SEARCH_RANGE = 260 -- only lights this close count
local RESCAN_EVERY = 0.4 -- seconds between looking for lights

type Source = { part: BasePart, color: Color3, strength: number }
type Disc = { frame: Frame, rim: UIStroke }

local function brighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

local function makeDisc(parent: Instance): Disc
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	frame.Visible = false
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = frame
	-- Real bokeh discs are a touch brighter at the edge.
	local rim = Instance.new("UIStroke")
	rim.Thickness = 1.5
	rim.Transparency = 1
	rim.Parent = frame
	frame.Parent = parent
	return { frame = frame, rim = rim }
end

function Bokeh.new(playerGui: Instance)
	local self = setmetatable({}, Bokeh)
	self.amount = 0 -- 0 = closed, 1 = fully out of focus
	self.target = 0
	self.sources = {} :: { Source }
	self.rescanAt = 0

	-- Lens blur: everything near and far out of focus.
	self.depth = Lighting:FindFirstChild("InventoryDepth") or Instance.new("DepthOfFieldEffect")
	self.depth.Name = "InventoryDepth"
	self.depth.FocusDistance = 0
	self.depth.InFocusRadius = 0
	self.depth.NearIntensity = 0
	self.depth.FarIntensity = 0
	self.depth.Enabled = true
	self.depth.Parent = Lighting
	-- A light extra blur so it's soft even where the lens blur is weak (some phones).
	self.blur = Lighting:FindFirstChild("InventoryBlur") or Instance.new("BlurEffect")
	self.blur.Name = "InventoryBlur"
	self.blur.Size = 0
	self.blur.Parent = Lighting

	-- The discs sit on the screen behind every other bit of interface.
	local gui = Instance.new("ScreenGui")
	gui.Name = "Bokeh"
	gui.IgnoreGuiInset = true -- so screen positions line up exactly with the world
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -10
	gui.Parent = playerGui
	self.gui = gui
	self.discs = {} :: { Disc }
	for _ = 1, MAX_DISCS + 4 do
		table.insert(self.discs, makeDisc(gui))
	end
	return self
end

function Bokeh.setOpen(self, open: boolean)
	self.target = if open then 1 else 0
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(self.depth, info, {
		NearIntensity = if open then 1 else 0,
		FarIntensity = if open then 1 else 0,
	}):Play()
	TweenService:Create(self.blur, info, { Size = if open then 8 else 0 }):Play()
	if open then
		self.rescanAt = 0
	end
end

-- Find the lights near the camera: glowing (neon) parts, parts with a light in
-- them, and see-through bubbles.
function Bokeh._scan(self, eye: Vector3)
	local found: { Source } = {}
	local character = Players.LocalPlayer.Character
	for _, part in workspace:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 and not (character and part:IsDescendantOf(character)) then
			local distance = (part.Position - eye).Magnitude
			if distance < SEARCH_RANGE then
				local light = part:FindFirstChildWhichIsA("Light")
				local strength = 0
				local color = part.Color
				if light and light.Enabled then
					strength = 1
					color = light.Color:Lerp(part.Color, 0.4)
				elseif part.Material == Enum.Material.Neon then
					strength = 0.8
				elseif part.Name == "Bubble" then
					strength = 0.35
					color = brighten(part.Color, 0.5)
				end
				if strength > 0 then
					table.insert(found, { part = part, color = color, strength = strength / (1 + distance / 60) })
				end
			end
		end
	end
	-- Keep the strongest (brightest and nearest).
	table.sort(found, function(a, b)
		return a.strength > b.strength
	end)
	for i = #found, MAX_DISCS + 1, -1 do
		found[i] = nil
	end
	self.sources = found
end

function Bokeh.update(self, dt: number)
	self.amount += (self.target - self.amount) * math.min(1, dt * 8)
	local visible = self.amount > 0.01
	self.gui.Enabled = visible
	if not visible then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	if now >= self.rescanAt then
		self.rescanAt = now + RESCAN_EVERY
		self:_scan(eye)
	end

	local used = 0
	local function place(screen: Vector3, diameter: number, color: Color3, opacity: number)
		used += 1
		local disc = self.discs[used]
		if not disc then
			return
		end
		disc.frame.Visible = true
		disc.frame.Position = UDim2.fromOffset(screen.X, screen.Y)
		disc.frame.Size = UDim2.fromOffset(diameter, diameter)
		disc.frame.BackgroundColor3 = color
		disc.frame.BackgroundTransparency = 1 - opacity * self.amount
		disc.rim.Color = brighten(color, 0.35)
		disc.rim.Transparency = 1 - opacity * 1.6 * self.amount
	end

	local viewport = camera.ViewportSize
	local scale = viewport.Y / 720
	for _, source in self.sources do
		local part = source.part
		if part.Parent then
			local screen, onScreen = camera:WorldToViewportPoint(part.Position)
			if onScreen and screen.Z > 0 then
				-- Nearer and bigger lights make bigger discs.
				local size = math.clamp((part.Size.Magnitude * 260 / screen.Z + 26) * scale, 22 * scale, 150 * scale)
				place(screen, size, brighten(source.color, 0.25), math.clamp(0.1 + source.strength * 0.35, 0.1, 0.38))
			end
		end
	end

	-- The sun, if it's in view: a big warm glow, plus a few faint discs along
	-- the line through the middle of the screen, the way a lens catches it.
	local sunDirection = Lighting:GetSunDirection()
	if sunDirection.Y > 0 then
		local sun, onScreen = camera:WorldToViewportPoint(eye + sunDirection * 2000)
		if onScreen and sun.Z > 0 then
			local warm = Color3.fromRGB(255, 246, 220)
			place(sun, 240 * scale, warm, 0.22)
			local centre = Vector3.new(viewport.X / 2, viewport.Y / 2, 0)
			for i, step in { 0.5, 1.25, 1.7 } do
				local point = Vector3.new(sun.X, sun.Y, 0):Lerp(centre, step)
				place(point, (70 - i * 14) * scale, Color3.fromRGB(200, 236, 255), 0.1)
			end
		end
	end

	for i = used + 1, #self.discs do
		self.discs[i].frame.Visible = false
	end
end

return Bokeh
