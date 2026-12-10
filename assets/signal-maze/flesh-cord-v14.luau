local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local MESH_ID = "138537056475291"
local MODEL_NAME = "FleshCord"
local PREVIEW_NAME = "FleshCord_Preview"
local STOVE_MODEL = "Pot_For_Flesh_World"
local STOVE_PART = "Stove"
local TAG = "FleshCord"
local BUILD_VERSION = 14
local FLESH_TINT = Color3.fromRGB(222, 146, 142)
local GLOW_COLOR = Color3.fromRGB(255, 104, 72)

local TAU = 2 * math.pi
local UP = Vector3.new(0, 1, 0)
local WALL_OUT = Vector3.new(0, 0, 1)
local SEGMENTS = 24
local RINGS_PER_STATION = 5
local STATION_SPACING = 3
local LOBES = 4
local UV_STUDS = 9.4
local ENTRY_HEIGHT = 1.75
local ENTRY_INSET = 0.9
local FLOOR_HEIGHT = 1.25
local FLESH_DEPTH = 1.5
local BODY_RADIUS = 1.55
local NECK_RADIUS = 1.1
local COLLAR = { At = 1.3, Width = 0.55, Height = 0.42 }
local FLARE = { Start = 5, End = 1.6, Height = 1.9 }
local WALL_SEARCH = { Side = 18.5, Height = 6, Min = 26, Max = 40 }
local COLLISION = { RingStep = 4, RadiusScale = 0.8, Overlap = 0.9, StartAt = 1.6, EndBefore = 3 }
local GLOWS = 3
local GLOW = { Brightness = 1.1, Range = 11 }
local PREVIEW_RADIUS = 48

local VEINS = {
	{ phase = 0.4, twist = 0.16, wobble = 0.31, height = 0.15 },
	{ phase = 2.6, twist = -0.11, wobble = 0.23, height = 0.12 },
	{ phase = 4.5, twist = 0.07, wobble = 0.4, height = 0.1 },
}

local WALL_ROOTS = {
	{ angle = -22, length = 5.5, radius = 0.7 },
	{ angle = 8, length = 6.5, radius = 0.85 },
	{ angle = 38, length = 8, radius = 0.95 },
	{ angle = 68, length = 7, radius = 0.75 },
	{ angle = 94, length = 9.5, radius = 1 },
	{ angle = 122, length = 6, radius = 0.8 },
	{ angle = 152, length = 3, radius = 0.6 },
}
local WALL_ROOT = { Offset = 1.2, Tip = 0.2, Wiggle = 1, Lift = 0.3 }
local ROOT_PROUD = 0.35
local STOVE_ROOTS = {
	{ angle = 58, length = 1.2, radius = 0.3 },
	{ angle = 88, length = 2.2, radius = 0.36 },
	{ angle = 124, length = 1.3, radius = 0.3 },
}
local STOVE_ROOT = { Offset = 0.8, Tip = 0.1, Wiggle = 0.34, Lift = 0.1 }

type Knot = { position: Vector3, wall: number }
type Ring = {
	position: Vector3,
	tangent: Vector3,
	normal: Vector3,
	binormal: Vector3,
	out: Vector3,
	sway: Vector3,
	s: number,
	wall: number,
	radius: number,
	pin: number,
}
type BoneSpec = { name: string, position: Vector3, attributes: { [string]: any } }
type Geometry = {
	positions: { Vector3 },
	slots: { { number } },
	weights: { { number } },
	uvs: { Vector2 },
	tris: { { number } },
	triUvs: { { number } },
	bones: { BoneSpec },
	rings: { Ring },
	length: number,
	stations: number,
	spacing: number,
	offset: Vector3,
	size: Vector3,
}
type Site = {
	map: Instance,
	stove: BasePart,
	frame: CFrame,
	back: number,
	wall: number,
}

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function angleDiff(a: number, b: number): number
	return (a - b + math.pi) % TAU - math.pi
