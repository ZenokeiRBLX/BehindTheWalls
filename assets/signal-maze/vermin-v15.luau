local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local MESH_ID = "122629479736435"
local BUILD_VERSION = 15
local ASSET_ROOT = "Assets"
local ASSET_FOLDER = "Vermin"
local RAT_NAME = "FleshRat"
local PREVIEW_NAME = "Vermin_Preview"
local HABITAT_TAG = "VerminHabitat"
local MOOD_NAME = "MoodFX"
local RAT_TINT = Color3.fromRGB(226, 150, 146)
local FLAKE_TEXTURE = "rbxassetid://106712121012074"

local TAU = 2 * math.pi
local BODY_SEGMENTS = 16
local TAIL_SEGMENTS = 8
local LEG_SEGMENTS = 7
local BODY_STEP = 0.065
local TAIL = { Start = 1.02, Length = 2.25, Rings = 40, Radius = 0.125, Tip = 0.016, Height = 0.455, Droop = 0.17 }
local TAIL_BONES = 6
local TAIL_BONE_START = 1.06
local TAIL_BONE_STEP = 0.37
local EYE = { Position = Vector3.new(0.158, 0.578, -0.86), Radius = 0.056, Color = Color3.new(0.03, 0.018, 0.018) }
local EAR = { Base = Vector3.new(0.165, 0.655, -0.6), Radius = 0.19, Cup = 0.055, Points = 10 }

local BODY = {
	{ z = -1.44, w = 0.026, h = 0.026, y = 0.385 },
	{ z = -1.38, w = 0.052, h = 0.05, y = 0.39 },
	{ z = -1.26, w = 0.082, h = 0.082, y = 0.4 },
	{ z = -1.12, w = 0.112, h = 0.112, y = 0.415 },
	{ z = -0.97, w = 0.15, h = 0.148, y = 0.44 },
	{ z = -0.83, w = 0.19, h = 0.19, y = 0.47 },
	{ z = -0.69, w = 0.222, h = 0.222, y = 0.495 },
	{ z = -0.56, w = 0.232, h = 0.232, y = 0.505 },
	{ z = -0.42, w = 0.218, h = 0.222, y = 0.505 },
	{ z = -0.26, w = 0.295, h = 0.3, y = 0.522 },
	{ z = -0.08, w = 0.365, h = 0.37, y = 0.555 },
	{ z = 0.12, w = 0.4, h = 0.41, y = 0.59 },
	{ z = 0.34, w = 0.425, h = 0.435, y = 0.61 },
	{ z = 0.56, w = 0.43, h = 0.43, y = 0.6 },
	{ z = 0.74, w = 0.39, h = 0.39, y = 0.57 },
	{ z = 0.9, w = 0.3, h = 0.3, y = 0.52 },
	{ z = 1.02, w = 0.19, h = 0.19, y = 0.47 },
	{ z = 1.12, w = 0.11, h = 0.105, y = 0.445 },
}

local SPINE = {
	{ name = "Head", z = -0.62 },
	{ name = "Neck", z = -0.42 },
	{ name = "Chest", z = -0.12 },
	{ name = "Spine", z = 0.24 },
	{ name = "Root", z = 0.62 },
}

local FRONT_LEG = {
	{ position = Vector3.new(0.2, 0.42, -0.24), radius = 0.115, bone = 1 },
	{ position = Vector3.new(0.235, 0.25, -0.22), radius = 0.085, bone = 1 },
	{ position = Vector3.new(0.245, 0.105, -0.26), radius = 0.06, bone = 1.5 },
	{ position = Vector3.new(0.25, 0.04, -0.33), radius = 0.05, bone = 2 },
	{ position = Vector3.new(0.255, 0.024, -0.44), radius = 0.03, bone = 2 },
}
local FRONT_TIP = Vector3.new(0.255, 0.018, -0.49)
local HIND_LEG = {
	{ position = Vector3.new(0.265, 0.48, 0.6), radius = 0.175, bone = 1 },
	{ position = Vector3.new(0.335, 0.27, 0.45), radius = 0.12, bone = 1 },
	{ position = Vector3.new(0.34, 0.135, 0.66), radius = 0.066, bone = 1.5 },
	{ position = Vector3.new(0.34, 0.045, 0.55), radius = 0.052, bone = 2 },
	{ position = Vector3.new(0.345, 0.026, 0.35), radius = 0.033, bone = 2 },
}
local HIND_TIP = Vector3.new(0.345, 0.018, 0.29)

