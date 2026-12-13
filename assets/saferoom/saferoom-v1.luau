local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local BUILD_VERSION = 1
local SEED = 20261212
local MODEL_NAME = "Saferoom"
local BACKUP_NAME = "Saferoom_Original"
local DOOR_BACKUP_NAME = "Saferoom_DoorBackup"
local PREVIEW_NAME = "Saferoom_Preview"
local PREVIEW_FOLDER = "LumenPreview"
local PREVIEW_OFFSET = Vector3.new(0, 5200, 0)
local FURNISHINGS_NAME = "Furnishings"
local DOORS_NAME = "SaferoomDoors"
local MAP_NAME = "SignalMaze"
local TV_FOLDER = "EmbeddedTVs"
local ROOM_TAG = "Saferoom"
local SCREEN_TAG = "SaferoomScreen"
local DOOR_TAG = "SaferoomDoor"
local EXIT_TAG = "SaferoomExit"
local MONSTER_TV_TAG = "MonsterTV"
local FLESH_TAG = "SignalMazeFlesh"
local MESH_IDS = { Couch = "111795435085743", LampBase = "106104575677279", LampShade = "126731074013055" }
local FLESH_VARIANT = "Flesh_WetFolds_V9"
local FLESH_PART_COLOR = Color3.fromRGB(255, 215, 208)
local SOCKET_COLOR = Color3.fromRGB(214, 140, 136)
local COUCH_TINT = Color3.fromRGB(240, 206, 198)
local LAMP_TINT = Color3.fromRGB(255, 214, 190)
local SHADE_TINT = Color3.fromRGB(255, 226, 206)
local SHADE_EMISSIVE = { Strength = 5, Tint = Color3.fromRGB(255, 128, 78) }
local WOOD_COLOR = Color3.fromRGB(62, 41, 30)
local WOOD_DARK = Color3.fromRGB(40, 26, 20)
local BRASS_COLOR = Color3.fromRGB(140, 110, 62)
local IRON_COLOR = Color3.fromRGB(112, 110, 106)
local HANDLE_COLOR = Color3.fromRGB(150, 104, 62)
local HAMMER_SCALE = 1.4
local TILE = 4.5
local TAU = 2 * math.pi
local UP = Vector3.yAxis
local BACK = Vector3.new(0, 0, -1)

local TV_RATIO = Vector3.new(1, 42.84035873413086 / 50, 31.546161651611328 / 50)
local EYE_MESH = "rbxassetid://15266375179"
local EYE_TEXTURE = "rbxassetid://15266427873"
local EYE_CORRECTION = CFrame.Angles(0, math.pi, 0)
local FEMUR_MESH = "rbxassetid://16593126598"
local FEMUR_COLOR = Color3.fromRGB(168, 148, 112)
local STATIC_IMAGE = "rbxassetid://79102717337929"

local SCREEN = {
	Background = Color3.fromRGB(238, 241, 248),
	StaticColor = Color3.fromRGB(255, 255, 255),
	StaticTransparency = 0.35,
	Brightness = 3,
	PixelsPerStud = 60,
	RollColor = Color3.fromRGB(255, 255, 255),
	RollTransparency = 0.6,
	LightColor = Color3.fromRGB(222, 232, 255),
	LightBrightness = 1.4,
	LightRange = 22,
	LightAngle = 110,
}

local LAYOUT = {
	CouchBackGap = 0.25,
	CouchSink = 0.12,
	NightstandGap = 0.6,
	NightstandSize = Vector3.new(2.8, 2.9, 2.5),
	ExitDistance = 12.5,
	ExitWidth = 5,
	StandSize = Vector3.new(6.6, 2.15, 3.4),
	ArrivalDistance = 3.8,
	BrokenWidth = 4.4,
	BrokenInset = 3.6,
	BrokenTiltDegrees = 6,
	WallMargin = 0.08,
}

local EYES = {
	PerWall = 4,
	Ceiling = 3,
	Spacing = 2.6,
	CornerMargin = 3.4,
	FloorMargin = 2.4,
	CeilingMargin = 2.8,
	FurnitureMargin = 1.4,
	ClusterChance = 0.35,
	ClusterOffset = Vector2.new(5.2, 4.2),
	ClusterRadius = { 0.55, 0.9 },
	GlintMinRadius = 0.3,
	Sizes = { { 0.45, 1.8, 2.6 }, { 0.38, 2.8, 3.8 }, { 0.17, 4.4, 5.6 } },
	Embed = 0.28,
	Tries = 900,
}

local ROOM_LIGHT = {
	Brightness = 0.55,
	Range = 45,
	Color = Color3.fromRGB(255, 196, 182),
	Drop = 3.5,
}

local DOORS = {
	Count = 2,
	MaxGlassBottom = 3.2,
	StandOff = 3.5,
	Probe = 6,
	ProbeHeight = 2.5,
	Clearance = 1.3,
	MinEntryDistance = 70,
	MinStoveDistance = 50,
	Jitter = 18,
}

type BoneSpec = { name: string, position: Vector3, sigma: number }
type Geometry = {
	positions: { Vector3 },
	vertexBones: { { number } },
	uvs: { Vector2 },
	tris: { { number } },
	triUvs: { { number } },
	bones: { BoneSpec },
	boneIndex: { [string]: number },
}
type Shell = {
	center: Vector3,
	half: Vector3,
	exponent: number,
	rotation: CFrame?,
	n: number,
	bones: { string },
	noise: number,
	lumps: number,
	lumpHeight: number,
}
type Room = {
	model: Model,
	floor: BasePart,
	ceiling: BasePart,
	walls: { BasePart },
	frame: CFrame,
	floorY: number,
	ceilingY: number,
	right: number,
	left: number,
	back: number,
	front: number,
	wallSide: { [BasePart]: number },
}
type Box = { cframe: CFrame, size: Vector3 }

local FACES = {
	{ axis = Vector3.xAxis, u = -Vector3.zAxis, v = Vector3.yAxis },
	{ axis = -Vector3.xAxis, u = Vector3.zAxis, v = Vector3.yAxis },
	{ axis = Vector3.yAxis, u = Vector3.xAxis, v = -Vector3.zAxis },
	{ axis = -Vector3.yAxis, u = Vector3.xAxis, v = Vector3.zAxis },
	{ axis = Vector3.zAxis, u = Vector3.xAxis, v = Vector3.yAxis },
	{ axis = -Vector3.zAxis, u = -Vector3.xAxis, v = Vector3.yAxis },
}

local function newGeometry(): Geometry
	return { positions = {}, vertexBones = {}, uvs = {}, tris = {}, triUvs = {}, bones = {}, boneIndex = {} }
end

local function addBone(geometry: Geometry, name: string, position: Vector3, sigma: number)
	table.insert(geometry.bones, { name = name, position = position, sigma = sigma })
	geometry.boneIndex[name] = #geometry.bones
end

local function boneList(geometry: Geometry, names: { string }): { number }
	local list = {}
	for _, name in names do
		local index = geometry.boneIndex[name]
		assert(index, "unknown bone " .. name)
		table.insert(list, index)
	end
	return list
end

local function addVertex(geometry: Geometry, position: Vector3, bones: { number }): number
	table.insert(geometry.positions, position)
	table.insert(geometry.vertexBones, bones)
	return #geometry.positions
end

local function addUv(geometry: Geometry, uv: Vector2): number
	table.insert(geometry.uvs, uv)
	return #geometry.uvs
end

local function addTri(geometry: Geometry, a: number, b: number, c: number, ua: number, ub: number, uc: number)
	table.insert(geometry.tris, { a, b, c })
	table.insert(geometry.triUvs, { ua, ub, uc })
end

local function spow(x: number, e: number): number
	return math.sign(x) * math.abs(x) ^ e
end

local function randomUnit(rng: Random): Vector3
	local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
	return if v.Magnitude > 1e-3 then v.Unit else Vector3.xAxis
end

local function addShell(geometry: Geometry, shell: Shell, rng: Random)
	local n = shell.n
	local h = shell.half
	local e = shell.exponent
	local rotation = shell.rotation or CFrame.identity
	local bones = boneList(geometry, shell.bones)
	local waves = {}
	for _ = 1, 5 do
		table.insert(waves, {
			k = randomUnit(rng) * rng:NextNumber(1.4, 3.4),
			phase = rng:NextNumber(0, TAU),
			amp = shell.noise * rng:NextNumber(0.35, 1),
		})
	end
	local lumps = {}
	for _ = 1, shell.lumps do
		table.insert(lumps, {
			dir = randomUnit(rng),
			width = rng:NextNumber(0.15, 0.38),
			height = shell.lumpHeight * rng:NextNumber(-0.5, 1),
		})
	end
	local uvShift = Vector2.new(rng:NextNumber(0, TILE), rng:NextNumber(0, TILE))
	local shared: { [string]: number } = {}
	local locals: { [number]: Vector3 } = {}
	for _, face in FACES do
		local grid: { { number } } = {}
		local uvGrid: { { number } } = {}
		for i = 0, n do
			grid[i] = {}
			uvGrid[i] = {}
			for j = 0, n do
				local s = -1 + 2 * i / n
				local t = -1 + 2 * j / n
				local q = face.axis + face.u * s + face.v * t
				local key = ("%d,%d,%d"):format(math.round(q.X * n), math.round(q.Y * n), math.round(q.Z * n))
				local index = shared[key]
				if not index then
					local warped = Vector3.new(math.tan(q.X * math.pi / 4), math.tan(q.Y * math.pi / 4), math.tan(q.Z * math.pi / 4))
					local dir = warped.Unit
					local p = Vector3.new(h.X * spow(dir.X, e), h.Y * spow(dir.Y, e), h.Z * spow(dir.Z, e))
					local normal = Vector3.new(
						spow(dir.X, 2 - e) / h.X,
						spow(dir.Y, 2 - e) / h.Y,
						spow(dir.Z, 2 - e) / h.Z
					)
					normal = if normal.Magnitude > 1e-6 then normal.Unit else dir
					local displacement = 0
					for _, wave in waves do
						displacement += wave.amp * math.sin(wave.k:Dot(p) + wave.phase)
					end
					for _, lump in lumps do
						local a = 1 - dir:Dot(lump.dir)
						displacement += lump.height * math.exp(-a / (lump.width * lump.width) * 2)
					end
					local localPoint = p + normal * displacement
					local world = shell.center + rotation:VectorToWorldSpace(localPoint)
					index = addVertex(geometry, world, bones)
					shared[key] = index
					locals[index] = localPoint
				end
				grid[i][j] = index
				local lp = locals[index]
				uvGrid[i][j] = addUv(geometry, (Vector2.new(lp:Dot(face.u), lp:Dot(face.v)) + uvShift) / TILE)
			end
		end
		for i = 0, n - 1 do
			for j = 0, n - 1 do
				local a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]
				local ua, ub, uc, ud = uvGrid[i][j], uvGrid[i + 1][j], uvGrid[i + 1][j + 1], uvGrid[i][j + 1]
				addTri(geometry, a, b, c, ua, ub, uc)
				addTri(geometry, a, c, d, ua, uc, ud)
			end
		end
	end
