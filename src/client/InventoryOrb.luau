-- The inventory as a glass orb. Item slots cover its surface; drag to spin it
-- any way you like (it keeps drifting a little after you let go). Slots near
-- the middle rise off the glass into little glass bubbles; the nearer the
-- middle, the higher they rise. Tap a slot to pick its item.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Glass = require(game:GetService("ReplicatedFirst"):WaitForChild("Glass"))

-- Same search as the server's: any model with a matching name, case-insensitive.
local function Kit_findImported(roots: { Instance }, wanted: string): (Instance?, { string })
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
local OrbMath = require(ReplicatedStorage.Shared.OrbMath)
local Config = require(ReplicatedStorage.Shared.Config)

local Orb = {}
Orb.__index = Orb

-- The 3D orb model (imported in Studio as "InventoryOrb" into ReplicatedStorage;
-- see the README). Each part's colour and see-through-ness is set here by name,
-- so the shell and core let you see the bubbles and the clownfish inside.
local MODEL_NAME = "InventoryOrb"
local LOOKS = {
	{ prefix = "Pearlescent_Liquid_Glass", color = Color3.fromRGB(176, 222, 255), transparency = 0.7 },
	{ prefix = "Translucent_Aqua_Core", color = Color3.fromRGB(58, 150, 240), transparency = 0.88 }, -- clear enough to see the fish
	{ prefix = "Bubble_Glass", color = Color3.fromRGB(205, 238, 255), transparency = 0.4 },
	-- The clownfish swimming in the middle.
	{ prefix = "Clownfish_Body", color = Color3.fromRGB(255, 100, 10), transparency = 0 },
	{ prefix = "Clownfish_Stripes", color = Color3.fromRGB(250, 250, 250), transparency = 0 },
	{ prefix = "Clownfish_Edges", color = Color3.fromRGB(18, 18, 22), transparency = 0 },
	{ prefix = "Clownfish_FinEdges", color = Color3.fromRGB(18, 18, 22), transparency = 0 },
	{ prefix = "Clownfish_Fins", color = Color3.fromRGB(255, 120, 20), transparency = 0 },
	{ prefix = "Clownfish_EyeWhites", color = Color3.fromRGB(245, 245, 245), transparency = 0 },
	{ prefix = "Clownfish_Pupils", color = Color3.fromRGB(10, 10, 12), transparency = 0 },
}