local SOUNDS = {
	Rat_Squeak_1 = { id = "rbxassetid://9118058248", volume = 0.5, min = 5, max = 55 },
	Rat_Squeak_2 = { id = "rbxassetid://9118055004", volume = 0.5, min = 5, max = 55 },
	Rat_Squeak_3 = { id = "rbxassetid://9118058682", volume = 0.5, min = 5, max = 55 },
	Rat_Squeak_4 = { id = "rbxassetid://9118058012", volume = 0.5, min = 5, max = 55 },
	Rat_Splash_1 = { id = "rbxassetid://9117947034", volume = 0.45, min = 5, max = 50 },
	Rat_Splash_2 = { id = "rbxassetid://9117946651", volume = 0.45, min = 5, max = 50 },
	Rat_Splash_3 = { id = "rbxassetid://9117948326", volume = 0.45, min = 5, max = 50 },
	Fly_Buzz = { id = "rbxassetid://9114505206", volume = 0.55, min = 2.5, max = 34, looped = true },
	Fly_Pass_1 = { id = "rbxassetid://9114505208", volume = 0.6, min = 1.5, max = 22 },
	Fly_Pass_2 = { id = "rbxassetid://9114869925", volume = 0.6, min = 1.5, max = 22 },
	Fly_Pass_3 = { id = "rbxassetid://9114869907", volume = 0.6, min = 1.5, max = 22 },
}

local MIST = {
	Rate = 0.3,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.91),
		NumberSequenceKeypoint.new(0.75, 0.93),
		NumberSequenceKeypoint.new(1, 1),
	}),
}

local FLAKES = {
	Name = "Flakes",
	OldName = "Motes",
	Rate = 0.5,
	Lifetime = NumberRange.new(9, 14),
	Speed = NumberRange.new(0.1, 0.35),
	Acceleration = Vector3.new(0, -0.03, 0),
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-40, 40),
	Color = Color3.fromRGB(238, 208, 198),
	Brightness = 1.5,
	Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2, 0.1),
		NumberSequenceKeypoint.new(1, 0.24, 0.1),
	}),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.42),
		NumberSequenceKeypoint.new(0.8, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Framerate = NumberRange.new(9, 20),
}

type BoneSpec = { name: string, position: Vector3, parent: number? }
type Geometry = {
	positions: { Vector3 },
	slots: { { number } },
	weights: { { number } },
	colors: { Color3 },
	uvs: { Vector2 },
	tris: { { number } },
	triUvs: { { number } },
	bones: { BoneSpec },
	boneIndex: { [string]: number },
	offset: Vector3,
	size: Vector3,
}
type Ring = {
	center: Vector3,
	v: number,
	pointAt: (number) -> Vector3,
	colorAt: (number) -> Color3,
	slots: { number },
	weights: { number },
}
type LegRing = { position: Vector3, radius: number, bone: number }

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function catmull(p0: number, p1: number, p2: number, p3: number, t: number): number
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

local function shade(color: Color3, amount: number): Color3
	return Color3.new(
		math.clamp(color.R * amount, 0, 1),
		math.clamp(color.G * amount, 0, 1),
		math.clamp(color.B * amount, 0, 1)
	)
end

local function newGeometry(): Geometry
	return {
		positions = {},
		slots = {},
		weights = {},
		colors = {},
		uvs = {},
		tris = {},
		triUvs = {},
		bones = {},
		boneIndex = {},
		offset = Vector3.zero,
		size = Vector3.zero,
	}
end

