local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SEED = 20261213
local MAPS_FOLDER = "Maps"
local MAP_NAME = "SignalMaze"
local STEAM_NAME = "Steam"
local PREVIEW_NAME = "SignalMaze_SteamPreview"
local PREVIEW_CONTAINER = "LumenPreview"
local PREVIEW_LIFT = 6000
local TV_TAG = "MonsterTV"
local COLLISION_NAME = "Collision"
local COLUMNS_NAME = "FleshColumns"
local CORD_NAME = "FleshCord"
local POT_NAME = "Pot_For_Flesh_World"
local ENTRY_NAME = "LevelEntry"
local EXIT_NAME = "ExitHole"
local WALL_PATTERN = "^([VH])(%d+)_(%d+)_(%d+)$"
local TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local COLOR = Color3.fromRGB(204, 184, 180)
local WATER_TOP = 1.3

local WISP = {
	count = 30,
	litShare = 0.65,
	spacing = 30,
	jitter = 4,
	lift = 0.15,
	litReach = 14,
	litMaxGlass = 16,
}

local VENT = {
	count = 24,
	litCount = 16,
	spacing = 26,
	jitter = 5,
	depth = 1.2,
	height = 0.6,
	endMargin = 6,
	tvMargin = 1.5,
	litReach = 9,
	litMaxGlass = 20,
	faceSlack = 3.5,
}

local CLEAR = {
	pot = 16,
	entry = 12,
	exit = 9,
	column = 3,
	cord = 4,
}

type Kind = {
	partSize: Vector3,
	direction: Enum.NormalId,
	size: { { number } },
	transparency: { { number } },
	lifetime: { number },
	speed: { number },
	rate: number,
	spread: number,
	acceleration: Vector3,
	drag: number,
	rotSpeed: number,
	lightInfluence: number,
	brightness: number,
	zOffset: number,
}

local KINDS: { [string]: Kind } = {
	Wisp = {
		partSize = Vector3.new(5, 0.2, 5),
		direction = Enum.NormalId.Top,
		size = { { 0, 1.2 }, { 0.4, 3.6 }, { 1, 7 } },
		transparency = { { 0, 1 }, { 0.15, 0.82 }, { 0.6, 0.88 }, { 1, 1 } },
		lifetime = { 6, 9 },
		speed = { 0.9, 1.6 },
		rate = 1.4,
		spread = 10,
		acceleration = Vector3.new(0.12, 0.28, 0.08),
		drag = 0.25,
		rotSpeed = 10,
		lightInfluence = 1,
		brightness = 1.6,
		zOffset = 0.5,
	},
	Vent = {
		partSize = Vector3.new(3, 1.2, 0.3),
		direction = Enum.NormalId.Front,
		size = { { 0, 0.6 }, { 0.3, 2.2 }, { 1, 4.5 } },
		transparency = { { 0, 1 }, { 0.1, 0.78 }, { 0.55, 0.87 }, { 1, 1 } },
		lifetime = { 3.5, 5.5 },
		speed = { 2.5, 4 },
		rate = 2.4,
		spread = 18,
		acceleration = Vector3.new(0, 1.2, 0),
		drag = 0.9,
		rotSpeed = 16,
		lightInfluence = 1,
		brightness = 1.6,
		zOffset = 1.5,
	},
}

type Box = {
	cframe: CFrame,
	size: Vector3,
}

type Screen = {
	position: Vector3,
	normal: Vector3,
}

type Spot = {
	kind: string,
	cframe: CFrame,
	lit: boolean,
}

type Level = {
	map: Model,
	min: Vector3,
	max: Vector3,
	cell: number,
	grid: number,
	tvBoxes: { Box },
	screens: { Screen },
	obstacles: { Box },
	cords: { Box },
	pot: Vector3?,
	entry: Vector3?,
	exit: Vector3?,
}

local function findMap(): Model
	local folder = ServerStorage:FindFirstChild(MAPS_FOLDER)
	local map = folder and folder:FindFirstChild(MAP_NAME)
	assert(map and map:IsA("Model"), "ServerStorage." .. MAPS_FOLDER .. "." .. MAP_NAME .. " is missing")
	return map
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function boxOf(instance: Instance): Box?
	if instance:IsA("Model") then
		local cframe, size = instance:GetBoundingBox()
		return { cframe = cframe, size = size }
	elseif instance:IsA("BasePart") then
		return { cframe = instance.CFrame, size = instance.Size }
	end
	return nil
