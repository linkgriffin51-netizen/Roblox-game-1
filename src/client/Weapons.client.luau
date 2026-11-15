-- Player-side controls for the Rifle (hold click / R2 to shoot, R / Square to
-- reload) and the Grapple (click / R2 on a surface to get pulled to it, jump to let go).
-- Using tools with R2 and switching items with L1 / R1 are built into Roblox.
-- The server checks every shot, so this script only sends where you aimed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Input = require(ReplicatedStorage.Shared.Input)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireEvent = Remotes:WaitForChild("Fire")
local ReloadEvent = Remotes:WaitForChild("Reload")
local GrappleEvent = Remotes:WaitForChild("Grapple")

local rifleCfg = Config.Rifle
local grappleCfg = Config.Grapple
local player = Players.LocalPlayer
local mouse = player:GetMouse()

local function aimPoint(): Vector3
	local ignore = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	return Input.getAimPoint(mouse, ignore)
end

local hookedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local equippedRifle: Tool? = nil
local firing = false
local fireLoopRunning = false

local grappling = false
local cancelGrapple = false
local grappleReadyAt = 0

-------------------------------------------------------------------------------
-- Rifle
-------------------------------------------------------------------------------
local function fireLoop(tool: Tool)
	if fireLoopRunning then
		return
	end
	fireLoopRunning = true
	while firing and equippedRifle == tool and tool.Parent == player.Character do
		if not tool:GetAttribute("Reloading") then
			FireEvent:FireServer(aimPoint())
			player:SetAttribute("LastShotAt", os.clock()) -- the first-person gun kicks back
		end
		task.wait(rifleCfg.FireCooldown)
	end
	fireLoopRunning = false
end

local function hookRifle(tool: Tool)
	tool.Activated:Connect(function()
		firing = true
		task.spawn(fireLoop, tool)
	end)
	tool.Deactivated:Connect(function()
		firing = false
	end)
	tool.Equipped:Connect(function()
		equippedRifle = tool
	end)
	tool.Unequipped:Connect(function()
		firing = false
		if equippedRifle == tool then
			equippedRifle = nil
		end
		mouse.Icon = ""
	end)
end

-------------------------------------------------------------------------------
-- Grapple
-------------------------------------------------------------------------------
local function grapple(tool: Tool)
	if grappling or os.clock() < grappleReadyAt then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if not character or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return
	end
	if not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return
	end

	-- Find the surface being aimed at.
	local origin = head.Position
	local aim = aimPoint() - origin
	if aim.Magnitude < 0.1 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(origin, aim.Unit * grappleCfg.Range, params)
	if not result then
		return -- nothing in range
	end

	local hook = result.Position
	-- Aim for a spot just off the surface (and a bit up) so you clear ledges.
	local destination = hook + result.Normal * 3 + Vector3.new(0, 2, 0)

	grappling = true
	cancelGrapple = false
	GrappleEvent:FireServer(true, hook)

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local pull = Instance.new("LinearVelocity")
	pull.Attachment0 = attachment
	pull.RelativeTo = Enum.ActuatorRelativeTo.World
	pull.MaxForce = root.AssemblyMass * 900
	pull.VectorVelocity = (destination - root.Position).Unit * grappleCfg.PullSpeed
	pull.Parent = root
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)

	local started = os.clock()
	local stuckFor = 0
	while true do
		local dt = RunService.Heartbeat:Wait()
		local elapsed = os.clock() - started
		if cancelGrapple or humanoid.Health <= 0 or tool.Parent ~= character or elapsed > grappleCfg.MaxTime then
			break
		end
		local toDestination = destination - root.Position
		if toDestination.Magnitude < grappleCfg.StopDistance then
			break
		end
		pull.VectorVelocity = toDestination.Unit * grappleCfg.PullSpeed
		-- Let go if something is blocking the way.
		if elapsed > 0.3 and root.AssemblyLinearVelocity.Magnitude < 8 then
			stuckFor += dt
			if stuckFor > 0.35 then
				break
			end
		else
			stuckFor = 0
		end
	end

	pull:Destroy()
	attachment:Destroy()
	-- Keep a little momentum, but not enough to go flying.
	local velocity = root.AssemblyLinearVelocity
	if velocity.Magnitude > 45 then
		root.AssemblyLinearVelocity = velocity.Unit * 45
	end
	GrappleEvent:FireServer(false)
	grappling = false
	grappleReadyAt = os.clock() + grappleCfg.Cooldown
	player:SetAttribute("GrappleReadyAt", grappleReadyAt) -- the HUD reads this
end

local function hookGrapple(tool: Tool)
	tool.Activated:Connect(function()
		grapple(tool)
	end)
	tool.Unequipped:Connect(function()
		cancelGrapple = true
	end)
end

-- Jumping lets go of the grapple.
UserInputService.JumpRequest:Connect(function()
	if grappling then
		cancelGrapple = true
	end
end)

-------------------------------------------------------------------------------
-- Hooking up tools as they appear
-------------------------------------------------------------------------------
local function hookTool(child: Instance)
	if not child:IsA("Tool") or hookedTools[child] then
		return
	end
	if child.Name == rifleCfg.ToolName then
		hookedTools[child] = true
		hookRifle(child)
	elseif child.Name == grappleCfg.ToolName then
		hookedTools[child] = true
		hookGrapple(child)
	end
end

local function onCharacterAdded(character: Model)
	mouse.TargetFilter = character -- don't aim at yourself
	equippedRifle = nil
	firing = false
	cancelGrapple = true
	mouse.Icon = ""

	local backpack = player:WaitForChild("Backpack")
	backpack.ChildAdded:Connect(hookTool)
	for _, child in backpack:GetChildren() do
		hookTool(child)
	end
	character.ChildAdded:Connect(hookTool)
	for _, child in character:GetChildren() do
		hookTool(child)
	end
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	local reloadKey = input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX -- Square on PlayStation
	if reloadKey and equippedRifle then
		ReloadEvent:FireServer()
	end
end)
