-- A lake, pond or pool surface: a grid mesh that rolls with layered waves
-- (Gerstner waves, the kind used for game oceans), carries ripples that
-- spread and bounce off the shore, and fades from shallow to deep colour.
--
-- It is drawn from an invisible "source" part. The top face of that part is
-- the water level. Only your own device draws it.
local MeshUtil = require(script.Parent.MeshUtil)

local Surface = {}
Surface.__index = Surface

local REAL_GRAVITY = 35 -- studs/s^2, sets how fast waves of each length travel
local RIPPLE_SPEED = 11 -- studs per second
local RIPPLE_STEP = 1 / 30
local RIPPLE_DAMPING = 0.985
local RIPPLE_LIMIT = 1.2 -- tallest ripple, in studs
local WHITE = Color3.new(1, 1, 1)

type Wave = { dx: number, dz: number, k: number, amp: number, omega: number, q: number }

local function attribute(part: Instance, name: string, default: any): any
	local value = part:GetAttribute(name)
	if value == nil or typeof(value) ~= typeof(default) then
		return default
	end
	return value
end

-- Simple mode: a flat, see-through sheet of water (no waves), used when Roblox
-- won't let us build meshes. Still looks like water from a distance.
local function flatSheet(self, parent: Instance, shallow: Color3, deep: Color3)
	local sheet = Instance.new("Part")
	sheet.Name = self.source.Name .. "Surface"
	sheet.Anchored = true
	sheet.CanCollide = false
	sheet.CanQuery = false
	sheet.CanTouch = false
	sheet.CastShadow = false
	sheet.Material = Enum.Material.SmoothPlastic
	sheet.Color = shallow:Lerp(deep, 0.45)
	sheet.Transparency = self.baseTransparency
	sheet.Reflectance = 0.2
	if self.circle then
		sheet.Shape = Enum.PartType.Cylinder
		sheet.Size = Vector3.new(0.1, self.radius * 2, self.radius * 2)
		sheet.CFrame = self:topCFrame() * CFrame.Angles(0, 0, math.pi / 2)
	else
		sheet.Size = Vector3.new(self.halfX * 2, 0.1, self.halfZ * 2)
		sheet.CFrame = self:topCFrame()
	end
	sheet.Parent = parent
	self.sheet = sheet
end

