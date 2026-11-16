-- A body of free-flowing liquid: pours, jets, splashes and puddles.
--
-- Physics: hundreds of small drops pull together and push apart like a real
-- liquid ("double density relaxation", Clavet et al. 2005), so they flow as
-- one mass, form streams and spread into puddles.
--
-- Look: every frame the drops are blended into one smooth, closed surface
-- ("surface nets"), so you see a single wobbly body of liquid, not balls.
--
-- Everything happens inside a box (the "domain"). Drops that leave it vanish.
-- Only your own device runs this.
local MeshUtil = require(script.Parent.MeshUtil)

local Liquid = {}
Liquid.__index = Liquid

-- Physics constants (tuned together; change with care).
local STEP = 1 / 60
local RADIUS = 0.9 -- how far drops feel each other
local REST = 2.5 -- how tightly drops like to pack
local STIFF = 60 -- how hard they resist being squashed
local STIFF_NEAR = 240 -- keeps drops from clumping; gives surface tension
local VISCOSITY = 0.25 -- keeps streams together
local DROP_RADIUS = 0.22 -- for bumping into things
local FRICTION = 0.08 -- slows sliding along surfaces
local GROUND_DRAG = 0.06 -- slows drops sitting on a floor, every step (so splashes settle)
local GROUND_MEMORY = 0.6 -- seconds a drop counts as "on the floor" after touching it
local MAX_LIFE = 12 -- seconds before a drop dries up
local FADE_TIME = 1.5 -- drops shrink away over this long before drying up
local ISO = 0.32 -- where the blended surface sits
local MAX_CORNERS = 30000 -- size limit for the grid the surface is built on
local MAX_TRIANGLES = 19000 -- Roblox allows 20,000 per mesh

export type Nozzle = { attachment: Attachment, carry: number }

export type Options = {
	center: Vector3, -- middle of the box the liquid lives in
	size: Vector3, -- size of that box
	color: Color3?,
	tier: any,
	settings: any,
	parent: Instance, -- where to put the liquid's mesh part
	params: RaycastParams, -- what drops can bump into
	hitWater: ((from: Vector3, to: Vector3, speed: number) -> boolean)?, -- true = the drop fell into a lake
	source: BasePart?, -- the emitter part, if any
	grip: number?, -- how quickly water stops sliding on floors (1 = normal; higher = splashes stop where they land)
	cohesion: number?, -- how strongly spread-out drops pull back together (1 = normal; lower = splashes spread flatter instead of beading up)
}

function Liquid.new(options: Options)
	local self = setmetatable({}, Liquid)
	self.center = options.center
	self.half = options.size / 2
	self.tier = options.tier
	self.settings = options.settings
	self.params = options.params
	self.hitWater = options.hitWater
	self.source = options.source
	self.cohesion = options.cohesion or 1
	self.grip = options.grip or 1
	self.nozzles = {} :: { Nozzle }
	self.n = 0
	self.px, self.py, self.pz = {}, {}, {}
	self.vx, self.vy, self.vz = {}, {}, {}
	self.age = {}
	self.grounded = {} -- seconds left of floor drag, per drop
	self.clock = 0
	self.meshClock = 0
	self.emptyFor = 0
	self.meshShowing = false
	-- Reused work space.
	self.head, self.nextInCell, self.cellOf = {}, {}, {}
	self.neighbours, self.both = {}, {}
	self.ox, self.oy, self.oz = {}, {}, {}
	self.field, self.cellVertex = {}, {}

	self.color = options.color or Color3.fromRGB(150, 212, 236)
	local mesh = MeshUtil.create()
	if mesh then
		self.mesh = mesh
		MeshUtil.addBounds(mesh, self.half)
		local part = MeshUtil.part(mesh, "Liquid")
		if part then
			part.CFrame = CFrame.new(self.center)
			self:setLook(part, self.color)
			part.Parent = options.parent
			self.part = part
		else
			mesh:Destroy() -- no part to show it, so free it
			self.mesh = nil
		end
	end
	if not self.part then
		-- Simple mode: each drop is drawn as a little ball (see drawDrops).
		self.balls = {} :: { Part }
		self.ballsShown = 0
		self.ballParent = options.parent
		self.moveParts, self.moveFrames = {}, {}
	end
	return self
end

function Liquid.setLook(self, part: MeshPart, color: Color3)
	part.Color = color
	if self.tier.Glass then
		part.Material = Enum.Material.Glass
		part.Transparency = 0.35
		part.Reflectance = 0.22
	else
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0.28
		part.Reflectance = 0.12
	end
