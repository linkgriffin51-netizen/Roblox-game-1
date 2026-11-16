-- The start menu: a retro computer desktop (blue cloudy sky, rolling green
-- hills, a glass taskbar) with a liquid-glass "play" app. Tapping play shows
-- a short loading screen (a bobbing, spinning Earth orb and a blue loading
-- bar) for 5 seconds while the game loads, then fades into the game.
-- This runs from ReplicatedFirst so it appears before anything else.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Glass = require(script.Parent:WaitForChild("Glass"))

local LOADING_SECONDS = 5

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
player:SetAttribute("InMenu", true) -- other scripts wait for this to turn false

local gui = Instance.new("ScreenGui")
gui.Name = "StartMenu"
gui.IgnoreGuiInset = true -- cover the whole screen
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

-- Stop the character walking about behind the menu.
local controls = nil
task.spawn(function()
	local ok, module = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
	end)
	if ok and module and player:GetAttribute("InMenu") then
		controls = module:GetControls()
		controls:Disable()
	end
end)

local camera = workspace.CurrentCamera
for _ = 1, 50 do
	if camera and camera.ViewportSize.X > 2 then
		break
	end
	task.wait(0.05)
	camera = workspace.CurrentCamera
end
local screen = if camera then camera.ViewportSize else Vector2.new(800, 400)
local isPhone = math.min(screen.X, screen.Y) < 500

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
local function frame(parent: Instance, name: string, size: UDim2, position: UDim2, color: Color3?, transparency: number?, zIndex: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = position
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or Color3.new(1, 1, 1)
	f.BackgroundTransparency = transparency or 0
	f.ZIndex = zIndex or 1
	f.Parent = parent
	return f
end

local function round(f: GuiObject, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0.5, 0)
	c.Parent = f
end

local function verticalGradient(f: GuiObject, keys: { any }): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	local points = {}
	for _, key in keys do
		table.insert(points, ColorSequenceKeypoint.new(key[1], key[2]))
	end
	g.Color = ColorSequence.new(points)
	g.Parent = f
	return g
end

local function text(parent: Instance, value: string, size: UDim2, position: UDim2, textSize: number, zIndex: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = position
	t.Font = Glass.FONT
	t.Text = value
	t.TextSize = textSize
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeColor3 = Color3.fromRGB(10, 50, 110)
	t.TextStrokeTransparency = 0.35
	t.ZIndex = zIndex
	t.Parent = parent
	return t
end

-------------------------------------------------------------------------------
-- Pixel-art Earth (for the play icon)
-------------------------------------------------------------------------------
local EARTH = {
	"....OOOO....",
	"..OOLLGOOO..",
	".OOLGGGGOOO.",
	".OGGGGOOOGO.",
	"OOOGGOOOGGGO",
	"OOOOGOOOGGGO",
	"OWOOOOOGGGOO",
	"OOGGOOOOGOOO",
	".OGGGOOOOOO.",
	".OOGGOOOOWO.",
	"..OOOOOOOO..",
	"....OOOO....",
}
local PIXEL_COLORS = {
	O = Color3.fromRGB(38, 118, 222), -- ocean
	L = Color3.fromRGB(140, 220, 110), -- sunlit land
	G = Color3.fromRGB(62, 170, 64), -- land
	W = Color3.fromRGB(245, 250, 255), -- cloud
}
local function pixelEarth(parent: Instance, pixel: number, zIndex: number): Frame
	local holder = frame(parent, "PixelEarth", UDim2.fromOffset(pixel * 12, pixel * 12), UDim2.fromScale(0.5, 0.5), nil, 1, zIndex)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	for row, line in EARTH do
		for column = 1, #line do
			local key = string.sub(line, column, column)
			local color = PIXEL_COLORS[key]
			if color then
				-- Light from the top left: lighten pixels up there, darken the far edge.
				local shade = (column + row) / 24
				local lit = if shade < 0.45 then color:Lerp(Color3.new(1, 1, 1), 0.18) elseif shade > 0.8 then color:Lerp(Color3.new(0, 0, 0.2), 0.2) else color
				frame(holder, "Px", UDim2.fromOffset(pixel, pixel), UDim2.fromOffset((column - 1) * pixel, (row - 1) * pixel), lit, 0, zIndex)
			end
		end
	end
	return holder
end

-------------------------------------------------------------------------------
-- Desktop
-------------------------------------------------------------------------------
local desktop = frame(gui, "Desktop", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 0, 1)

-- Sky: deep blue up top, pale near the horizon.
verticalGradient(desktop, {
	{ 0, Color3.fromRGB(16, 82, 196) },
	{ 0.5, Color3.fromRGB(80, 156, 236) },
	{ 0.78, Color3.fromRGB(182, 222, 252) },
	{ 1, Color3.fromRGB(214, 238, 255) },
})

-- A soft glow where the sun would be: a few stacked, faint circles.
for i, layer in { { 0.62, 0.9 }, { 0.42, 0.84 }, { 0.26, 0.74 }, { 0.13, 0.5 } } do
	local glow = frame(desktop, "SunGlow" .. i, UDim2.fromScale(layer[1], layer[1]), UDim2.fromScale(0.84, 0.1), Color3.fromRGB(255, 252, 235), layer[2], 2)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.SizeConstraint = Enum.SizeConstraint.RelativeYY
	round(glow)
end

-- Clouds: clusters of soft white puffs that drift slowly to the right.
type Cloud = { frame: Frame, start: number, speed: number }
local clouds: { Cloud } = {}
local function cloud(x: number, y: number, scale: number, speed: number)
	local h = 0.16 * scale
	local c = frame(desktop, "Cloud", UDim2.fromScale(h * 2.6, h), UDim2.fromScale(x, y), nil, 1, 3)
	c.SizeConstraint = Enum.SizeConstraint.RelativeYY
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	for _, puff in { { 0.22, 0.62, 0.5 }, { 0.42, 0.42, 0.8 }, { 0.62, 0.5, 0.65 }, { 0.8, 0.66, 0.42 }, { 0.5, 0.72, 0.5 } } do
		local p = frame(c, "Puff", UDim2.fromScale(puff[3] * 0.38, puff[3]), UDim2.fromScale(puff[1], puff[2]), Color3.fromRGB(255, 255, 255), 0.04, 3)
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.SizeConstraint = Enum.SizeConstraint.RelativeYY
		p.Size = UDim2.fromScale(puff[3], puff[3])
		round(p)
		verticalGradient(p, { { 0, Color3.fromRGB(255, 255, 255) }, { 1, Color3.fromRGB(214, 232, 250) } })
	end
	table.insert(clouds, { frame = c, start = x, speed = speed })
end
cloud(0.18, 0.2, 1.1, 0.006)
cloud(0.55, 0.12, 0.8, 0.004)
cloud(0.78, 0.32, 0.9, 0.007)
cloud(0.36, 0.4, 0.6, 0.005)
cloud(0.95, 0.08, 0.7, 0.005)

-- Rolling hills: the tops of three enormous circles.
local function hill(centerX: number, top: number, width: number, light: Color3, dark: Color3, zIndex: number)
	local h = frame(desktop, "Hill", UDim2.fromScale(width, width), UDim2.fromScale(centerX, top), light, 0, zIndex)
	h.SizeConstraint = Enum.SizeConstraint.RelativeXX -- keep it a circle
	h.AnchorPoint = Vector2.new(0.5, 0)
	round(h)
	verticalGradient(h, { { 0, light }, { 0.06, dark }, { 1, dark } })
	-- A bright rim of sunlit grass along the crest.
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(200, 255, 150)
	rim.Thickness = 2
	rim.Transparency = 0.4
	rim.Parent = h
end
hill(0.82, 0.55, 2.0, Color3.fromRGB(150, 214, 104), Color3.fromRGB(82, 160, 56), 4)
hill(0.1, 0.62, 2.4, Color3.fromRGB(134, 214, 84), Color3.fromRGB(58, 150, 40), 5)
hill(0.68, 0.76, 2.8, Color3.fromRGB(118, 206, 70), Color3.fromRGB(46, 136, 32), 6)

-- Taskbar along the bottom.
local BAR = if isPhone then 42 else 48
local _, barContent = Glass.panel({
	name = "Taskbar",
	size = UDim2.new(1, 0, 0, BAR),
	position = UDim2.new(0, 0, 1, -BAR),
	radius = 0,
	top = Color3.fromRGB(120, 196, 250),
	bottom = Color3.fromRGB(14, 92, 196),
	opacity = 0.85,
	shadow = false,
	parent = desktop,
})
local orbButton, orbContent = Glass.panel({
	name = "StartOrb",
	size = UDim2.fromOffset(BAR + 8, BAR + 8),
	position = UDim2.new(0, 12, 0.5, 0),
	anchor = Vector2.new(0, 0.5),
	radius = 999,
	top = Color3.fromRGB(170, 240, 170),
	bottom = Color3.fromRGB(30, 150, 60),
	opacity = 0.95,
	parent = barContent,
})
orbButton.ZIndex = 5
pixelEarth(orbContent, math.floor((BAR - 6) / 12), 6)
local clockHolder, clockContent = Glass.panel({
	name = "Clock",
	size = UDim2.fromOffset(84, BAR - 12),
	position = UDim2.new(1, -12, 0.5, 0),
	anchor = Vector2.new(1, 0.5),
	radius = 10,
	top = Color3.fromRGB(150, 210, 250),
	bottom = Color3.fromRGB(40, 120, 210),
	opacity = 0.6,
	shadow = false,
	parent = barContent,
})
clockHolder.ZIndex = 5
local clock = text(clockContent, "", UDim2.fromScale(1, 1), UDim2.new(), if isPhone then 15 else 17, 6)

-- Desktop icon: the "play" app.
local ICON = if isPhone then 64 else 76
local iconArea = frame(desktop, "PlayApp", UDim2.fromOffset(ICON + 30, ICON + 34), UDim2.fromOffset(if isPhone then 70 else 36, if isPhone then 60 else 80), nil, 1, 10)
local selection = frame(iconArea, "Selection", UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(120, 190, 255), 1, 10)
round(selection, UDim.new(0, 12))
local iconShell, iconContent = Glass.panel({
	name = "Shell",
	size = UDim2.fromOffset(ICON, ICON),
	position = UDim2.new(0.5, 0, 0, 4),
	anchor = Vector2.new(0.5, 0),
	radius = math.floor(ICON * 0.26),
	top = Color3.fromRGB(240, 250, 255),
	bottom = Color3.fromRGB(120, 196, 250),
	opacity = 0.55,
	parent = iconArea,
})
iconShell.ZIndex = 11
pixelEarth(iconContent, math.floor(ICON * 0.62 / 12), 12)
text(iconArea, "play", UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 0, ICON + 8), if isPhone then 17 else 19, 12)
local playButton = Instance.new("TextButton")
playButton.Name = "Tap"
playButton.BackgroundTransparency = 1
playButton.Text = ""
playButton.Size = UDim2.fromScale(1, 1)
playButton.ZIndex = 20
playButton.Parent = iconArea
Glass.pressable(playButton, iconShell)

-------------------------------------------------------------------------------
-- Loading screen
-------------------------------------------------------------------------------
local loading = frame(gui, "Loading", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 0, 50)
loading.Visible = false
verticalGradient(loading, {
	{ 0, Color3.fromRGB(8, 52, 142) },
	{ 0.6, Color3.fromRGB(24, 118, 220) },
	{ 1, Color3.fromRGB(110, 196, 250) },
})
-- Sweeping aero light bands: the edges of two huge faint rings.
for i, ring in { { 0.15, 1.15, 1.9 }, { 0.95, 1.35, 2.3 } } do
	local band = frame(loading, "Swoosh" .. i, UDim2.fromScale(ring[3], ring[3]), UDim2.fromScale(ring[1], ring[2]), nil, 1, 51)
	band.SizeConstraint = Enum.SizeConstraint.RelativeXX
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	round(band)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(190, 236, 255)
	stroke.Thickness = if isPhone then 22 else 34
	stroke.Transparency = 0.82
	stroke.Parent = band
end

local ORB = math.floor(math.min(screen.X, screen.Y) * (if isPhone then 0.34 else 0.3))
local orbHolder = frame(loading, "EarthOrb", UDim2.fromOffset(ORB, ORB), UDim2.new(0.5, 0, 0.44, 0), nil, 1, 52)
orbHolder.AnchorPoint = Vector2.new(0.5, 0.5)
local orbShadow = frame(loading, "OrbShadow", UDim2.fromOffset(ORB * 0.7, ORB * 0.12), UDim2.new(0.5, 0, 0.44, ORB * 0.62), Color3.fromRGB(4, 30, 90), 0.65, 51)
orbShadow.AnchorPoint = Vector2.new(0.5, 0.5)
round(orbShadow)

-- The planet, clipped to a circle.
local planet = Instance.new("CanvasGroup")
planet.Name = "Planet"
planet.Size = UDim2.fromScale(1, 1)
planet.BackgroundColor3 = Color3.new(1, 1, 1)
planet.BorderSizePixel = 0
planet.ZIndex = 52
round(planet)
verticalGradient(planet, { { 0, Color3.fromRGB(70, 160, 245) }, { 1, Color3.fromRGB(16, 82, 196) } })
planet.Parent = orbHolder

-- Continents and clouds sit on long strips that slide sideways to look like spinning.
local function strip(name: string, blobs: { { number } }, color: Color3, transparency: number, zIndex: number): { Frame }
	local copies = {}
	for copy = 0, 1 do
		local s = frame(planet, name, UDim2.fromScale(2, 1), UDim2.fromScale(copy * 2, 0), nil, 1, zIndex)
		for _, b in blobs do
			-- Blob numbers are in planet widths; the strip is two planets wide.
			local blob = frame(s, "Blob", UDim2.fromScale(b[3] / 2, b[4]), UDim2.fromScale(b[1] / 2, b[2]), color, transparency, zIndex)
			blob.AnchorPoint = Vector2.new(0.5, 0.5)
			round(blob, UDim.new(0.45, 0))
		end
		table.insert(copies, s)
	end
	return copies
end
local land = strip("Land", {
	{ 0.12, 0.32, 0.16, 0.26 }, { 0.2, 0.5, 0.1, 0.3 }, { 0.42, 0.28, 0.2, 0.2 }, { 0.5, 0.58, 0.12, 0.34 },
	{ 0.72, 0.36, 0.14, 0.24 }, { 0.8, 0.66, 0.16, 0.18 }, { 0.95, 0.24, 0.08, 0.14 }, { 1.2, 0.4, 0.22, 0.3 },
	{ 1.3, 0.7, 0.1, 0.2 }, { 1.5, 0.3, 0.12, 0.2 }, { 1.62, 0.55, 0.18, 0.3 }, { 1.85, 0.4, 0.14, 0.22 },
}, Color3.fromRGB(76, 186, 72), 0, 53)
local cloudsOnPlanet = strip("Clouds", {
	{ 0.3, 0.18, 0.22, 0.08 }, { 0.62, 0.78, 0.28, 0.07 }, { 0.9, 0.45, 0.16, 0.06 }, { 1.25, 0.2, 0.3, 0.07 },
	{ 1.55, 0.82, 0.22, 0.06 }, { 1.8, 0.6, 0.18, 0.07 },
}, Color3.fromRGB(255, 255, 255), 0.15, 54)
-- Shading: darker toward the bottom right so it reads as a ball.
local shade = frame(planet, "Shade", UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(0, 20, 70), 0, 55)
local shadeFade = Instance.new("UIGradient")
shadeFade.Rotation = 45
shadeFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.55, 0.85),
	NumberSequenceKeypoint.new(1, 0.25),
})
shadeFade.Parent = shade
-- Glass on top: a rim, a glossy highlight and a little glint.
local orbRim = frame(orbHolder, "Rim", UDim2.fromScale(1, 1), UDim2.new(), nil, 1, 56)
round(orbRim)
local rimStroke = Instance.new("UIStroke")
rimStroke.Color = Color3.fromRGB(210, 244, 255)
rimStroke.Thickness = 2.5
rimStroke.Transparency = 0.2
rimStroke.Parent = orbRim
local shine = frame(orbHolder, "Shine", UDim2.fromScale(0.62, 0.36), UDim2.fromScale(0.42, 0.25), Color3.new(1, 1, 1), 0, 57)
shine.AnchorPoint = Vector2.new(0.5, 0.5)
shine.Rotation = -20
round(shine)
local shineFade = Instance.new("UIGradient")
shineFade.Rotation = 90
shineFade.Transparency = NumberSequence.new(0.35, 1)
shineFade.Parent = shine

