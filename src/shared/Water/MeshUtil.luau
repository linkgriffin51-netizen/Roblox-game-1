-- Small helpers for building meshes in the game with EditableMesh.
-- Published games need "Enable Mesh / Image APIs" switched on in the Creator
-- Dashboard, or none of this works (Studio works without it).
local AssetService = game:GetService("AssetService")

local MeshUtil = {}

local warned = false

-- When meshes can't be made, the engine falls back to simple water (drops drawn
-- as little balls, lakes as flat sheets). `onFallback` is told why, once.
MeshUtil.fallbackReason = nil :: string?
MeshUtil.onFallback = nil :: ((reason: string) -> ())?
function MeshUtil.noteFallback(reason: string)
	if MeshUtil.fallbackReason then
		return
	end
	MeshUtil.fallbackReason = reason
	if MeshUtil.onFallback then
		task.spawn(MeshUtil.onFallback, reason)
	end
end

function MeshUtil.create(): EditableMesh?
	if MeshUtil.fallbackReason then
		return nil -- already in simple mode: keep all the water consistent
	end
	local ok, result = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if ok and result then
		return result
	end
	MeshUtil.noteFallback(tostring(result))
	if not warned then
		warned = true
		warn("[Water] Couldn't create a mesh, so water is drawn in simple mode. In a published game, turn on 'Enable Mesh / Image APIs' in the Creator Dashboard. (" .. tostring(result) .. ")")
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
	-- Ask Roblox for the part, but don't wait more than a few seconds for it.
	local done, ok, result = false, false, nil :: any
	task.spawn(function()
		ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
		end)
		done = true
	end)
	local startedAt = os.clock()
	while not done and os.clock() - startedAt < 3 do
		task.wait()
	end
	if not done then
		result = "Roblox took too long to make the mesh part"
		ok = false
	end
	if not ok or not result then
		warn("[Water] Couldn't make a part for the water mesh: " .. tostring(result))
		MeshUtil.noteFallback(tostring(result))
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