-- Puts a copy of the 3D orb in a ViewportFrame that exactly fills the orb's
-- circle. Returns the frame and a function that turns the model, or nil if the
-- model hasn't been imported (then the flat glass orb is used instead).
-- Builds the 3D orb from `template` (the model), filling a ViewportFrame.
local function build3DOrb(template: Instance, parent: Instance, zIndex: number): (ViewportFrame?, ((CFrame) -> ())?)
	local model = Instance.new("Model")
	model.Name = "Orb"
	local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, original in template:GetDescendants() do
		if original:IsA("BasePart") then
			local part = original:Clone()
			for _, child in part:GetChildren() do
				if child:IsA("JointInstance") or child:IsA("WeldConstraint") or child:IsA("BaseScript") then
					child:Destroy()
				end
			end
			part.Anchored = true
			part.CastShadow = false
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0
			for _, look in LOOKS do
				if string.sub(part.Name, 1, #look.prefix) == look.prefix then
					part.Color = look.color
					part.Transparency = look.transparency
					break
				end
			end
			part.Parent = model
			local half = part.Size / 2
			low = low:Min(part.Position - half)
			high = high:Max(part.Position + half)
		end
	end
	if #model:GetChildren() == 0 then
		return nil, nil
	end
	local center = (low + high) / 2
	local radius = math.max(high.X - low.X, high.Y - low.Y, high.Z - low.Z) / 2
	model.WorldPivot = CFrame.new(center)
	local start = model:GetPivot()

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Orb3D"
	viewport.BackgroundTransparency = 1
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Position = UDim2.fromScale(0.5, 0.5)
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = zIndex
	viewport.Ambient = Color3.fromRGB(205, 205, 210) -- neutral, so the fish stays orange
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.LightDirection = Vector3.new(-0.5, -1, -0.6)
	model.Parent = viewport

	-- Narrow lens, placed so the sphere's edge touches the frame's edge exactly:
	-- the 3D orb is the same size on screen as the flat one was.
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local distance = radius / math.sin(math.rad(10))
	camera.CFrame = CFrame.lookAt(center + Vector3.new(0, 0, distance), center)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = parent

	-- Turned exactly like the slots (OrbMath uses +Z toward you, like this camera).
	local function turn(rotation: CFrame)
		model:PivotTo(start * rotation)
	end
	return viewport, turn
end

local WHITE = Color3.new(1, 1, 1)

local function circle(parent: Instance, name: string, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = zIndex
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = frame
	frame.Parent = parent
	return frame
end

local function gradient(parent: Instance, rotation: number, colors: ColorSequence?, transparency: NumberSequence?): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	if colors then
		g.Color = colors
	end
	if transparency then
		g.Transparency = transparency
	end
	g.Parent = parent
	return g
end

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new(from, to)
end

type SlotView = {
	container: Frame,
	plate: Frame, -- the flat disc lying on the glass
	shadow: Frame, -- under a raised bubble
	bubble: Frame, -- the raised glass bubble
	bubbleScale: UIScale,
	bubbleShine: Frame,
	bubbleRim: UIStroke,
	icon: Frame, -- holds the 3D item picture
	viewport: ViewportFrame?,
	tool: Tool?,
}

function Orb.new(parent: Instance, slotCount: number, radius: number)
	local self = setmetatable({}, Orb)
	self.radius = radius
	self.points = OrbMath.points(slotCount)
	self.rotation = CFrame.Angles(0.35, -0.4, 0)
	self.spinX, self.spinY = 0, 0 -- leftover spin after a drag (radians per second)
	self.idleFor = 0
	self.items = {} :: { Tool? }
	self.armed = {} :: { [number]: boolean } -- slots that are currently popped out and will tink when they settle
	self.lastTinkAt = 0
	self.tinks = {} :: { Sound }
	self.nextTink = 1
	self.onTap = nil :: ((tool: Tool?, slot: Frame) -> ())?
	self.layout = {} :: { OrbMath.Slot }

	local diameter = radius * 2
	local slotSize = radius * 0.44
	self.slotSize = slotSize

	-- Everything sits in this square, centred on screen.
	local holder = Instance.new("Frame")
	holder.Name = "InventoryOrb"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.new(0.5, 0, 0.5, 8)
	holder.Size = UDim2.fromOffset(diameter, diameter)
	holder.Visible = false
	holder.Parent = parent
	self.holder = holder
	-- A few sounds in a ring, so quick tinks can overlap instead of cutting each other off.
	local tinkId = Config.Sounds.GlassTinkId
	if tinkId then
		for i = 1, 4 do
			local sound = Instance.new("Sound")
			sound.Name = "GlassTink" .. i
			sound.SoundId = "rbxassetid://" .. tostring(tinkId)
			sound.Volume = Config.Sounds.GlassTinkVolume
			sound.Parent = holder
			self.tinks[i] = sound
		end
	end
	self.scale = Instance.new("UIScale")
	self.scale.Parent = holder

	-- A soft shadow on the "floor" below the orb.
	local floorShadow = circle(holder, "FloorShadow", 1)
	floorShadow.BackgroundColor3 = Color3.fromRGB(10, 40, 80)
	floorShadow.BackgroundTransparency = 0.82
	floorShadow.Size = UDim2.fromScale(0.78, 0.14)
	floorShadow.Position = UDim2.fromScale(0.5, 1.07)

	-- The sphere: pale at the top, aero blue at the bottom, with a glowing rim.
	-- The real 3D orb, if it's been imported. It sits underneath the flat glass
	-- layers (rim, underglow, shine) and the slots, which all stay as they were.
	local orb3D, turnOrb
	local template = Kit_findImported({ ReplicatedStorage }, MODEL_NAME)
	if template then
		orb3D, turnOrb = build3DOrb(template, holder, 2)
	end
	self.turnOrb = turnOrb

	local body = circle(holder, "Sphere", if orb3D then 3 else 2)
	body.BackgroundColor3 = WHITE
	body.BackgroundTransparency = if orb3D then 1 else 0.42 -- the 3D orb replaces the flat fill
	if not orb3D then
		-- The server loads the model in the background (see AssetLoader), so it
		-- may arrive a few seconds after the game starts. Until then the flat orb
		-- shows; once the model arrives it takes over.
		task.spawn(function()
			local late = ReplicatedStorage:WaitForChild(MODEL_NAME, 30)
			if not late then
				warn("[InventoryOrb] Orb model didn't arrive, so the flat orb is used. Check Config.Assets.InventoryOrbId.")
				return
			end
			if holder.Parent then
				local viewport, turn = build3DOrb(late, holder, 2)
				if viewport then
					self.turnOrb = turn
					body.BackgroundTransparency = 1
				end
			end
		end)
	end
	gradient(body, 90, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 250, 255)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(150, 214, 252)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 130, 225)),
	}))
	local rim = Instance.new("UIStroke")
	rim.Color = WHITE
	rim.Thickness = 2.5
	rim.Transparency = 0.15
	rim.Parent = body
	gradient(rim, 90, nil, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 0.2),
	}))

	-- Light shining up through the bottom of the glass.
	local underglow = circle(body, "Underglow", 3)
	underglow.BackgroundColor3 = Color3.fromRGB(190, 240, 255)
	underglow.Size = UDim2.fromScale(0.7, 0.36)
	underglow.Position = UDim2.fromScale(0.5, 0.8)
	gradient(underglow, -90, nil, fade(0.35, 1))

	-- The slots.
	self.slots = {} :: { SlotView }
	for i = 1, slotCount do
		local container = Instance.new("Frame")
		container.Name = "Slot" .. i
		container.BackgroundTransparency = 1
		container.AnchorPoint = Vector2.new(0.5, 0.5)
		container.Size = UDim2.fromOffset(slotSize, slotSize)
		container.Parent = holder

		local plate = circle(container, "Plate", 1)
		plate.BackgroundColor3 = Color3.fromRGB(235, 248, 255)
		local plateRim = Instance.new("UIStroke")
		plateRim.Color = WHITE
		plateRim.Transparency = 0.4
		plateRim.Parent = plate

		local shadow = circle(container, "Shadow", 2)
		shadow.BackgroundColor3 = Color3.fromRGB(10, 50, 100)

		local bubble = circle(container, "Bubble", 3)
		bubble.BackgroundColor3 = WHITE
		gradient(bubble, 90, ColorSequence.new(Glass.AERO_LIGHT, Glass.AERO_BLUE))
		local bubbleScale = Instance.new("UIScale")
		bubbleScale.Parent = bubble
		local bubbleRim = Instance.new("UIStroke")
		bubbleRim.Color = WHITE
		bubbleRim.Thickness = 1.6
		bubbleRim.Parent = bubble
		local bubbleShine = circle(bubble, "Shine", 4)
		bubbleShine.BackgroundColor3 = WHITE
		bubbleShine.Size = UDim2.fromScale(0.72, 0.42)
		bubbleShine.Position = UDim2.fromScale(0.5, 0.27)
		gradient(bubbleShine, 90, nil, fade(0.15, 0.95))

		local icon = Instance.new("Frame")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 5
		icon.Parent = container

		table.insert(self.slots, {
			container = container,
			plate = plate,
			shadow = shadow,
			bubble = bubble,
			bubbleScale = bubbleScale,
			bubbleShine = bubbleShine,
			bubbleRim = bubbleRim,
			icon = icon,
		})
	end

	-- The big shiny highlight on the top-left of the glass sits over the flat
	-- slots (they're "inside" the glass) but under the raised bubbles.
	local highlight = circle(holder, "Highlight", 40)
	highlight.BackgroundColor3 = WHITE
	highlight.Size = UDim2.fromScale(0.62, 0.36)
	highlight.Position = UDim2.fromScale(0.42, 0.24)
	highlight.Rotation = -20
	gradient(highlight, 90, nil, fade(0.3, 1))
	local glint = circle(holder, "Glint", 41)
	glint.BackgroundColor3 = WHITE
	glint.BackgroundTransparency = 0.25
	glint.Size = UDim2.fromScale(0.08, 0.05)
	glint.Position = UDim2.fromScale(0.27, 0.2)
	glint.Rotation = -30

	-- One invisible button over the whole orb handles dragging and tapping.
	local hit = Instance.new("TextButton")
	hit.Name = "Touch"
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.Size = UDim2.fromScale(1.15, 1.15)
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.5)
	hit.ZIndex = 200
	hit.Parent = holder

	local dragInput: InputObject? = nil
	local lastPosition = Vector3.zero
	local moved = 0
	local lastMoveAt = 0
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
			lastPosition = input.Position
			moved = 0
			lastMoveAt = os.clock()
			self.spinX, self.spinY = 0, 0
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragInput then
			return
		end
		local isMine = if dragInput.UserInputType == Enum.UserInputType.Touch
			then input == dragInput
			else input.UserInputType == Enum.UserInputType.MouseMovement
		if not isMine then
			return
		end
		local delta = input.Position - lastPosition
		lastPosition = input.Position
		moved += delta.Magnitude
		self.rotation = OrbMath.drag(self.rotation, delta.X, delta.Y, self.radius)
		-- Remember the drag speed so the orb keeps turning after you let go.
		local now = os.clock()
		local dt = math.max(now - lastMoveAt, 1 / 120)
		lastMoveAt = now
		local k = 1 / self.radius
		self.spinX = self.spinX * 0.5 + (delta.Y * k / dt) * 0.5
		self.spinY = self.spinY * 0.5 + (delta.X * k / dt) * 0.5
		self.idleFor = 0
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not dragInput then
			return
		end
		local isMine = if dragInput.UserInputType == Enum.UserInputType.Touch
			then input == dragInput
			else input.UserInputType == dragInput.UserInputType
		if not isMine then
			return
		end
		dragInput = nil
		if os.clock() - lastMoveAt > 0.08 then
			self.spinX, self.spinY = 0, 0 -- finger stopped before lifting: no fling
		end
		if moved < 10 then
			self:_tapAt(input.Position)
		end
	end)

	self:update(0)
	return self