end

local function couchGeometry(): Geometry
	local rng = Random.new(SEED + 1)
	local geometry = newGeometry()
	local columns = { -3.72, 0, 3.72 }
	addBone(geometry, "Couch_Base_L", Vector3.new(-3.8, 0.9, 0), 2.6)
	addBone(geometry, "Couch_Base_C", Vector3.new(0, 0.9, 0), 2.6)
	addBone(geometry, "Couch_Base_R", Vector3.new(3.8, 0.9, 0), 2.6)
	for index, x in columns do
		addBone(geometry, "Couch_Seat_" .. index, Vector3.new(x, 2.2, -0.5), 1.7)
		addBone(geometry, "Couch_Back_" .. index, Vector3.new(x, 3.6, 1.4), 1.6)
	end
	addBone(geometry, "Couch_Top_L", Vector3.new(-3.8, 4.8, 2.2), 2.2)
	addBone(geometry, "Couch_Top_C", Vector3.new(0, 4.8, 2.2), 2.2)
	addBone(geometry, "Couch_Top_R", Vector3.new(3.8, 4.8, 2.2), 2.2)
	addBone(geometry, "Couch_Arm_L", Vector3.new(-5.65, 2.6, 0.1), 1.7)
	addBone(geometry, "Couch_Arm_R", Vector3.new(5.65, 2.6, 0.1), 1.7)
	local base = { "Couch_Base_L", "Couch_Base_C", "Couch_Base_R" }
	addShell(geometry, {
		center = Vector3.new(0, 1.02, 0.15),
		half = Vector3.new(5.75, 1.02, 2.45),
		exponent = 0.32,
		n = 14,
		bones = base,
		noise = 0.05,
		lumps = 9,
		lumpHeight = 0.14,
	}, rng)
	addShell(geometry, {
		center = Vector3.new(0, 3.05, 2.2),
		half = Vector3.new(5.85, 2.3, 0.56),
		exponent = 0.34,
		n = 14,
		bones = { "Couch_Top_L", "Couch_Top_C", "Couch_Top_R", "Couch_Base_L", "Couch_Base_C", "Couch_Base_R" },
		noise = 0.05,
		lumps = 9,
		lumpHeight = 0.13,
	}, rng)
	for index, x in columns do
		addShell(geometry, {
			center = Vector3.new(x + rng:NextNumber(-0.06, 0.06), 2.05, -0.48),
			half = Vector3.new(1.88, 0.47, 1.98),
			exponent = 0.5,
			n = 11,
			bones = { "Couch_Seat_" .. index, "Couch_Base_L", "Couch_Base_C", "Couch_Base_R" },
			noise = 0.04,
			lumps = 6,
			lumpHeight = 0.1,
		}, rng)
		addShell(geometry, {
			center = Vector3.new(x, 3.55, 1.45),
			half = Vector3.new(1.84, 1.36, 0.62),
			exponent = 0.5,
			rotation = CFrame.Angles(math.rad(12), math.rad(rng:NextNumber(-3, 3)), 0),
			n = 11,
			bones = { "Couch_Back_" .. index, "Couch_Top_L", "Couch_Top_C", "Couch_Top_R" },
			noise = 0.04,
			lumps = 6,
			lumpHeight = 0.1,
		}, rng)
	end
	for _, side in { -1, 1 } do
		local arm = if side < 0 then "Couch_Arm_L" else "Couch_Arm_R"
		local baseBone = if side < 0 then "Couch_Base_L" else "Couch_Base_R"
		addShell(geometry, {
			center = Vector3.new(5.62 * side, 2.32, 0.12),
			half = Vector3.new(0.74, 1.22, 2.56),
			exponent = 0.42,
			n = 11,
			bones = { arm, baseBone },
			noise = 0.04,
			lumps = 6,
			lumpHeight = 0.11,
		}, rng)
		for _, depth in { -2.05, 2.15 } do
			addShell(geometry, {
				center = Vector3.new(5.1 * side, 0.16, depth),
				half = Vector3.new(rng:NextNumber(0.85, 1.15), 0.26, rng:NextNumber(0.75, 1)),
				exponent = 0.8,
				rotation = CFrame.Angles(0, rng:NextNumber(0, TAU), 0),
				n = 7,
				bones = { baseBone },
				noise = 0.03,
				lumps = 3,
				lumpHeight = 0.06,
			}, rng)
		end
	end
	return geometry
end

local SHADE = {
	Bottom = 2.12,
	Top = 3.32,
	BottomRadius = 0.98,
	TopRadius = 0.54,
	Thickness = 0.05,
	Segments = 40,
	Rings = 10,
}

local function addShade(geometry: Geometry, rng: Random)
	local s = SHADE.Segments
	local r = SHADE.Rings
	local bones = boneList(geometry, { "Lamp_Shade_1", "Lamp_Shade_2", "Lamp_Shade_3", "Lamp_Shade_4", "Lamp_Shade_Top" })
	local puckers = {}
	for _ = 1, 7 do
		table.insert(puckers, { angle = rng:NextNumber(0, TAU), y = rng:NextNumber(0.15, 0.85), size = rng:NextNumber(0.25, 0.5), depth = rng:NextNumber(-0.05, 0.07) })
	end
	local function radiusAt(theta: number, v: number): number
		local base = SHADE.BottomRadius + (SHADE.TopRadius - SHADE.BottomRadius) * v
		local pleat = 0.035 * math.sin(theta * 11 + v * 2.4) + 0.018 * math.sin(theta * 23 + 1.3)
		local pucker = 0
		for _, p in puckers do
			local da = math.abs(((theta - p.angle + math.pi) % TAU) - math.pi)
			local dv = v - p.y
			pucker += p.depth * math.exp(-(da * da + dv * dv * 4) / (p.size * p.size))
		end
		return base + pleat + pucker
	end
	local function heightAt(theta: number, v: number): number
		local y = SHADE.Bottom + (SHADE.Top - SHADE.Bottom) * v
		if v <= 0 then
			y += 0.05 * math.sin(theta * 7 + 0.4) + 0.025 * math.sin(theta * 13)
		elseif v >= 1 then
			y += 0.03 * math.sin(theta * 5 + 2.1)
		end
		return y
	end
	local outer, inner = {}, {}
	local outerUv, innerUv = {}, {}
	for k = 0, s do
		outer[k], inner[k], outerUv[k], innerUv[k] = {}, {}, {}, {}
		local theta = k / s * TAU
		local dir = Vector3.new(math.cos(theta), 0, math.sin(theta))
		for j = 0, r do
			local v = j / r
			local radius = radiusAt(theta, v)
			local y = heightAt(theta, v)
			if k < s then
				outer[k][j] = addVertex(geometry, dir * radius + Vector3.new(0, y, 0), bones)
				inner[k][j] = addVertex(geometry, dir * (radius - SHADE.Thickness) + Vector3.new(0, y, 0), bones)
			else
				outer[k][j] = outer[0][j]
				inner[k][j] = inner[0][j]
			end
			local u = theta * (SHADE.BottomRadius + SHADE.TopRadius) * 0.5 / TILE
			outerUv[k][j] = addUv(geometry, Vector2.new(u, y / TILE))
			innerUv[k][j] = addUv(geometry, Vector2.new(u + 0.37, y / TILE + 0.21))
		end
	end
	for k = 0, s - 1 do
		for j = 0, r - 1 do
			local a, b, c, d = outer[k][j], outer[k][j + 1], outer[k + 1][j + 1], outer[k + 1][j]
			local ua, ub, uc, ud = outerUv[k][j], outerUv[k][j + 1], outerUv[k + 1][j + 1], outerUv[k + 1][j]
			addTri(geometry, a, b, c, ua, ub, uc)
			addTri(geometry, a, c, d, ua, uc, ud)
			a, b, c, d = inner[k][j], inner[k][j + 1], inner[k + 1][j + 1], inner[k + 1][j]
			ua, ub, uc, ud = innerUv[k][j], innerUv[k][j + 1], innerUv[k + 1][j + 1], innerUv[k + 1][j]
			addTri(geometry, a, c, b, ua, uc, ub)
			addTri(geometry, a, d, c, ua, ud, uc)
		end
		local o0, o1, i0, i1 = outer[k][0], outer[k + 1][0], inner[k][0], inner[k + 1][0]
		local uo0, uo1, ui0, ui1 = outerUv[k][0], outerUv[k + 1][0], innerUv[k][0], innerUv[k + 1][0]
		addTri(geometry, o0, o1, i1, uo0, uo1, ui1)
		addTri(geometry, o0, i1, i0, uo0, ui1, ui0)
		o0, o1, i0, i1 = outer[k][r], outer[k + 1][r], inner[k][r], inner[k + 1][r]
		uo0, uo1, ui0, ui1 = outerUv[k][r], outerUv[k + 1][r], innerUv[k][r], innerUv[k + 1][r]
		addTri(geometry, o0, i1, o1, uo0, ui1, uo1)
		addTri(geometry, o0, i0, i1, uo0, ui0, ui1)
	end