-- Loading bar.
local BAR_WIDTH = math.floor(math.min(screen.X * 0.5, 460))
local track, trackContent = Glass.panel({
	name = "Track",
	size = UDim2.fromOffset(BAR_WIDTH, 22),
	position = UDim2.new(0.5, 0, 0.44, ORB * 0.62 + 46),
	anchor = Vector2.new(0.5, 0.5),
	radius = 11,
	top = Color3.fromRGB(230, 246, 255),
	bottom = Color3.fromRGB(150, 206, 245),
	opacity = 0.4,
	parent = loading,
})
track.ZIndex = 58
local fill = frame(trackContent, "Fill", UDim2.new(0, 0, 1, -6), UDim2.fromOffset(3, 3), Color3.new(1, 1, 1), 0, 59)
round(fill, UDim.new(0, 8))
verticalGradient(fill, { { 0, Color3.fromRGB(130, 214, 255) }, { 0.5, Color3.fromRGB(36, 150, 240) }, { 1, Color3.fromRGB(12, 96, 210) } })
local fillShine = frame(fill, "Shine", UDim2.new(1, -4, 0.45, 0), UDim2.fromOffset(2, 1), Color3.new(1, 1, 1), 0.45, 60)
round(fillShine, UDim.new(0, 6))
-- A soft glint that sweeps along the filled part.
local glint = frame(fill, "Glint", UDim2.new(0, 40, 1, 0), UDim2.new(), Color3.new(1, 1, 1), 0, 61)
local glintFade = Instance.new("UIGradient")
glintFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.45),
	NumberSequenceKeypoint.new(1, 1),
})
glintFade.Parent = glint
fill.ClipsDescendants = true
local loadingText = text(loading, "loading", UDim2.fromOffset(300, 24), UDim2.new(0.5, -150, 0.44, ORB * 0.62 + 66), 18, 58)

