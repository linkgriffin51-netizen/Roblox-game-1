-- Target dummies: they stand still, have a health bar, and come back a few
-- seconds after being destroyed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local cfg = Config.Dummies
local template = ServerStorage:WaitForChild("Characters"):WaitForChild("Dummy") :: Model

local map = workspace:WaitForChild("GeneratedMap")
while not map:GetAttribute("Built") do
	task.wait(0.1)
end

local folder = Instance.new("Folder")
folder.Name = "Dummies"
folder.Parent = workspace

local function addHealthBar(head: BasePart, humanoid: Humanoid)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromScale(4, 0.9)
	gui.StudsOffset = Vector3.new(0, 1.8, 0)
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Parent = gui

	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0, 0.55)
	back.Size = UDim2.fromScale(1, 0.4)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = gui

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = back

	local function update()
		local fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		fill.Size = UDim2.fromScale(fraction, 1)
		-- Green when healthy, red when nearly gone.
		fill.BackgroundColor3 = Color3.fromRGB(220, 60, 50):Lerp(Color3.fromRGB(70, 200, 90), fraction)
		label.Text = "Dummy  " .. math.ceil(humanoid.Health)
	end
	humanoid.HealthChanged:Connect(update)
	update()
	gui.Parent = head
end

local function spawnDummy(position: Vector3, facing: number)
	local dummy = template:Clone()
	dummy.Name = "Dummy"
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	local head = dummy:FindFirstChild("Head")
	if not humanoid or not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
		warn("[Dummies] The Dummy model is missing parts")
		return
	end

	humanoid.MaxHealth = cfg.Health
	humanoid.Health = cfg.Health
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- we draw our own bar
	root.Anchored = true -- keeps it standing in place
	dummy.PrimaryPart = root
	-- The middle of a classic character is 3 studs above the ground.
	dummy:PivotTo(CFrame.new(position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, facing, 0))
	addHealthBar(head, humanoid)
	dummy.Parent = folder

	humanoid.Died:Connect(function()
		task.wait(cfg.RespawnTime)
		dummy:Destroy()
		spawnDummy(position, facing)
	end)
end

local spots = map:WaitForChild("DummySpots")
for index, value in spots:GetChildren() do
	if value:IsA("Vector3Value") then
		spawnDummy(value.Value, index * 1.3)
	end
end