end

local function lampGeometry(): Geometry
	local rng = Random.new(SEED + 2)
	local geometry = newGeometry()
	addBone(geometry, "Lamp_Base", Vector3.new(0, 0.25, 0), 0.7)
	addBone(geometry, "Lamp_Collar", Vector3.new(0, SHADE.Bottom + 0.12, 0), 0.35)
	addShell(geometry, {
		center = Vector3.new(0, 0.2, 0),
		half = Vector3.new(0.66, 0.32, 0.6),
		exponent = 0.75,
		n = 11,
		bones = { "Lamp_Base" },
		noise = 0.025,
		lumps = 6,
		lumpHeight = 0.07,
	}, rng)
	addShell(geometry, {
		center = Vector3.new(0.34, 0.14, 0.26),
		half = Vector3.new(0.3, 0.2, 0.27),
		exponent = 0.8,
		n = 7,
		bones = { "Lamp_Base" },
		noise = 0.02,
		lumps = 3,
		lumpHeight = 0.05,
	}, rng)
	addShell(geometry, {
		center = Vector3.new(-0.3, 0.12, -0.24),
		half = Vector3.new(0.27, 0.18, 0.24),
		exponent = 0.8,
		n = 7,
		bones = { "Lamp_Base" },
		noise = 0.02,
		lumps = 3,
		lumpHeight = 0.05,
	}, rng)
	addShell(geometry, {
		center = Vector3.new(0, 0.5, 0),
		half = Vector3.new(0.22, 0.24, 0.22),
		exponent = 0.85,
		n = 7,
		bones = { "Lamp_Base" },
		noise = 0.015,
		lumps = 3,
		lumpHeight = 0.03,
	}, rng)
	addShell(geometry, {
		center = Vector3.new(0, SHADE.Bottom + 0.08, 0),
		half = Vector3.new(0.2, 0.15, 0.2),
		exponent = 0.85,
		n = 7,
		bones = { "Lamp_Collar" },
		noise = 0.015,
		lumps = 3,
		lumpHeight = 0.03,
	}, rng)
	return geometry
end

local function shadeGeometry(): Geometry
	local rng = Random.new(SEED + 7)
	local geometry = newGeometry()
	for index = 1, 4 do
		local theta = (index - 1) / 4 * TAU
		addBone(geometry, "Lamp_Shade_" .. index, Vector3.new(math.cos(theta) * 0.78, (SHADE.Bottom + SHADE.Top) / 2, math.sin(theta) * 0.78), 0.75)
	end
	addBone(geometry, "Lamp_Shade_Top", Vector3.new(0, SHADE.Top, 0), 0.55)
	addShade(geometry, rng)
	return geometry
end

local function centered(geometry: Geometry): (Vector3, Vector3)
	local minV = Vector3.one * math.huge
	local maxV = -Vector3.one * math.huge
	for _, p in geometry.positions do
		minV = minV:Min(p)
		maxV = maxV:Max(p)
	end
	return (minV + maxV) / 2, maxV - minV
end

local function weightsFor(geometry: Geometry, allowed: { number }, p: Vector3): ({ number }, { number })
	local scored = {}
	for _, index in allowed do
		local bone = geometry.bones[index]
		local d = (p - bone.position).Magnitude / bone.sigma
		table.insert(scored, { index = index, w = math.exp(-d * d) })
	end
	table.sort(scored, function(a, b)
		return a.w > b.w
	end)
	local slots, weights = {}, {}
	local total = 0
	for k = 1, 4 do
		local entry = scored[k] or scored[1]
		slots[k] = entry.index
		weights[k] = if scored[k] then entry.w else 0
		total += weights[k]
	end
	if total < 1e-6 then
		return slots, { 1, 0, 0, 0 }
	end
	for k = 1, 4 do
		weights[k] /= total
	end
	return slots, weights
end

local function toEditable(geometry: Geometry): EditableMesh
	local center = centered(geometry)
	local mesh = AssetService:CreateEditableMesh({ FixedSize = false })
	assert(mesh, "EditableMesh creation failed")
	local boneIds = {}
	for index, bone in geometry.bones do
		boneIds[index] = mesh:AddBone({ Name = bone.name, CFrame = CFrame.new(bone.position - center), Virtual = false })
	end
	local vertexIds = {}
	for index, p in geometry.positions do
		local id = mesh:AddVertex(p - center)
		vertexIds[index] = id
		local slots, weights = weightsFor(geometry, geometry.vertexBones[index], p)
		mesh:SetVertexBones(id, { boneIds[slots[1]], boneIds[slots[2]], boneIds[slots[3]], boneIds[slots[4]] })
		mesh:SetVertexBoneWeights(id, weights)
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

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function newPart(name: string, props: { [string]: any }, parent: Instance, className: string?): BasePart
	local part = Instance.new(className or "Part") :: BasePart
	part.Name = name
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	quiet(part)
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

local function ellipsoid(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): BasePart
	local part = newPart(name, {
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = Enum.Material.Salt,
		MaterialVariant = FLESH_VARIANT,
		Reflectance = 0.06,
		CastShadow = false,
	}, parent)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function wood(name: string, size: Vector3, cframe: CFrame, parent: Instance, color: Color3?): BasePart
	return newPart(name, {
		Size = size,
		CFrame = cframe,
		Color = color or WOOD_COLOR,
		Material = Enum.Material.Wood,
	}, parent)
end

local function cylinder(name: string, length: number, diameter: number, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): BasePart
	return newPart(name, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(length, diameter, diameter),
		CFrame = cframe,
		Color = color,
		Material = material,
	}, parent)
end

local function collider(name: string, size: Vector3, cframe: CFrame, parent: Instance): BasePart
	local part = newPart(name, {
		Size = size,
		CFrame = cframe,
		Transparency = 1,
		CastShadow = false,
	}, parent)
	part.CanCollide = true
	part.CanQuery = true
	return part
end

local function meshProp(name: string, meshId: string, textureId: string?, parent: Instance): MeshPart
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Name = name
	if textureId then
		part.TextureID = textureId
	end
	part.Material = Enum.Material.SmoothPlastic
	quiet(part)
	part.Parent = parent
	return part
end

local function findSkin(room: Model): SurfaceAppearance?
	for _, descendant in room:GetDescendants() do
		if descendant:IsA("SurfaceAppearance") and descendant.Name == "FleshSkin" then
			return descendant
		end
	end
	return nil
end

local function skinnedPart(name: string, geometry: Geometry, meshId: string, parent: Instance, skin: SurfaceAppearance?, tint: Color3, emissive: { Strength: number, Tint: Color3 }?): (MeshPart, Vector3)
	local center = centered(geometry)
	local part
	if meshId ~= "" then
		part = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. meshId), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
		})
	else
		part = AssetService:CreateMeshPartAsync(Content.fromObject(toEditable(geometry)), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
		})
	end
	part.Name = name
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	quiet(part)
	if skin then
		local copy = skin:Clone()
		copy.Color = tint
		if emissive then
			copy.EmissiveMaskContent = Content.fromUri(copy.ColorMap)
			copy.EmissiveStrength = emissive.Strength
			copy.EmissiveTint = emissive.Tint
			copy:SetAttribute("BaseEmissive", emissive.Strength)
		end
		copy.Parent = part
	else
		part.Color = FLESH_PART_COLOR
		part.Material = Enum.Material.Salt
		part.MaterialVariant = FLESH_VARIANT
	end
	for _, bone in geometry.bones do
		local instance = Instance.new("Bone")
		instance.Name = bone.name
		instance.Position = bone.position - center
		instance:SetAttribute("Sigma", bone.sigma)
		instance.Parent = part
	end
	part.Parent = parent
	return part, center
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else Vector3.zero
end

local function fleshSurface(): any
	local scripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local client = scripts and scripts:FindFirstChild("Client")
	local modules = client and client:FindFirstChild("Modules")
	local module = modules and modules:FindFirstChild("FleshSurface")
	assert(module and module:IsA("ModuleScript"), "StarterPlayerScripts.Client.Modules.FleshSurface not found")
	return require(module :: any)
end