-- White flash for going into the game.
local flash = frame(gui, "Flash", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1, 100)

-------------------------------------------------------------------------------
-- Animation
-------------------------------------------------------------------------------
local started = os.clock()
local loadingStartedAt: number? = nil
local spin = 0 -- how far round the planet has turned (strip widths)

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local connection = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - started

	if desktop.Visible then
		for _, c in clouds do
			local x = (c.start + t * c.speed + 0.25) % 1.5 - 0.25
			c.frame.Position = UDim2.fromScale(x, c.frame.Position.Y.Scale)
		end
		clock.Text = os.date("%H:%M")
	end

	local loadingAt = loadingStartedAt
	if loadingAt then
		local lt = os.clock() - loadingAt
		-- Bob gently up and down.
		local bob = math.sin(lt * 2.4) * ORB * 0.06
		orbHolder.Position = UDim2.new(0.5, 0, 0.44, bob)
		-- The shadow grows and darkens as the orb dips toward it.
		orbShadow.Size = UDim2.fromOffset(ORB * (0.7 + bob / ORB * 0.8), ORB * 0.12)
		orbShadow.BackgroundTransparency = 0.65 - bob / ORB * 0.8
		-- Turn slowly, with a quick spin every couple of seconds.
		local cycle = lt % 2.2
		local burst = if cycle > 1.6 then math.sin((cycle - 1.6) / 0.6 * math.pi) else 0
		spin += dt * (0.05 + burst * 1.4)
		for index, s in land do
			s.Position = UDim2.fromScale((index - 1) * 2 - (spin * 2) % 2, 0)
		end
		for index, s in cloudsOnPlanet do
			s.Position = UDim2.fromScale((index - 1) * 2 - (spin * 2.6) % 2, 0)
		end
		-- The loading bar.
		local progress = ease(lt / LOADING_SECONDS)
		fill.Size = UDim2.new(progress, -6, 1, -6)
		glint.Position = UDim2.new((lt * 0.6) % 1.4 - 0.2, 0, 0, 0)
		loadingText.Text = string.format("loading %d%%", math.floor(progress * 100))
	end
end)

-------------------------------------------------------------------------------
-- Play
-------------------------------------------------------------------------------
local function finish()
	TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
	task.wait(0.45)
	loading.Visible = false
	desktop.Visible = false
	if controls then
		controls:Enable()
	end
	player:SetAttribute("InMenu", false)
	local out = TweenService:Create(flash, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
	out:Play()
	out.Completed:Wait()
	connection:Disconnect()
	gui:Destroy()
end

local launched = false
playButton.Activated:Connect(function()
	if launched then
		return
	end
	launched = true
	selection.BackgroundTransparency = 0.6 -- highlighted, like a selected desktop icon
	task.wait(0.25)
	TweenService:Create(flash, TweenInfo.new(0.2), { BackgroundTransparency = 0.2 }):Play()
	task.wait(0.2)
	desktop.Visible = false
	loading.Visible = true
	loadingStartedAt = os.clock()
	TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()

	-- Show the loading screen for 5 seconds, and longer if the game still isn't ready.
	task.wait(LOADING_SECONDS)
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart", 10)
	finish()
end)
