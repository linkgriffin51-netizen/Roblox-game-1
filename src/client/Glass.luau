-- "Liquid glass" interface pieces with a Frutiger Aero feel: glossy, rounded,
-- see-through panels with a bright top shine, a soft shadow underneath, and
-- a glowing white rim. Roblox can't blur what's behind a panel, so the
-- inventory blurs the 3D world instead while it's open.
local TweenService = game:GetService("TweenService")

local Glass = {}

Glass.AERO_BLUE = Color3.fromRGB(46, 160, 238)
Glass.AERO_LIGHT = Color3.fromRGB(150, 222, 255)
Glass.AERO_DEEP = Color3.fromRGB(10, 104, 206)
Glass.ICE = Color3.fromRGB(226, 244, 255)
Glass.FONT = Enum.Font.FredokaOne

export type Options = {
	name: string?,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	radius: number?, -- corner roundness in pixels (999 = circle)
	top: Color3?, -- colour at the top of the glass
	bottom: Color3?, -- colour at the bottom
	opacity: number?, -- 0 = invisible, 1 = solid
	shadow: boolean?,
	parent: Instance?,
}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function layer(parent: Instance, name: string, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

-- Builds a glass shape. Returns the outer holder and an empty "Content" frame
-- on top of the glass to put things in.
function Glass.panel(options: Options): (Frame, Frame)
	local radius = options.radius or 18
	local top = options.top or Glass.AERO_LIGHT
	local bottom = options.bottom or Glass.AERO_BLUE
	local opacity = options.opacity or 0.6

	local holder = Instance.new("Frame")
	holder.Name = options.name or "Glass"
	holder.BackgroundTransparency = 1
	holder.Size = options.size
	holder.Position = options.position or UDim2.new()
	holder.AnchorPoint = options.anchor or Vector2.zero

	-- Soft shadow: a few faint, slightly larger layers offset downward.
	if options.shadow ~= false then
		for i, spread in { 2, 6, 11 } do
			local shadow = layer(holder, "Shadow" .. i, 1)
			shadow.BackgroundColor3 = Color3.fromRGB(10, 40, 80)
			shadow.BackgroundTransparency = 0.86 + i * 0.03
			shadow.Size = UDim2.new(1, spread * 2, 1, spread * 2)
			shadow.Position = UDim2.new(0, -spread, 0, -spread + 3 + i * 2)
			corner(shadow, radius + spread)
		end
	end

	-- The glass body: colour fades from light at the top to deeper at the bottom.
	local body = layer(holder, "Body", 2)
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = Color3.new(1, 1, 1)
	body.BackgroundTransparency = 1 - opacity
	corner(body, radius)
	local tint = Instance.new("UIGradient")
	tint.Color = ColorSequence.new(top, bottom)
	tint.Rotation = 90
	tint.Parent = body

	-- A bright rim, strongest along the top edge where the light catches it.
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.new(1, 1, 1)
	rim.Thickness = 1.6
	rim.Transparency = 0.1
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = body
	local rimFade = Instance.new("UIGradient")
	rimFade.Rotation = 90
	rimFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.6),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	rimFade.Parent = rim

	-- The glossy shine across the top half.
	local shine = layer(body, "Shine", 2)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.Size = UDim2.new(1, -6, 0.5, 0)
	shine.Position = UDim2.new(0, 3, 0, 2)
	corner(shine, math.max(2, radius - 2))
	local shineFade = Instance.new("UIGradient")
	shineFade.Rotation = 90
	shineFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0.95),
	})
	shineFade.Parent = shine

	-- Light bouncing up inside the bottom of the glass.
	local glow = layer(body, "Glow", 2)
	glow.BackgroundColor3 = Color3.new(1, 1, 1)
	glow.Size = UDim2.new(1, -10, 0.3, 0)
	glow.Position = UDim2.new(0, 5, 0.7, -3)
	corner(glow, math.max(2, radius - 4))
	local glowFade = Instance.new("UIGradient")
	glowFade.Rotation = -90
	glowFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	glowFade.Parent = glow

	local content = layer(holder, "Content", 3)
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 1)

	holder.Parent = options.parent
	return holder, content
end

-- Makes something squish slightly when pressed, like a soft button.
function Glass.pressable(button: GuiButton, target: GuiObject)
	local scale = Instance.new("UIScale")
	scale.Parent = target
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.92 }):Play()
	end)
	local function release()
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
end

-- A quick side-to-side shake (for "can't do that").
function Glass.shake(target: GuiObject)
	local start = target.Position
	task.spawn(function()
		for _, dx in { -8, 7, -5, 4, -2, 0 } do
			target.Position = start + UDim2.fromOffset(dx, 0)
			task.wait(0.035)
		end
		target.Position = start
	end)
end

-- A small 3D picture of a tool. Returns the frame and a function that turns it.
function Glass.preview(tool: Tool, parent: GuiObject): (ViewportFrame, (angle: number) -> ())
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Preview"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(190, 205, 220)
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.LightDirection = Vector3.new(-0.6, -1, -0.4)
	viewport.ZIndex = 4

	local model = Instance.new("Model")
	local handle = tool:FindFirstChild("Handle")
	for _, original in tool:GetDescendants() do
		if original:IsA("BasePart") and original.Transparency < 1 then
			local copy = original:Clone()
			for _, child in copy:GetChildren() do
				if child:IsA("JointInstance") or child:IsA("WeldConstraint") or child:IsA("BaseScript") then
					child:Destroy()
				end
			end
			-- Parts held by an adjustable weld (like the coffee level) sit where the weld says.
			local weld = original:FindFirstChildOfClass("Weld")
			if weld and handle and handle:IsA("BasePart") and weld.Part0 == handle then
				copy.CFrame = handle.CFrame * weld.C0
			end
			copy.Anchored = true
			copy.Parent = model
		end
	end
	model.Parent = viewport

	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local middle, size = Vector3.zero, Vector3.one
	if #model:GetChildren() > 0 then
		local box
		box, size = model:GetBoundingBox()
		middle = box.Position
	end
	local distance = (size.Magnitude / 2) / math.tan(math.rad(15)) * 1.05
	local function turn(angle: number)
		local direction = Vector3.new(math.sin(angle), 0.45, math.cos(angle)).Unit
		camera.CFrame = CFrame.lookAt(middle + direction * distance, middle)
	end
	turn(0.6)

	viewport.Parent = parent
	return viewport, turn
end

return Glass