local function measure(model: Model, surface: any): Room
	local floor, ceiling
	local walls = {}
	for _, child in model:GetChildren() do
		if child:IsA("MeshPart") and surface.get(child) then
			if math.abs(child.CFrame.LookVector.Y) > 0.9 then
				if not floor or child.Position.Y < floor.Position.Y then
					if floor then
						ceiling = floor
					end
					floor = child
				else
					ceiling = child
				end
			else
				table.insert(walls, child)
			end
		end
	end
	assert(floor and ceiling and #walls == 4, "Saferoom needs a floor, a ceiling and four walls made of flesh wall meshes")
	local sum = Vector3.zero
	for _, wall in walls do
		sum += wall.Position
	end
	local center = Vector3.new(sum.X / 4, (floor.Position.Y + ceiling.Position.Y) / 2, sum.Z / 4)
	local wallSide = {}
	for _, part in { floor, ceiling, table.unpack(walls) } do
		wallSide[part] = surface.side(surface.get(part), center)
	end
	local function samples(part: BasePart, step: number): { Vector3 }
		local wall = surface.get(part)
		local extent = surface.extent(wall)
		local list = {}
		local x = -extent.X + 0.5
		while x <= extent.X - 0.5 do
			local y = -extent.Y + 0.5
			while y <= extent.Y - 0.5 do
				local position = surface.evaluate(wall, wallSide[part], Vector2.new(x, y), Vector2.new(1, 0), 1)
				table.insert(list, position)
				y += step
			end
			x += step
		end
		return list
	end
	local axisOf = {}
	for _, wall in walls do
		axisOf[wall] = flat(wall.Position - center)
	end
	local reach = {}
	for _, wall in walls do
		reach[wall] = (wall.Position - center):Dot(axisOf[wall])
	end
	local function inside(p: Vector3, margin: number): boolean
		for _, wall in walls do
			if (p - center):Dot(axisOf[wall]) > reach[wall] - margin then
				return false
			end
		end
		return true
	end
	local floorSum, floorCount = 0, 0
	for _, p in samples(floor, 1) do
		if inside(p, 6) then
			floorSum += p.Y
			floorCount += 1
		end
	end
	local floorY = floorSum / math.max(floorCount, 1)
	local ceilingY = math.huge
	for _, p in samples(ceiling, 1) do
		if inside(p, 6) then
			ceilingY = math.min(ceilingY, p.Y)
		end
	end
	local nearest = {}
	for _, wall in walls do
		local best = math.huge
		for _, p in samples(wall, 1) do
			if p.Y > floorY - 0.5 and p.Y < floorY + 12 then
				best = math.min(best, (p - center):Dot(axisOf[wall]))
			end
		end
		nearest[wall] = best
	end
	local frame = CFrame.lookAt(Vector3.new(center.X, floorY, center.Z), Vector3.new(center.X, floorY, center.Z) + BACK)
	local function distanceToward(direction: Vector3): number
		local best, bestDot = math.huge, -math.huge
		for _, wall in walls do
			local d = axisOf[wall]:Dot(direction)
			if d > bestDot then
				bestDot = d
				best = nearest[wall]
			end
		end
		return best
	end
	return {
		model = model,
		floor = floor,
		ceiling = ceiling,
		walls = walls,
		frame = frame,
		floorY = floorY,
		ceilingY = ceilingY,
		right = distanceToward(frame.RightVector),
		left = distanceToward(-frame.RightVector),
		back = distanceToward(frame.LookVector),
		front = distanceToward(-frame.LookVector),
		wallSide = wallSide,
	}
end

local function roomPoint(room: Room, x: number, y: number, depth: number): CFrame
	return room.frame * CFrame.new(x, y, -depth)
end

local function facingFront(cframe: CFrame): CFrame
	return cframe * CFrame.Angles(0, math.pi, 0)
end

local function mazeFloorMaterial(): Enum.Material
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(MAP_NAME)
	local floorModel = map and map:FindFirstChild("Floor")
	local part = floorModel and floorModel:FindFirstChildWhichIsA("BasePart", true)
	return if part then part.Material else Enum.Material.Salt
end

local function buildCollision(room: Room, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Collision"
	local width = room.left + room.right
	local depth = room.back + room.front
	local midX = (room.right - room.left) / 2
	local midD = (room.back - room.front) / 2
	local height = room.ceilingY - room.floorY
	local floor = collider("Floor", Vector3.new(width + 4, 2, depth + 4), roomPoint(room, midX, -1, midD), model)
	floor.Material = mazeFloorMaterial()
	collider("Ceiling", Vector3.new(width + 4, 2, depth + 4), roomPoint(room, midX, height + 1, midD), model)
	local margin = LAYOUT.WallMargin
	collider("Wall_Right", Vector3.new(2, height + 2, depth + 4), roomPoint(room, room.right - margin + 1, height / 2, midD), model)
	collider("Wall_Left", Vector3.new(2, height + 2, depth + 4), roomPoint(room, -room.left + margin - 1, height / 2, midD), model)
	collider("Wall_Back", Vector3.new(width + 4, height + 2, 2), roomPoint(room, midX, height / 2, room.back - margin + 1), model)
	collider("Wall_Front", Vector3.new(width + 4, height + 2, 2), roomPoint(room, midX, height / 2, -room.front + margin - 1), model)
	model.Parent = parent
	return model
end

local function buildCouch(room: Room, parent: Instance, skin: SurfaceAppearance?, collision: Instance): (Model, Box)
	local model = Instance.new("Model")
	model.Name = "Couch"
	local geometry = couchGeometry()
	local depth = room.back - LAYOUT.CouchBackGap - 2.75
	local frame = facingFront(roomPoint(room, 0, -LAYOUT.CouchSink, depth))
	local part, center = skinnedPart("Flesh", geometry, MESH_IDS.Couch, model, skin, COUCH_TINT)
	part.CFrame = frame * CFrame.new(center)
	part.CastShadow = true
	model.PrimaryPart = part
	local audio = Instance.new("Attachment")
	audio.Name = "CouchAudio"
	audio.Position = Vector3.new(0, 2.6 - center.Y, -center.Z)
	audio.Parent = part
	collider("Couch_Seat", Vector3.new(12.6, 2.4, 5.3), frame * CFrame.new(0, 1.2, 0.1), collision)
	collider("Couch_Back", Vector3.new(12.6, 5.3, 1.4), frame * CFrame.new(0, 2.65, 2.15), collision)
	model:SetAttribute("Breathing", true)
	model.Parent = parent
	return model, { cframe = frame * CFrame.new(0, 2.7, 0.15), size = Vector3.new(13, 5.6, 5.6) }
end

local function knob(name: string, cframe: CFrame, parent: Instance)
	local part = newPart(name, {
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.17, 0.17, 0.17),
		CFrame = cframe,
		Color = BRASS_COLOR,
		Material = Enum.Material.Metal,
		Reflectance = 0.15,
	}, parent)
	part.CastShadow = false
end

local function buildNightstand(room: Room, parent: Instance, collision: Instance): (Model, CFrame, Box)
	local model = Instance.new("Model")
	model.Name = "Nightstand"
	local size = LAYOUT.NightstandSize
	local x = 6.35 + LAYOUT.NightstandGap + size.X / 2
	local depth = room.back - 0.35 - size.Z / 2
	local frame = facingFront(roomPoint(room, x, 0, depth)) * CFrame.Angles(0, math.rad(-6), 0)
	local legHeight = 0.42
	local bodyHeight = size.Y - legHeight - 0.16
	for _, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		wood("Leg", Vector3.new(0.24, legHeight, 0.24), frame * CFrame.new(corner[1] * (size.X / 2 - 0.2), legHeight / 2, corner[2] * (size.Z / 2 - 0.2)), model, WOOD_DARK)
	end
	wood("Body", Vector3.new(size.X - 0.16, bodyHeight, size.Z - 0.16), frame * CFrame.new(0, legHeight + bodyHeight / 2, 0.02), model)
	local top = wood("Top", Vector3.new(size.X, 0.16, size.Z), frame * CFrame.new(0, size.Y - 0.08, 0), model, WOOD_DARK)
	local frontZ = -(size.Z / 2 - 0.08)
	local drawer = wood("Drawer", Vector3.new(size.X - 0.42, 0.78, 0.1), frame * CFrame.new(0, legHeight + bodyHeight - 0.52, frontZ - 0.3), model)
	wood("DrawerBox", Vector3.new(size.X - 0.5, 0.6, 0.36), frame * CFrame.new(0, legHeight + bodyHeight - 0.56, frontZ - 0.1), model, WOOD_DARK)
	knob("Knob", drawer.CFrame * CFrame.new(0, 0, -0.1), model)
	local door = wood("Door", Vector3.new(size.X - 0.42, bodyHeight - 1.18, 0.08), frame * CFrame.new(0, legHeight + (bodyHeight - 1.02) / 2 + 0.06, frontZ - 0.04), model)
	knob("Knob", door.CFrame * CFrame.new(size.X / 2 - 0.5, 0.1, -0.08), model)
	local rng = Random.new(SEED + 3)
	for index = 1, 5 do
		local leg = (index % 2 == 0) and -1 or 1
		local t = index / 5
		ellipsoid("Growth", Vector3.new(rng:NextNumber(0.3, 0.55), rng:NextNumber(0.2, 0.42), rng:NextNumber(0.3, 0.5)),
			frame * CFrame.new(leg * (size.X / 2 - 0.15), 0.05 + t * 0.9, size.Z / 2 - 0.1 - rng:NextNumber(0, 0.4)) * CFrame.Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0),
			FLESH_PART_COLOR, model)
	end
	collider("Nightstand", size, frame * CFrame.new(0, size.Y / 2, 0), collision)
	model.Parent = parent
	local lampSpot = top.CFrame * CFrame.new(0.08, 0.08, 0.15)
	return model, lampSpot, { cframe = frame * CFrame.new(0, size.Y + 1.7, 0), size = Vector3.new(size.X + 0.6, size.Y * 2 + 3.6, size.Z + 0.6) }
end

local function lampLight(name: string, parent: Instance, color: Color3, brightness: number, range: number, shadows: boolean): PointLight
	local light = Instance.new("PointLight")
	light.Name = name
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = shadows
	light:SetAttribute("BaseBrightness", brightness)
	light:SetAttribute("BaseRange", range)
	light.Parent = parent
	return light
end

local function buildLamp(spot: CFrame, parent: Instance, skin: SurfaceAppearance?): Model
	local model = Instance.new("Model")
	model.Name = "Lamp"
	local base = CFrame.new(spot.Position) * spot.Rotation * CFrame.Angles(0, math.rad(25), 0)
	local geometry = lampGeometry()
	local part, center = skinnedPart("Flesh", geometry, MESH_IDS.LampBase, model, skin, LAMP_TINT)
	part.CFrame = base * CFrame.new(center)
	part.CastShadow = true
	model.PrimaryPart = part
	local shadeGeometryData = shadeGeometry()
	local shade, shadeCenter = skinnedPart("Shade", shadeGeometryData, MESH_IDS.LampShade, model, skin, SHADE_TINT, SHADE_EMISSIVE)
	shade.CFrame = base * CFrame.new(shadeCenter)
	shade.CastShadow = true
	local femur = meshProp("Stem", FEMUR_MESH, nil, model)
	femur.Color = FEMUR_COLOR
	local length = SHADE.Bottom + 0.35 - 0.3
	femur.Size = femur.Size * (length / femur.Size.Y)
	femur.CFrame = base * CFrame.new(0, 0.3 + length / 2, 0) * CFrame.Angles(0, math.rad(40), math.rad(3))
	femur.CastShadow = true
	local bulbFrame = base * CFrame.new(0, SHADE.Bottom + 0.42, 0)
	local bulb = ellipsoid("Bulb", Vector3.new(0.42, 0.5, 0.42), bulbFrame, Color3.fromRGB(255, 178, 120), model)
	bulb.Material = Enum.Material.Neon
	bulb.MaterialVariant = ""
	bulb.Transparency = 0.05
	bulb:SetAttribute("BaseColor", bulb.Color)
	lampLight("Glow", bulb, Color3.fromRGB(255, 150, 104), 1.8, 24, true)
	local fill = Instance.new("Attachment")
	fill.Name = "FillAnchor"
	fill.Parent = bulb
	fill.WorldPosition = (base * CFrame.new(0, SHADE.Top + 0.7, 0)).Position
	lampLight("Fill", fill, Color3.fromRGB(255, 136, 96), 0.5, 16, false)
	model:SetAttribute("Lit", true)
	model.Parent = parent
	return model