end

function Liquid.addNozzle(self, attachment: Attachment)
	table.insert(self.nozzles, { attachment = attachment, carry = 0 })
end

function Liquid.contains(self, position: Vector3): boolean
	local d = position - self.center
	local h = self.half
	return math.abs(d.X) <= h.X and math.abs(d.Y) <= h.Y and math.abs(d.Z) <= h.Z
end

function Liquid.count(self): number
	return self.n
end

-- Adds one drop (world position and velocity). Returns false when full.
function Liquid.add(self, position: Vector3, velocity: Vector3): boolean
	if self.n >= self.tier.MaxParticles or not self:contains(position) then
		return false
	end
	local i = self.n + 1
	self.n = i
	local rel = position - self.center
	self.px[i], self.py[i], self.pz[i] = rel.X, rel.Y, rel.Z
	self.vx[i], self.vy[i], self.vz[i] = velocity.X, velocity.Y, velocity.Z
	self.age[i] = 0
	self.grounded[i] = 0
	return true
end

local function remove(self, i: number)
	local last = self.n
	self.px[i], self.py[i], self.pz[i] = self.px[last], self.py[last], self.pz[last]
	self.vx[i], self.vy[i], self.vz[i] = self.vx[last], self.vy[last], self.vz[last]
	self.age[i] = self.age[last]
	self.grounded[i] = self.grounded[last]
	self.n = last - 1
end

-- A random direction within `spread` radians of `direction`.
local function scatter(direction: Vector3, spread: number): Vector3
	if spread <= 0 then
		return direction
	end
	local random = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
	return (direction + random * math.tan(spread) * math.random()).Unit
end

local function emit(self, dt: number)
	local source = self.source
	if not source or source:GetAttribute("Enabled") == false then
		return
	end
	local rate = (source:GetAttribute("Rate") or 30) * self.tier.EmitScale
	local speed = source:GetAttribute("Speed") or 12
	local spread = math.rad(source:GetAttribute("Spread") or 4)
	for _, nozzle in self.nozzles do
		local attachment = nozzle.attachment
		if attachment.Parent then
			nozzle.carry += rate * dt
			while nozzle.carry >= 1 do
				nozzle.carry -= 1
				local frame = attachment.WorldCFrame
				local direction = scatter(frame.LookVector, spread)
				local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.25
				self:add(frame.Position + jitter, direction * speed * (0.95 + math.random() * 0.1))
			end
		end
	end
end

