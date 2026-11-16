-- Small helpers for building meshes in the game with EditableMesh.
-- Published games need "Enable Mesh / Image APIs" switched on in the Creator
-- Dashboard, or none of this works (Studio works without it).
local AssetService = game:GetService("AssetService")

local MeshUtil = {}

local warned = false

function MeshUtil.create(): EditableMesh?
	local ok, result = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if ok and result then
		return result
	end
	if not warned then
		warned = true
		warn("[Water] Couldn't create a mesh, so water is hidden. In a published game, turn on 'Enable Mesh / Image APIs' in the Creator Dashboard. (" .. tostring(result) .. ")")
	end
	return nil
end

-- A zero-area (invisible) triangle stretching from -half to +half. It keeps the
-- mesh's bounding box the same size however the water moves, so Roblox never
-- rescales the mesh.
function MeshUtil.addBounds(mesh: EditableMesh, half: Vector3)
	local a = mesh:AddVertex(-half)
	local b = mesh:AddVertex(half)
	local c = mesh:AddVertex(half)
	mesh:AddTriangle(a, b, c)
end

-- Removes everything from a mesh.
function MeshUtil.clear(mesh: EditableMesh)
	local ok = pcall(function()
		mesh:Clear()
	end)
	if not ok then
		for _, face in mesh:GetFaces() do
			mesh:RemoveFace(face)
		end
		mesh:RemoveUnused()
	end
end

-- Makes a MeshPart that shows the mesh. Changes to the mesh show up straight away.
function MeshUtil.part(mesh: EditableMesh, name: string): MeshPart?
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
	end)
	if not ok or not result then
		warn("[Water] Couldn't make a part for the water mesh: " .. tostring(result))
		return nil
	end
	local part = result :: MeshPart
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
end

-- Returns a function that writes many values at once (positions, normals or
-- colours). It uses the fast batch call when this Roblox version has it, and
-- falls back to one call per value when it doesn't.
function MeshUtil.writer(mesh: EditableMesh, single: string): ({ number }, { any }) -> ()
	local useBatch = true
	return function(ids, values)
		if useBatch then
			local ok = pcall(function()
				(mesh :: any):BatchSetValues(ids, values)
			end)
			if ok then
				return
			end
			useBatch = false
		end
		local set = (mesh :: any)[single]
		for i, id in ids do
			set(mesh, id, values[i])
		end
	end
end

return MeshUtil
