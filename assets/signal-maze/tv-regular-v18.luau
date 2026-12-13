local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local SEED = 20261212
local BUILD_VERSION = 18
local MAPS_FOLDER = "Maps"
local MAP_NAME = "SignalMaze"
local WORK_NAME = "SignalMaze_V18Work"
local PREVIEW_NAME = "SignalMaze_V18Preview"
local LIFT = 3000
local TV_TAG = "MonsterTV"
local SHAFT_NAME = "EntryShaft"
local COLLISION_NAME = "Collision"
local FLOOR_NAME = "Floor"
local CEILING_NAME = "Ceiling_RemoveForLayoutView"
local OBSTACLE_NAMES = { "FleshColumns", "FleshCord", "Pot_For_Flesh_World" }
local MIN_WIDTH = 10
local MAX_WIDTH = 12
local MAX_GLASS_HEIGHT = 19.5
local MIN_BOTTOM = 0.75
local CEILING_CLEARANCE = 1.5
local OVERLAP_PADDING = 0.3
local BACK_TO_BACK = -0.7
local OBSTACLE_PADDING = 0.25
local EDGE_INSET = 0.6
local PROBE_FRONT = 3
local PROBE_DEPTH = 12
local SIDE_PROBE_FRONT = 0.3
local WIDTH_STEP = 0.5
local SLIDE_STEP = 0.5
local SLIDE_MAX = 8
local JOINT_STEP = 1
local JOINT_REACH = 8
local JOINT_SHRINK_COST = 3
local FALLBACK_WIDTH = 9
local SHIFT_STEP = 0.5
local SHIFT_MAX = 4
local SHIFT_WEIGHT = 0.75
local STAND_OFF = 8
local FLOOR_PROBE = 40
local CLEARANCE = Vector3.new(7, 8, 6)
local PUSH_PER_SCALE = 0.6
local MAX_PUSH = 1.4
local PUSH_TOLERANCE = 0.05
local SPAWN_NAME = "MonsterSpawn"
local SPAWN_DISTANCE = 2.5
local RED_RANGE = { 14, 36 }
local STATIC_RANGE = { 12, 28 }
local RANGE_BASE = 9
local RANGE_PER_STUD = 2.2
local BRIGHTNESS_LIMITS = { 0.45, 1.05 }
local FROM_PIVOT = "RegFromPivot"
local FROM_SCALE = "RegFromScale"
local FROM_TV_SCALE = "RegFromTvScale"
local FROM_SIZE_CLASS = "RegFromSizeClass"
local FROM_SCREEN_SIZE = "RegFromScreenSize"
local FROM_POSITION = "RegFromPosition"
local FROM_BRIGHTNESS = "RegFromBrightness"
local FROM_RANGE = "RegFromRange"
local FROM_BUILD = "RegFromBuildVersion"

type Settings = {
	name: string?,
	minWidth: number?,
	fallbackWidth: number?,
	maxWidth: number?,
	maxGlassHeight: number?,
	hideCeiling: boolean?,
}

type Level = {
	root: Model,
	floorTop: number,
	ceiling: number,
	collisionParams: RaycastParams,
	floorParams: RaycastParams,
	clearanceParams: OverlapParams,
	obstacleParams: OverlapParams,
}

type Tv = {
	key: string,
	model: Model,
	housing: BasePart,
	glass: BasePart,
	front: Vector3,
	right: Vector3,
	anchor: Vector3,
	depth: number,
	baseScale: number,
	scale: number,
	pivot: CFrame,
	width: number,
	target: number,
	bottomLimit: number,
	upper: boolean,
	ignored: { [BasePart]: boolean },
	changed: boolean,
	reason: string?,
	slide: number,
	shift: number,
	minimum: Vector3,
	maximum: Vector3,
}

type Placement = {
	key: string,
	scale: number,
	pivot: CFrame,
}

local function flat(vector: Vector3): Vector3
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > 0.001 then value.Unit else Vector3.zAxis
end

local function pushFor(factor: number): number
	return math.clamp((factor - 1) * PUSH_PER_SCALE, 0, MAX_PUSH)
end

local function seedOf(name: string): number
	local hash = SEED
	for index = 1, #name do
		hash = (hash * 31 + string.byte(name, index)) % 2147483647
	end
	return hash
end

local function sizeClassOf(factor: number): string
	return if factor >= 1.8 then "Giant" elseif factor >= 1.2 then "Large" elseif factor >= 0.8 then "Medium" else "Small"
end