-- One physics step.
local function step(self, dt: number)
	emit(self, dt)
	local n = self.n
	if n == 0 then
		return
	end
	local px, py, pz, vx, vy, vz = self.px, self.py, self.pz, self.vx, self.vy, self.vz
	local gravity = self.settings.Gravity * dt

	-- 1. Gravity.
	for i = 1, n do
		vy[i] -= gravity
	end

	-- 2. Find who is near whom (sort drops into boxes the size of RADIUS).
	local head, nextInCell = self.head, self.nextInCell
	table.clear(head)
	local cellOf = self.cellOf
	for i = 1, n do
		local cx = math.floor(px[i] / RADIUS) + 512
		local cy = math.floor(py[i] / RADIUS) + 512
		local cz = math.floor(pz[i] / RADIUS) + 512
		local key = cx + cy * 1024 + cz * 1048576
		cellOf[i] = key
		nextInCell[i] = head[key] or 0
		head[key] = i
	end
	local neighbours = self.neighbours
	local r2max = RADIUS * RADIUS
	for i = 1, n do
		local list = neighbours[i]
		if list then
			table.clear(list)
		else
			list = {}
			neighbours[i] = list
		end
		local key = cellOf[i]
		local x, y, z = px[i], py[i], pz[i]
		for oz = -1048576, 1048576, 1048576 do
			for oy = -1024, 1024, 1024 do
				for ox = -1, 1 do
					local j = head[key + ox + oy + oz]
					while j and j ~= 0 do
						if j > i then
							local dx, dy, dz = px[j] - x, py[j] - y, pz[j] - z
							if dx * dx + dy * dy + dz * dz < r2max then
								table.insert(list, j)
							end
						end
						j = nextInCell[j]
					end
				end
			end
		end
	end

	-- 3. Viscosity: drops moving apart drag each other along.
	for i = 1, n do
		for _, j in neighbours[i] do
			local dx, dy, dz = px[j] - px[i], py[j] - py[i], pz[j] - pz[i]
			local r = math.sqrt(dx * dx + dy * dy + dz * dz)
			if r > 1e-6 then
				dx, dy, dz = dx / r, dy / r, dz / r
				local u = (vx[i] - vx[j]) * dx + (vy[i] - vy[j]) * dy + (vz[i] - vz[j]) * dz
				if u > 0 then
					local impulse = dt * (1 - r / RADIUS) * VISCOSITY * u * 0.5
					vx[i] -= impulse * dx
					vy[i] -= impulse * dy
					vz[i] -= impulse * dz
					vx[j] += impulse * dx
					vy[j] += impulse * dy
					vz[j] += impulse * dz
				end
			end
		end
	end

	-- 4. Move.
	local ox, oy, oz = self.ox, self.oy, self.oz
	for i = 1, n do
		ox[i], oy[i], oz[i] = px[i], py[i], pz[i]
		px[i] += vx[i] * dt
		py[i] += vy[i] * dt
		pz[i] += vz[i] * dt
	end

	-- 5. Pressure: push squashed drops apart, pull spread-out ones together.
	-- Each pair is listed once, so look both ways.
	local both = self.both
	for i = 1, n do
		local list = both[i]
		if list then
			table.clear(list)
		else
			both[i] = {}
		end
	end
	for i = 1, n do
		local mine = both[i]
		for _, j in neighbours[i] do
			table.insert(mine, j)
			table.insert(both[j], i)
		end
	end
	local dt2 = dt * dt
	local cohesion = self.cohesion
	for i = 1, n do
		local list = both[i]
		if #list > 0 then
			local x, y, z = px[i], py[i], pz[i]
			local rho, rhoNear = 0, 0
			for _, j in list do
				local dx, dy, dz = px[j] - x, py[j] - y, pz[j] - z
				local r = math.sqrt(dx * dx + dy * dy + dz * dz)
				if r < RADIUS then
					local q = 1 - r / RADIUS
					rho += q * q
					rhoNear += q * q * q
				end
			end
			local pressure = STIFF * (rho - REST)
			if pressure < 0 then
				pressure *= cohesion -- the "pull together" half: weaker cohesion = flatter splashes
			end
			local pressureNear = STIFF_NEAR * rhoNear
			local mx, my, mz = 0, 0, 0
			for _, j in list do
				local dx, dy, dz = px[j] - x, py[j] - y, pz[j] - z
				local r = math.sqrt(dx * dx + dy * dy + dz * dz)
				if r < RADIUS and r > 1e-6 then
					local q = 1 - r / RADIUS
					local push = dt2 * (pressure * q + pressureNear * q * q) * 0.5 / r
					local ddx, ddy, ddz = dx * push, dy * push, dz * push
					px[j] += ddx
					py[j] += ddy
					pz[j] += ddz
					mx -= ddx
					my -= ddy
					mz -= ddz
				end
			end
			px[i] += mx
			py[i] += my
			pz[i] += mz
		end
	end

	-- 6. Bump into the world, fall into lakes, dry up.
	local center = self.center
	local params = self.params
	local hitWater = self.hitWater
	local half = self.half
	local i = 1
	while i <= n do
		local age = self.age[i] + dt
		self.age[i] = age
		local from = center + Vector3.new(ox[i], oy[i], oz[i])
		local to = center + Vector3.new(px[i], py[i], pz[i])
		local move = to - from
		local distance = move.Magnitude
		local gone = age > MAX_LIFE
			or math.abs(px[i]) > half.X
			or math.abs(py[i]) > half.Y
			or math.abs(pz[i]) > half.Z
		if not gone and hitWater and distance > 1e-4 and hitWater(from, to, distance / dt) then
			gone = true
		end
		local grounded = self.grounded[i] or 0
		if not gone and distance > 1e-5 then
			local direction = move / distance
			local result = workspace:Raycast(from, direction * (distance + DROP_RADIUS), params)
			if result and result.Normal.Y > 0.5 then
				grounded = GROUND_MEMORY -- touched a floor
			end
			if result then
				local normal = result.Normal
				local resting = result.Position + normal * DROP_RADIUS
				-- Rest on the surface, and keep the sliding part of the drop's
				-- real move (a little slowed). The sliding part comes from the
				-- move itself, not from where the (longer) test ray hit, or
				-- every touch would nudge drops forward and puddles would creep.
				local into = normal * (resting - from):Dot(normal)
				local slide = move - normal * move:Dot(normal)
				local landed = from + into + slide * math.max(0, 1 - FRICTION * self.grip)
				local rel = landed - center
				px[i], py[i], pz[i] = rel.X, rel.Y, rel.Z
			end
		end
		-- Drops on a floor lose sideways speed, so splashes spread and then settle
		-- instead of skating away. (A drop only "hits" the floor when moving into
		-- it, so without this, sliding water kept almost all of its speed.)
		if not gone and grounded > 0 then
			grounded -= dt
			local keep = math.max(0, 1 - GROUND_DRAG * self.grip)
			px[i] = ox[i] + (px[i] - ox[i]) * keep
			pz[i] = oz[i] + (pz[i] - oz[i]) * keep
		end
		self.grounded[i] = grounded
		if gone then
			-- Move the last drop into this slot (and its starting point too).
			local last = n
			ox[i], oy[i], oz[i] = ox[last], oy[last], oz[last]
			remove(self, i)
			n -= 1
		else
			i += 1
		end
	end

	-- 7. Velocity is how far each drop really moved.
	local inv = 1 / dt
	for k = 1, n do
		vx[k] = (px[k] - ox[k]) * inv
		vy[k] = (py[k] - oy[k]) * inv
		vz[k] = (pz[k] - oz[k]) * inv
	end