local function addBone(geometry: Geometry, name: string, position: Vector3, parent: string?): number
	local index = #geometry.bones + 1
	geometry.bones[index] = { name = name, position = position, parent = if parent then geometry.boneIndex[parent] else nil }
	geometry.boneIndex[name] = index
	return index
end

local function addVertex(geometry: Geometry, position: Vector3, slots: { number }, weights: { number }, color: Color3): number
	local index = #geometry.positions + 1
	geometry.positions[index] = position
	geometry.slots[index] = slots
	geometry.weights[index] = weights
	geometry.colors[index] = color
	return index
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

local function addTube(geometry: Geometry, rings: { Ring }, segments: number, startTip: Vector3?, endTip: Vector3?)
	local vertexBase = #geometry.positions
	local uvBase = #geometry.uvs
	for _, ring in rings do
		for j = 0, segments do
			local theta = j / segments * TAU
			if j < segments then
				addVertex(geometry, ring.pointAt(theta), ring.slots, ring.weights, ring.colorAt(theta))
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
	for i = 1, #rings - 1 do
		for j = 0, segments - 1 do
			local a, b, c, d = vertex(i, j), vertex(i, j + 1), vertex(i + 1, j + 1), vertex(i + 1, j)
			local outward = geometry.positions[a] + geometry.positions[c] - rings[i].center - rings[i + 1].center
			addFace(geometry, a, b, c, uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), outward)
			addFace(geometry, a, c, d, uv(i, j), uv(i + 1, j + 1), uv(i + 1, j), outward)
		end
	end
	local function cap(tip: Vector3, index: number, away: Vector3, dv: number)
		local ring = rings[index]
		local tipVertex = addVertex(geometry, tip, ring.slots, ring.weights, ring.colorAt(0))
		table.insert(geometry.uvs, Vector2.new(0.5, ring.v + dv))
		local tipUv = #geometry.uvs
		for j = 0, segments - 1 do
			addFace(geometry, vertex(index, j), vertex(index, j + 1), tipVertex, uv(index, j), uv(index, j + 1), tipUv, away)
		end
	end
	if startTip then
		cap(startTip, 1, startTip - rings[1].center, -0.04)
	end
	if endTip then
		cap(endTip, #rings, endTip - rings[#rings].center, 0.04)
	end
end

local CHAIN_NAMES: { string } = {}
local CHAIN_BOUNDS: { number } = {}
for index, joint in SPINE do
	CHAIN_NAMES[index] = joint.name
	if index < #SPINE then
		CHAIN_BOUNDS[index] = joint.z
	end
end
for index = 1, TAIL_BONES do
	table.insert(CHAIN_NAMES, "Tail" .. index)
	table.insert(CHAIN_BOUNDS, TAIL_BONE_START + (index - 1) * TAIL_BONE_STEP)
end

local function chainWeights(geometry: Geometry, z: number): ({ number }, { number })
	local owner = 1
	for _, bound in CHAIN_BOUNDS do
		if z >= bound then
			owner += 1
		end
	end
	local function slot(index: number): number
		return geometry.boneIndex[CHAIN_NAMES[index]]
	end
	local low = if owner > 1 then CHAIN_BOUNDS[owner - 1] else -math.huge
	local high = if owner <= #CHAIN_BOUNDS then CHAIN_BOUNDS[owner] else math.huge
	local width = math.min(0.11, (high - low) * 0.4)
	if owner > 1 and z - low < width then
		local t = smoothstep(low - width, low + width, z)
		return { slot(owner - 1), slot(owner), slot(owner), slot(owner) }, { 1 - t, t, 0, 0 }
	end
	if owner <= #CHAIN_BOUNDS and high - z < width then
		local t = smoothstep(high - width, high + width, z)
		return { slot(owner), slot(owner + 1), slot(owner), slot(owner) }, { 1 - t, t, 0, 0 }
	end
	return { slot(owner), slot(owner), slot(owner), slot(owner) }, { 1, 0, 0, 0 }
end

local function bodyStation(z: number): (number, number, number)
	local index = 1
	for i = 1, #BODY - 1 do
		if z >= BODY[i].z then
			index = i
		end
	end
	local a = BODY[index]
	local b = BODY[index + 1]
	local before = BODY[math.max(index - 1, 1)]
	local after = BODY[math.min(index + 2, #BODY)]
	local t = math.clamp((z - a.z) / (b.z - a.z), 0, 1)
	return math.max(catmull(before.w, a.w, b.w, after.w, t), 0.02),
		math.max(catmull(before.h, a.h, b.h, after.h, t), 0.02),
		catmull(before.y, a.y, b.y, after.y, t)
end

local function bodyPoint(z: number, theta: number): Vector3
	local w, h, y = bodyStation(z)
	local sin, cos = math.sin(theta), math.cos(theta)
	local torso = smoothstep(-0.5, -0.15, z) * (1 - smoothstep(0.85, 1.05, z))
	local lump = 1 + 0.085 * torso * math.noise(z * 2.3 + 4.1, sin * 1.9 + 7.3, cos * 1.9 - 2.6)
	local height = h * (if cos < 0 then 0.9 else 1)
	local x = w * sin * lump
	local up = height * cos * lump
	local ridge = math.max(cos, 0) ^ 12
	up += 0.035 * torso * ridge * (0.55 + 0.45 * math.cos(z * 15.5))
	local ribs = smoothstep(-0.15, 0.05, z) * (1 - smoothstep(0.35, 0.55, z))
	x += 0.016 * ribs * sin * math.abs(sin) * math.cos(z * 27)
	local haunch = math.exp(-((z - 0.6) / 0.2) ^ 2)
	local shoulder = math.exp(-((z + 0.22) / 0.14) ^ 2)
	local low = smoothstep(0.55, -0.35, cos)
	x += sin * math.abs(sin) * low * (0.055 * haunch + 0.03 * shoulder)
	local brow = math.exp(-((z + 0.78) / 0.09) ^ 2)
	up += 0.02 * brow * math.max(cos, 0) ^ 3
	return Vector3.new(x, y + up, z)
end

local function bodyColor(z: number, theta: number): Color3
	local cos = math.cos(theta)
	local blotch = math.noise(z * 1.7 + 9.2, math.sin(theta) * 1.4 + 3.3, cos * 1.4 + 5.1)
	local raw = smoothstep(0.08, 0.42, blotch)
	local base = Color3.new(1, 0.94, 0.93):Lerp(Color3.new(0.93, 0.84, 0.83), 0.5 + 0.5 * cos)
	local color = base:Lerp(Color3.new(0.74, 0.5, 0.5), raw * 0.75)
	local snout = 1 - smoothstep(-1.44, -1.24, z)
	return color:Lerp(Color3.new(0.55, 0.34, 0.34), snout * 0.8)
end

local function addBody(geometry: Geometry)
	local rings: { Ring } = {}
	local v = 0
	local previous: number? = nil
	for index = 1, #BODY - 1 do
		local a = BODY[index]
		local b = BODY[index + 1]
		local steps = math.max(1, math.ceil((b.z - a.z) / BODY_STEP))
		local last = if index == #BODY - 1 then steps else steps - 1
		for step = 0, last do
			local z = a.z + (b.z - a.z) * step / steps
			local w, h, y = bodyStation(z)
			if previous then
				v += (z - previous) / (TAU * math.max((w + h) / 2, 0.14))
			end
			previous = z
			local slots, weights = chainWeights(geometry, z)
			table.insert(rings, {
				center = Vector3.new(0, y, z),
				v = v,
				pointAt = function(theta: number): Vector3
					return bodyPoint(z, theta)
				end,
				colorAt = function(theta: number): Color3
					return bodyColor(z, theta)
				end,
				slots = slots,
				weights = weights,
			})
		end
	end
	local first = BODY[1]
	local final = BODY[#BODY]
	addTube(geometry, rings, BODY_SEGMENTS, Vector3.new(0, first.y - 0.005, first.z - 0.035), Vector3.new(0, final.y, final.z + 0.05))
end

local function tailCenter(t: number): Vector3
	return Vector3.new(0, TAIL.Height - TAIL.Droop * t ^ 1.4, TAIL.Start + TAIL.Length * t)
end

local function addTail(geometry: Geometry)
	local rings: { Ring } = {}
	local v = 0.37
	local color = Color3.new(1, 0.86, 0.84)
	for index = 0, TAIL.Rings do
		local t = index / TAIL.Rings
		local center = tailCenter(t)
		local radius = (TAIL.Radius + (TAIL.Tip - TAIL.Radius) * t ^ 0.7) * (1 + 0.07 * math.cos(index * TAU / 4))
		if index > 0 then
			v += (TAIL.Length / TAIL.Rings) / (TAU * math.max(radius, 0.05))
		end
		local slots, weights = chainWeights(geometry, center.Z)
		local tint = shade(color, 1 - 0.18 * (0.5 + 0.5 * math.cos(index * TAU / 4)))
		table.insert(rings, {
			center = center,
			v = v,
			pointAt = function(theta: number): Vector3
				return center + Vector3.new(math.sin(theta), math.cos(theta), 0) * radius
			end,
			colorAt = function(_: number): Color3
				return tint
			end,
			slots = slots,
			weights = weights,
		})
	end
	addTube(geometry, rings, TAIL_SEGMENTS, nil, tailCenter(1) + Vector3.new(0, 0, 0.05))
end

local function addLeg(geometry: Geometry, spec: { LegRing }, tip: Vector3, side: number, upper: string, lower: string)
	local function mirrored(p: Vector3): Vector3
		return Vector3.new(p.X * side, p.Y, p.Z)
	end
	local upperSlot = geometry.boneIndex[upper]
	local lowerSlot = geometry.boneIndex[lower]
	local rings: { Ring } = {}
	local v = 0.11 * (side + 2)
	local color = Color3.new(1, 0.88, 0.86)
	for index, entry in spec do
		local center = mirrored(entry.position)
		local before = mirrored(spec[math.max(index - 1, 1)].position)
		local after = if index < #spec then mirrored(spec[index + 1].position) else mirrored(tip)
		local tangent = (after - before).Unit
		local normal = Vector3.xAxis - tangent * tangent.X
		normal = normal.Unit
		local binormal = tangent:Cross(normal).Unit
		local radius = entry.radius
		if index > 1 then
			v += (center - before).Magnitude / (TAU * math.max(radius, 0.05))
		end
		local blend = math.clamp(entry.bone - 1, 0, 1)
		local flat = if entry.bone >= 2 then 0.62 else 1
		table.insert(rings, {
			center = center,
			v = v,
			pointAt = function(theta: number): Vector3
				local offset = normal * math.cos(theta) * radius + binormal * math.sin(theta) * radius
				return center + Vector3.new(offset.X, offset.Y * flat, offset.Z)
			end,
			colorAt = function(_: number): Color3
				return shade(color, 1 - 0.12 * blend)
			end,
			slots = { upperSlot, lowerSlot, upperSlot, upperSlot },
			weights = { 1 - blend, blend, 0, 0 },
		})
	end
	addTube(geometry, rings, LEG_SEGMENTS, nil, mirrored(tip))
end

local function addEye(geometry: Geometry, side: number)
	local head = geometry.boneIndex.Head
	local center = Vector3.new(EYE.Position.X * side, EYE.Position.Y, EYE.Position.Z)
	local axis = Vector3.new(side * 0.8, 0.45, -0.4).Unit
	local normal = axis:Cross(Vector3.yAxis).Unit
	local binormal = axis:Cross(normal).Unit
	local rings: { Ring } = {}
	local latitudes = 4
	for index = 1, latitudes do
		local angle = -math.pi / 2 + math.pi * index / (latitudes + 1)
		local ringCenter = center + axis * (math.sin(angle) * EYE.Radius)
		local radius = math.cos(angle) * EYE.Radius
		table.insert(rings, {
			center = ringCenter,
			v = 0.9 + index * 0.01,
			pointAt = function(theta: number): Vector3
				return ringCenter + (normal * math.cos(theta) + binormal * math.sin(theta)) * radius
			end,
			colorAt = function(_: number): Color3
				return EYE.Color
			end,
			slots = { head, head, head, head },
			weights = { 1, 0, 0, 0 },
		})
	end
	addTube(geometry, rings, 8, center - axis * EYE.Radius, center + axis * EYE.Radius)
end

local function addEar(geometry: Geometry, side: number)
	local head = geometry.boneIndex.Head
	local slots = { head, head, head, head }
	local weights = { 1, 0, 0, 0 }
	local facing = Vector3.new(side * 0.62, 0.12, -0.78).Unit
	local up = Vector3.new(side * 0.42, 1, 0.3)
	up = (up - facing * up:Dot(facing)).Unit
	local across = up:Cross(facing).Unit
	local base = Vector3.new(EAR.Base.X * side, EAR.Base.Y, EAR.Base.Z)
	local center = base + up * EAR.Radius * 0.92
	local inner = Color3.new(1, 0.8, 0.78)
	for _, face in { 1, -1 } do
		local middle = addVertex(geometry, center - facing * EAR.Cup, slots, weights, inner)
		table.insert(geometry.uvs, Vector2.new(0.5, 0.5))
		local middleUv = #geometry.uvs
		local rim: { number } = {}
		local rimUv: { number } = {}
		for index = 0, EAR.Points - 1 do
			local angle = index / EAR.Points * TAU
			local torn = 0.82 + 0.3 * math.noise(index * 1.37 + side * 5.1, 2.7)
			local radius = EAR.Radius * torn
			local point = center + across * (math.cos(angle) * radius * 0.82) + up * (math.sin(angle) * radius)
			rim[index + 1] = addVertex(geometry, point, slots, weights, shade(inner, 0.9))
			table.insert(geometry.uvs, Vector2.new(0.5 + 0.4 * math.cos(angle), 0.5 + 0.4 * math.sin(angle)))
			rimUv[index + 1] = #geometry.uvs
		end
		for index = 1, EAR.Points do
			local following = index % EAR.Points + 1
			addFace(geometry, middle, rim[index], rim[following], middleUv, rimUv[index], rimUv[following], facing * face)
		end
	end
end

local function buildGeometry(): Geometry
	local geometry = newGeometry()
	local function spineY(z: number): number
		local _, _, y = bodyStation(z)
		return y
	end
	addBone(geometry, "Root", Vector3.new(0, spineY(0.62), 0.62), nil)
	addBone(geometry, "Spine", Vector3.new(0, spineY(0.24), 0.24), "Root")
	addBone(geometry, "Chest", Vector3.new(0, spineY(-0.12), -0.12), "Spine")
	addBone(geometry, "Neck", Vector3.new(0, spineY(-0.42), -0.42), "Chest")
	addBone(geometry, "Head", Vector3.new(0, spineY(-0.62), -0.62), "Neck")
	for index = 1, TAIL_BONES do
		local z = TAIL_BONE_START + (index - 1) * TAIL_BONE_STEP
		local center = tailCenter((z - TAIL.Start) / TAIL.Length)
		addBone(geometry, "Tail" .. index, Vector3.new(0, center.Y, z), if index == 1 then "Root" else "Tail" .. (index - 1))
	end
	for _, side in { { key = "L", sign = -1 }, { key = "R", sign = 1 } } do
		local function at(p: Vector3): Vector3
			return Vector3.new(p.X * side.sign, p.Y, p.Z)
		end
		addBone(geometry, "F" .. side.key .. "1", at(FRONT_LEG[1].position), "Chest")
		addBone(geometry, "F" .. side.key .. "2", at(FRONT_LEG[3].position), "F" .. side.key .. "1")
		addBone(geometry, "B" .. side.key .. "1", at(HIND_LEG[1].position), "Root")
		addBone(geometry, "B" .. side.key .. "2", at(HIND_LEG[3].position), "B" .. side.key .. "1")
	end
	addBody(geometry)
	addTail(geometry)
	for _, side in { { key = "L", sign = -1 }, { key = "R", sign = 1 } } do
		addLeg(geometry, FRONT_LEG, FRONT_TIP, side.sign, "F" .. side.key .. "1", "F" .. side.key .. "2")
		addLeg(geometry, HIND_LEG, HIND_TIP, side.sign, "B" .. side.key .. "1", "B" .. side.key .. "2")
		addEye(geometry, side.sign)
		addEar(geometry, side.sign)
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
		boneIds[index] = mesh:AddBone({
			Name = bone.name,
			CFrame = CFrame.new(bone.position),
			Virtual = false,
			ParentId = if bone.parent then boneIds[bone.parent] else nil,
		})
	end
	local vertexIds = {}
	local colorIds = {}
	for index, p in geometry.positions do
		local id = mesh:AddVertex(p)
		vertexIds[index] = id
		local slots = geometry.slots[index]
		mesh:SetVertexBones(id, { boneIds[slots[1]], boneIds[slots[2]], boneIds[slots[3]], boneIds[slots[4]] })
		mesh:SetVertexBoneWeights(id, geometry.weights[index])
		colorIds[index] = mesh:AddColor(geometry.colors[index], 1)
	end
	local uvIds = {}
	for index, uv in geometry.uvs do
		uvIds[index] = mesh:AddUV(uv)
	end
	for index, t in geometry.tris do
		local face = mesh:AddTriangle(vertexIds[t[1]], vertexIds[t[2]], vertexIds[t[3]])
		local u = geometry.triUvs[index]
		mesh:SetFaceUVs(face, { uvIds[u[1]], uvIds[u[2]], uvIds[u[3]] })
		mesh:SetFaceColors(face, { colorIds[t[1]], colorIds[t[2]], colorIds[t[3]] })
	end
	mesh:RemoveUnused()
	return mesh
end

local function findMap(): Instance
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = (maps and maps:FindFirstChild("SignalMaze")) or Workspace:FindFirstChild("SignalMaze")
	assert(map, "SignalMaze map not found")
	return map
end

local function findSkin(map: Instance): SurfaceAppearance?
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("SurfaceAppearance") and descendant.Name == "FleshSkin" then
			return descendant
		end
	end
	return nil
end

local function assemble(geometry: Geometry, rat: MeshPart, map: Instance): MeshPart
	rat.Name = RAT_NAME
	rat.Size = geometry.size
	rat.Material = Enum.Material.SmoothPlastic
	rat.Color = Color3.new(1, 1, 1)
	rat.Anchored = true
	rat.CanCollide = false
	rat.CanQuery = false
	rat.CanTouch = false
	rat.CastShadow = true
	rat.PivotOffset = CFrame.new(-geometry.offset)
	for _, child in rat:GetChildren() do
		if child:IsA("Bone") or child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	local skin = findSkin(map)
	if skin then
		local copy = skin:Clone()
		copy.Color = RAT_TINT
		copy.Parent = rat
	else
		warn("FleshSkin SurfaceAppearance not found; the rat will be untextured")
		rat.Color = Color3.fromRGB(170, 84, 84)
	end
	local instances: { Bone } = {}
	for index, spec in geometry.bones do
		local bone = Instance.new("Bone")
		bone.Name = spec.name
		local parent = if spec.parent then geometry.bones[spec.parent] else nil
		bone.CFrame = CFrame.new(spec.position - (if parent then parent.position else Vector3.zero))
		bone.Parent = if spec.parent then instances[spec.parent] else rat
		instances[index] = bone
	end
	rat:SetAttribute("CenterOffset", geometry.offset)
	rat:SetAttribute("Length", geometry.size.Z)
	rat:SetAttribute("BuildVersion", BUILD_VERSION)
	return rat
end

local function ratFromAsset(): MeshPart
	assert(MESH_ID ~= "", "MESH_ID is empty: run the upload mode first")
	return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. MESH_ID), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
end

local function ensureSounds(): number
	local count = 0
	for name, spec in SOUNDS do
		local sound = SoundService:FindFirstChild(name)
		if not (sound and sound:IsA("Sound")) then
			sound = Instance.new("Sound")
			sound.Name = name
			sound.Parent = SoundService
		end
		local s = sound :: Sound
		s.SoundId = spec.id
		s.Volume = spec.volume
		s.Looped = spec.looped == true
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = spec.min
		s.RollOffMaxDistance = spec.max
		count += 1
	end
	return count
end

local function retuneMood(map: Instance): (number, number)
	local mood = map:FindFirstChild(MOOD_NAME)
	assert(mood, "The map has no MoodFX model")
	local mist = 0
	local flakes = 0
	for _, volume in mood:GetChildren() do
		local emitter = volume:FindFirstChild("GroundMist")
		if emitter and emitter:IsA("ParticleEmitter") then
			emitter.Rate = MIST.Rate
			emitter.Transparency = MIST.Transparency
			mist += 1
		end
		local old = volume:FindFirstChild(FLAKES.OldName) or volume:FindFirstChild(FLAKES.Name)
		if old and old:IsA("ParticleEmitter") then
			old:Destroy()
			local flake = Instance.new("ParticleEmitter")
			flake.Name = FLAKES.Name
			flake.Texture = FLAKE_TEXTURE
			flake.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
			flake.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			flake.FlipbookFramerate = FLAKES.Framerate
			flake.FlipbookStartRandom = true
			flake.Rate = FLAKES.Rate
			flake.Lifetime = FLAKES.Lifetime
			flake.Speed = FLAKES.Speed
			flake.SpreadAngle = Vector2.new(180, 180)
			flake.Acceleration = FLAKES.Acceleration
			flake.Rotation = FLAKES.Rotation
			flake.RotSpeed = FLAKES.RotSpeed
			flake.Color = ColorSequence.new(FLAKES.Color)
			flake.Brightness = FLAKES.Brightness
			flake.Size = FLAKES.Size
			flake.Transparency = FLAKES.Transparency
			flake.LightEmission = 0
			flake.LightInfluence = 1
			flake.Parent = volume
			flakes += 1
		end
	end
	return mist, flakes
end

return function(mode: "preview" | "upload" | "apply", options: { [string]: any }?): string
	local opts = options or {}
	local geometry = buildGeometry()
	local report: { [string]: any } = {
		vertices = #geometry.positions,
		triangles = #geometry.tris,
		bones = #geometry.bones,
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
				Name = "FleshRat_V15",
				Description = "Flesh rat for the Flesh World, with a nested spine, tail and leg bone rig.",
			})
		end)
		mesh:Destroy()
		report.ok = ok
		report.result = tostring(result)
		report.assetId = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else nil
		return HttpService:JSONEncode(report)
	end
	local map = findMap()
	if mode == "preview" then
		local rat = if MESH_ID ~= "" and not opts.editable
			then ratFromAsset()
			else AssetService:CreateMeshPartAsync(Content.fromObject(toEditable(geometry)))
		local old = ServerStorage:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local model = Instance.new("Model")
		model.Name = PREVIEW_NAME
		assemble(geometry, rat, map).Parent = model
		model.PrimaryPart = rat
		model.Parent = ServerStorage
		report.parent = model:GetFullName()
		return HttpService:JSONEncode(report)
	end
	local assets = ReplicatedStorage:FindFirstChild(ASSET_ROOT)
	assert(assets, "ReplicatedStorage." .. ASSET_ROOT .. " not found")
	local folder = assets:FindFirstChild(ASSET_FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = ASSET_FOLDER
		folder.Parent = assets
	end
	local old = folder:FindFirstChild(RAT_NAME)
	if old then
		old:Destroy()
	end
	local rat = assemble(geometry, ratFromAsset(), map)
	rat.Parent = folder
	if opts.mood ~= false then
		report.mist, report.flakes = retuneMood(map)
	end
	report.sounds = ensureSounds()
	CollectionService:AddTag(map, HABITAT_TAG)
	map:SetAttribute("FleshRatMesh", MESH_ID)
	map:SetAttribute("BuildVersion", BUILD_VERSION)
	report.parent = rat:GetFullName()
	return HttpService:JSONEncode(report)
end