end

local function nearBox(box: Box, point: Vector3, margin: number): boolean
	local localPoint = box.cframe:PointToObjectSpace(point)
	local half = box.size / 2
	return math.abs(localPoint.X) <= half.X + margin
		and math.abs(localPoint.Y) <= half.Y + margin
		and math.abs(localPoint.Z) <= half.Z + margin
end

local function nearAny(boxes: { Box }, point: Vector3, margin: number): boolean
	for _, box in boxes do
		if nearBox(box, point, margin) then
			return true
		end
	end
	return false
end

local function flatDistance(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function readLevel(map: Model): Level
	local origin = map:GetAttribute("Origin")
	local cell = map:GetAttribute("CellSize")
	local grid = map:GetAttribute("GridSize")
	assert(typeof(origin) == "Vector3", "map has no Origin attribute")
	assert(type(cell) == "number" and type(grid) == "number", "map has no CellSize or GridSize attribute")
	local half = cell * grid / 2
	local level: Level = {
		map = map,
		min = Vector3.new(origin.X - half, origin.Y, origin.Z - half),
		max = Vector3.new(origin.X + half, origin.Y, origin.Z + half),
		cell = cell,
		grid = grid,
		tvBoxes = {},
		screens = {},
		obstacles = {},
		cords = {},
	}
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("Model") and CollectionService:HasTag(descendant, TV_TAG) then
			local box = boxOf(descendant)
			if box then
				table.insert(level.tvBoxes, box)
			end
			local glass = descendant:FindFirstChild("BroadcastGlass", true)
			if glass and glass:IsA("BasePart") then
				table.insert(level.screens, { position = glass.Position, normal = glass.CFrame.LookVector })
			end
		end
	end
	local columns = map:FindFirstChild(COLUMNS_NAME)
	if columns then
		for _, column in columns:GetChildren() do
			local box = boxOf(column)
			if box then
				table.insert(level.obstacles, box)
			end
		end
	end
	local cord = map:FindFirstChild(CORD_NAME)
	local cordCollision = cord and cord:FindFirstChild(COLLISION_NAME)
	if cordCollision then
		for _, part in cordCollision:GetChildren() do
			local box = boxOf(part)
			if box then
				table.insert(level.cords, box)
			end
		end
	end
	local pot = map:FindFirstChild(POT_NAME)
	if pot and pot:IsA("Model") then
		level.pot = pot:GetPivot().Position
	end
	local entry = map:FindFirstChild(ENTRY_NAME, true)
	if entry and entry:IsA("BasePart") then
		level.entry = entry.Position
	end
	local exit = map:FindFirstChild(EXIT_NAME)
	if exit and exit:IsA("Model") then
		level.exit = exit:GetPivot().Position
	end
	return level
end

local function blockedFloor(level: Level, point: Vector3): boolean
	if level.pot and flatDistance(point, level.pot) < CLEAR.pot then
		return true
	end
	if level.entry and flatDistance(point, level.entry) < CLEAR.entry then
		return true
	end
	if level.exit and flatDistance(point, level.exit) < CLEAR.exit then
		return true
	end
	return nearAny(level.obstacles, point, CLEAR.column) or nearAny(level.cords, point, CLEAR.cord)
end

local function wispLit(level: Level, point: Vector3): boolean
	for _, screen in level.screens do
		if screen.position.Y - WATER_TOP <= WISP.litMaxGlass and flatDistance(screen.position, point) <= WISP.litReach then
			return true
		end
	end
	return false
end

local function ventLit(level: Level, face: Vector3, normal: Vector3): boolean
	for _, screen in level.screens do
		if screen.position.Y - WATER_TOP > VENT.litMaxGlass or screen.normal:Dot(normal) < 0.7 then
			continue
		end
		local offset = flat(screen.position - face)
		if math.abs(offset:Dot(normal)) <= VENT.faceSlack and (offset - normal * offset:Dot(normal)).Magnitude <= VENT.litReach then
			return true
		end
	end
	return false
end

local function wispCandidates(level: Level, random: Random): { Spot }
	local list = {}
	for row = 0, level.grid - 1 do
		for column = 0, level.grid - 1 do
			local x = level.min.X + (column + 0.5) * level.cell + random:NextNumber(-WISP.jitter, WISP.jitter)
			local z = level.min.Z + (row + 0.5) * level.cell + random:NextNumber(-WISP.jitter, WISP.jitter)
			local point = Vector3.new(x, level.min.Y + WATER_TOP + WISP.lift, z)
			if blockedFloor(level, point) or nearAny(level.tvBoxes, point, 2) then
				continue
			end
			table.insert(list, { kind = "Wisp", cframe = CFrame.new(point), lit = wispLit(level, point) })
		end
	end
	return list
end

local function ventCandidates(level: Level, random: Random): { Spot }
	local list = {}
	local collision = level.map:FindFirstChild(COLLISION_NAME)
	if not collision then
		return list
	end
	local y = level.min.Y + WATER_TOP + VENT.height
	for _, part in collision:GetChildren() do
		if not (part:IsA("BasePart") and string.match(part.Name, WALL_PATTERN)) then
			continue
		end
		local alongX = part.Size.X > part.Size.Z
		local axis = if alongX then Vector3.xAxis else Vector3.zAxis
		local across = if alongX then Vector3.zAxis else Vector3.xAxis
		local length = if alongX then part.Size.X else part.Size.Z
		local thickness = if alongX then part.Size.Z else part.Size.X
		local reach = length / 2 - VENT.endMargin
		for _, sign in { -1, 1 } do
			local normal = across * sign
			local faceCenter = flat(part.Position) + normal * (thickness / 2)
			local acrossValue = faceCenter:Dot(across)
			local lowest = level.min:Dot(across)
			local highest = level.max:Dot(across)
			if acrossValue <= lowest + 1 or acrossValue >= highest - 1 then
				continue
			end
			local startValue = part.Position:Dot(axis) - reach
			local lowValue = level.min:Dot(axis)
			for index = 0, level.grid - 1 do
				local centerValue = lowValue + (index + 0.5) * level.cell
				local value = centerValue + random:NextNumber(-VENT.jitter, VENT.jitter)
				if value < startValue or value > startValue + reach * 2 then
					continue
				end
				local face = faceCenter + axis * (value - part.Position:Dot(axis)) + Vector3.new(0, y, 0)
				local probe = face + normal * 0.5
				if nearAny(level.tvBoxes, probe, VENT.tvMargin) or blockedFloor(level, probe) then
					continue
				end
				local position = face - normal * VENT.depth
				table.insert(list, {
					kind = "Vent",
					cframe = CFrame.lookAt(position, position + normal),
					lit = ventLit(level, face, normal),
				})
			end
		end
	end
	return list
end

local function shuffle(list: { Spot }, random: Random)
	for index = #list, 2, -1 do
		local other = random:NextInteger(1, index)
		list[index], list[other] = list[other], list[index]
	end
end

local function pick(candidates: { Spot }, chosen: { Spot }, total: number, litTarget: number, spacing: number): number
	local added = 0
	local function spaced(spot: Spot): boolean
		for _, other in chosen do
			if other.kind == spot.kind and flatDistance(other.cframe.Position, spot.cframe.Position) < spacing then
				return false
			end
		end
		return true
	end
	for pass = 1, 2 do
		for _, spot in candidates do
			if added >= total then
				return added
			end
			if pass == 1 and (not spot.lit or added >= litTarget) then
				continue
			end
			if table.find(chosen, spot) or not spaced(spot) then
				continue
			end
			table.insert(chosen, spot)
			added += 1
		end
	end
	return added
end

local function layout(map: Model): ({ Spot }, { [string]: number })
	local level = readLevel(map)
	local random = Random.new(SEED)
	local vents = ventCandidates(level, random)
	local wisps = wispCandidates(level, random)
	shuffle(vents, random)
	shuffle(wisps, random)
	local chosen: { Spot } = {}
	local ventCount = pick(vents, chosen, VENT.count, VENT.litCount, VENT.spacing)
	local wispCount = pick(wisps, chosen, WISP.count, math.floor(WISP.count * WISP.litShare + 0.5), WISP.spacing)
	local lit = 0
	for _, spot in chosen do
		if spot.lit then
			lit += 1
		end
	end
	return chosen,
		{
			ventCandidates = #vents,
			wispCandidates = #wisps,
			vents = ventCount,
			wisps = wispCount,
			lit = lit,
			screens = #level.screens,
		}
end

local function sequence(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

local function buildEmitter(anchor: BasePart, kind: Kind)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Steam"
	emitter.Texture = TEXTURE
	emitter.Color = ColorSequence.new(COLOR)
	emitter.LightEmission = 0
	emitter.LightInfluence = kind.lightInfluence
	emitter.Brightness = kind.brightness
	emitter.Size = sequence(kind.size)
	emitter.Transparency = sequence(kind.transparency)
	emitter.Lifetime = NumberRange.new(kind.lifetime[1], kind.lifetime[2])
	emitter.Speed = NumberRange.new(kind.speed[1], kind.speed[2])
	emitter.Rate = kind.rate
	emitter.SpreadAngle = Vector2.new(kind.spread, kind.spread)
	emitter.EmissionDirection = kind.direction
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Acceleration = kind.acceleration
	emitter.Drag = kind.drag
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-kind.rotSpeed, kind.rotSpeed)
	emitter.Orientation = Enum.ParticleOrientation.FacingCamera
	emitter.ZOffset = kind.zOffset
	emitter.Enabled = true
	emitter.Parent = anchor
end

local function build(map: Model, spots: { Spot }, offset: Vector3): Model
	local old = map:FindFirstChild(STEAM_NAME)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = STEAM_NAME
	local counters: { [string]: number } = {}
	for _, spot in spots do
		local kind = KINDS[spot.kind]
		counters[spot.kind] = (counters[spot.kind] or 0) + 1
		local anchor = Instance.new("Part")
		anchor.Name = string.format("%s_%02d", spot.kind, counters[spot.kind])
		anchor.Size = kind.partSize
		anchor.CFrame = spot.cframe + offset
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.CastShadow = false
		anchor.Transparency = 1
		anchor:SetAttribute("SteamKind", spot.kind)
		anchor:SetAttribute("SteamLit", spot.lit)
		buildEmitter(anchor, kind)
		anchor.Parent = model
	end
	model.Parent = map
	return model
end

local function encode(value: { [string]: any }): string
	return HttpService:JSONEncode(value)
end

local function clearPreview(): boolean
	local container = Workspace:FindFirstChild(PREVIEW_CONTAINER)
	local preview = container and container:FindFirstChild(PREVIEW_NAME)
	if preview then
		preview:Destroy()
		return true
	end
	return false
end

return function(mode: "plan" | "preview" | "clear" | "apply" | "revert"): string
	if mode == "plan" then
		local _, report = layout(findMap())
		return encode(report)
	elseif mode == "preview" then
		local map = findMap()
		local spots, report = layout(map)
		clearPreview()
		local container = Workspace:FindFirstChild(PREVIEW_CONTAINER)
		assert(container, "Workspace." .. PREVIEW_CONTAINER .. " is missing; load the recipe with load_modules first")
		local copy = map:Clone()
		local terrain = copy:FindFirstChildWhichIsA("TerrainRegion")
		if terrain then
			terrain:Destroy()
		end
		local old = copy:FindFirstChild(STEAM_NAME)
		if old then
			old:Destroy()
		end
		copy.Name = PREVIEW_NAME
		copy:PivotTo(copy:GetPivot() + Vector3.new(0, PREVIEW_LIFT, 0))
		copy.Parent = container
		build(copy, spots, Vector3.new(0, PREVIEW_LIFT, 0))
		report.preview = copy:GetFullName()
		report.lift = PREVIEW_LIFT
		return encode(report)
	elseif mode == "clear" then
		return encode({ cleared = clearPreview() })
	elseif mode == "apply" then
		local map = findMap()
		local spots, report = layout(map)
		ChangeHistoryService:SetWaypoint("Before Signal Maze steam")
		build(map, spots, Vector3.zero)
		map:SetAttribute("SteamSeed", SEED)
		ChangeHistoryService:SetWaypoint("After Signal Maze steam")
		return encode(report)
	elseif mode == "revert" then
		local map = findMap()
		ChangeHistoryService:SetWaypoint("Before Signal Maze steam revert")
		local steam = map:FindFirstChild(STEAM_NAME)
		if steam then
			steam:Destroy()
		end
		map:SetAttribute("SteamSeed", nil)
		ChangeHistoryService:SetWaypoint("After Signal Maze steam revert")
		return encode({ removed = steam ~= nil })
	end
	error("Unknown mode " .. tostring(mode) .. "; use plan, preview, clear, apply or revert")
end