end

-- Which item (if any) is under a tap.
function Orb._tapAt(self, position: Vector3)
	local centre = self.holder.AbsolutePosition + self.holder.AbsoluteSize / 2
	local scale = self.scale.Scale
	local best, bestDepth = nil, 0.2 -- only slots facing you can be picked
	for index, slot in self.layout do
		local dx = position.X - (centre.X + slot.x * scale)
		local dy = position.Y - (centre.Y + slot.y * scale)
		local reach = self.slotSize * slot.scale * scale * 0.55
		if slot.depth > bestDepth and dx * dx + dy * dy < reach * reach then
			best, bestDepth = index, slot.depth
		end
	end
	if best and self.onTap then
		self.onTap(self.items[best], self.slots[best].container)
	end
end

-- Show these items in the slots (in order).
function Orb.setItems(self, tools: { Tool }, makePreview: (tool: Tool, parent: GuiObject) -> ViewportFrame)
	for index, slot in self.slots do
		local tool = tools[index]
		self.items[index] = tool
		if slot.tool ~= tool then
			if slot.viewport then
				slot.viewport:Destroy()
				slot.viewport = nil
			end
			slot.tool = tool
			if tool then
				slot.viewport = makePreview(tool, slot.icon)
			end
		end
	end
end

function Orb.setOpen(self, open: boolean)
	if open then
		self.holder.Visible = true
		self.scale.Scale = 0.75
		TweenService:Create(self.scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		self.spinY = 1.6 -- a little welcome spin
	else
		local shrink = TweenService:Create(self.scale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.75 })
		shrink:Play()
		shrink.Completed:Connect(function()
			if self.scale.Scale < 0.8 then
				self.holder.Visible = false
			end
		end)
	end