end

local function sourceTv(): Model
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(MAP_NAME)
	local backup = ServerStorage:FindFirstChild(DOOR_BACKUP_NAME)
	for _, root in { map and map:FindFirstChild(TV_FOLDER), backup } do
		if root then
			for _, tv in root:GetChildren() do
				local glass = tv:FindFirstChild("BroadcastGlass")
				local gui = glass and glass:FindFirstChild("Signal")
				if tv:IsA("Model") and tv:FindFirstChild("Housing") and gui and gui:FindFirstChild("Static") then
					return tv
				end
			end
		end
	end
	error("no maze TV with a Static screen found in ServerStorage.Maps.SignalMaze.EmbeddedTVs")
end

local function whiteScreen(glass: BasePart)
	local gui = glass:FindFirstChild("Signal") :: SurfaceGui?
	assert(gui and gui:IsA("SurfaceGui"), "TV glass has no Signal SurfaceGui")
	gui.Brightness = SCREEN.Brightness
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SCREEN.PixelsPerStud
	gui:SetAttribute("BaseBrightness", SCREEN.Brightness)
	for _, child in gui:GetChildren() do
		if child.Name == "RedSilhouette" then
			child:Destroy()
		end
	end
	local static = gui:FindFirstChild("Static") :: ImageLabel?
	if not static then
		local label = Instance.new("ImageLabel")
		label.Name = "Static"
		label.Size = UDim2.fromScale(1, 1)
		label.BorderSizePixel = 0
		label.ZIndex = 1
		label.Parent = gui
		static = label
	end
	local label = static :: ImageLabel
	label.Image = STATIC_IMAGE
	label.ImageRectSize = Vector2.new(256, 256)
	label.ImageRectOffset = Vector2.zero
	label.ImageColor3 = SCREEN.StaticColor
	label.ImageTransparency = SCREEN.StaticTransparency
	label.BackgroundColor3 = SCREEN.Background
	label.BackgroundTransparency = 0
	label.ScaleType = Enum.ScaleType.Stretch
	local roll = gui:FindFirstChild("RollBar")
	if roll and roll:IsA("Frame") then
		roll.BackgroundColor3 = SCREEN.RollColor
		roll.BackgroundTransparency = SCREEN.RollTransparency
	end
	glass.Color = SCREEN.Background
	local light = glass:FindFirstChildOfClass("SurfaceLight")
	if not light then
		light = Instance.new("SurfaceLight")
		light.Parent = glass
	end
	local surfaceLight = light :: SurfaceLight
	surfaceLight.Color = SCREEN.LightColor
	surfaceLight.Brightness = SCREEN.LightBrightness
	surfaceLight.Range = SCREEN.LightRange
	surfaceLight.Angle = SCREEN.LightAngle
	surfaceLight.Face = Enum.NormalId.Front
	surfaceLight.Shadows = false
	surfaceLight:SetAttribute("BaseLightBrightness", nil)
	surfaceLight:SetAttribute("BaseLightRange", nil)
	surfaceLight:SetAttribute("BaseBrightness", SCREEN.LightBrightness)
	surfaceLight:SetAttribute("BaseRange", SCREEN.LightRange)
end

local function standingTv(name: string, width: number, frame: CFrame, parent: Instance): (Model, BasePart, BasePart)
	local source = sourceTv()
	local housingSource = source:FindFirstChild("Housing") :: BasePart
	local glassSource = source:FindFirstChild("BroadcastGlass") :: BasePart
	local relative = housingSource.CFrame:ToObjectSpace(glassSource.CFrame)
	local normalized = Vector3.new(relative.X / housingSource.Size.X, relative.Y / housingSource.Size.Y, 0)
	local glassScale = Vector2.new(glassSource.Size.X / housingSource.Size.X, glassSource.Size.Y / housingSource.Size.Y)
	local model = Instance.new("Model")
	model.Name = name
	local housing = housingSource:Clone()
	local glass = glassSource:Clone()
	for _, child in glass:GetChildren() do
		if child:IsA("Attachment") then
			child:Destroy()
		end
	end
	local size = TV_RATIO * width
	housing.Size = size
	housing.CFrame = frame * CFrame.new(0, size.Y / 2, 0)
	housing.CastShadow = true
	quiet(housing)
	housing.Parent = model
	glass.Size = Vector3.new(glassScale.X * size.X, glassScale.Y * size.Y, glassSource.Size.Z)
	glass.CFrame = housing.CFrame * CFrame.new(normalized.X * size.X, normalized.Y * size.Y, -size.Z / 2 - 0.03)
	quiet(glass)
	glass.Parent = model
	model.PrimaryPart = housing
	model.Parent = parent
	return model, housing, glass
end

local function buildStand(frame: CFrame, parent: Instance, collision: Instance): Model
	local model = Instance.new("Model")
	model.Name = "TvStand"
	local size = LAYOUT.StandSize
	wood("Body", Vector3.new(size.X - 0.2, size.Y - 0.5, size.Z - 0.2), frame * CFrame.new(0, 0.3 + (size.Y - 0.5) / 2, 0), model)
	wood("Top", Vector3.new(size.X, 0.18, size.Z), frame * CFrame.new(0, size.Y - 0.09, 0), model, WOOD_DARK)
	wood("Plinth", Vector3.new(size.X - 0.1, 0.32, size.Z - 0.3), frame * CFrame.new(0, 0.16, 0), model, WOOD_DARK)
	local frontZ = size.Z / 2 - 0.06
	for _, side in { -1, 1 } do
		local door = wood("Door", Vector3.new(size.X / 2 - 0.3, size.Y - 0.95, 0.08), frame * CFrame.new(side * (size.X / 4), 0.3 + (size.Y - 0.5) / 2, frontZ), model)
		knob("Knob", door.CFrame * CFrame.new(-side * (size.X / 4 - 0.45), 0, 0.08), model)
	end
	collider("TvStand", Vector3.new(size.X, size.Y + 4.4, size.Z), frame * CFrame.new(0, (size.Y + 4.4) / 2, 0), collision)
	model.Parent = parent
	return model
end

local function buildExitTv(room: Room, couchDepth: number, parent: Instance, collision: Instance): (Model, CFrame, Box)
	local depth = couchDepth - LAYOUT.ExitDistance
	local frame = roomPoint(room, 0, 0, depth)
	buildStand(frame * CFrame.Angles(0, math.pi, 0), parent, collision)
	local tvFrame = frame * CFrame.new(0, LAYOUT.StandSize.Y, 0)
	local model, housing, glass = standingTv("ExitTv", LAYOUT.ExitWidth, tvFrame, parent)
	whiteScreen(glass)
	local audio = Instance.new("Attachment")
	audio.Name = "ScreenAudio"
	audio.Parent = glass
	local bezel = Instance.new("Attachment")
	bezel.Name = "BezelLight"
	bezel.Position = Vector3.new(0, 0, -1.3)
	bezel.Parent = glass
	local bezelLight = Instance.new("PointLight")
	bezelLight.Name = "Bezel"
	bezelLight.Color = SCREEN.LightColor
	bezelLight.Brightness = 0.35
	bezelLight.Range = 8
	bezelLight.Shadows = false
	bezelLight:SetAttribute("BaseBrightness", bezelLight.Brightness)
	bezelLight.Parent = bezel
	CollectionService:AddTag(model, EXIT_TAG)
	CollectionService:AddTag(model, SCREEN_TAG)
	local arrivalFeet = roomPoint(room, 0, 0, depth + housing.Size.Z / 2 + LAYOUT.ArrivalDistance)
	return model, arrivalFeet, { cframe = frame * CFrame.new(0, 3.6, 0), size = Vector3.new(LAYOUT.StandSize.X + 1, 7.2, LAYOUT.StandSize.Z + 2.6) }
end

local function buildRoomLight(room: Room, parent: Instance)
	local height = room.ceilingY - room.floorY
	local part = newPart("RoomLight", {
		Size = Vector3.new(1, 1, 1),
		CFrame = roomPoint(room, (room.right - room.left) / 2, height - ROOM_LIGHT.Drop, (room.back - room.front) / 2),
		Transparency = 1,
		CastShadow = false,
	}, parent)
	part.CanQuery = false
	local light = Instance.new("PointLight")
	light.Name = "Fill"
	light.Color = ROOM_LIGHT.Color
	light.Brightness = ROOM_LIGHT.Brightness
	light.Range = ROOM_LIGHT.Range
	light.Shadows = false
	light:SetAttribute("BaseBrightness", light.Brightness)
	light.Parent = part
end

local function buildArrival(feet: CFrame, parent: Instance)
	local part = newPart("Arrival", {
		Size = Vector3.new(2, 0.2, 1),
		CFrame = feet * CFrame.new(0, 0.1, 0),
		Transparency = 1,
		CastShadow = false,
	}, parent)
	part.CanQuery = false
end