end

-------------------------------------------------------------------------------
-- Building the surface
-------------------------------------------------------------------------------
-- The 8 corners of a grid cell (x changes fastest) and its 12 edges.
local CORNER_X = { 0, 1, 0, 1, 0, 1, 0, 1 }
local CORNER_Y = { 0, 0, 1, 1, 0, 0, 1, 1 }
local CORNER_Z = { 0, 0, 0, 0, 1, 1, 1, 1 }
local EDGES = {
	{ 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 },
	{ 1, 3 }, { 2, 4 }, { 5, 7 }, { 6, 8 },
	{ 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 },
}

local function rebuild(self)
	local mesh = self.mesh
	if not mesh then
		return
	end
	local n = self.n
	MeshUtil.clear(mesh)
	MeshUtil.addBounds(mesh, self.half)
	if n == 0 then
		self.meshShowing = false
		return
	end
	self.meshShowing = true

	local px, py, pz = self.px, self.py, self.pz
	local cell = self.tier.LiquidCell
	local kernel = math.max(0.8, 1.6 * cell)

	-- The box around all the drops.
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for i = 1, n do
		minX, maxX = math.min(minX, px[i]), math.max(maxX, px[i])
		minY, maxY = math.min(minY, py[i]), math.max(maxY, py[i])
		minZ, maxZ = math.min(minZ, pz[i]), math.max(maxZ, pz[i])
	end
	local nx, ny, nz, loX, loY, loZ
	repeat
		local margin = kernel + cell
		loX, loY, loZ = minX - margin, minY - margin, minZ - margin
		nx = math.floor((maxX + margin - loX) / cell) + 2
		ny = math.floor((maxY + margin - loY) / cell) + 2
		nz = math.floor((maxZ + margin - loZ) / cell) + 2
		local tooBig = nx * ny * nz > MAX_CORNERS
		if tooBig then
			cell *= 1.2 -- spread out too far: build a coarser surface
			kernel = math.max(0.8, 1.6 * cell)
		end
	until not tooBig
	local sx, sxy = nx, nx * ny
	local total = nx * ny * nz

	-- 1. Blend the drops into a smooth "how much liquid is here" field.
	local field = self.field
	for k = 1, total do
		field[k] = 0
	end
	local reach = kernel / cell
	local invK2 = 1 / (kernel * kernel)
	local age = self.age
	for i = 1, n do
		local weight = math.clamp((MAX_LIFE - age[i]) / FADE_TIME, 0, 1)
		local gx, gy, gz = (px[i] - loX) / cell, (py[i] - loY) / cell, (pz[i] - loZ) / cell
		local x0, x1 = math.max(0, math.ceil(gx - reach)), math.min(nx - 1, math.floor(gx + reach))
		local y0, y1 = math.max(0, math.ceil(gy - reach)), math.min(ny - 1, math.floor(gy + reach))
		local z0, z1 = math.max(0, math.ceil(gz - reach)), math.min(nz - 1, math.floor(gz + reach))
		for z = z0, z1 do
			local dz = (z - gz) * cell
			for y = y0, y1 do
				local dy = (y - gy) * cell
				local base = z * sxy + y * sx + 1
				for x = x0, x1 do
					local dx = (x - gx) * cell
					local r2 = (dx * dx + dy * dy + dz * dz) * invK2
					if r2 < 1 then
						local w = 1 - r2
						field[base + x] += w * w * w * weight
					end
				end
			end
		end
	end

	-- 2. One point per grid cell that the surface passes through.
	local cnx, cny = nx - 1, ny - 1
	local cellVertex = self.cellVertex
	table.clear(cellVertex)
	local vertX, vertY, vertZ = {}, {}, {}
	local normX, normY, normZ = {}, {}, {}
	local count = 0
	local corner = table.create(8, 0)
	local offsets = { 0, 1, sx, sx + 1, sxy, sxy + 1, sxy + sx, sxy + sx + 1 }
	for z = 0, nz - 2 do
		for y = 0, ny - 2 do
			for x = 0, nx - 2 do
				local base = z * sxy + y * sx + x + 1
				local mask = 0
				for c = 1, 8 do
					local value = field[base + offsets[c]]
					corner[c] = value
					if value > ISO then
						mask += 1
					end
				end
				if mask > 0 and mask < 8 then
					local sumX, sumY, sumZ, hits = 0, 0, 0, 0
					for _, e in EDGES do
						local a, b = e[1], e[2]
						local va, vb = corner[a], corner[b]
						if (va > ISO) ~= (vb > ISO) then
							local t = (ISO - va) / (vb - va)
							sumX += CORNER_X[a] + t * (CORNER_X[b] - CORNER_X[a])
							sumY += CORNER_Y[a] + t * (CORNER_Y[b] - CORNER_Y[a])
							sumZ += CORNER_Z[a] + t * (CORNER_Z[b] - CORNER_Z[a])
							hits += 1
						end
					end
					count += 1
					vertX[count] = loX + (x + sumX / hits) * cell
					vertY[count] = loY + (y + sumY / hits) * cell
					vertZ[count] = loZ + (z + sumZ / hits) * cell
					-- The surface faces away from where the liquid is thickest.
					local c1, c2, c3, c4, c5, c6, c7, c8 = corner[1], corner[2], corner[3], corner[4], corner[5], corner[6], corner[7], corner[8]
					local gx = (c2 - c1) + (c4 - c3) + (c6 - c5) + (c8 - c7)
					local gy = (c3 - c1) + (c4 - c2) + (c7 - c5) + (c8 - c6)
					local gz = (c5 - c1) + (c6 - c2) + (c7 - c3) + (c8 - c4)
					local length = math.sqrt(gx * gx + gy * gy + gz * gz)
					if length < 1e-9 then
						length = 1
						gy = -1
					end
					normX[count], normY[count], normZ[count] = -gx / length, -gy / length, -gz / length
					cellVertex[z * cnx * cny + y * cnx + x + 1] = count
				end
			end
		end
	end

	-- 3. Join neighbouring points into triangles, across every grid edge the
	-- surface crosses.
	local tris = {}
	local triCount = 0
	local flip = self.settings.FlipLiquidFaces
	local function cellAt(x: number, y: number, z: number): number
		return cellVertex[z * cnx * cny + y * cnx + x + 1] or 0
	end
	local function quad(q1: number, q2: number, q3: number, q4: number, keep: boolean)
		if q1 == 0 or q2 == 0 or q3 == 0 or q4 == 0 or triCount + 2 > MAX_TRIANGLES then
			return
		end
		if keep ~= flip then
			tris[triCount * 3 + 1], tris[triCount * 3 + 2], tris[triCount * 3 + 3] = q1, q2, q3
			tris[triCount * 3 + 4], tris[triCount * 3 + 5], tris[triCount * 3 + 6] = q1, q3, q4
		else
			tris[triCount * 3 + 1], tris[triCount * 3 + 2], tris[triCount * 3 + 3] = q1, q3, q2
			tris[triCount * 3 + 4], tris[triCount * 3 + 5], tris[triCount * 3 + 6] = q1, q4, q3
		end
		triCount += 2
	end
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				local index = z * sxy + y * sx + x + 1
				local inside = field[index] > ISO
				local midY = y >= 1 and y <= ny - 2
				local midZ = z >= 1 and z <= nz - 2
				local midX = x >= 1 and x <= nx - 2
				-- Edge along X (the quad lies in Y/Z).
				if x < nx - 1 and midY and midZ and inside ~= (field[index + 1] > ISO) then
					quad(cellAt(x, y - 1, z - 1), cellAt(x, y, z - 1), cellAt(x, y, z), cellAt(x, y - 1, z), inside)
				end
				-- Edge along Y (the quad lies in X/Z; this one turns the other way).
				if y < ny - 1 and midX and midZ and inside ~= (field[index + sx] > ISO) then
					quad(cellAt(x - 1, y, z - 1), cellAt(x, y, z - 1), cellAt(x, y, z), cellAt(x - 1, y, z), not inside)
				end
				-- Edge along Z (the quad lies in X/Y).
				if z < nz - 1 and midX and midY and inside ~= (field[index + sxy] > ISO) then
					quad(cellAt(x - 1, y - 1, z), cellAt(x, y - 1, z), cellAt(x, y, z), cellAt(x - 1, y, z), inside)
				end
			end
		end
	end

	-- 4. Hand it to Roblox.
	local vertexIds, normalIds = table.create(count, 0), table.create(count, 0)
	for k = 1, count do
		vertexIds[k] = mesh:AddVertex(Vector3.new(vertX[k], vertY[k], vertZ[k]))
		normalIds[k] = mesh:AddNormal(Vector3.new(normX[k], normY[k], normZ[k]))
	end
	for t = 0, triCount - 1 do
		local a, b, c = tris[t * 3 + 1], tris[t * 3 + 2], tris[t * 3 + 3]
		local face = mesh:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
		mesh:SetFaceNormals(face, { normalIds[a], normalIds[b], normalIds[c] })
	end