function Surface.new(source: BasePart, tier, parent: Instance)
	local size = source.Size
	local halfX, halfZ = size.X / 2, size.Z / 2
	local circle = attribute(source, "Shape", "Box") == "Circle"
	local radius = math.min(halfX, halfZ)

	local waveHeight = attribute(source, "WaveHeight", 0.25)
	local waveLength = math.max(1, attribute(source, "WaveLength", 10))
	local waveSpeed = attribute(source, "WaveSpeed", 1)
	local choppiness = math.clamp(attribute(source, "Choppiness", 0.5), 0, 1)
	local shallow = attribute(source, "ShallowColor", Color3.fromRGB(122, 204, 212))
	local deep = attribute(source, "DeepColor", Color3.fromRGB(24, 82, 112))
	local shoreFade = attribute(source, "ShoreFade", circle) -- calm, light water near the edges

	-- The grid.
	local cell = tier.SurfaceCell
	local nx, nz
	repeat
		nx = math.max(2, math.ceil(size.X / cell))
		nz = math.max(2, math.ceil(size.Z / cell))
		cell *= 1.15
	until (nx + 1) * (nz + 1) <= tier.SurfaceMaxPoints
	local dx, dz = size.X / nx, size.Z / nz
	local stride = nx + 1
	local count = stride * (nz + 1)

	local self = setmetatable({}, Surface)
	self.source = source
	self.tier = tier
	self.nx, self.nz, self.dx, self.dz, self.stride = nx, nz, dx, dz, stride
	self.halfX, self.halfZ, self.radius, self.circle = halfX, halfZ, radius, circle
	self.waveHeight = waveHeight
	self.shallow, self.deep = shallow, deep
	self.baseTransparency = attribute(source, "WaterTransparency", 0.3)
	self.time = 0
	self.sinceUpdate = math.huge
	self.rippleTime = 0
	self.colorTick = 0

	-- Waves: one long swell plus shorter, faster waves at other angles.
	local waves: { Wave } = {}
	local shapes = {
		{ angle = 0.35, length = 1, share = 0.5 },
		{ angle = 1.9, length = 0.61, share = 0.24 },
		{ angle = 3.7, length = 0.4, share = 0.16 },
		{ angle = 5.1, length = 0.26, share = 0.1 },
	}
	for _, shape in shapes do
		local k = 2 * math.pi / (waveLength * shape.length)
		local amp = waveHeight * shape.share
		table.insert(waves, {
			dx = math.cos(shape.angle),
			dz = math.sin(shape.angle),
			k = k,
			amp = amp,
			omega = math.sqrt(REAL_GRAVITY * k) * waveSpeed,
			-- How sharp the crests are. Kept below the point where they'd fold over.
			q = if amp > 0 then choppiness / (k * amp * #shapes) else 0,
		})
	end
	self.waves = waves

	-- Per point: where it rests, whether it's water, how far from the shore.
	local baseX, baseZ, inside, edge, depth = {}, {}, {}, {}, {}
	local used = table.create(count, false)
	for j = 0, nz do
		for i = 0, nx do
			local index = j * stride + i + 1
			local x, z = -halfX + i * dx, -halfZ + j * dz
			baseX[index], baseZ[index] = x, z
			local distance -- to the shore
			if circle then
				distance = radius - math.sqrt(x * x + z * z)
			else
				distance = math.min(halfX - math.abs(x), halfZ - math.abs(z))
			end
			inside[index] = distance > -0.75 * math.max(dx, dz)
			edge[index] = if shoreFade then math.clamp(distance / (2.5 * math.max(dx, dz)), 0, 1) else 1
			depth[index] = if shoreFade then math.clamp(distance / (0.45 * radius), 0, 1) else 1
		end
	end
	self.baseX, self.baseZ, self.inside, self.edge, self.depth = baseX, baseZ, inside, edge, depth

	-- Ripples (a little wave simulation on the same grid).
	self.h = table.create(count, 0)
	self.hp = table.create(count, 0)
	local c = RIPPLE_SPEED * RIPPLE_STEP / math.min(dx, dz)
	self.rippleC2 = math.min(c * c, 0.45)
	self.heights = table.create(count, 0)

	-- Build the mesh.
	local mesh = MeshUtil.create()
	if not mesh then
		flatSheet(self, parent, shallow, deep)
		return self
	end
	self.mesh = mesh
	MeshUtil.addBounds(mesh, Vector3.new(halfX + 2, waveHeight * 2.5 + RIPPLE_LIMIT + 0.5, halfZ + 2))

	local vertexIds, normalIds, colorIds = {}, {}, {}
	local function point(index: number)
		if vertexIds[index] == nil then
			vertexIds[index] = mesh:AddVertex(Vector3.new(baseX[index], 0, baseZ[index]))
			normalIds[index] = mesh:AddNormal(Vector3.yAxis)
			colorIds[index] = mesh:AddColor(self:colorFor(index, 0), 1)
			used[index] = true
		end
	end
	local function face(a: number, b: number, c2: number)
		local id = mesh:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c2])
		mesh:SetFaceNormals(id, { normalIds[a], normalIds[b], normalIds[c2] })
		mesh:SetFaceColors(id, { colorIds[a], colorIds[b], colorIds[c2] })
	end
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local a = j * stride + i + 1
			local b, c2, d = a + 1, a + stride, a + stride + 1
			if inside[a] and inside[b] and inside[c2] and inside[d] then
				point(a)
				point(b)
				point(c2)
				point(d)
				-- Facing up...
				face(a, c2, b)
				face(b, c2, d)
				-- ...and down, so it can be seen from underwater.
				face(a, b, c2)
				face(b, d, c2)
			end
		end
	end

	-- Only points that are part of the water get updated.
	local active = {}
	for index = 1, count do
		if used[index] then
			table.insert(active, index)
		end
	end
	self.active = active
	self.vertexIds, self.normalIds, self.colorIds = vertexIds, normalIds, colorIds
	self.used = used
	self.positionIdList, self.normalIdList, self.colorIdList = {}, {}, {}
	for n, index in active do
		self.positionIdList[n] = vertexIds[index]
		self.normalIdList[n] = normalIds[index]
		self.colorIdList[n] = colorIds[index]
	end
	self.positions = table.create(#active, Vector3.zero)
	self.normals = table.create(#active, Vector3.yAxis)
	self.colors = table.create(#active, WHITE)
	self.writePositions = MeshUtil.writer(mesh, "SetPosition")
	self.writeNormals = MeshUtil.writer(mesh, "SetNormal")
	self.writeColors = MeshUtil.writer(mesh, "SetColor")

	local part = MeshUtil.part(mesh, source.Name .. "Surface")
	if part then
		part.Color = WHITE -- the real colours are painted onto the mesh
		part.Material = if tier.Glass then Enum.Material.Glass else Enum.Material.SmoothPlastic
		part.Reflectance = attribute(source, "WaterReflectance", 0.32) * (if tier.Glass then 1 else 0.4)
		part.Transparency = self.baseTransparency
		part.CFrame = self:topCFrame()
		part.Parent = parent
		self.part = part
	else
		flatSheet(self, parent, shallow, deep)
	end
	return self
end

-- The middle of the water's top face.
function Surface.topCFrame(self): CFrame
	return self.source.CFrame * CFrame.new(0, self.source.Size.Y / 2, 0)
end

function Surface.colorFor(self, index: number, foam: number): Color3
	local base = self.shallow:Lerp(self.deep, self.depth[index])
	if foam > 0 then
		return base:Lerp(WHITE, math.min(foam, 1) * 0.75)
	end
	return base
end

-- Is this world position over the water (ignoring height)?
function Surface.contains(self, position: Vector3): boolean
	local localPos = self:topCFrame():PointToObjectSpace(position)
	if self.circle then
		return localPos.X * localPos.X + localPos.Z * localPos.Z <= self.radius * self.radius
	end
	return math.abs(localPos.X) <= self.halfX and math.abs(localPos.Z) <= self.halfZ
end

local function nearestIndex(self, localPos: Vector3): number?
	local i = math.floor((localPos.X + self.halfX) / self.dx + 0.5)
	local j = math.floor((localPos.Z + self.halfZ) / self.dz + 0.5)
	if i < 0 or j < 0 or i > self.nx or j > self.nz then
		return nil
	end
	return j * self.stride + i + 1
end

-- World height of the water right above/below `position`.
function Surface.levelAt(self, position: Vector3): number
	local top = self:topCFrame()
	local index = nearestIndex(self, top:PointToObjectSpace(position))
	local offset = if index then self.heights[index] else 0
	return top.Position.Y + offset
end

-- Push the water down at `position` (a stone dropping in). Bigger = bigger rings.
function Surface.ripple(self, position: Vector3, strength: number)
	local index = nearestIndex(self, self:topCFrame():PointToObjectSpace(position))
	if not index or not self.inside[index] then
		return
	end
	local h = self.h
	local s = math.clamp(strength, 0, 1.5)
	h[index] -= s
	for _, offset in { -1, 1, -self.stride, self.stride } do
		local n = index + offset
		if self.inside[n] then
			h[n] -= s * 0.5
		end
	end
end

local function stepRipples(self)
	local h, hp, inside = self.h, self.hp, self.inside
	local stride, nx, nz = self.stride, self.nx, self.nz
	local c2 = self.rippleC2
	for j = 1, nz - 1 do
		local row = j * stride + 1
		for i = 1, nx - 1 do
			local index = row + i
			if inside[index] then
				local here = h[index]
				local lap = h[index - 1] + h[index + 1] + h[index - stride] + h[index + stride] - 4 * here
				local nextValue = (2 * here - hp[index] + c2 * lap) * RIPPLE_DAMPING
				hp[index] = math.clamp(nextValue, -RIPPLE_LIMIT, RIPPLE_LIMIT)
			end
		end
	end
	self.h, self.hp = hp, h
end

function Surface.update(self, dt: number, camera: Vector3)
	self.time += dt
	self.sinceUpdate += dt
	self.rippleTime = math.min(self.rippleTime + dt, RIPPLE_STEP * 4)
	while self.rippleTime >= RIPPLE_STEP do
		self.rippleTime -= RIPPLE_STEP
		stepRipples(self)
	end
	if not self.part or self.sinceUpdate < 1 / self.tier.SurfaceRate then
		return
	end
	self.sinceUpdate = 0

	local t = self.time
	local waves = self.waves
	local baseX, baseZ, edge = self.baseX, self.baseZ, self.edge
	local h, heights = self.h, self.heights
	local stride, dx, dz = self.stride, self.dx, self.dz
	local positions, normals, colors = self.positions, self.normals, self.colors
	local foamOn = self.tier.Foam and self.waveHeight > 0
	self.colorTick += 1
	local doColors = foamOn and self.colorTick % 2 == 0
	local crestLevel = self.waveHeight * 0.45

	for n, index in self.active do
		local x0, z0 = baseX[index], baseZ[index]
		local fade = edge[index]
		local x, y, z = x0, 0, z0
		local nxSum, nySum, nzSum = 0, 0, 0
		for _, w in waves do
			local theta = w.k * (w.dx * x0 + w.dz * z0) - w.omega * t
			local c, s = math.cos(theta), math.sin(theta)
			local qa = w.q * w.amp * fade
			x += qa * w.dx * c
			z += qa * w.dz * c
			y += w.amp * s
			local wa = w.k * w.amp
			nxSum += w.dx * wa * c
			nzSum += w.dz * wa * c
			nySum += w.q * wa * s
		end
		y *= fade
		local ripple = h[index]
		y += ripple
		heights[index] = y
		positions[n] = Vector3.new(x, y, z)

		-- Slope of the ripples, from the neighbours on each side.
		local left = if self.used[index - 1] then h[index - 1] else ripple
		local right = if self.used[index + 1] then h[index + 1] else ripple
		local back = if self.used[index - stride] then h[index - stride] else ripple
		local front = if self.used[index + stride] then h[index + stride] else ripple
		local slopeX = (right - left) / (2 * dx)
		local slopeZ = (front - back) / (2 * dz)
		local normal = Vector3.new(-nxSum * fade - slopeX, 1 - nySum * fade, -nzSum * fade - slopeZ)
		normals[n] = normal.Unit

		if doColors then
			local foam = 0
			if y > crestLevel then
				foam = (y - crestLevel) / (crestLevel + 0.01)
			end
			foam += math.abs(ripple) * 1.5
			if fade < 0.35 then
				foam += (0.35 - fade) * 1.4 -- a soft line of foam along the shore
			end
			colors[n] = self:colorFor(index, foam)
		end
	end
	self.writePositions(self.positionIdList, positions)
	self.writeNormals(self.normalIdList, normals)
	if doColors then
		self.writeColors(self.colorIdList, colors)
	end

	-- Like real water, it's clearer looking straight down and more mirror-like
	-- at a low angle.
	local top = self:topCFrame()
	local toCamera = camera - top.Position
	local steep = if toCamera.Magnitude > 0 then math.abs(toCamera.Unit.Y) else 1
	self.part.Transparency = math.clamp(self.baseTransparency * (0.55 + 0.9 * steep), 0, 0.85)
	if self.part.CFrame ~= top then
		self.part.CFrame = top
	end
end

-- Switch to simple mode (a flat sheet) after something went wrong.
function Surface.toSimple(self, parent: Instance)
	if self.sheet then
		return
	end
	if self.part then
		self.part:Destroy()
		self.part = nil
	end
	if self.mesh then
		pcall(function()
			self.mesh:Destroy()
		end)
		self.mesh = nil
	end
	local source = self.source
	flatSheet(self, parent, attribute(source, "ShallowColor", Color3.fromRGB(122, 204, 212)), attribute(source, "DeepColor", Color3.fromRGB(24, 82, 112)))
end

function Surface.destroy(self)
	if self.part then
		self.part:Destroy()
	end
	if self.sheet then
		self.sheet:Destroy()
	end
	if self.mesh then
		self.mesh:Destroy()
	end
end

return Surface