local function crackLines(gui: SurfaceGui, aspect: number, rng: Random, count: number, center: Vector2)
	local cracks = Instance.new("Frame")
	cracks.Name = "HammerCracks"
	cracks.Size = UDim2.fromScale(1, 1)
	cracks.BackgroundTransparency = 1
	cracks.ZIndex = 20
	cracks.Parent = gui
	for index = 1, count do
		local angle = (index / count) * TAU + rng:NextNumber(-0.3, 0.3)
		local length = rng:NextNumber(0.3, 0.85)
		local segments = 3
		local x, y = center.X, center.Y
		local heading = angle
		for _ = 1, segments do
			local piece = length / segments
			local dx = piece * math.cos(heading) / aspect
			local dy = piece * math.sin(heading)
			local line = Instance.new("Frame")
			line.Name = "Crack"
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromScale(x + dx / 2, y + dy / 2)
			line.Size = UDim2.fromScale(math.sqrt(dx * dx + dy * dy), rng:NextNumber(0.005, 0.012))
			line.Rotation = math.deg(math.atan2(dy, dx))
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.fromRGB(226, 232, 245)
			line.BackgroundTransparency = rng:NextNumber(0.2, 0.45)
			line.ZIndex = 21
			line.Parent = cracks
			x += dx
			y += dy
			heading += rng:NextNumber(-0.35, 0.35)
		end
	end
	for ring = 1, 2 do
		local radius = 0.12 * ring + rng:NextNumber(0, 0.04)
		local pieces = 7 + ring * 3
		for index = 1, pieces do
			local a0 = index / pieces * TAU + rng:NextNumber(-0.1, 0.1)
			local a1 = a0 + TAU / pieces * rng:NextNumber(0.6, 0.95)
			local p0 = Vector2.new(center.X + radius * math.cos(a0) / aspect, center.Y + radius * math.sin(a0))
			local p1 = Vector2.new(center.X + radius * math.cos(a1) / aspect, center.Y + radius * math.sin(a1))
			local mid = (p0 + p1) / 2
			local delta = p1 - p0
			local line = Instance.new("Frame")
			line.Name = "Ring"
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromScale(mid.X, mid.Y)
			line.Size = UDim2.fromScale(delta.Magnitude, 0.009)
			line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.fromRGB(214, 222, 238)
			line.BackgroundTransparency = 0.25
			line.ZIndex = 21
			line.Parent = cracks
		end
	end
end

local function holeShape(gui: SurfaceGui, aspect: number, rng: Random, center: Vector2)
	local hole = Instance.new("Frame")
	hole.Name = "HammerHole"
	hole.Size = UDim2.fromScale(1, 1)
	hole.BackgroundTransparency = 1
	hole.ZIndex = 18
	hole.Parent = gui
	for index = 1, 9 do
		local w = rng:NextNumber(0.1, 0.2)
		local h = rng:NextNumber(0.1, 0.22)
		local piece = Instance.new("Frame")
		piece.Name = "Gap"
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		local a = index / 9 * TAU
		local r = rng:NextNumber(0, 0.07)
		piece.Position = UDim2.fromScale(center.X + r * math.cos(a) / aspect, center.Y + r * math.sin(a))
		piece.Size = UDim2.fromScale(w / aspect, h)
		piece.Rotation = rng:NextNumber(0, 90)
		piece.BorderSizePixel = 0
		piece.BackgroundColor3 = Color3.fromRGB(3, 2, 3)
		piece.ZIndex = 19
		piece.Parent = hole
	end
end

local function shard(name: string, size: Vector3, cframe: CFrame, parent: Instance)
	local part = newPart(name, {
		Size = size,
		CFrame = cframe,
		Material = Enum.Material.Glass,
		Color = Color3.fromRGB(150, 160, 175),
		Transparency = 0.35,
		CastShadow = false,
	}, parent, "WedgePart")
	part.Reflectance = 0.2
end

local function buildHammer(cframe: CFrame, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Hammer"
	local handle = cylinder("Handle", 1.75, 0.15, cframe * CFrame.new(0, 0, 0.88) * CFrame.Angles(0, math.rad(90), 0), HANDLE_COLOR, Enum.Material.Wood, model)
	handle.CastShadow = true
	cylinder("Grip", 0.55, 0.18, cframe * CFrame.new(0, 0, 1.45) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(54, 44, 38), Enum.Material.Fabric, model)
	local head = newPart("Head", {
		Size = Vector3.new(0.24, 0.24, 0.42),
		CFrame = cframe * CFrame.new(0, 0.12, 0) * CFrame.Angles(math.rad(90), 0, 0),
		Color = IRON_COLOR,
		Material = Enum.Material.CorrodedMetal,
	}, model)
	head.CastShadow = true
	cylinder("Face", 0.2, 0.27, cframe * CFrame.new(0, 0.38, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON_COLOR, Enum.Material.CorrodedMetal, model)
	for _, side in { -1, 1 } do
		newPart("Claw", {
			Size = Vector3.new(0.08, 0.36, 0.2),
			CFrame = cframe * CFrame.new(side * 0.06, -0.24, 0.02) * CFrame.Angles(math.rad(-30), 0, 0),
			Color = IRON_COLOR,
			Material = Enum.Material.CorrodedMetal,
		}, model, "WedgePart")
	end
	local anchor = head.Position
	model:ScaleTo(HAMMER_SCALE)
	model:PivotTo(model:GetPivot() + (anchor - head.Position))
	model.Parent = parent
end

local function buildBrokenTv(room: Room, parent: Instance, collision: Instance): (Model, Box)
	local rng = Random.new(SEED + 4)
	local x = -room.left + LAYOUT.BrokenInset
	local depth = room.back - LAYOUT.BrokenInset
	local spot = roomPoint(room, x, 0, depth)
	local toCenter = flat(room.frame.Position - spot.Position)
	local frame = CFrame.lookAt(spot.Position, spot.Position + toCenter) * CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(LAYOUT.BrokenTiltDegrees), 0, 0)
	local model, housing, glass = standingTv("BrokenTv", LAYOUT.BrokenWidth, frame, parent)
	local gui = glass:FindFirstChild("Signal") :: SurfaceGui
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SCREEN.PixelsPerStud
	gui.Brightness = 1.15
	gui.LightInfluence = 0.2
	for _, child in gui:GetChildren() do
		if child.Name == "RedSilhouette" or child.Name == "RollBar" then
			child:Destroy()
		end
	end
	local static = gui:FindFirstChild("Static") :: ImageLabel
	static.ImageTransparency = 0.55
	static.ImageColor3 = Color3.fromRGB(200, 205, 220)
	static.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	static.BackgroundTransparency = 0
	static:SetAttribute("BaseTransparency", static.ImageTransparency)
	glass.Color = Color3.fromRGB(8, 8, 10)
	local light = glass:FindFirstChildOfClass("SurfaceLight")
	if light then
		light:Destroy()
	end
	local aspect = glass.Size.X / math.max(glass.Size.Y, 0.01)
	local impact = Vector2.new(rng:NextNumber(0.42, 0.56), rng:NextNumber(0.4, 0.52))
	holeShape(gui, aspect, rng, impact)
	crackLines(gui, aspect, rng, 14, impact)
	local size = glass.Size
	for index = 1, 10 do
		local edge = index % 4
		local along = rng:NextNumber(-0.42, 0.42)
		local inset = rng:NextNumber(0.04, 0.14)
		local px, py
		if edge == 0 then
			px, py = along * size.X, (0.5 - inset) * size.Y
		elseif edge == 1 then
			px, py = along * size.X, -(0.5 - inset) * size.Y
		elseif edge == 2 then
			px, py = (0.5 - inset) * size.X, along * size.Y
		else
			px, py = -(0.5 - inset) * size.X, along * size.Y
		end
		shard("EdgeShard", Vector3.new(0.03, rng:NextNumber(0.22, 0.6) * size.Y * 0.5, rng:NextNumber(0.2, 0.5) * size.X * 0.35),
			glass.CFrame * CFrame.new(px, py, -0.02) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(rng:NextNumber(0, 360)), 0, 0), model)
	end
	local shards = Instance.new("Model")
	shards.Name = "FloorShards"
	local front = flat(glass.CFrame.LookVector)
	local side = front:Cross(UP)
	for _ = 1, 16 do
		local distance = rng:NextNumber(0.4, 3.4)
		local lateral = rng:NextNumber(-1.8, 1.8) * (0.5 + distance / 3.4)
		local position = Vector3.new(glass.Position.X, room.floorY + 0.02, glass.Position.Z) + front * distance + side * lateral
		local s = rng:NextNumber(0.12, 0.42)
		shard("Shard", Vector3.new(0.025, s, s * rng:NextNumber(0.6, 1.4)),
			CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0) * CFrame.Angles(0, 0, math.rad(90 + rng:NextNumber(-8, 8))), shards)
	end
	shards.Parent = model
	local hole = Instance.new("Attachment")
	hole.Name = "Hole"
	hole.Position = Vector3.new((impact.X - 0.5) * size.X, (0.5 - impact.Y) * size.Y, -0.05)
	hole.Parent = glass
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 214, 150))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.25, 0.7)
	sparks.Speed = NumberRange.new(4, 10)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Rate = 0
	sparks.EmissionDirection = Enum.NormalId.Back
	sparks.Parent = hole
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 58, 58))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.85), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.6) })
	smoke.Lifetime = NumberRange.new(2.5, 4)
	smoke.Speed = NumberRange.new(0.4, 0.9)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Acceleration = Vector3.new(0, 0.6, 0)
	smoke.Rate = 1.2
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.EmissionDirection = Enum.NormalId.Back
	smoke.Parent = hole
	local dying = Instance.new("PointLight")
	dying.Name = "DyingLight"
	dying.Color = Color3.fromRGB(176, 190, 255)
	dying.Brightness = 0.9
	dying.Range = 10
	dying.Shadows = false
	dying:SetAttribute("BaseBrightness", dying.Brightness)
	dying.Parent = hole
	local spark = Instance.new("PointLight")
	spark.Name = "SparkLight"
	spark.Color = Color3.fromRGB(255, 200, 140)
	spark.Brightness = 0
	spark.Range = 9
	spark.Shadows = false
	spark.Parent = hole
	local holeWorld = glass.CFrame * CFrame.new(hole.Position)
	local look = glass.CFrame.LookVector
	local strike = (-look * 0.8 - glass.CFrame.UpVector * 0.6).Unit
	local hang = -glass.CFrame.UpVector * 0.72 + glass.CFrame.RightVector * 0.42 + look * 0.55
	hang = (hang - strike * hang:Dot(strike)).Unit
	buildHammer(CFrame.fromMatrix(holeWorld.Position + strike * 0.05, strike:Cross(hang), strike, hang), model)
	model:SetAttribute("Broken", true)
	collider("BrokenTv", housing.Size + Vector3.new(0.2, 0, 0.2), housing.CFrame, collision)
	return model, { cframe = housing.CFrame, size = housing.Size + Vector3.new(2, 2, 2) }