end

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

local function rayBox(part: BasePart, origin: Vector3, direction: Vector3): number?
	local o = part.CFrame:PointToObjectSpace(origin)
	local d = part.CFrame:VectorToObjectSpace(direction)
	local half = part.Size / 2
	local near, far = 0, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local oa = (o :: any)[axis]
		local da = (d :: any)[axis]
		local ha = (half :: any)[axis]
		if math.abs(da) < 1e-8 then
			if math.abs(oa) > ha then
				return nil
			end
		else
			local t1 = (-ha - oa) / da
			local t2 = (ha - oa) / da
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			near = math.max(near, t1)
			far = math.min(far, t2)
			if near > far then
				return nil
			end
		end
	end
	return near
end

local function findSite(): Site
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = (maps and maps:FindFirstChild("SignalMaze")) or Workspace:FindFirstChild("SignalMaze")
	assert(map, "SignalMaze map not found")
	local pot = map:FindFirstChild(STOVE_MODEL)
	assert(pot, STOVE_MODEL .. " not found in the map: run the flesh pot recipe first")
	local stove = pot:FindFirstChild(STOVE_PART)
	assert(stove and stove:IsA("BasePart"), "The stove part was not found")
	local right = stove.CFrame.RightVector
	local back = Vector3.new(right.X, 0, right.Z).Unit
	local rotation = stove.CFrame.Rotation
	local half = stove.Size / 2
	local extent = Vector3.new(
		math.abs(rotation.RightVector.X) * half.X + math.abs(rotation.UpVector.X) * half.Y + math.abs(rotation.LookVector.X) * half.Z,
		math.abs(rotation.RightVector.Y) * half.X + math.abs(rotation.UpVector.Y) * half.Y + math.abs(rotation.LookVector.Y) * half.Z,
		math.abs(rotation.RightVector.Z) * half.X + math.abs(rotation.UpVector.Z) * half.Y + math.abs(rotation.LookVector.Z) * half.Z
	)
	local origin = Vector3.new(stove.Position.X, stove.Position.Y - extent.Y, stove.Position.Z)
	local frame = CFrame.lookAlong(origin, back, UP)
	local backDistance = math.abs(back.X) * extent.X + math.abs(back.Z) * extent.Z
	local collision = map:FindFirstChild("Collision")
	assert(collision, "The map has no Collision model")
	local rayOrigin = frame:PointToWorldSpace(Vector3.new(WALL_SEARCH.Side, WALL_SEARCH.Height, 0))
	local best = math.huge
	for _, part in collision:GetDescendants() do
		if part:IsA("BasePart") then
			local hit = rayBox(part, rayOrigin, back)
			if hit and hit > 1 and hit < best then
				best = hit
			end
		end
	end
	assert(best >= WALL_SEARCH.Min and best <= WALL_SEARCH.Max, "No wall where the cord expects one: found " .. tostring(best))
	return { map = map, stove = stove, frame = frame, back = backDistance, wall = best }
end

local function knots(back: number, wall: number): { Knot }
	local surface = wall + FLESH_DEPTH
	local hug = surface - 1
	local function knot(r: number, y: number, b: number, onWall: number): Knot
		return { position = Vector3.new(r, y, -b), wall = onWall }
	end
	return {
		knot(0, ENTRY_HEIGHT, back - ENTRY_INSET, 0),
		knot(0, ENTRY_HEIGHT, back + 0.7, 0),
		knot(0.2, 1.45, back + 2.6, 0),
		knot(1.2, FLOOR_HEIGHT, 7, 0),
		knot(4.6, FLOOR_HEIGHT, 10.2, 0),
		knot(8.8, FLOOR_HEIGHT, 12.6, 0),
		knot(11.6, FLOOR_HEIGHT, 16.4, 0),
		knot(10.4, FLOOR_HEIGHT, 20.8, 0),
		knot(8.2, FLOOR_HEIGHT, 24.4, 0),
		knot(9.6, FLOOR_HEIGHT, 28, 0),
		knot(13.4, FLOOR_HEIGHT, 30.4, 0),
		knot(16.6, 1.3, hug - 0.9, 0.15),
		knot(18.3, 2.7, hug - 0.1, 0.7),
		knot(18.6, 5.6, hug + 0.05, 1),
		knot(18.7, 8.6, hug, 1),
		knot(19.6, 11.2, hug + 0.05, 1),
		knot(21.3, 13.3, hug + 0.5, 1),
		knot(22.4, 14.4, surface + 0.2, 1),
		knot(23, 15, surface + 2, 1),
	}