local function partsOf(model: Model): (BasePart?, BasePart?)
	local housing = model:FindFirstChild("Housing")
	local glass = model:FindFirstChild("BroadcastGlass")
	if not housing or not housing:IsA("BasePart") or not glass or not glass:IsA("BasePart") then
		return nil, nil
	end
	return housing, glass
end

local function anchorOf(housing: BasePart, glass: BasePart): Vector3
	local frontCenter = glass.CFrame:PointToWorldSpace(Vector3.new(0, 0, -glass.Size.Z / 2))
	local bottom = housing.Position.Y - housing.ExtentsSize.Y / 2
	return Vector3.new(frontCenter.X, bottom, frontCenter.Z)
end

local function baseScaleOf(model: Model): number
	local baseScale = model:GetAttribute("BaseScale")
	return if type(baseScale) == "number" and baseScale > 0 then baseScale else 1
end

local function spawnOf(glass: BasePart): Attachment?
	local spawn = glass:FindFirstChild(SPAWN_NAME)
	return if spawn and spawn:IsA("Attachment") then spawn else nil
end

local function lightOf(glass: BasePart): SurfaceLight?
	return glass:FindFirstChildOfClass("SurfaceLight")
end

local function keyOf(root: Instance, model: Model): string
	local names = {}
	local current: Instance? = model
	while current and current ~= root do
		table.insert(names, 1, current.Name)
		current = current.Parent
	end
	return table.concat(names, "/")
end

local function collect(root: Instance): { Model }
	local shaft = root:FindFirstChild(SHAFT_NAME)
	local list = {}
	for _, model in root:GetDescendants() do
		if not model:IsA("Model") or not CollectionService:HasTag(model, TV_TAG) then
			continue
		end
		if shaft and model:IsDescendantOf(shaft) then
			continue
		end
		if partsOf(model) then
			table.insert(list, model)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

local function restore(model: Model): boolean
	local fromScale = model:GetAttribute(FROM_SCALE)
	local fromPivot = model:GetAttribute(FROM_PIVOT)
	if type(fromScale) ~= "number" or typeof(fromPivot) ~= "CFrame" then
		return false
	end
	model:ScaleTo(fromScale)
	model:PivotTo(fromPivot)
	model:SetAttribute("TvScale", model:GetAttribute(FROM_TV_SCALE))
	model:SetAttribute("SizeClass", model:GetAttribute(FROM_SIZE_CLASS))
	model:SetAttribute("ScreenSize", model:GetAttribute(FROM_SCREEN_SIZE))
	for _, name in { FROM_SCALE, FROM_PIVOT, FROM_TV_SCALE, FROM_SIZE_CLASS, FROM_SCREEN_SIZE } do
		model:SetAttribute(name, nil)
	end
	local _, glass = partsOf(model)
	if glass then
		local spawn = spawnOf(glass)
		if spawn then
			local position = spawn:GetAttribute(FROM_POSITION)
			if typeof(position) == "Vector3" then
				spawn.Position = position
			end
			spawn:SetAttribute(FROM_POSITION, nil)
		end
		local light = lightOf(glass)
		if light then
			local brightness = light:GetAttribute(FROM_BRIGHTNESS)
			local range = light:GetAttribute(FROM_RANGE)
			if type(brightness) == "number" then
				light.Brightness = brightness
			end
			if type(range) == "number" then
				light.Range = range
			end
			light:SetAttribute(FROM_BRIGHTNESS, nil)
			light:SetAttribute(FROM_RANGE, nil)
		end
	end
	return true
end

local function remember(model: Model, glass: BasePart)
	model:SetAttribute(FROM_SCALE, model:GetScale())
	model:SetAttribute(FROM_PIVOT, model:GetPivot())
	model:SetAttribute(FROM_TV_SCALE, model:GetAttribute("TvScale"))
	model:SetAttribute(FROM_SIZE_CLASS, model:GetAttribute("SizeClass"))
	model:SetAttribute(FROM_SCREEN_SIZE, model:GetAttribute("ScreenSize"))
	local spawn = spawnOf(glass)
	if spawn then
		spawn:SetAttribute(FROM_POSITION, spawn.Position)
	end
	local light = lightOf(glass)
	if light then
		light:SetAttribute(FROM_BRIGHTNESS, light.Brightness)
		light:SetAttribute(FROM_RANGE, light.Range)
	end
end