end

local function insideBox(box: Box, point: Vector3, margin: number): boolean
	local p = box.cframe:PointToObjectSpace(point)
	return math.abs(p.X) <= box.size.X / 2 + margin and math.abs(p.Y) <= box.size.Y / 2 + margin and math.abs(p.Z) <= box.size.Z / 2 + margin
end

local function eyeRadius(rng: Random): number
	local roll = rng:NextNumber()
	for _, entry in EYES.Sizes do
		roll -= entry[1]
		if roll <= 0 then
			return rng:NextNumber(entry[2], entry[3]) / 2
		end
	end
	local last = EYES.Sizes[1]
	return rng:NextNumber(last[2], last[3]) / 2
end

local function buildEye(index: number, wall: BasePart, side: number, at: Vector2, radius: number, up: Vector3, surface: any, parent: Instance): Model
	local wallData = surface.get(wall)
	local position, normal = surface.evaluate(wallData, side, at, Vector2.new(1, 0), 1)
	local upAxis = up - normal * up:Dot(normal)
	upAxis = if upAxis.Magnitude > 1e-3 then upAxis.Unit else wall.CFrame.UpVector
	local base = CFrame.lookAt(position - normal * radius * EYES.Embed, position - normal * radius * EYES.Embed + normal, upAxis)
	local model = Instance.new("Model")
	model.Name = ("Eye_%02d"):format(index)
	local ball = meshProp("Ball", EYE_MESH, EYE_TEXTURE, model)
	ball.Size = ball.Size * (radius * 2 / math.max(ball.Size.X, ball.Size.Y, ball.Size.Z))
	ball.CFrame = base * EYE_CORRECTION
	ball.Reflectance = 0.12
	ball.CastShadow = false
	model.PrimaryPart = ball
	if radius >= EYES.GlintMinRadius then
		local glint = Instance.new("Attachment")
		glint.Name = "Glint"
		glint.Position = Vector3.new(0, 0, radius + 0.5)
		glint.Parent = ball
		local light = Instance.new("PointLight")
		light.Name = "Glint"
		light.Color = Color3.fromRGB(255, 222, 210)
		light.Brightness = 0.55
		light.Range = 1.6 + radius * 3
		light.Shadows = false
		light:SetAttribute("BaseBrightness", light.Brightness)
		light.Parent = glint
	end
	local r = radius
	local socket = ellipsoid("Socket", Vector3.new(2.7 * r, 2.35 * r, 1.1 * r), base * CFrame.new(0, 0, 0.42 * r), SOCKET_COLOR, model)
	socket.Reflectance = 0.04
	ellipsoid("UpperLid", Vector3.new(2.3 * r, 0.8 * r, 1.85 * r), base * CFrame.new(0, 0.66 * r, -0.05 * r) * CFrame.Angles(math.rad(-16), 0, 0), FLESH_PART_COLOR, model)
	ellipsoid("LowerLid", Vector3.new(2.18 * r, 0.6 * r, 1.72 * r), base * CFrame.new(0, -0.7 * r, -0.05 * r) * CFrame.Angles(math.rad(12), 0, 0), FLESH_PART_COLOR, model)
	local link = Instance.new("ObjectValue")
	link.Name = "Wall"
	link.Value = wall
	link.Parent = model
	model:SetAttribute("Radius", radius)
	model:SetAttribute("Side", side)
	model:SetAttribute("At", at)
	model:SetAttribute("Up", up)
	model:SetAttribute("Embed", EYES.Embed)
	model:SetAttribute("Correction", EYE_CORRECTION)
	model.Parent = parent
	return model
end

local function buildEyes(room: Room, parent: Instance, surface: any, avoid: { Box }): number
	local rng = Random.new(SEED + 5)
	local folder = Instance.new("Model")
	folder.Name = "Eyes"
	local placed: { { position: Vector3, radius: number } } = {}
	local count = 0
	local center = room.frame.Position
	local function fits(position: Vector3, radius: number): boolean
		for _, other in placed do
			if (other.position - position).Magnitude < EYES.Spacing * 0.5 + radius + other.radius then
				return false
			end
		end
		for _, box in avoid do
			if insideBox(box, position, EYES.FurnitureMargin + radius) then
				return false
			end
		end
		return true
	end
	local function inBounds(position: Vector3, isCeiling: boolean, acrossX: boolean): boolean
		local p = room.frame:PointToObjectSpace(position)
		local x, depth = p.X, -p.Z
		local m = EYES.CornerMargin
		local inX = x < room.right - m and x > -room.left + m
		local inDepth = depth < room.back - m and depth > -room.front + m
		if isCeiling then
			return inX and inDepth
		end
		if p.Y < EYES.FloorMargin or p.Y > room.ceilingY - room.floorY - EYES.CeilingMargin then
			return false
		end
		return if acrossX then inDepth else inX
	end
	local function place(wall: BasePart, wanted: number, isCeiling: boolean, up: Vector3)
		local data = surface.get(wall)
		local side = room.wallSide[wall]
		local extent = surface.extent(data)
		local axis = room.frame:VectorToObjectSpace(flat(wall.Position - center))
		local acrossX = math.abs(axis.X) > math.abs(axis.Z)
		local made = 0
		for _ = 1, EYES.Tries do
			if made >= wanted then
				break
			end
			local at = Vector2.new(rng:NextNumber(-extent.X, extent.X), rng:NextNumber(-extent.Y, extent.Y))
			local position, normal = surface.evaluate(data, side, at, Vector2.new(1, 0), 1)
			if normal:Dot(center + UP * 8 - position) <= 0 then
				continue
			end
			if not inBounds(position, isCeiling, acrossX) then
				continue
			end
			local radius = eyeRadius(rng)
			if not fits(position, radius) then
				continue
			end
			count += 1
			made += 1
			buildEye(count, wall, side, at, radius, up, surface, folder)
			table.insert(placed, { position = position, radius = radius })
			if rng:NextNumber() < EYES.ClusterChance and not isCeiling then
				for _ = 1, rng:NextInteger(1, 2) do
					local offset = Vector2.new(rng:NextNumber(-EYES.ClusterOffset.X, EYES.ClusterOffset.X), rng:NextNumber(-EYES.ClusterOffset.Y, EYES.ClusterOffset.Y))
					local small = rng:NextNumber(EYES.ClusterRadius[1], EYES.ClusterRadius[2])
					local spot = at + offset
					if math.abs(spot.X) > extent.X or math.abs(spot.Y) > extent.Y then
						continue
					end
					local p2 = surface.evaluate(data, side, spot, Vector2.new(1, 0), 1)
					if not inBounds(p2, false, acrossX) then
						continue
					end
					local okay = true
					for _, other in placed do
						if (other.position - p2).Magnitude < small + other.radius + 0.35 then
							okay = false
							break
						end
					end
					for _, box in avoid do
						if insideBox(box, p2, EYES.FurnitureMargin + small) then
							okay = false
							break
						end
					end
					if okay then
						count += 1
						buildEye(count, wall, side, spot, small, up, surface, folder)
						table.insert(placed, { position = p2, radius = small })
					end
				end
			end
		end
	end
	for _, wall in room.walls do
		place(wall, EYES.PerWall, false, UP)
	end
	place(room.ceiling, EYES.Ceiling, true, -room.frame.LookVector)
	folder.Parent = parent
	return count
end

local function mapModel(): Model?
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(MAP_NAME)
	return if map and map:IsA("Model") then map else nil
end

local function collisionBoxes(map: Model): { BasePart }
	local list = {}
	local collision = map:FindFirstChild("Collision")
	if collision then
		for _, part in collision:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(list, part)
			end
		end
	end
	return list
end

local function blocked(boxes: { BasePart }, point: Vector3, margin: number): boolean
	for _, part in boxes do
		local p = part.CFrame:PointToObjectSpace(point)
		local half = part.Size / 2
		if math.abs(p.X) <= half.X + margin and math.abs(p.Y) <= half.Y + margin and math.abs(p.Z) <= half.Z + margin then
			return true
		end
	end
	return false
end

