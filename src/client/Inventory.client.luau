-- The hotbar (bottom of the screen), the glass inventory button (top right),
-- and the inventory window it opens.
--   Inventory closed: tap a hotbar item to hold it (tap again to put it down).
--   Inventory open:   tap an inventory item to move it to the hotbar,
--                     tap a hotbar item to put it away in the inventory.
-- Keyboard: 1-6 pick hotbar items, Tab or B opens the inventory.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Glass = require(script.Parent.Glass)
local MoveEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("InventoryMove")

local cfg = Config.Inventory
local player = Players.LocalPlayer
local inventoryFolder = player:WaitForChild("Inventory")

-- Our own hotbar replaces Roblox's.
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end) then
			break
		end
		task.wait(0.5)
	end
end)

-- Wait until the screen size is known (it can read 1 x 1 for a moment at start-up).
local camera = workspace.CurrentCamera
for _ = 1, 50 do
	if camera and camera.ViewportSize.X > 2 then
		break
	end
	task.wait(0.1)
	camera = workspace.CurrentCamera
end
local viewport = if camera then camera.ViewportSize else Vector2.new(800, 400)
local isPhone = math.min(viewport.X, viewport.Y) < 500

local gui = Instance.new("ScreenGui")
gui.Name = "Inventory"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function label(parent: Instance, text: string, size: UDim2, position: UDim2, textSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = Glass.FONT
	l.Text = text
	l.TextSize = textSize
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeColor3 = Glass.AERO_DEEP
	l.TextStrokeTransparency = 0.55
	l.ZIndex = 5
	l.Parent = parent
	return l
end

local function invisibleButton(parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundTransparency = 1
	b.Text = ""
	b.Size = UDim2.fromScale(1, 1)
	b.ZIndex = 10
	b.AutoButtonColor = false
	b.Parent = parent
	return b
end

-------------------------------------------------------------------------------
-- Inventory button (top right)
-------------------------------------------------------------------------------
local BUTTON = if isPhone then 54 else 62
local invButton, invButtonContent = Glass.panel({
	name = "InventoryButton",
	size = UDim2.fromOffset(BUTTON, BUTTON),
	position = UDim2.new(1, -14, 0, 10),
	anchor = Vector2.new(1, 0),
	radius = 16,
	top = Glass.AERO_LIGHT,
	bottom = Glass.AERO_DEEP,
	opacity = 0.92,
	parent = gui,
})
-- Icon: a 2 x 2 grid of rounded squares.
local icon = Instance.new("Frame")
icon.BackgroundTransparency = 1
icon.AnchorPoint = Vector2.new(0.5, 0.5)
icon.Position = UDim2.fromScale(0.5, 0.5)
icon.Size = UDim2.fromScale(0.46, 0.46)
icon.ZIndex = 5
icon.Parent = invButtonContent
for i = 0, 3 do
	local square = Instance.new("Frame")
	square.BackgroundColor3 = Color3.new(1, 1, 1)
	square.BorderSizePixel = 0
	square.Size = UDim2.fromScale(0.42, 0.42)
	square.Position = UDim2.fromScale((i % 2) * 0.58, (i // 2) * 0.58)
	square.ZIndex = 5
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.3, 0)
	round.Parent = square
	local outline = Instance.new("UIStroke")
	outline.Color = Glass.AERO_DEEP
	outline.Transparency = 0.6
	outline.Parent = square
	square.Parent = icon
end
local invButtonHit = invisibleButton(invButtonContent)
Glass.pressable(invButtonHit, invButton)

-------------------------------------------------------------------------------
-- Inventory window
-------------------------------------------------------------------------------
local window, windowContent = Glass.panel({
	name = "InventoryWindow",
	size = UDim2.fromScale(0.72, 0.68),
	position = UDim2.fromScale(0.5, 0.47),
	anchor = Vector2.new(0.5, 0.5),
	radius = 28,
	top = Color3.fromRGB(236, 248, 255),
	bottom = Color3.fromRGB(150, 210, 250),
	opacity = 0.55,
	parent = gui,
})
window.Visible = false
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(760, 470)
sizeLimit.MinSize = Vector2.new(300, 220)
sizeLimit.Parent = window
local windowScale = Instance.new("UIScale")
windowScale.Parent = window

local title = label(windowContent, "inventory", UDim2.new(1, -120, 0, 40), UDim2.fromOffset(24, 12), if isPhone then 26 else 30)
title.TextXAlignment = Enum.TextXAlignment.Left
local countLabel = label(windowContent, "", UDim2.new(0, 120, 0, 40), UDim2.new(1, -178, 0, 12), 18)
countLabel.TextXAlignment = Enum.TextXAlignment.Right
countLabel.TextTransparency = 0.15

-- Round close button.
local closeHolder, closeContent = Glass.panel({
	name = "Close",
	size = UDim2.fromOffset(38, 38),
	position = UDim2.new(1, -16, 0, 14),
	anchor = Vector2.new(1, 0),
	radius = 999,
	top = Glass.AERO_LIGHT,
	bottom = Glass.AERO_BLUE,
	opacity = 0.9,
	shadow = false,
	parent = windowContent,
})
closeHolder.ZIndex = 6
label(closeContent, "×", UDim2.fromScale(1, 1), UDim2.new(0, 0, 0, -2), 28)
local closeHit = invisibleButton(closeContent)
Glass.pressable(closeHit, closeHolder)

local hint = label(windowContent, "", UDim2.new(1, -48, 0, 22), UDim2.new(0, 24, 1, -34), 15)
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.TextTransparency = 0.2

local grid = Instance.new("ScrollingFrame")
grid.Name = "Items"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.Position = UDim2.fromOffset(18, 62)
grid.Size = UDim2.new(1, -36, 1, -104)
grid.ScrollBarThickness = 4
grid.ScrollBarImageColor3 = Color3.new(1, 1, 1)
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.CanvasSize = UDim2.new()
grid.ZIndex = 5
grid.Parent = windowContent
local layout = Instance.new("UIGridLayout")
layout.CellSize = if isPhone then UDim2.fromOffset(84, 100) else UDim2.fromOffset(100, 118)
layout.CellPadding = UDim2.fromOffset(12, 12)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = grid
local gridPadding = Instance.new("UIPadding")
gridPadding.PaddingTop = UDim.new(0, 8)
gridPadding.PaddingLeft = UDim.new(0, 8)
gridPadding.PaddingRight = UDim.new(0, 8)
gridPadding.PaddingBottom = UDim.new(0, 12)
gridPadding.Parent = grid

local emptyLabel = label(grid, "", UDim2.new(1, -16, 0, 60), UDim2.fromOffset(0, 0), 17)
emptyLabel.TextWrapped = true
emptyLabel.Text = "nothing in here yet\ntap an item in your hotbar to put it away"
emptyLabel.TextTransparency = 0.15

-------------------------------------------------------------------------------
-- Hotbar (bottom middle)
-------------------------------------------------------------------------------
local SLOT = if isPhone then 60 else 70
local hotbar = Instance.new("Frame")
hotbar.Name = "Hotbar"
hotbar.BackgroundTransparency = 1
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Position = UDim2.new(0.5, 0, 1, if isPhone then -8 else -14)
hotbar.Size = UDim2.fromOffset(SLOT, SLOT)
hotbar.AutomaticSize = Enum.AutomaticSize.X
hotbar.Parent = gui
local hotbarLayout = Instance.new("UIListLayout")
hotbarLayout.FillDirection = Enum.FillDirection.Horizontal
hotbarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hotbarLayout.Padding = UDim.new(0, 10)
hotbarLayout.SortOrder = Enum.SortOrder.LayoutOrder
hotbarLayout.Parent = hotbar

-------------------------------------------------------------------------------
-- Keeping track of items
-------------------------------------------------------------------------------
local open = false
local order: { Tool } = {} -- hotbar order, oldest first
local spinners: { (number) -> () } = {}

local function hotbarTools(): { Tool }
	local present: { [Tool]: boolean } = {}
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, container in { backpack, player.Character } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") then
					present[child] = true
				end
			end
		end
	end
	-- Keep existing order, drop what's gone, add new items at the end.
	local kept = {}
	for _, tool in order do
		if present[tool] then
			table.insert(kept, tool)
			present[tool] = nil
		end
	end
	for tool in present do
		table.insert(kept, tool)
	end
	order = kept
	return kept
end

local function inventoryTools(): { Tool }
	local list = {}
	for _, child in inventoryFolder:GetChildren() do
		if child:IsA("Tool") then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

local function equip(tool: Tool)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if tool.Parent == character then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(tool)
	end
end

local refresh: () -> ()

local function moveToInventory(tool: Tool, tile: GuiObject)
	if #inventoryTools() >= cfg.Capacity then
		Glass.shake(tile)
		return
	end
	MoveEvent:FireServer(tool, "Inventory")
end

local function moveToHotbar(tool: Tool, tile: GuiObject)
	if #hotbarTools() >= cfg.HotbarSlots then
		Glass.shake(hotbar)
		Glass.shake(tile)
		hint.Text = "your hotbar is full - put something away first"
		return
	end
	MoveEvent:FireServer(tool, "Hotbar")
end

local function itemTile(tool: Tool, size: UDim2, selected: boolean): (Frame, TextButton)
	local tile, content = Glass.panel({
		name = tool.Name,
		size = size,
		radius = 16,
		top = if selected then Color3.fromRGB(190, 236, 255) else Color3.fromRGB(240, 250, 255),
		bottom = if selected then Glass.AERO_BLUE else Color3.fromRGB(170, 216, 245),
		opacity = if selected then 0.85 else 0.6,
		shadow = true,
	})
	local _, turn = Glass.preview(tool, content)
	table.insert(spinners, turn)
	local hit = invisibleButton(content)
	Glass.pressable(hit, tile)
	return tile, hit
end

function refresh()
	table.clear(spinners)

	-- Hotbar
	for _, child in hotbar:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local character = player.Character
	for index, tool in hotbarTools() do
		local tile, hit = itemTile(tool, UDim2.fromOffset(SLOT, SLOT), tool.Parent == character)
		tile.LayoutOrder = index
		if not isPhone and index <= 9 then
			local number = label(tile, tostring(index), UDim2.fromOffset(16, 16), UDim2.fromOffset(6, 4), 13)
			number.ZIndex = 6
		end
		if open then
			-- A small "put away" arrow while the inventory is open.
			local arrow = label(tile, "↑", UDim2.fromOffset(18, 18), UDim2.new(1, -20, 0, 2), 16)
			arrow.ZIndex = 6
		end
		hit.Activated:Connect(function()
			if open then
				moveToInventory(tool, tile)
			else
				equip(tool)
			end
		end)
		tile.Parent = hotbar
	end

	-- Inventory window
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") and child ~= emptyLabel then
			child:Destroy()
		end
	end
	local stored = inventoryTools()
	emptyLabel.Visible = #stored == 0
	countLabel.Text = #stored .. " / " .. cfg.Capacity
	hint.Text = "tap an item to move it to your hotbar"
	for index, tool in stored do
		local tile, hit = itemTile(tool, UDim2.fromScale(1, 1), false)
		tile.LayoutOrder = index
		local name = label(tile, string.lower(tool.Name), UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -22), 14)
		name.ZIndex = 6
		name.TextTruncate = Enum.TextTruncate.AtEnd
		hit.Activated:Connect(function()
			moveToHotbar(tool, tile)
		end)
		tile.Parent = grid
	end
end

-- Redraw (once) whenever items move around.
local refreshQueued = false
local function queueRefresh()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.defer(function()
		refreshQueued = false
		refresh()
	end)
end

local function watch(container: Instance)
	container.ChildAdded:Connect(queueRefresh)
	container.ChildRemoved:Connect(queueRefresh)
end
watch(inventoryFolder)
local function onCharacter(character: Model)
	watch(character)
	local backpack = player:WaitForChild("Backpack")
	watch(backpack)
	queueRefresh()
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end
player.ChildAdded:Connect(function(child)
	if child:IsA("Backpack") then
		watch(child)
		queueRefresh()
	end
end)

-------------------------------------------------------------------------------
-- Opening and closing
-------------------------------------------------------------------------------
local blur = Instance.new("BlurEffect")
blur.Name = "InventoryBlur"
blur.Size = 0
blur.Parent = Lighting

local function setOpen(value: boolean)
	open = value
	local fast = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if open then
		window.Visible = true
		windowScale.Scale = 0.88
		TweenService:Create(windowScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(blur, fast, { Size = 14 }):Play()
	else
		TweenService:Create(blur, fast, { Size = 0 }):Play()
		local shrink = TweenService:Create(windowScale, fast, { Scale = 0.9 })
		shrink:Play()
		shrink.Completed:Connect(function()
			if not open then
				window.Visible = false
			end
		end)
	end
	queueRefresh()
end

invButtonHit.Activated:Connect(function()
	setOpen(not open)
end)
closeHit.Activated:Connect(function()
	setOpen(false)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Tab or input.KeyCode == Enum.KeyCode.B then
		setOpen(not open)
		return
	end
	-- Number keys pick hotbar items.
	local keys = {
		[Enum.KeyCode.One] = 1,
		[Enum.KeyCode.Two] = 2,
		[Enum.KeyCode.Three] = 3,
		[Enum.KeyCode.Four] = 4,
		[Enum.KeyCode.Five] = 5,
		[Enum.KeyCode.Six] = 6,
	}
	local slot = keys[input.KeyCode]
	if slot then
		local tool = hotbarTools()[slot]
		if tool then
			equip(tool)
		end
	end
end)

-- Item previews slowly turn while the inventory is open.
RunService.RenderStepped:Connect(function()
	if open then
		local angle = os.clock() * 0.8
		for index, turn in spinners do
			turn(angle + index * 0.7)
		end
	end
end)

-- With the inventory open the mouse needs to be free (first person locks it).
RunService:BindToRenderStep("InventoryMouse", Enum.RenderPriority.Last.Value, function()
	if open then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end
end)

refresh()