local function finish(model: Model)
	local housing, glass = partsOf(model)
	if not housing or not glass then
		return
	end
	local front = flat(model:GetPivot().LookVector)
	local factor = model:GetScale() / baseScaleOf(model)
	local spawn = spawnOf(glass)
	if spawn then
		spawn.WorldPosition = glass.Position + front * SPAWN_DISTANCE
	end
	model:SetAttribute("ScreenSize", Vector2.new(glass.Size.X, glass.Size.Y))
	local baseTvScale = model:GetAttribute("BaseTvScale")
	if type(baseTvScale) == "number" then
		model:SetAttribute("TvScale", math.round(baseTvScale * factor * 100) / 100)
	end
	model:SetAttribute("SizeClass", sizeClassOf(factor))
	local light = lightOf(glass)
	if light then
		local signal = glass:FindFirstChild("Signal")
		local red = signal ~= nil and signal:FindFirstChild("RedSilhouette") ~= nil
		local limits = if red then RED_RANGE else STATIC_RANGE
		local baseBrightness = light:GetAttribute("BaseLightBrightness")
		local brightness = if type(baseBrightness) == "number" then baseBrightness * math.sqrt(factor) else light.Brightness
		light.Brightness = math.clamp(brightness, BRIGHTNESS_LIMITS[1], BRIGHTNESS_LIMITS[2])
		light.Range = math.clamp(RANGE_BASE + RANGE_PER_STUD * glass.Size.X, limits[1], limits[2])
	end
end

local function bounds(model: Model): (Vector3, Vector3)
	local cframe, size = model:GetBoundingBox()
	local half = size / 2
	local minimum = Vector3.one * math.huge
	local maximum = -Vector3.one * math.huge
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local corner = cframe:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z))
				minimum = minimum:Min(corner)
				maximum = maximum:Max(corner)
			end
		end
	end
	return minimum, maximum
end

local function overlaps(a: Tv, b: Tv): boolean
	local pad = OVERLAP_PADDING
	return a.minimum.X < b.maximum.X - pad
		and a.maximum.X > b.minimum.X + pad
		and a.minimum.Y < b.maximum.Y - pad
		and a.maximum.Y > b.minimum.Y + pad
		and a.minimum.Z < b.maximum.Z - pad
		and a.maximum.Z > b.minimum.Z + pad
end

local function basePlane(model: Model, anchor: Vector3, front: Vector3): number
	local current = anchor:Dot(front)
	local basePivot = model:GetAttribute("BasePivot")
	if typeof(basePivot) ~= "CFrame" then
		return current - pushFor(model:GetScale() / baseScaleOf(model))
	end
	local pivot = model:GetPivot()
	local offset = pivot:VectorToObjectSpace(anchor - pivot.Position) * (baseScaleOf(model) / model:GetScale())
	local baseAnchor = basePivot.Position + basePivot:VectorToWorldSpace(offset)
	local push = current - baseAnchor:Dot(front)
	if push < -PUSH_TOLERANCE or push > MAX_PUSH + PUSH_TOLERANCE then
		return current - pushFor(model:GetScale() / baseScaleOf(model))
	end
	return baseAnchor:Dot(front)
end

local function obstacleParts(level: Level, part: BasePart): { BasePart }
	local size = (part.Size - Vector3.one * OBSTACLE_PADDING * 2):Max(Vector3.one * 0.1)
	return workspace:GetPartBoundsInBox(part.CFrame, size, level.obstacleParams)
end

local function place(tv: Tv, width: number, slide: number, shift: number)
	local model = tv.model
	local ratio = width / tv.width
	local scale = tv.scale * ratio
	model:ScaleTo(scale)
	local factor = scale / tv.baseScale
	local anchor = tv.anchor + tv.right * slide + Vector3.yAxis * shift
	local target = anchor + tv.front * (tv.depth + pushFor(factor) - anchor:Dot(tv.front))
	model:PivotTo(model:GetPivot() + (target - anchorOf(tv.housing, tv.glass)))
	tv.slide = slide
	tv.shift = shift
	tv.minimum, tv.maximum = bounds(model)
end

local function backed(tv: Tv, level: Level): boolean
	local housing = tv.housing
	local frontCenter = tv.glass.CFrame:PointToWorldSpace(Vector3.new(0, 0, -tv.glass.Size.Z / 2))
	local halfWidth = housing.Size.X / 2 - EDGE_INSET
	local bottom = housing.Position.Y - housing.Size.Y / 2
	for _, side in { -1, 1 } do
		for _, height in { 0.25, 0.85 } do
			local point = Vector3.new(frontCenter.X, bottom + housing.Size.Y * height, frontCenter.Z) + tv.right * side * halfWidth
			if not workspace:Raycast(point + tv.front * PROBE_FRONT, -tv.front * PROBE_DEPTH, level.collisionParams) then
				return false
			end
		end
		local start = frontCenter + tv.front * SIDE_PROBE_FRONT
		if workspace:Raycast(start, tv.right * side * (housing.Size.X / 2 + 0.3), level.collisionParams) then
			return false
		end
	end
	return true