local function chooseDoors(map: Model): { Model }
	local folder = map:FindFirstChild(TV_FOLDER)
	assert(folder, "the map has no " .. TV_FOLDER)
	local floorTop = 0
	local floorModel = map:FindFirstChild("Floor")
	if floorModel then
		for _, part in floorModel:GetDescendants() do
			if part:IsA("BasePart") then
				floorTop = math.max(floorTop, part.Position.Y + part.Size.Y / 2)
			end
		end
	end
	local entry = map:FindFirstChild("LevelEntry", true)
	local entryPosition = if entry and entry:IsA("BasePart") then entry.Position else map:GetPivot().Position
	local pot = map:FindFirstChild("Pot_For_Flesh_World")
	local potPosition = if pot and pot:IsA("Model") then pot:GetPivot().Position else nil
	local boxes = collisionBoxes(map)
	local candidates = {}
	for _, tv in folder:GetChildren() do
		if not tv:IsA("Model") or not CollectionService:HasTag(tv, MONSTER_TV_TAG) then
			continue
		end
		local glass = tv:FindFirstChild("BroadcastGlass")
		if not glass or not glass:IsA("BasePart") or math.abs(glass.CFrame.LookVector.Y) > 0.3 then
			continue
		end
		if glass.Position.Y - glass.Size.Y / 2 - floorTop > DOORS.MaxGlassBottom then
			continue
		end
		local look = flat(glass.CFrame.LookVector)
		local standXZ = glass.Position + look * DOORS.StandOff
		local stand = Vector3.new(standXZ.X, floorTop + DOORS.ProbeHeight, standXZ.Z)
		local probe = Vector3.new(glass.Position.X, floorTop + DOORS.ProbeHeight, glass.Position.Z) + look * DOORS.Probe
		if blocked(boxes, stand, DOORS.Clearance) or blocked(boxes, probe, DOORS.Clearance) then
			continue
		end
		if (stand - entryPosition).Magnitude < DOORS.MinEntryDistance then
			continue
		end
		if potPosition and (stand - potPosition).Magnitude < DOORS.MinStoveDistance then
			continue
		end
		table.insert(candidates, { tv = tv, position = stand })
	end
	table.sort(candidates, function(a, b)
		return a.tv.Name < b.tv.Name
	end)
	local rng = Random.new(SEED + 6)
	local anchors = { entryPosition }
	local chosen = {}
	for _ = 1, DOORS.Count do
		local best, bestScore = nil, -math.huge
		for _, candidate in candidates do
			if table.find(chosen, candidate.tv) then
				continue
			end
			local nearest = math.huge
			for _, anchor in anchors do
				nearest = math.min(nearest, (candidate.position - anchor).Magnitude)
			end
			local score = nearest + rng:NextNumber(0, DOORS.Jitter)
			if score > bestScore then
				best, bestScore = candidate, score
			end
		end
		if not best then
			break
		end
		table.insert(chosen, best.tv)
		table.insert(anchors, best.position)
	end
	return chosen
end

local function convertDoors(map: Model): { string }
	local existing = map:FindFirstChild(DOORS_NAME)
	if existing then
		local names = {}
		for _, tv in existing:GetChildren() do
			table.insert(names, tv.Name)
		end
		return names
	end
	local doors = chooseDoors(map)
	local backup = ServerStorage:FindFirstChild(DOOR_BACKUP_NAME)
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = DOOR_BACKUP_NAME
		backup.Parent = ServerStorage
	end
	local folder = Instance.new("Model")
	folder.Name = DOORS_NAME
	folder.Parent = map
	local names = {}
	for index, tv in doors do
		local copy = tv:Clone()
		copy.Parent = backup
		CollectionService:RemoveTag(tv, MONSTER_TV_TAG)
		CollectionService:AddTag(tv, DOOR_TAG)
		CollectionService:AddTag(tv, SCREEN_TAG)
		tv:SetAttribute("SaferoomDoor", index)
		local glass = tv:FindFirstChild("BroadcastGlass") :: BasePart
		whiteScreen(glass)
		local spawn = glass:FindFirstChild("MonsterSpawn")
		if spawn then
			spawn:Destroy()
		end
		local audio = Instance.new("Attachment")
		audio.Name = "ScreenAudio"
		audio.Parent = glass
		tv.Parent = folder
		table.insert(names, tv.Name)
	end
	return names
end

local function revertDoors(): number
	local map = mapModel()
	local backup = ServerStorage:FindFirstChild(DOOR_BACKUP_NAME)
	if not map or not backup then
		return 0
	end
	local folder = map:FindFirstChild(DOORS_NAME)
	if folder then
		folder:Destroy()
	end
	local tvs = map:FindFirstChild(TV_FOLDER)
	local count = 0
	for _, tv in backup:GetChildren() do
		tv.Parent = tvs
		count += 1
	end
	backup:Destroy()
	return count
end

local function furnish(model: Model, report: { [string]: any })
	local surface = fleshSurface()
	local old = model:FindFirstChild(FURNISHINGS_NAME)
	if old then
		old:Destroy()
	end
	local room = measure(model, surface)
	local skin = findSkin(model)
	local furnishings = Instance.new("Model")
	furnishings.Name = FURNISHINGS_NAME
	local collision = buildCollision(room, furnishings)
	local couch, couchBox = buildCouch(room, furnishings, skin, collision)
	local couchDepth = room.back - LAYOUT.CouchBackGap - 2.75
	local _, lampSpot, standBox = buildNightstand(room, furnishings, collision)
	buildLamp(lampSpot, furnishings, skin)
	local _, arrival, exitBox = buildExitTv(room, couchDepth, furnishings, collision)
	buildArrival(arrival, furnishings)
	buildRoomLight(room, furnishings)
	local _, brokenBox = buildBrokenTv(room, furnishings, collision)
	local eyes = buildEyes(room, furnishings, surface, { couchBox, standBox, exitBox, brokenBox })
	furnishings.Parent = model
	for _, part in { room.floor, room.ceiling, table.unpack(room.walls) } do
		CollectionService:AddTag(part, FLESH_TAG)
	end
	CollectionService:AddTag(model, ROOM_TAG)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("BuildVersion", BUILD_VERSION)
	model:SetAttribute("FloorHeight", room.floorY - model:GetPivot().Position.Y)
	report.room = {
		floorY = room.floorY,
		ceilingY = room.ceilingY,
		right = room.right,
		left = room.left,
		back = room.back,
		front = room.front,
	}
	report.couch = couch:GetFullName()
	report.eyes = eyes
	report.arrival = tostring(arrival.Position)
end

return function(mode: "plan" | "preview" | "upload" | "apply" | "revert", options: { [string]: any }?): string
	local opts = options or {}
	local report: { [string]: any } = { mode = mode, version = BUILD_VERSION }
	if mode == "upload" then
		local results = {}
		for name, build in { Couch = couchGeometry, LampBase = lampGeometry, LampShade = shadeGeometry } do
			if opts.only and opts.only ~= name then
				continue
			end
			local geometry = build()
			local mesh = toEditable(geometry)
			local ok, result, assetId = pcall(function()
				return AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
					CreatorId = game.CreatorId,
					CreatorType = if game.CreatorType == Enum.CreatorType.Group
						then Enum.AssetCreatorType.Group
						else Enum.AssetCreatorType.User,
					Name = "Saferoom_" .. name .. "_V" .. BUILD_VERSION,
					Description = "Skinned flesh " .. string.lower(name) .. " for the Flesh World saferoom.",
				})
			end)
			mesh:Destroy()
			results[name] = {
				ok = ok,
				result = tostring(result),
				assetId = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else nil,
				triangles = #geometry.tris,
				vertices = #geometry.positions,
			}
		end
		report.results = results
		return HttpService:JSONEncode(report)
	end
	if mode == "plan" then
		local couch = couchGeometry()
		local lamp = lampGeometry()
		local shade = shadeGeometry()
		report.couch = { vertices = #couch.positions, triangles = #couch.tris, bones = #couch.bones }
		report.lamp = { vertices = #lamp.positions, triangles = #lamp.tris, bones = #lamp.bones }
		report.shade = { vertices = #shade.positions, triangles = #shade.tris, bones = #shade.bones }
		local model = Workspace:FindFirstChild(MODEL_NAME)
		if model and model:IsA("Model") then
			local room = measure(model, fleshSurface())
			report.room = { floorY = room.floorY, ceilingY = room.ceilingY, right = room.right, left = room.left, back = room.back, front = room.front }
		end
		local map = mapModel()
		if map then
			local names = {}
			for _, tv in chooseDoors(map) do
				local glass = tv:FindFirstChild("BroadcastGlass") :: BasePart
				table.insert(names, ("%s at %s"):format(tv.Name, tostring(glass.Position)))
			end
			report.doors = names
		end
		return HttpService:JSONEncode(report)
	end
	if mode == "revert" then
		local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
		if backup then
			local current = Workspace:FindFirstChild(MODEL_NAME)
			if current then
				current:Destroy()
			end
			local restored = backup:Clone()
			restored.Name = MODEL_NAME
			restored.Parent = Workspace
			report.room = "restored"
		end
		report.doors = revertDoors()
		return HttpService:JSONEncode(report)
	end
	local source = Workspace:FindFirstChild(MODEL_NAME)
	assert(source and source:IsA("Model"), "Workspace." .. MODEL_NAME .. " not found")
	if mode == "preview" then
		local container = Workspace:FindFirstChild(PREVIEW_FOLDER)
		assert(container, "Workspace." .. PREVIEW_FOLDER .. " not found; load the recipe with lumen load_modules first")
		local old = container:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local copy = source:Clone()
		copy.Name = PREVIEW_NAME
		local furnishings = copy:FindFirstChild(FURNISHINGS_NAME)
		if furnishings then
			furnishings:Destroy()
		end
		copy:PivotTo(copy:GetPivot() + (opts.offset or PREVIEW_OFFSET))
		copy.Parent = container
		furnish(copy, report)
		CollectionService:RemoveTag(copy, ROOM_TAG)
		for _, tagged in copy:GetDescendants() do
			CollectionService:RemoveTag(tagged, EXIT_TAG)
		end
		report.parent = copy:GetFullName()
		report.pivot = tostring(copy:GetPivot().Position)
		return HttpService:JSONEncode(report)
	end
	assert(mode == "apply", "unknown mode " .. tostring(mode))
	assert(MESH_IDS.Couch ~= "" and MESH_IDS.LampBase ~= "" and MESH_IDS.LampShade ~= "", "run upload first and set MESH_IDS")
	if not ServerStorage:FindFirstChild(BACKUP_NAME) then
		local backup = source:Clone()
		backup.Name = BACKUP_NAME
		local furnishings = backup:FindFirstChild(FURNISHINGS_NAME)
		if furnishings then
			furnishings:Destroy()
		end
		backup.Parent = ServerStorage
	end
	furnish(source, report)
	local map = mapModel()
	if map then
		report.doors = convertDoors(map)
	else
		report.doors = "ServerStorage.Maps.SignalMaze not found"
	end
	return HttpService:JSONEncode(report)
end
