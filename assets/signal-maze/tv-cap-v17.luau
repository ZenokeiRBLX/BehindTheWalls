local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local SEED = 20261210
local BUILD_VERSION = 17
local MAPS_FOLDER = "Maps"
local MAP_NAME = "SignalMaze"
local PREVIEW_NAME = "SignalMaze_V17Preview"
local PREVIEW_LIFT = 3000
local TV_TAG = "MonsterTV"
local SHAFT_NAME = "EntryShaft"
local MAX_WIDTH = 12
local MIN_WIDTH = 9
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
local FROM_PIVOT = "CapFromPivot"
local FROM_SCALE = "CapFromScale"
local FROM_TV_SCALE = "CapFromTvScale"
local FROM_SIZE_CLASS = "CapFromSizeClass"
local FROM_SCREEN_SIZE = "CapFromScreenSize"
local FROM_POSITION = "CapFromPosition"
local FROM_BRIGHTNESS = "CapFromBrightness"
local FROM_RANGE = "CapFromRange"
local FROM_BUILD = "CapFromBuildVersion"

type Settings = {
	maxWidth: number?,
	minWidth: number?,
	lift: number?,
	hideCeiling: boolean?,
}

type Change = {
	name: string,
	from: number,
	to: number,
	factor: number,
	sizeClass: string,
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
		local housing = partsOf(model)
		if housing then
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

local function planeDepth(model: Model, anchor: Vector3, front: Vector3, factor: number, newFactor: number): number
	local current = anchor:Dot(front)
	local fallback = current - math.max(0, pushFor(factor) - pushFor(newFactor))
	local basePivot = model:GetAttribute("BasePivot")
	if typeof(basePivot) ~= "CFrame" then
		return fallback
	end
	local pivot = model:GetPivot()
	local offset = pivot:VectorToObjectSpace(anchor - pivot.Position) * (baseScaleOf(model) / model:GetScale())
	local baseAnchor = basePivot.Position + basePivot:VectorToWorldSpace(offset)
	local push = current - baseAnchor:Dot(front)
	if push < -PUSH_TOLERANCE or push > MAX_PUSH + PUSH_TOLERANCE then
		return fallback
	end
	return baseAnchor:Dot(front) + pushFor(newFactor)
end

local function cap(model: Model, targetWidth: number): Change
	local housing, glass = partsOf(model)
	assert(housing and glass, model.Name .. " has no housing or glass")
	local width = housing.Size.X
	local baseScale = baseScaleOf(model)
	local scale = model:GetScale()
	local factor = scale / baseScale
	local ratio = targetWidth / width
	local newFactor = factor * ratio
	local front = flat(model:GetPivot().LookVector)
	local anchor = anchorOf(housing, glass)
	local depth = planeDepth(model, anchor, front, factor, newFactor)
	local target = anchor + front * (depth - anchor:Dot(front))

	remember(model, glass)
	model:ScaleTo(scale * ratio)
	model:PivotTo(model:GetPivot() + (target - anchorOf(housing, glass)))

	local spawn = spawnOf(glass)
	if spawn then
		spawn.WorldPosition = glass.Position + front * SPAWN_DISTANCE
	end
	model:SetAttribute("ScreenSize", Vector2.new(glass.Size.X, glass.Size.Y))
	local baseTvScale = model:GetAttribute("BaseTvScale")
	local tvScale = model:GetAttribute("TvScale")
	if type(baseTvScale) == "number" then
		model:SetAttribute("TvScale", math.round(baseTvScale * newFactor * 100) / 100)
	elseif type(tvScale) == "number" then
		model:SetAttribute("TvScale", math.round(tvScale * ratio * 100) / 100)
	end
	local sizeClass = sizeClassOf(newFactor)
	model:SetAttribute("SizeClass", sizeClass)
	local light = lightOf(glass)
	if light then
		local signal = glass:FindFirstChild("Signal")
		local red = signal ~= nil and signal:FindFirstChild("RedSilhouette") ~= nil
		local limits = if red then RED_RANGE else STATIC_RANGE
		local baseBrightness = light:GetAttribute("BaseLightBrightness")
		local brightness = if type(baseBrightness) == "number"
			then baseBrightness * math.sqrt(newFactor)
			else light.Brightness * math.sqrt(ratio)
		light.Brightness = math.clamp(brightness, BRIGHTNESS_LIMITS[1], BRIGHTNESS_LIMITS[2])
		light.Range = math.clamp(RANGE_BASE + RANGE_PER_STUD * glass.Size.X, limits[1], limits[2])
	end
	return {
		name = model.Name,
		from = math.round(width * 10) / 10,
		to = math.round(housing.Size.X * 10) / 10,
		factor = math.round(newFactor * 100) / 100,
		sizeClass = sizeClass,
	}
end

local function targetWidthOf(model: Model, minWidth: number, maxWidth: number): number
	return Random.new(seedOf(model.Name)):NextNumber(minWidth, maxWidth)
end

local function run(root: Instance, settings: Settings, dryRun: boolean)
	local maxWidth = settings.maxWidth or MAX_WIDTH
	local minWidth = math.min(settings.minWidth or MIN_WIDTH, maxWidth)
	local list = collect(root)
	local restored = 0
	local changes: { Change } = {}
	local widths = {}
	for _, model in list do
		if not dryRun and restore(model) then
			restored += 1
		end
		local housing = partsOf(model) :: BasePart
		local width = housing.Size.X
		if width > maxWidth + 0.01 then
			local target = targetWidthOf(model, minWidth, maxWidth)
			if dryRun then
				table.insert(changes, {
					name = model.Name,
					from = math.round(width * 10) / 10,
					to = math.round(target * 10) / 10,
					factor = 0,
					sizeClass = "",
				})
			else
				table.insert(changes, cap(model, target))
			end
		end
		table.insert(widths, if dryRun and width > maxWidth + 0.01 then targetWidthOf(model, minWidth, maxWidth) else housing.Size.X)
	end
	table.sort(widths)
	table.sort(changes, function(a, b)
		return a.from > b.from
	end)
	local lines = {}
	for _, change in changes do
		table.insert(lines, string.format("%s %.1f -> %.1f %s", change.name, change.from, change.to, change.sizeClass))
	end
	return {
		screens = #list,
		capped = #changes,
		restored = restored,
		maxWidth = maxWidth,
		minWidth = minWidth,
		median = widths[math.max(1, #widths // 2)],
		largest = widths[#widths],
		changes = lines,
	}
end

local function findMap(): Model
	local maps = ServerStorage:FindFirstChild(MAPS_FOLDER)
	local map = maps and maps:FindFirstChild(MAP_NAME)
	assert(map and map:IsA("Model"), "ServerStorage." .. MAPS_FOLDER .. "." .. MAP_NAME .. " not found")
	return map
end

return function(mode: string, options: Settings?)
	local settings: Settings = options or {}
	if mode == "plan" then
		return run(findMap(), settings, true)
	elseif mode == "preview" then
		local container = workspace:FindFirstChild("LumenPreview")
		assert(container, "Workspace.LumenPreview not found; load this recipe with lumen load_modules first")
		local old = container:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local copy = findMap():Clone()
		copy.Name = PREVIEW_NAME
		local terrain = copy:FindFirstChildOfClass("TerrainRegion")
		if terrain then
			terrain:Destroy()
		end
		if settings.hideCeiling ~= false then
			local ceiling = copy:FindFirstChild("Ceiling_RemoveForLayoutView")
			if ceiling then
				ceiling:Destroy()
			end
		end
		copy:PivotTo(copy:GetPivot() + Vector3.new(0, settings.lift or PREVIEW_LIFT, 0))
		copy.Parent = container
		return run(copy, settings, false)
	elseif mode == "apply" then
		local map = findMap()
		ChangeHistoryService:SetWaypoint("Before Signal Maze v17 TV cap")
		if map:GetAttribute(FROM_BUILD) == nil then
			map:SetAttribute(FROM_BUILD, map:GetAttribute("BuildVersion"))
		end
		local result = run(map, settings, false)
		map:SetAttribute("BuildVersion", BUILD_VERSION)
		map:SetAttribute("TvMaxWidth", result.maxWidth)
		map:SetAttribute("TvCapSeed", SEED)
		ChangeHistoryService:SetWaypoint("After Signal Maze v17 TV cap")
		return result
	elseif mode == "revert" then
		local map = findMap()
		ChangeHistoryService:SetWaypoint("Before Signal Maze v17 TV cap revert")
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
		map:SetAttribute("TvMaxWidth", nil)
		map:SetAttribute("TvCapSeed", nil)
		ChangeHistoryService:SetWaypoint("After Signal Maze v17 TV cap revert")
		return { restored = restored }
	end
	error("Unknown mode " .. tostring(mode) .. "; use plan, preview, apply or revert")
end