end

local function usable(tv: Tv, level: Level, maxGlassHeight: number): boolean
	local glass = tv.glass.Position
	local stand = glass + tv.front * STAND_OFF
	local hit = workspace:Raycast(Vector3.new(stand.X, glass.Y, stand.Z), Vector3.new(0, -FLOOR_PROBE, 0), level.floorParams)
	if not hit or glass.Y - hit.Position.Y > maxGlassHeight then
		return false
	end
	local center = Vector3.new(stand.X, hit.Position.Y + CLEARANCE.Y / 2 + 1, stand.Z)
	return #workspace:GetPartBoundsInBox(CFrame.new(center), CLEARANCE, level.clearanceParams) == 0
end

local function blocker(tv: Tv, list: { Tv }, level: Level, maxGlassHeight: number): string?
	local housing = tv.housing
	local bottom = housing.Position.Y - housing.ExtentsSize.Y / 2
	local top = housing.Position.Y + housing.ExtentsSize.Y / 2
	if bottom < tv.bottomLimit - 0.01 then
		return "floor"
	end
	if top > level.ceiling - CEILING_CLEARANCE then
		return "ceiling"
	end
	if tv.glass.Position.Y - level.floorTop > maxGlassHeight then
		return "height"
	end
	if not backed(tv, level) then
		return "wall"
	end
	for _, other in list do
		if other ~= tv and other.front:Dot(tv.front) > BACK_TO_BACK and overlaps(tv, other) then
			return other.model.Name
		end
	end
	for _, part in obstacleParts(level, housing) do
		if not tv.ignored[part] then
			return part:GetFullName()
		end
	end
	if not usable(tv, level, maxGlassHeight) then
		return "exit"
	end
	return nil
end

local function fits(tv: Tv, list: { Tv }, level: Level, maxGlassHeight: number): boolean
	return blocker(tv, list, level, maxGlassHeight) == nil
end

local function offsets(): { { number } }
	local list = {}
	local slides = math.floor(SLIDE_MAX / SLIDE_STEP)
	local shifts = math.floor(SHIFT_MAX / SHIFT_STEP)
	for i = -slides, slides do
		for j = -shifts, shifts do
			if i ~= 0 or j ~= 0 then
				table.insert(list, { i * SLIDE_STEP, j * SHIFT_STEP })
			end
		end
	end
	table.sort(list, function(a, b)
		local costA = math.abs(a[1]) + math.abs(a[2]) * SHIFT_WEIGHT
		local costB = math.abs(b[1]) + math.abs(b[2]) * SHIFT_WEIGHT
		if math.abs(costA - costB) > 0.001 then
			return costA < costB
		end
		if a[2] ~= b[2] then
			return a[2] > b[2]
		end
		return a[1] < b[1]
	end)
	return list
end

local function widthsFrom(high: number, low: number): { number }
	local list = { high }
	local value = high - WIDTH_STEP
	while value > low + 0.001 do
		table.insert(list, value)
		value -= WIDTH_STEP
	end
	if high > low + 0.001 then
		table.insert(list, low)
	end
	return list
end