end

-- Simple mode: put a little ball on every drop (shrinking as it dries up).
local BALL_SIZE = 0.75
local function drawDrops(self)
	local n, balls = self.n, self.balls
	local parts, frames = self.moveParts, self.moveFrames
	table.clear(parts)
	table.clear(frames)
	local center = self.center
	for i = 1, n do
		local ball = balls[i]
		if not ball then
			ball = Instance.new("Part")
			ball.Name = "Drop"
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.new(BALL_SIZE, BALL_SIZE, BALL_SIZE)
			ball.Anchored = true
			ball.CanCollide = false
			ball.CanQuery = false
			ball.CanTouch = false
			ball.CastShadow = false
			self:setLook(ball, self.color)
			ball.Parent = self.ballParent
			balls[i] = ball
		elseif i > self.ballsShown then
			self:setLook(ball, self.color) -- was hidden; show it again
		end
		local left = MAX_LIFE - self.age[i]
		local size = if left < FADE_TIME then BALL_SIZE * math.max(0.1, left / FADE_TIME) else BALL_SIZE
		if ball.Size.X ~= size then
			ball.Size = Vector3.new(size, size, size)
		end
		parts[i] = ball
		frames[i] = CFrame.new(center.X + self.px[i], center.Y + self.py[i], center.Z + self.pz[i])
	end
	for i = n + 1, self.ballsShown do
		local ball = balls[i]
		if ball then
			ball.Transparency = 1
		end
	end
	self.ballsShown = n
	if n > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-------------------------------------------------------------------------------