end

local function bodyRadius(s: number, length: number): number
	local radius = BODY_RADIUS + 0.28 * math.noise(s * 0.11, 4.2)
	radius = NECK_RADIUS + (radius - NECK_RADIUS) * smoothstep(2.2, 6.5, s)
	local collar = (s - COLLAR.At) / COLLAR.Width
	radius += COLLAR.Height * math.exp(-collar * collar)
	local flare = smoothstep(length - FLARE.Start, length - FLARE.End, s)
	return radius + FLARE.Height * flare * flare
end

local function skinRadius(s: number, theta: number, radius: number): number
	local wrinkle = 0.5 + 0.5 * math.cos(TAU * s / 2.6 + 2.8 * math.noise(s * 0.3, 9.1))
	local lump = math.noise(s * 0.42, math.cos(theta) * 1.3 + 11.3, math.sin(theta) * 1.3 - 5.7)
	local vein = 0
	for index, spec in VEINS do
		local center = spec.phase + spec.twist * s + 0.7 * math.sin(s * spec.wobble + index)
		local d = angleDiff(theta, center % TAU) / 0.3
		vein += spec.height * math.exp(-d * d)
	end
	return radius * (1 - 0.09 * wrinkle + 0.3 * lump) + vein
end

local function buildRings(back: number, wall: number): ({ Ring }, number, number, number)
	local points = knots(back, wall)
	local dense: { Vector3 } = {}
	local denseWall: { number } = {}
	local steps = 32
	for index = 1, #points - 1 do
		local p1 = points[index].position
		local p2 = points[index + 1].position
		local p0 = if index > 1 then points[index - 1].position else p1 + (p1 - p2)
		local p3 = if index + 2 <= #points then points[index + 2].position else p2 + (p2 - p1)
		local last = if index == #points - 1 then steps else steps - 1
		for step = 0, last do
			local t = step / steps
			table.insert(dense, catmull(p0, p1, p2, p3, t))
			table.insert(denseWall, points[index].wall + (points[index + 1].wall - points[index].wall) * t)
		end
	end
	local cumulative = { 0 }
	for index = 2, #dense do
		cumulative[index] = cumulative[index - 1] + (dense[index] - dense[index - 1]).Magnitude
	end
	local length = cumulative[#dense]
	local stations = math.round(length / STATION_SPACING) + 1
	local spacing = length / (stations - 1)
	local count = (stations - 1) * RINGS_PER_STATION + 1
	local rings: { Ring } = {}
	local cursor = 1
	for index = 0, count - 1 do
		local s = length * index / (count - 1)
		while cursor < #dense - 1 and cumulative[cursor + 1] < s do
			cursor += 1
		end
		local span = cumulative[cursor + 1] - cumulative[cursor]
		local t = if span > 1e-6 then (s - cumulative[cursor]) / span else 0
		table.insert(rings, {
			position = dense[cursor]:Lerp(dense[cursor + 1], t),
			tangent = UP,
			normal = UP,
			binormal = UP,
			out = UP,
			sway = UP,
			s = s,
			wall = denseWall[cursor] + (denseWall[cursor + 1] - denseWall[cursor]) * t,
			radius = bodyRadius(s, length),
			pin = smoothstep(1.5, 8, s) * (1 - smoothstep(length - 9, length - 2.5, s)),
		})
	end
	local normal: Vector3? = nil
	local lastOut = UP
	for index, ring in rings do
		local before = rings[math.max(index - 1, 1)].position
		local after = rings[math.min(index + 1, #rings)].position
		ring.tangent = (after - before).Unit
		local out = UP:Lerp(WALL_OUT, ring.wall)
		out -= ring.tangent * out:Dot(ring.tangent)
		if out.Magnitude < 0.05 then
			out = lastOut - ring.tangent * lastOut:Dot(ring.tangent)
		end
		ring.out = out.Unit
		lastOut = ring.out
		ring.sway = ring.tangent:Cross(ring.out).Unit
		local carried = normal or ring.out
		carried -= ring.tangent * carried:Dot(ring.tangent)
		ring.normal = carried.Unit
		normal = ring.normal
		ring.binormal = ring.tangent:Cross(ring.normal).Unit
		ring.pin *= 1 - 0.55 * ring.wall
	end
	return rings, length, stations, spacing
end

local function newGeometry(): Geometry
	return {
		positions = {},
		slots = {},
		weights = {},
		uvs = {},
		tris = {},
		triUvs = {},
		bones = {},
		rings = {},
		length = 0,
		stations = 0,
		spacing = 0,
		offset = Vector3.zero,
		size = Vector3.zero,
	}
end

local function addFace(geometry: Geometry, a: number, b: number, c: number, ua: number, ub: number, uc: number, outward: Vector3)
	local positions = geometry.positions
	local normal = (positions[b] - positions[a]):Cross(positions[c] - positions[a])
	if normal:Dot(outward) >= 0 then
		table.insert(geometry.tris, { a, b, c })
		table.insert(geometry.triUvs, { ua, ub, uc })
	else
		table.insert(geometry.tris, { a, c, b })
		table.insert(geometry.triUvs, { ua, uc, ub })
	end
end

type TubeRing = {
	center: Vector3,
	tangent: Vector3,
	normal: Vector3,
	binormal: Vector3,
	v: number,
	radiusAt: (number) -> number,
	weightsAt: (number) -> ({ number }, { number }),
}

local function addTube(geometry: Geometry, tube: { TubeRing }, segments: number, tip: Vector3?)
	local vertexBase = #geometry.positions
	local uvBase = #geometry.uvs
	for _, ring in tube do
		for j = 0, segments do
			local theta = j / segments * TAU
			if j < segments then
				local direction = ring.normal * math.cos(theta) + ring.binormal * math.sin(theta)
				table.insert(geometry.positions, ring.center + direction * ring.radiusAt(theta))
				local slots, weights = ring.weightsAt(theta)
				table.insert(geometry.slots, slots)
				table.insert(geometry.weights, weights)
			end
			table.insert(geometry.uvs, Vector2.new(j / segments, ring.v))
		end
	end
	local function vertex(i: number, j: number): number
		return vertexBase + (i - 1) * segments + (j % segments) + 1
	end
	local function uv(i: number, j: number): number
		return uvBase + (i - 1) * (segments + 1) + j + 1
	end
	for i = 1, #tube - 1 do
		for j = 0, segments - 1 do
			local a, b, c, d = vertex(i, j), vertex(i, j + 1), vertex(i + 1, j + 1), vertex(i + 1, j)
			local outward = geometry.positions[a] + geometry.positions[c] - tube[i].center - tube[i + 1].center
			addFace(geometry, a, b, c, uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), outward)
			addFace(geometry, a, c, d, uv(i, j), uv(i + 1, j + 1), uv(i + 1, j), outward)
		end
	end
	if tip then
		local last = tube[#tube]
		table.insert(geometry.positions, tip)
		local slots, weights = last.weightsAt(0)
		table.insert(geometry.slots, slots)
		table.insert(geometry.weights, weights)
		table.insert(geometry.uvs, Vector2.new(0.5, last.v + 0.05))
		local tipVertex = #geometry.positions
		local tipUv = #geometry.uvs
		for j = 0, segments - 1 do
			addFace(geometry, vertex(#tube, j), vertex(#tube, j + 1), tipVertex, uv(#tube, j), uv(#tube, j + 1), tipUv, last.tangent)
		end
	end
end

local function lobeWeights(station: number, theta: number, stations: number): ({ number }, { number })
	local i0 = math.clamp(math.floor(station), 0, stations - 2)
	local t = math.clamp(station - i0, 0, 1)
	local ts = t * t * (3 - 2 * t)
	local a = (theta % TAU) / (TAU / LOBES)
	local k0 = math.floor(a) % LOBES
	local k1 = (k0 + 1) % LOBES
	local w1 = math.sin((a - math.floor(a)) * math.pi / 2) ^ 2
	local w0 = 1 - w1
	return { i0 * LOBES + k0 + 1, i0 * LOBES + k1 + 1, (i0 + 1) * LOBES + k0 + 1, (i0 + 1) * LOBES + k1 + 1 },
		{ (1 - ts) * w0, (1 - ts) * w1, ts * w0, ts * w1 }
end

local function addCord(geometry: Geometry, rings: { Ring }, stations: number)
	for station = 0, stations - 1 do
		local ring = rings[station * RINGS_PER_STATION + 1]
		for lobe = 0, LOBES - 1 do
			local angle = lobe / LOBES * TAU
			local direction = ring.normal * math.cos(angle) + ring.binormal * math.sin(angle)
			table.insert(geometry.bones, {
				name = string.format("Cord_%02d_%d", station + 1, lobe + 1),
				position = ring.position + direction * ring.radius,
				attributes = if lobe == 0
					then { S = ring.s, Sway = ring.sway, Out = ring.out, Pin = ring.pin, Radius = ring.radius }
					else {},
			})
		end
	end
	local tube: { TubeRing } = {}
	for index, ring in rings do
		local station = (index - 1) / RINGS_PER_STATION
		table.insert(tube, {
			center = ring.position,
			tangent = ring.tangent,
			normal = ring.normal,
			binormal = ring.binormal,
			v = ring.s / UV_STUDS,
			radiusAt = function(theta: number): number
				return skinRadius(ring.s, theta, ring.radius)
			end,
			weightsAt = function(theta: number): ({ number }, { number })
				return lobeWeights(station, theta, stations)
			end,
		})
	end
	addTube(geometry, tube, SEGMENTS, nil)
end

local function addRoot(
	geometry: Geometry,
	name: string,
	anchor: number,
	center: Vector3,
	normal: Vector3,
	spec: { angle: number, length: number, radius: number },
	style: { Offset: number, Tip: number, Wiggle: number, Lift: number },
	seed: number
)
	local angle = math.rad(spec.angle)
	local direction = Vector3.new(math.cos(angle), math.sin(angle), 0)
	local side = normal:Cross(direction).Unit
	local base = center + direction * style.Offset
	local count = math.max(6, math.ceil(spec.length / 0.45))
	local segments = if spec.radius > 0.4 then 10 else 7
	local phase = seed * 2.39
	local centers: { Vector3 } = {}
	local radii: { number } = {}
	for index = 0, count do
		local t = index / count
		local radius = (spec.radius + (style.Tip - spec.radius) * t ^ 0.75) * (1 + 0.12 * math.sin(t * 9 + phase))
		local wiggle = style.Wiggle * math.sin(t * (4 + seed % 3) + phase) * t + style.Wiggle * 0.8 * math.cos(phase) * t * t
		centers[index + 1] = base + direction * (spec.length * t) + side * wiggle + normal * (radius * style.Lift)
		radii[index + 1] = radius
	end
	local middle = math.round(count * 0.55) + 1
	local midBone = #geometry.bones + 1
	table.insert(geometry.bones, { name = name .. "_1", position = centers[middle], attributes = { Sway = side, Reach = 0.45 } })
	table.insert(geometry.bones, { name = name .. "_2", position = centers[count + 1], attributes = { Sway = side, Reach = 1 } })
	local tube: { TubeRing } = {}
	for index = 1, count + 1 do
		local t = (index - 1) / count
		local tangent = (centers[math.min(index + 1, count + 1)] - centers[math.max(index - 1, 1)]).Unit
		local radius = radii[index]
		local slots, weights
		if t < 0.55 then
			local u = smoothstep(0, 0.55, t)
			slots, weights = { anchor, midBone, midBone + 1, anchor }, { 1 - u, u, 0, 0 }
		else
			local u = smoothstep(0.55, 1, t)
			slots, weights = { anchor, midBone, midBone + 1, anchor }, { 0, 1 - u, u, 0 }
		end
		table.insert(tube, {
			center = centers[index],
			tangent = tangent,
			normal = normal,
			binormal = tangent:Cross(normal).Unit,
			v = t * spec.length / UV_STUDS + seed * 0.37,
			radiusAt = function(_: number): number
				return radius
			end,
			weightsAt = function(_: number): ({ number }, { number })
				return slots, weights
			end,
		})
	end
	local last = tube[#tube]
	addTube(geometry, tube, segments, last.center + last.tangent * (radii[count + 1] * 1.6))
end

local function buildGeometry(back: number, wall: number): Geometry
	local geometry = newGeometry()
	local rings, length, stations, spacing = buildRings(back, wall)
	geometry.rings = rings
	geometry.length = length
	geometry.stations = stations
	geometry.spacing = spacing
	addCord(geometry, rings, stations)
	local surface = wall + FLESH_DEPTH
	local socket = rings[#rings].position
	for index = #rings, 1, -1 do
		if -rings[index].position.Z <= surface then
			socket = rings[index].position
			break
		end
	end
	socket = Vector3.new(socket.X, socket.Y, ROOT_PROUD - surface)
	table.insert(geometry.bones, { name = "Cord_Anchor", position = socket, attributes = {} })
	local anchor = #geometry.bones
	for index, spec in WALL_ROOTS do
		addRoot(geometry, string.format("Root_%02d", index), anchor, socket, WALL_OUT, spec, WALL_ROOT, index)
	end
	local stoveCenter = Vector3.new(0, ENTRY_HEIGHT, -(back + 0.03))
	for index, spec in STOVE_ROOTS do
		addRoot(geometry, string.format("Root_%02d", #WALL_ROOTS + index), anchor, stoveCenter, -WALL_OUT, spec, STOVE_ROOT, index + 20)
	end
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, p in geometry.positions do
		low = low:Min(p)
		high = high:Max(p)
	end
	local offset = (low + high) / 2
	for index, p in geometry.positions do
		geometry.positions[index] = p - offset
	end
	for _, bone in geometry.bones do
		bone.position -= offset
	end
	geometry.offset = offset
	geometry.size = high - low
	return geometry
end

local function toEditable(geometry: Geometry): EditableMesh
	local mesh = AssetService:CreateEditableMesh({ FixedSize = false })
	assert(mesh, "EditableMesh creation failed")
	local boneIds = {}
	for index, bone in geometry.bones do
		boneIds[index] = mesh:AddBone({ Name = bone.name, CFrame = CFrame.new(bone.position), Virtual = false })
	end
	local vertexIds = {}
	for index, p in geometry.positions do
		local id = mesh:AddVertex(p)
		vertexIds[index] = id
		local slots = geometry.slots[index]
		mesh:SetVertexBones(id, { boneIds[slots[1]], boneIds[slots[2]], boneIds[slots[3]], boneIds[slots[4]] })
		mesh:SetVertexBoneWeights(id, geometry.weights[index])
	end
	local uvIds = {}
	for index, uv in geometry.uvs do
		uvIds[index] = mesh:AddUV(uv)
	end
	for index, t in geometry.tris do
		local face = mesh:AddTriangle(vertexIds[t[1]], vertexIds[t[2]], vertexIds[t[3]])
		local u = geometry.triUvs[index]
		mesh:SetFaceUVs(face, { uvIds[u[1]], uvIds[u[2]], uvIds[u[3]] })
	end
	mesh:RemoveUnused()
	return mesh
end

local function findSkin(map: Instance): SurfaceAppearance?
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("SurfaceAppearance") and descendant.Name == "FleshSkin" then
			return descendant
		end
	end
	return nil
end

local function ringAt(geometry: Geometry, s: number): Ring
	local rings = geometry.rings
	local index = math.clamp(math.round(s / geometry.length * (#rings - 1)) + 1, 1, #rings)
	return rings[index]
end

local function assemble(geometry: Geometry, cord: MeshPart, site: Site, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	cord.Name = "Cord"
	cord.Size = geometry.size
	cord.CFrame = site.frame * CFrame.new(geometry.offset)
	cord.Material = Enum.Material.SmoothPlastic
	cord.Color = Color3.new(1, 1, 1)
	cord.Anchored = true
	cord.CanCollide = false
	cord.CanQuery = false
	cord.CanTouch = false
	cord.CastShadow = true
	cord:SetAttribute("Length", geometry.length)
	cord:SetAttribute("Stations", geometry.stations)
	cord:SetAttribute("StationSpacing", geometry.spacing)
	local skin = findSkin(site.map)
	if skin then
		local copy = skin:Clone()
		copy.Color = FLESH_TINT
		copy.Parent = cord
	else
		warn("FleshSkin SurfaceAppearance not found; the cord will be untextured")
		cord.Color = Color3.fromRGB(150, 70, 70)
	end
	for _, spec in geometry.bones do
		local bone = Instance.new("Bone")
		bone.Name = spec.name
		bone.CFrame = CFrame.new(spec.position)
		for key, value in spec.attributes do
			bone:SetAttribute(key, value)
		end
		bone.Parent = cord
	end
	for index = 1, GLOWS do
		local ring = ringAt(geometry, geometry.length * (index - 0.5) / GLOWS)
		local attachment = Instance.new("Attachment")
		attachment.Name = "Glow_" .. index
		attachment.Position = ring.position - geometry.offset + ring.out * (ring.radius + 1)
		attachment.Parent = cord
		local light = Instance.new("PointLight")
		light.Name = "Light"
		light.Color = GLOW_COLOR
		light.Brightness = GLOW.Brightness
		light.Range = GLOW.Range
		light.Shadows = false
		light.Parent = attachment
	end
	local mouth = ringAt(geometry, COLLAR.At + 0.6)
	local mouthAttachment = Instance.new("Attachment")
	mouthAttachment.Name = "Mouth"
	mouthAttachment.Position = mouth.position - geometry.offset
	mouthAttachment.Parent = cord
	local middle = ringAt(geometry, geometry.length * 0.45)
	local audio = Instance.new("Attachment")
	audio.Name = "PumpAudio"
	audio.Position = middle.position - geometry.offset
	audio.Parent = cord
	cord.Parent = model
	model.PrimaryPart = cord

	local collision = Instance.new("Model")
	collision.Name = "Collision"
	collision.Parent = model
	local rings = geometry.rings
	local index = 1
	while index + COLLISION.RingStep <= #rings do
		local a = rings[index]
		local b = rings[index + COLLISION.RingStep]
		if a.s >= COLLISION.StartAt and b.s <= geometry.length - COLLISION.EndBefore then
			local span = b.position - a.position
			local tangent = span.Unit
			local up = a.out - tangent * a.out:Dot(tangent)
			local diameter = (a.radius + b.radius) * COLLISION.RadiusScale
			local part = Instance.new("Part")
			part.Name = "CordCollision"
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(span.Magnitude + COLLISION.Overlap, diameter, diameter)
			part.CFrame = site.frame * CFrame.fromMatrix((a.position + b.position) / 2, tangent, up.Unit)
			part.Transparency = 1
			part.Anchored = true
			part.CanCollide = true
			part.CanTouch = false
			part.CanQuery = true
			part.CastShadow = false
			part.Material = Enum.Material.Salt
			part.Parent = collision
		end
		index += COLLISION.RingStep
	end

	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("BuildVersion", BUILD_VERSION)
	model.Parent = parent
	return model
end

local function cordFromAsset(): MeshPart
	assert(MESH_ID ~= "", "MESH_ID is empty: run the upload mode first")
	return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. MESH_ID), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
end

local function addContext(site: Site, model: Model)
	local center = site.frame.Position
	local context = Instance.new("Model")
	context.Name = "Context"
	context.Parent = model
	for _, name in { "FleshWalls", "FleshColumns", "EmbeddedTVs", STOVE_MODEL } do
		local source = site.map:FindFirstChild(name)
		if source then
			local list = if name == STOVE_MODEL then { source } else source:GetChildren()
			for _, child in list do
				local pivot = if child:IsA("PVInstance") then child:GetPivot().Position else nil
				if pivot and (Vector3.new(pivot.X, 0, pivot.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude <= PREVIEW_RADIUS then
					child:Clone().Parent = context
				end
			end
		end
	end
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(PREVIEW_RADIUS * 2, 1, PREVIEW_RADIUS * 2)
	floor.CFrame = CFrame.new(center.X, center.Y - 0.5, center.Z)
	floor.Material = Enum.Material.Salt
	floor.MaterialVariant = "Flesh_WetFolds_V9"
	floor.Parent = context
end

return function(mode: "preview" | "upload" | "apply", options: { [string]: any }?): string
	local opts = options or {}
	local site = findSite()
	local geometry = buildGeometry(site.back, site.wall)
	local report: { [string]: any } = {
		vertices = #geometry.positions,
		triangles = #geometry.tris,
		bones = #geometry.bones,
		length = geometry.length,
		stations = geometry.stations,
		spacing = geometry.spacing,
		wall = site.wall,
		back = site.back,
		size = tostring(geometry.size),
		offset = tostring(geometry.offset),
	}
	if mode == "upload" then
		local mesh = toEditable(geometry)
		local ok, result, assetId = pcall(function()
			return AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
				CreatorId = game.CreatorId,
				CreatorType = if game.CreatorType == Enum.CreatorType.Group
					then Enum.AssetCreatorType.Group
					else Enum.AssetCreatorType.User,
				Name = "FleshCord_V14",
				Description = "Flesh power cord from the Flesh World stove to the wall, with Cord_* lobe bones and Root_* tendril bones.",
			})
		end)
		mesh:Destroy()
		report.ok = ok
		report.result = tostring(result)
		report.assetId = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else nil
		return HttpService:JSONEncode(report)
	end
	if mode == "preview" then
		local cord = if MESH_ID ~= "" and not opts.editable
			then cordFromAsset()
			else AssetService:CreateMeshPartAsync(Content.fromObject(toEditable(geometry)))
		local old = ServerStorage:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local model = assemble(geometry, cord, site, ServerStorage)
		model.Name = PREVIEW_NAME
		if opts.context ~= false then
			addContext(site, model)
		end
		report.parent = model:GetFullName()
		return HttpService:JSONEncode(report)
	end
	local old = site.map:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	local cord = cordFromAsset()
	local model = assemble(geometry, cord, site, site.map)
	CollectionService:AddTag(cord, TAG)
	site.map:SetAttribute("FleshCordMesh", MESH_ID)
	report.parent = model:GetFullName()
	report.pivot = tostring(model:GetPivot().Position)
	return HttpService:JSONEncode(report)
end