local function prepare(root: Model, settings: Settings): (Level, { Tv })
	local collision = root:FindFirstChild(COLLISION_NAME)
	assert(collision, MAP_NAME .. "." .. COLLISION_NAME .. " not found")
	local floorModel = root:FindFirstChild(FLOOR_NAME)
	assert(floorModel, MAP_NAME .. "." .. FLOOR_NAME .. " not found")
	local floorPart = floorModel:FindFirstChildWhichIsA("BasePart", true)
	assert(floorPart, "floor part not found")
	local ceilingModel = root:FindFirstChild(CEILING_NAME)
	local ceilingPart = ceilingModel and ceilingModel:FindFirstChildWhichIsA("BasePart", true)
	local floorTop = floorPart.Position.Y + floorPart.Size.Y / 2
	local ceiling = if ceilingPart then ceilingPart.Position.Y - ceilingPart.Size.Y / 2 else floorTop + 32

	local collisionParams = RaycastParams.new()
	collisionParams.FilterType = Enum.RaycastFilterType.Include
	collisionParams.FilterDescendantsInstances = { collision }
	local floorParams = RaycastParams.new()
	floorParams.FilterType = Enum.RaycastFilterType.Include
	floorParams.FilterDescendantsInstances = { floorModel }
	local clearanceParams = OverlapParams.new()
	clearanceParams.FilterType = Enum.RaycastFilterType.Include
	clearanceParams.FilterDescendantsInstances = { collision }
	local obstacles = {}
	for _, name in OBSTACLE_NAMES do
		local child = root:FindFirstChild(name)
		if child then
			table.insert(obstacles, child)
		end
	end
	local obstacleParams = OverlapParams.new()
	obstacleParams.FilterType = Enum.RaycastFilterType.Include
	obstacleParams.FilterDescendantsInstances = obstacles

	local level: Level = {
		root = root,
		floorTop = floorTop,
		ceiling = ceiling,
		collisionParams = collisionParams,
		floorParams = floorParams,
		clearanceParams = clearanceParams,
		obstacleParams = obstacleParams,
	}

	local minWidth = settings.minWidth or MIN_WIDTH
	local maxWidth = math.max(settings.maxWidth or MAX_WIDTH, minWidth)
	local list: { Tv } = {}
	for _, model in collect(root) do
		local housing, glass = partsOf(model)
		assert(housing and glass, model.Name .. " has no housing or glass")
		local front = flat(model:GetPivot().LookVector)
		local anchor = anchorOf(housing, glass)
		local ignored = {}
		for _, part in obstacleParts(level, housing) do
			ignored[part] = true
		end
		local tv: Tv = {
			key = keyOf(root, model),
			model = model,
			housing = housing,
			glass = glass,
			front = front,
			right = front:Cross(Vector3.yAxis),
			anchor = anchor,
			depth = basePlane(model, anchor, front),
			baseScale = baseScaleOf(model),
			scale = model:GetScale(),
			pivot = model:GetPivot(),
			width = housing.Size.X,
			target = Random.new(seedOf(model.Name)):NextNumber(minWidth, maxWidth),
			bottomLimit = math.min(anchor.Y, floorTop + MIN_BOTTOM),
			upper = string.find(model.Name, "_Upper", 1, true) ~= nil,
			ignored = ignored,
			changed = false,
			reason = nil,
			slide = 0,
			shift = 0,
			minimum = Vector3.zero,
			maximum = Vector3.zero,
		}
		tv.minimum, tv.maximum = bounds(model)
		table.insert(list, tv)
	end
	return level, list
end

type State = {
	scale: number,
	pivot: CFrame,
	slide: number,
	shift: number,
}

local function save(tv: Tv): State
	return { scale = tv.model:GetScale(), pivot = tv.model:GetPivot(), slide = tv.slide, shift = tv.shift }
end

local function load(tv: Tv, state: State)
	tv.model:ScaleTo(state.scale)
	tv.model:PivotTo(state.pivot)
	tv.slide = state.slide
	tv.shift = state.shift
	tv.minimum, tv.maximum = bounds(tv.model)
end

local function sideNeighbors(tv: Tv, list: { Tv }): (Tv?, Tv?)
	local left: Tv? = nil
	local right: Tv? = nil
	local leftDistance = math.huge
	local rightDistance = math.huge
	local center = tv.anchor + tv.right * tv.slide
	for _, other in list do
		if other == tv or other.front:Dot(tv.front) < 0.95 then
			continue
		end
		local offset = other.housing.Position - center
		if math.abs(offset:Dot(tv.front)) > 3 then
			continue
		end
		if other.minimum.Y > tv.maximum.Y + 1 or other.maximum.Y < tv.minimum.Y - 1 then
			continue
		end
		local along = offset:Dot(tv.right)
		local gap = math.abs(along) - other.housing.Size.X / 2
		if gap > MAX_WIDTH / 2 + SLIDE_MAX + JOINT_REACH then
			continue
		end
		if along < 0 and gap < leftDistance then
			left, leftDistance = other, gap
		elseif along >= 0 and gap < rightDistance then
			right, rightDistance = other, gap
		end
	end
	return left, right
end