end

-- A soft glass tink each time a slot that was popped out settles back flat onto
-- the orb (as it's turned away from the middle).
function Orb._tinkCheck(self)
	local now = os.clock()
	for index, slot in self.layout do
		if slot.lift >= 0.18 then
			self.armed[index] = true
		elseif self.armed[index] and slot.lift <= 0.03 then
			self.armed[index] = false
			-- Only slots you can see, and not too many at once.
			if slot.depth > 0.25 and #self.tinks > 0 and now - self.lastTinkAt > 0.05 and self.holder.Visible then
				self.lastTinkAt = now
				local sound = self.tinks[self.nextTink]
				self.nextTink = self.nextTink % #self.tinks + 1
				sound.PlaybackSpeed = 0.9 + math.random() * 0.45 -- each one a slightly different pitch
				sound.Volume = Config.Sounds.GlassTinkVolume * (0.7 + math.random() * 0.3)
				sound:Play()
			end
		end
	end
end

-- Call every frame while the orb is showing.
function Orb.update(self, dt: number)
	-- Leftover spin slowly dies away; when nobody's touching it, it idles round.
	local decay = math.exp(-2.5 * dt)
	self.spinX *= decay
	self.spinY *= decay
	self.idleFor += dt
	local idle = if self.idleFor > 2 then 0.18 else 0
	self.rotation = CFrame.Angles(self.spinX * dt, 0, 0) * CFrame.Angles(0, (self.spinY + idle) * dt, 0) * self.rotation

	if self.turnOrb then
		self.turnOrb(self.rotation)
	end
	self.layout = OrbMath.layout(self.rotation, self.points, self.radius)
	self:_tinkCheck()
	local size = self.slotSize
	for index, slot in self.layout do
		local view = self.slots[index]
		local visible = slot.alpha > 0.01
		view.container.Visible = visible
		if visible then
			local lift = slot.lift
			view.container.Position = UDim2.new(0.5, slot.x, 0.5, slot.y)
			-- Raised bubbles draw above the orb's shine; flat slots draw under it.
			view.container.ZIndex = if lift > 0.02 then 60 + math.floor(slot.depth * 20) else 10 + math.floor((slot.depth + 1) * 10)

			-- Flat disc on the glass, squashed toward the edges like a real sphere.
			view.plate.Rotation = slot.angle
			view.plate.Size = UDim2.fromScale(slot.squash * slot.scale, slot.scale)
			view.plate.BackgroundTransparency = 1 - 0.5 * slot.alpha * (1 - lift)

			-- Raised bubble: grows, gets glossier and casts a shadow as it lifts.
			view.bubble.Visible = lift > 0.01
			view.shadow.Visible = lift > 0.01
			if lift > 0.01 then
				view.bubbleScale.Scale = slot.scale
				view.bubble.BackgroundTransparency = 1 - 0.62 * lift -- still glassy at full lift
				view.bubbleShine.BackgroundTransparency = 1 - lift
				view.bubbleRim.Transparency = 1 - 0.9 * lift
				view.shadow.Size = UDim2.fromScale(slot.scale * 0.95, slot.scale * 0.95)
				view.shadow.Position = UDim2.new(0.5, 0, 0.5, 2 + 5 * lift)
				view.shadow.BackgroundTransparency = 1 - 0.22 * lift
			end

			-- The item picture.
			local iconSize = size * 0.7 * slot.scale * (0.55 + 0.45 * math.max(slot.squash, 0))
			view.icon.Size = UDim2.fromOffset(iconSize, iconSize)
			if view.viewport then
				view.viewport.ImageTransparency = 1 - slot.alpha
			end
		end
	end
end

return Orb
