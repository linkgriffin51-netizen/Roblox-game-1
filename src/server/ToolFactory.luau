-- Builds the Rifle, Grapple and Med Kit tools out of parts.
-- Used for players' loadouts and for the enemies' rifles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local rifleCfg = Config.Rifle
local grappleCfg = Config.Grapple
local medCfg = Config.MedKit

local ToolFactory = {}

local function newTool(name: string, tip: string, handleSize: Vector3, color: Color3, material: Enum.Material): (Tool, Part)
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = tip
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = handleSize
	handle.Color = color
	handle.Material = material
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	return tool, handle
end

-- Adds a decorative part welded to the handle. Offset is relative to the handle.
local function addPiece(tool: Tool, handle: Part, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Size = size
	piece.Color = color
	piece.Material = material
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Massless = true
	if shape then
		piece.Shape = shape
	end
	piece.CFrame = handle.CFrame * offset
	piece.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = piece
	weld.Parent = handle
	return piece
end

local DARK = Color3.fromRGB(38, 40, 44)
local STEEL = Color3.fromRGB(80, 84, 90)

-- The front of every tool points along -Z of its handle.
function ToolFactory.buildRifle(): Tool
	local tool, handle = newTool(rifleCfg.ToolName, "Hold click to shoot, R to reload", Vector3.new(0.35, 0.55, 2.2), DARK, Enum.Material.Metal)
	addPiece(tool, handle, "Barrel", Vector3.new(0.18, 0.18, 1.6), CFrame.new(0, 0.1, -1.9), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "Handguard", Vector3.new(0.4, 0.4, 0.9), CFrame.new(0, 0, -1.4), Color3.fromRGB(96, 70, 44), Enum.Material.Wood)
	addPiece(tool, handle, "Stock", Vector3.new(0.3, 0.6, 1.1), CFrame.new(0, -0.12, 1.6) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(96, 70, 44), Enum.Material.Wood)
	addPiece(tool, handle, "Magazine", Vector3.new(0.25, 0.9, 0.4), CFrame.new(0, -0.65, -0.35) * CFrame.Angles(math.rad(12), 0, 0), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "Grip", Vector3.new(0.28, 0.6, 0.3), CFrame.new(0, -0.5, 0.55) * CFrame.Angles(math.rad(-15), 0, 0), DARK, Enum.Material.Plastic)
	addPiece(tool, handle, "Sight", Vector3.new(0.1, 0.2, 0.3), CFrame.new(0, 0.38, -0.6), DARK, Enum.Material.Metal)
	tool.Grip = CFrame.new(0, -0.45, 0.55)
	tool:SetAttribute("Ammo", rifleCfg.MagSize)
	tool:SetAttribute("Reloading", false)
	return tool
end

function ToolFactory.buildGrapple(): Tool
	local tool, handle = newTool(grappleCfg.ToolName, "Click a surface to pull yourself to it", Vector3.new(0.4, 0.5, 1.2), Color3.fromRGB(200, 120, 30), Enum.Material.Metal)
	addPiece(tool, handle, "Tube", Vector3.new(0.3, 0.3, 0.8), CFrame.new(0, 0.05, -0.9), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "HookLeft", Vector3.new(0.1, 0.1, 0.5), CFrame.new(-0.2, 0.05, -1.45) * CFrame.Angles(0, math.rad(-35), 0), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "HookRight", Vector3.new(0.1, 0.1, 0.5), CFrame.new(0.2, 0.05, -1.45) * CFrame.Angles(0, math.rad(35), 0), STEEL, Enum.Material.Metal)
	addPiece(tool, handle, "Grip", Vector3.new(0.3, 0.6, 0.3), CFrame.new(0, -0.5, 0.3), DARK, Enum.Material.Plastic)
	tool.Grip = CFrame.new(0, -0.45, 0.3)
	return tool
end

function ToolFactory.buildMedKit(): Tool
	local tool, handle = newTool(medCfg.ToolName, "Click to heal (one use)", Vector3.new(1.4, 1, 0.6), Color3.fromRGB(235, 235, 235), Enum.Material.SmoothPlastic)
	local red = Color3.fromRGB(210, 40, 40)
	for _, side in { -1, 1 } do
		addPiece(tool, handle, "CrossA", Vector3.new(0.7, 0.2, 0.05), CFrame.new(0, 0, side * 0.31), red, Enum.Material.SmoothPlastic)
		addPiece(tool, handle, "CrossB", Vector3.new(0.2, 0.7, 0.05), CFrame.new(0, 0, side * 0.31), red, Enum.Material.SmoothPlastic)
	end
	addPiece(tool, handle, "Strap", Vector3.new(0.6, 0.12, 0.2), CFrame.new(0, 0.56, 0), DARK, Enum.Material.Fabric)
	tool.Grip = CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(90), 0)
	return tool
end

return ToolFactory