local function arrange(tv: Tv, width: number, floorWidth: number, list: { Tv }, level: Level, maxGlassHeight: number): boolean
	place(tv, width, tv.slide, tv.shift)
	local left, right = sideNeighbors(tv, list)
	if not left and not right then
		return false
	end
	local own = save(tv)
	local leftState = if left then save(left) else nil
	local rightState = if right then save(right) else nil
	local steps = math.floor(JOINT_REACH / JOINT_STEP)
	local slides = math.floor(SLIDE_MAX / JOINT_STEP)
	local leftWidths = if left then { left.housing.Size.X } else { 0 }
	local rightWidths = if right then { right.housing.Size.X } else { 0 }
	if left and left.housing.Size.X > floorWidth + 0.01 then
		table.insert(leftWidths, floorWidth)
	end
	if right and right.housing.Size.X > floorWidth + 0.01 then
		table.insert(rightWidths, floorWidth)
	end
	local combos = {}
	for a = -slides, slides do
		for l = 0, if left then steps else 0 do
			for r = 0, if right then steps else 0 do
				for li, leftWidth in leftWidths do
					for ri, rightWidth in rightWidths do
						local cost = math.abs(a) + l + r + (li - 1) * JOINT_SHRINK_COST + (ri - 1) * JOINT_SHRINK_COST
						table.insert(combos, { a * JOINT_STEP, l * JOINT_STEP, r * JOINT_STEP, cost, leftWidth, rightWidth })
					end
				end
			end
		end
	end
	table.sort(combos, function(x, y)
		if x[4] ~= y[4] then
			return x[4] < y[4]
		end
		if x[1] ~= y[1] then
			return math.abs(x[1]) < math.abs(y[1])
		end
		if x[2] ~= y[2] then
			return x[2] < y[2]
		end
		return x[3] < y[3]
	end)
	for _, combo in combos do
		local leftMoved = left ~= nil and (combo[2] ~= 0 or combo[5] < left.housing.Size.X - 0.01)
		local rightMoved = right ~= nil and (combo[3] ~= 0 or combo[6] < right.housing.Size.X - 0.01)
		if left and leftState then
			if leftMoved then
				place(left, combo[5], leftState.slide - combo[2], leftState.shift)
			else
				load(left, leftState)
			end
		end
		if right and rightState then
			if rightMoved then
				place(right, combo[6], rightState.slide + combo[3], rightState.shift)
			else
				load(right, rightState)
			end
		end
		place(tv, width, own.slide + combo[1], own.shift)
		if
			fits(tv, list, level, maxGlassHeight)
			and (not leftMoved or fits(left :: Tv, list, level, maxGlassHeight))
			and (not rightMoved or fits(right :: Tv, list, level, maxGlassHeight))
		then
			if left and leftMoved then
				left.changed = true
			end
			if right and rightMoved then
				right.changed = true
			end
			return true
		end
		if left and leftState and leftMoved then
			load(left, leftState)
		end
		if right and rightState and rightMoved then
			load(right, rightState)
		end
	end
	if left and leftState then
		load(left, leftState)
	end
	if right and rightState then
		load(right, rightState)
	end
	load(tv, own)
	return false
end

local function settle(
	tv: Tv,
	width: number,
	floorWidth: number,
	list: { Tv },
	level: Level,
	maxGlassHeight: number,
	candidates: { { number } }
): boolean
	local baseSlide = tv.slide
	local baseShift = tv.shift
	for _, offset in candidates do
		place(tv, width, baseSlide + offset[1], baseShift + offset[2])
		if fits(tv, list, level, maxGlassHeight) then
			return true
		end
	end
	place(tv, width, baseSlide, baseShift)
	return arrange(tv, width, floorWidth, list, level, maxGlassHeight)
end