-- Running
-------------------------------------------------------------------------------
-- Call every frame. Returns false once a temporary body is empty and can go.
function Liquid.update(self, dt: number): boolean
	self.clock = math.min(self.clock + dt, STEP * 3)
	while self.clock >= STEP do
		self.clock -= STEP
		step(self, STEP)
	end
	if self.balls then
		drawDrops(self)
	end
	self.meshClock += dt
	if self.meshClock >= 1 / self.tier.LiquidMeshRate then
		self.meshClock = 0
		if self.n > 0 or self.meshShowing then
			rebuild(self)
		end
	end
	if self.n == 0 then
		self.emptyFor += dt
	else
		self.emptyFor = 0
	end
	return self.source ~= nil or self.emptyFor < 1
end

-- Stop moving drops but keep them (for when the camera is far away).
function Liquid.idle(self)
	self.clock = 0
	for _, nozzle in self.nozzles do
		nozzle.carry = 0
	end
end

-- Switch to simple mode (a ball per drop) after something went wrong.
function Liquid.toSimple(self, parent: Instance)
	if self.balls then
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
	self.balls = {}
	self.ballsShown = 0
	self.ballParent = parent
	self.moveParts, self.moveFrames = {}, {}
end

function Liquid.destroy(self)
	if self.part then
		self.part:Destroy()
	end
	if self.balls then
		for _, ball in self.balls do
			ball:Destroy()
		end
	end
	if self.mesh then
		self.mesh:Destroy()
	end
end

return Liquid