local function fit(level: Level, list: { Tv }, settings: Settings)
	local minWidth = settings.minWidth or MIN_WIDTH
	local maxWidth = math.max(settings.maxWidth or MAX_WIDTH, minWidth)
	local fallbackWidth = math.min(settings.fallbackWidth or FALLBACK_WIDTH, minWidth)
	local maxGlassHeight = settings.maxGlassHeight or MAX_GLASS_HEIGHT
	local pending: { Tv } = {}
	for _, tv in list do
		local regular = tv.width >= minWidth - 0.01 and tv.width <= maxWidth + 0.01
		if not regular or not fits(tv, list, level, maxGlassHeight) then
			table.insert(pending, tv)
		end
	end
	table.sort(pending, function(a, b)
		if a.upper ~= b.upper then
			return not a.upper
		end
		return a.model.Name < b.model.Name
	end)

	local candidates = offsets()
	local stuck: { Tv } = {}
	local narrow = 0
	for _, tv in pending do
		local placed = false
		local kept = false
		local original = save(tv)
		for _, width in widthsFrom(math.clamp(tv.housing.Size.X, minWidth, maxWidth), minWidth) do
			place(tv, width, tv.slide, tv.shift)
			if fits(tv, list, level, maxGlassHeight) then
				placed = true
				break
			end
		end
		if not placed then
			tv.reason = blocker(tv, list, level, maxGlassHeight)
			placed = settle(tv, minWidth, minWidth, list, level, maxGlassHeight, candidates)
		end
		if not placed and fallbackWidth < minWidth then
			load(tv, original)
			if original.scale / tv.scale * tv.width >= fallbackWidth - 0.01 and fits(tv, list, level, maxGlassHeight) then
				placed = true
				kept = true
			else
				for _, width in widthsFrom(minWidth - WIDTH_STEP, fallbackWidth) do
					place(tv, width, original.slide, original.shift)
					if fits(tv, list, level, maxGlassHeight) then
						placed = true
						break
					end
				end
				if not placed then
					load(tv, original)
					placed = settle(tv, fallbackWidth, fallbackWidth, list, level, maxGlassHeight, candidates)
				end
			end
			if placed then
				narrow += 1
			end
		end
		if placed then
			tv.changed = tv.changed or not kept
		else
			load(tv, original)
			table.insert(stuck, tv)
		end
	end

	local grown = 0
	for _, tv in list do
		if not tv.changed then
			continue
		end
		local current = tv.housing.Size.X
		if tv.target <= current + 0.01 then
			continue
		end
		for _, width in widthsFrom(tv.target, current) do
			if width <= current + 0.01 then
				break
			end
			place(tv, width, tv.slide, tv.shift)
			if fits(tv, list, level, maxGlassHeight) then
				grown += 1
				break
			end
			place(tv, current, tv.slide, tv.shift)
		end
	end
	return stuck, grown, narrow
end

local function summarize(level: Level, list: { Tv }, stuck: { Tv }, grown: number, narrow: number, settings: Settings)
	local maxGlassHeight = settings.maxGlassHeight or MAX_GLASS_HEIGHT
	local widths = {}
	local unusable = {}
	local moved = 0
	local lines = {}
	for _, tv in list do
		table.insert(widths, tv.housing.Size.X)
		if not usable(tv, level, maxGlassHeight) then
			table.insert(unusable, tv.model.Name)
		end
	end
	local changed = 0
	for _, tv in list do
		if tv.changed then
			changed += 1
			if tv.slide ~= 0 or tv.shift ~= 0 then
				moved += 1
			end
			table.insert(
				lines,
				string.format(
					"%s %.1f -> %.1f%s",
					tv.model.Name,
					tv.width,
					tv.housing.Size.X,
					if tv.slide ~= 0 or tv.shift ~= 0 then string.format(" slide %.1f up %.1f", tv.slide, tv.shift) else ""
				)
			)
		end
	end
	table.sort(widths)
	local stuckNames = {}
	for _, tv in stuck do
		table.insert(stuckNames, string.format("%s %.1f (%s)", tv.model.Name, tv.width, tv.reason or "?"))
	end
	local highest = 0
	for _, tv in list do
		highest = math.max(highest, tv.glass.Position.Y - level.floorTop)
	end
	return {
		screens = #list,
		changed = changed,
		grownPastMinimum = grown,
		narrow = narrow,
		moved = moved,
		stuck = stuckNames,
		unusable = unusable,
		smallest = math.round(widths[1] * 10) / 10,
		median = math.round(widths[math.max(1, #widths // 2)] * 10) / 10,
		largest = math.round(widths[#widths] * 10) / 10,
		highestGlass = math.round(highest * 10) / 10,
		changes = lines,
	}
end

local function findMap(): Model
	local maps = ServerStorage:FindFirstChild(MAPS_FOLDER)
	local map = maps and maps:FindFirstChild(MAP_NAME)
	assert(map and map:IsA("Model"), "ServerStorage." .. MAPS_FOLDER .. "." .. MAP_NAME .. " not found")
	return map
end

local function workCopy(source: Model, name: string): Model
	local container = workspace:FindFirstChild("LumenPreview")
	assert(container, "Workspace.LumenPreview not found; load this recipe with lumen load_modules first")
	local old = container:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local copy = source:Clone()
	copy.Name = name
	local terrain = copy:FindFirstChildOfClass("TerrainRegion")
	if terrain then
		terrain:Destroy()
	end
	copy:PivotTo(copy:GetPivot() + Vector3.new(0, LIFT, 0))
	copy.Parent = container
	for _, model in collect(copy) do
		restore(model)
	end
	return copy
end

local function run(copy: Model, settings: Settings)
	local level, list = prepare(copy, settings)
	local stuck, grown, narrow = fit(level, list, settings)
	for _, tv in list do
		if tv.changed then
			finish(tv.model)
		end
	end
	return list, summarize(level, list, stuck, grown, narrow, settings)
end

return function(mode: string, options: Settings?)
	local settings: Settings = options or {}
	if mode == "plan" then
		local copy = workCopy(findMap(), WORK_NAME)
		local _, result = run(copy, settings)
		copy:Destroy()
		return result
	elseif mode == "preview" then
		local copy = workCopy(findMap(), PREVIEW_NAME)
		local _, result = run(copy, settings)
		if settings.hideCeiling ~= false then
			local ceiling = copy:FindFirstChild(CEILING_NAME)
			if ceiling then
				ceiling:Destroy()
			end
		end
		return result
	elseif mode == "explain" then
		assert(settings.name, "explain needs { name = <TV name> }")
		local copy = workCopy(findMap(), WORK_NAME)
		local level, list = prepare(copy, settings)
		fit(level, list, settings)
		local maxGlassHeight = settings.maxGlassHeight or MAX_GLASS_HEIGHT
		local lines = {}
		for _, tv in list do
			if tv.model.Name ~= settings.name then
				continue
			end
			local state = save(tv)
			table.insert(lines, string.format("%s now %.1f slide %.1f up %.1f", tv.model.Name, tv.housing.Size.X, tv.slide, tv.shift))
			for _, width in { settings.minWidth or MIN_WIDTH, settings.fallbackWidth or FALLBACK_WIDTH } do
				local row = {}
				for step = -SLIDE_MAX, SLIDE_MAX, 1 do
					place(tv, width, step, 0)
					table.insert(row, string.format("%d:%s", step, blocker(tv, list, level, maxGlassHeight) or "ok"))
				end
				table.insert(lines, string.format("width %.1f  %s", width, table.concat(row, "  ")))
			end
			load(tv, state)
		end
		copy:Destroy()
		return table.concat(lines, "\n")
	elseif mode == "apply" then
		local map = findMap()
		local copy = workCopy(map, WORK_NAME)
		local list, result = run(copy, settings)
		local placements: { [string]: Placement } = {}
		for _, tv in list do
			if tv.changed then
				placements[tv.key] = {
					key = tv.key,
					scale = tv.model:GetScale(),
					pivot = tv.model:GetPivot() - Vector3.new(0, LIFT, 0),
				}
			end
		end
		copy:Destroy()
		ChangeHistoryService:SetWaypoint("Before Signal Maze v18 regular TVs")
		if map:GetAttribute(FROM_BUILD) == nil then
			map:SetAttribute(FROM_BUILD, map:GetAttribute("BuildVersion"))
		end
		local applied = 0
		for _, model in collect(map) do
			restore(model)
			local placement = placements[keyOf(map, model)]
			if placement then
				local _, glass = partsOf(model)
				remember(model, glass :: BasePart)
				model:ScaleTo(placement.scale)
				model:PivotTo(placement.pivot)
				finish(model)
				applied += 1
			end
		end
		map:SetAttribute("BuildVersion", BUILD_VERSION)
		map:SetAttribute("TvMinWidth", settings.minWidth or MIN_WIDTH)
		map:SetAttribute("TvMaxWidth", math.max(settings.maxWidth or MAX_WIDTH, settings.minWidth or MIN_WIDTH))
		map:SetAttribute("TvRegularSeed", SEED)
		ChangeHistoryService:SetWaypoint("After Signal Maze v18 regular TVs")
		result.applied = applied
		return result
	elseif mode == "revert" then
		local map = findMap()
		ChangeHistoryService:SetWaypoint("Before Signal Maze v18 regular TVs revert")
		local restored = 0
		for _, model in collect(map) do
			if restore(model) then
				restored += 1
			end
		end
		local fromBuild = map:GetAttribute(FROM_BUILD)
		if fromBuild ~= nil then
			map:SetAttribute("BuildVersion", fromBuild)
		end
		map:SetAttribute(FROM_BUILD, nil)
		map:SetAttribute("TvMinWidth", nil)
		map:SetAttribute("TvRegularSeed", nil)
		ChangeHistoryService:SetWaypoint("After Signal Maze v18 regular TVs revert")
		return { restored = restored }
	end
	error("Unknown mode " .. tostring(mode) .. "; use plan, preview, explain, apply or revert")
end
