local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local SEED = 20261209
local FROM_VERSION = 15
local BUILD_VERSION = 16
local MAPS_FOLDER = "Maps"
local MAP_NAME = "SignalMaze"
local BACKUP_NAME = "SignalMaze_V16Backup"
local PREVIEW_NAME = "SignalMaze_V16Preview"
local PREVIEW_LIFT = 3000
local TV_TAG = "MonsterTV"
local COST_WEIGHT = 3
local SPLIT_COST = 2
local TV_COST = { Small = 0.5, Medium = 1, Large = 2, Giant = 4 }
local CORD_CLEARANCE = 8
local MAX_OPENINGS = 80
local SHORTCUT_LOOP = 10
local SHORTCUT_BUDGET = 12
local COLUMN_CLEARANCE = 4.55
local SHRINK_STEP = 0.9
local MIN_SHRINK = 0.5
local MAX_SLIDE = 3
local THIN = 0.94
local BONE_SHIFT = 1.4
local BONE_ROLL = 0.06
local COLUMN_YAW = { 30, 60 }
local SPAWN_NAME = "MonsterSpawn"
local SPAWN_DISTANCE = 2.5
local RED_RANGE = { 14, 36 }
local STATIC_RANGE = { 12, 28 }
local RANGE_BASE = 9
local RANGE_PER_STUD = 2.2
local BRIGHTNESS_LIMITS = { 0.45, 1.05 }
local ROWS = { "Lower", "Middle", "Upper" }
local COLUMNS = { "Left", "Center", "Right" }

type Edge = {
	key: string,
	kind: string,
	line: number,
	k: number,
	a: number,
	b: number,
	p0: Vector3,
	p1: Vector3,
	v0: { number },
	v1: { number },
	locked: boolean,
}

type Grid = {
	root: Model,
	origin: Vector3,
	cell: number,
	n: number,
	half: number,
	walls: { [string]: boolean },
	runs: { [string]: BasePart },
	edges: { [string]: Edge },
	interior: { Edge },
	meshOf: { [string]: Model },
	meshEdges: { [Model]: { string } },
	tvsOf: { [string]: { Model } },
	anomalies: { string },
}

type Opening = {
	key: string,
	bridge: string,
	side: number,
	loop: number,
	cost: number,
}

local function edgeKey(kind: string, line: number, k: number): string
	return kind .. line .. "_" .. k
end

local function vertexKey(i: number, j: number): string
	return i .. ":" .. j
end

local function vertexAt(grid: Grid, i: number, j: number): Vector3
	return grid.origin + Vector3.new(i * grid.cell - grid.half, 0, j * grid.cell - grid.half)
end

local function cellId(grid: Grid, i: number, j: number): number
	return i * grid.n + j
end

local function cellIJ(grid: Grid, id: number): (number, number)
	return id // grid.n, id % grid.n
end

local function flat(vector: Vector3): Vector3
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > 0.001 then value.Unit else Vector3.zAxis
end

local function segmentDistance(point: Vector3, a: Vector3, b: Vector3): number
	local p = Vector3.new(point.X, 0, point.Z)
	local s = Vector3.new(a.X, 0, a.Z)
	local e = Vector3.new(b.X, 0, b.Z)
	local d = e - s
	local t = math.clamp((p - s):Dot(d) / d:Dot(d), 0, 1)
	return (p - (s + d * t)).Magnitude
end

local function wallEdge(grid: Grid, kind: string, line: number, k: number): Edge
	local key = edgeKey(kind, line, k)
	local edge = grid.edges[key]
	if edge then
		return edge
	end
	local v0 = if kind == "V" then { line, k } else { k, line }
	local v1 = if kind == "V" then { line, k + 1 } else { k + 1, line }
	edge = {
		key = key,
		kind = kind,
		line = line,
		k = k,
		a = -1,
		b = -1,
		p0 = vertexAt(grid, v0[1], v0[2]),
		p1 = vertexAt(grid, v1[1], v1[2]),
		v0 = v0,
		v1 = v1,
		locked = true,
	}
	grid.edges[key] = edge
	return edge
end

local function readGrid(root: Model): Grid
	local origin = root:GetAttribute("Origin")
	local cell = root:GetAttribute("CellSize")
	local n = root:GetAttribute("GridSize")
	assert(typeof(origin) == "Vector3" and type(cell) == "number" and type(n) == "number", "Map grid attributes are missing")
	local grid: Grid = {
		root = root,
		origin = origin,
		cell = cell,
		n = n,
		half = n * cell / 2,
		walls = {},
		runs = {},
		edges = {},
		interior = {},
		meshOf = {},
		meshEdges = {},
		tvsOf = {},
		anomalies = {},
	}

	local collision = root:FindFirstChild("Collision")
	assert(collision, "Collision model is missing")
	for _, box in collision:GetChildren() do
		local kind, line, first, last = string.match(box.Name, "^([VH])(%d+)_(%d+)_(%d+)$")
		if kind and box:IsA("BasePart") then
			for k = tonumber(first) :: number, tonumber(last) :: number do
				local key = edgeKey(kind, tonumber(line) :: number, k)
				grid.walls[key] = true
				grid.runs[key] = box
			end
		end
	end

	for line = 1, n - 1 do
		for k = 0, n - 1 do
			local v = wallEdge(grid, "V", line, k)
			v.a = cellId(grid, line - 1, k)
			v.b = cellId(grid, line, k)
			v.locked = false
			table.insert(grid.interior, v)
			local h = wallEdge(grid, "H", line, k)
			h.a = cellId(grid, k, line - 1)
			h.b = cellId(grid, k, line)
			h.locked = false
			table.insert(grid.interior, h)
		end
	end
	for k = 0, n - 1 do
		wallEdge(grid, "V", 0, k)
		wallEdge(grid, "V", n, k)
		wallEdge(grid, "H", 0, k)
		wallEdge(grid, "H", n, k)
	end

	local cord = root:FindFirstChild("FleshCord")
	local cordCollision = cord and cord:FindFirstChild("Collision")
	if cordCollision then
		for _, part in cordCollision:GetDescendants() do
			if part:IsA("BasePart") then
				for _, edge in grid.interior do
					if segmentDistance(part.Position, edge.p0, edge.p1) < CORD_CLEARANCE then
						edge.locked = true
					end
				end
			end
		end
	end

	local walls = root:FindFirstChild("FleshWalls")
	assert(walls, "FleshWalls model is missing")
	for _, model in walls:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		local part = model.PrimaryPart or model:FindFirstChild("Wall")
		if not part or not part:IsA("BasePart") then
			table.insert(grid.anomalies, "wall without mesh " .. model.Name)
			continue
		end
		local right = part.CFrame.RightVector
		local alongX = math.abs(right.X) > math.abs(right.Z)
		local span = math.max(1, math.round((part.Size.X - 3) / cell))
		local c = part.Position
		local kind, line, first
		if alongX then
			kind = "H"
			line = math.floor((c.Z - origin.Z + grid.half) / cell + 0.5)
			first = math.floor((c.X - origin.X + grid.half - span * cell / 2) / cell + 0.5)
		else
			kind = "V"
			line = math.floor((c.X - origin.X + grid.half) / cell + 0.5)
			first = math.floor((c.Z - origin.Z + grid.half - span * cell / 2) / cell + 0.5)
		end
		local keys = {}
		for k = first, first + span - 1 do
			local key = edgeKey(kind, line, k)
			if not grid.walls[key] then
				table.insert(grid.anomalies, model.Name .. " covers open edge " .. key)
			end
			if grid.meshOf[key] then
				table.insert(grid.anomalies, model.Name .. " overlaps " .. grid.meshOf[key].Name .. " on " .. key)
			end
			grid.meshOf[key] = model
			table.insert(keys, key)
		end
		grid.meshEdges[model] = keys
	end
	for key in grid.walls do
		if not grid.meshOf[key] then
			table.insert(grid.anomalies, "no mesh on wall " .. key)
		end
	end

	local screens = root:FindFirstChild("EmbeddedTVs")
	assert(screens, "EmbeddedTVs model is missing")
	for _, model in screens:GetChildren() do
		local key = string.match(model.Name, "^%a%d+_([VH]%d+_%d+)")
		if key and model:IsA("Model") then
			grid.tvsOf[key] = grid.tvsOf[key] or {}
			table.insert(grid.tvsOf[key], model)
		end
	end
	table.sort(grid.anomalies)
	return grid
end

local function neighbours(grid: Grid, walls: { [string]: boolean }, id: number): { { cell: number, key: string } }
	local i, j = cellIJ(grid, id)
	local n = grid.n
	local list = {}
	if i > 0 then
		local key = edgeKey("V", i, j)
		if not walls[key] then
			table.insert(list, { cell = cellId(grid, i - 1, j), key = key })
		end
	end
	if i < n - 1 then
		local key = edgeKey("V", i + 1, j)
		if not walls[key] then
			table.insert(list, { cell = cellId(grid, i + 1, j), key = key })
		end
	end
	if j > 0 then
		local key = edgeKey("H", j, i)
		if not walls[key] then
			table.insert(list, { cell = cellId(grid, i, j - 1), key = key })
		end
	end
	if j < n - 1 then
		local key = edgeKey("H", j + 1, i)
		if not walls[key] then
			table.insert(list, { cell = cellId(grid, i, j + 1), key = key })
		end
	end
	return list
end

local function distances(grid: Grid, walls: { [string]: boolean }, from: number, skip: string?): { [number]: number }
	local dist = { [from] = 0 }
	local queue = { from }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		for _, nb in neighbours(grid, walls, current) do
			if nb.key ~= skip and dist[nb.cell] == nil then
				dist[nb.cell] = dist[current] + 1
				table.insert(queue, nb.cell)
			end
		end
	end
	return dist
end

local function findBridges(grid: Grid, walls: { [string]: boolean }): ({ string }, number)
	local index: { [number]: number } = {}
	local low: { [number]: number } = {}
	local counter = 0
	local bridges = {}
	local function visit(id: number, parentKey: string?)
		counter += 1
		index[id] = counter
		low[id] = counter
		for _, nb in neighbours(grid, walls, id) do
			if nb.key == parentKey then
				continue
			end
			if index[nb.cell] == nil then
				visit(nb.cell, nb.key)
				low[id] = math.min(low[id], low[nb.cell])
				if low[nb.cell] > index[id] then
					table.insert(bridges, nb.key)
				end
			else
				low[id] = math.min(low[id], index[nb.cell])
			end
		end
	end
	visit(0, nil)
	table.sort(bridges)
	return bridges, counter
end

local function deadEnds(grid: Grid, walls: { [string]: boolean }): { string }
	local list = {}
	for id = 0, grid.n * grid.n - 1 do
		if #neighbours(grid, walls, id) <= 1 then
			local i, j = cellIJ(grid, id)
			table.insert(list, i .. "," .. j)
		end
	end
	return list
end

local function edgeCost(grid: Grid, edge: Edge, opened: { [string]: boolean }): number
	local cost = 0
	for _, tv in grid.tvsOf[edge.key] or {} do
		cost += TV_COST[tv:GetAttribute("SizeClass") :: string] or 1
	end
	local mesh = grid.meshOf[edge.key]
	local keys = mesh and grid.meshEdges[mesh]
	if keys and #keys > 1 then
		for _, other in keys do
			if other ~= edge.key and not opened[other] then
				cost += SPLIT_COST
			end
		end
	end
	return cost
end

local function plan(grid: Grid, shortcutLoop: number, shortcutBudget: number): ({ [string]: boolean }, { [string]: boolean }, { Opening }, { string })
	local walls = table.clone(grid.walls)
	local opened: { [string]: boolean } = {}
	local openings: { Opening } = {}
	local unresolved: { string } = {}
	local skipped: { [string]: boolean } = {}
	local total = grid.n * grid.n
	for _ = 1, MAX_OPENINGS do
		local bridges, reached = findBridges(grid, walls)
		assert(reached == total, "The maze is not connected")
		local target: string? = nil
		local targetSide: { [number]: boolean } = {}
		local targetSize = math.huge
		for _, key in bridges do
			if skipped[key] then
				continue
			end
			local edge = grid.edges[key]
			local side = distances(grid, walls, edge.a, key)
			local size = 0
			for _ in side do
				size += 1
			end
			local small: { [number]: boolean } = {}
			if size <= total / 2 then
				for id in side do
					small[id] = true
				end
			else
				size = total - size
				for id = 0, total - 1 do
					if side[id] == nil then
						small[id] = true
					end
				end
			end
			if size < targetSize then
				target, targetSide, targetSize = key, small, size
			end
		end
		if not target then
			break
		end
		local best: Edge? = nil
		local bestScore = -math.huge
		local bestLoop = 0
		local bestCost = 0
		for _, edge in grid.interior do
			if not walls[edge.key] or edge.locked or (targetSide[edge.a] == true) == (targetSide[edge.b] == true) then
				continue
			end
			local loop = (distances(grid, walls, edge.a)[edge.b] or 0) + 1
			local cost = edgeCost(grid, edge, opened)
			local score = loop - COST_WEIGHT * cost
			if score > bestScore then
				best, bestScore, bestLoop, bestCost = edge, score, loop, cost
			end
		end
		if not best then
			skipped[target] = true
			table.insert(unresolved, target)
			continue
		end
		walls[best.key] = nil
		opened[best.key] = true
		table.insert(openings, { key = best.key, bridge = target, side = targetSize, loop = bestLoop, cost = bestCost })
	end
	for _ = 1, shortcutBudget do
		local best: Edge? = nil
		local bestScore = -math.huge
		local bestLoop = 0
		local bestCost = 0
		for _, edge in grid.interior do
			if not walls[edge.key] or edge.locked then
				continue
			end
			local loop = (distances(grid, walls, edge.a)[edge.b] or 0) + 1
			if loop <= shortcutLoop then
				continue
			end
			local cost = edgeCost(grid, edge, opened)
			local score = loop - COST_WEIGHT * cost
			if score > bestScore then
				best, bestScore, bestLoop, bestCost = edge, score, loop, cost
			end
		end
		if not best then
			break
		end
		walls[best.key] = nil
		opened[best.key] = true
		table.insert(openings, { key = best.key, bridge = "shortcut", side = 0, loop = bestLoop, cost = bestCost })
	end
	return walls, opened, openings, unresolved
end

local function render(grid: Grid, walls: { [string]: boolean }, opened: { [string]: boolean }?): string
	local n = grid.n
	local lines = {}
	for j = 0, n do
		local row = {}
		for i = 0, n - 1 do
			local key = edgeKey("H", j, i)
			local mark = if walls[key] then "--" elseif opened and opened[key] then ".." else "  "
			table.insert(row, "+" .. mark)
		end
		table.insert(lines, table.concat(row) .. "+")
		if j < n then
			row = {}
			for i = 0, n do
				local key = edgeKey("V", i, j)
				local mark = if walls[key] then "|" elseif opened and opened[key] then ":" else " "
				table.insert(row, mark .. (if i < n then "  " else ""))
			end
			table.insert(lines, table.concat(row))
		end
	end
	return table.concat(lines, "\n")
end

local function role(grid: Grid, walls: { [string]: boolean }, i: number, j: number): string
	local up = j > 0 and walls[edgeKey("V", i, j - 1)] == true
	local down = j < grid.n and walls[edgeKey("V", i, j)] == true
	local left = i > 0 and walls[edgeKey("H", j, i - 1)] == true
	local right = i < grid.n and walls[edgeKey("H", j, i)] == true
	local count = (if up then 1 else 0) + (if down then 1 else 0) + (if left then 1 else 0) + (if right then 1 else 0)
	if count == 0 then
		return "empty"
	elseif count == 1 then
		return "end"
	elseif count == 2 and ((up and down) or (left and right)) then
		return "straight"
	end
	return "joint"
end

local function incident(grid: Grid, i: number, j: number): { string }
	local list = {}
	if j > 0 then
		table.insert(list, edgeKey("V", i, j - 1))
	end
	if j < grid.n then
		table.insert(list, edgeKey("V", i, j))
	end
	if i > 0 then
		table.insert(list, edgeKey("H", j, i - 1))
	end
	if i < grid.n then
		table.insert(list, edgeKey("H", j, i))
	end
	return list
end

local function nearVertex(position: Vector3, point: Vector3, radius: number): boolean
	return Vector2.new(position.X - point.X, position.Z - point.Z).Magnitude <= radius
end

local function highestIndex(root: Model): number
	local highest = 0
	for _, folderName in { "FleshWalls", "FleshColumns", "Landmarks" } do
		local folder = root:FindFirstChild(folderName)
		if folder then
			for _, child in folder:GetChildren() do
				local number = tonumber(string.match(child.Name, "_(%d+)$"))
				if number and number > highest then
					highest = number
				end
			end
		end
	end
	return highest
end

local function anchorOf(model: Model): Vector3
	local glass = model:FindFirstChild("BroadcastGlass") :: BasePart
	local housing = (model:FindFirstChild("Housing") or glass) :: BasePart
	local frontCenter = glass.CFrame:PointToWorldSpace(Vector3.new(0, 0, -glass.Size.Z / 2))
	local bottom = housing.Position.Y - housing.ExtentsSize.Y / 2
	return Vector3.new(frontCenter.X, bottom, frontCenter.Z)
end

local function extent(model: Model, axis: Vector3): (number, number)
	local housing = (model:FindFirstChild("Housing") or model:FindFirstChild("BroadcastGlass")) :: BasePart
	local half = housing.Size / 2
	local lo, hi = math.huge, -math.huge
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local value = housing.CFrame:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z)):Dot(axis)
				lo = math.min(lo, value)
				hi = math.max(hi, value)
			end
		end
	end
	return lo, hi
end

local function refreshTv(model: Model, factor: number)
	local glass = model:FindFirstChild("BroadcastGlass")
	if not glass or not glass:IsA("BasePart") then
		return
	end
	local front = flat(model:GetPivot().LookVector)
	local spawn = glass:FindFirstChild(SPAWN_NAME)
	if spawn and spawn:IsA("Attachment") then
		spawn.WorldPosition = glass.Position + front * SPAWN_DISTANCE
	end
	model:SetAttribute("ScreenSize", Vector2.new(glass.Size.X, glass.Size.Y))
	local tvScale = model:GetAttribute("TvScale")
	if type(tvScale) == "number" then
		model:SetAttribute("TvScale", math.round(tvScale * factor * 100) / 100)
	end
	local baseScale = model:GetAttribute("BaseScale")
	local total = model:GetScale() / (if type(baseScale) == "number" and baseScale > 0 then baseScale else 1)
	model:SetAttribute("SizeClass", if total >= 1.8 then "Giant" elseif total >= 1.2 then "Large" elseif total >= 0.8 then "Medium" else "Small")
	local light = glass:FindFirstChildOfClass("SurfaceLight")
	if light then
		local signal = glass:FindFirstChild("Signal")
		local red = signal ~= nil and signal:FindFirstChild("RedSilhouette") ~= nil
		local limits = if red then RED_RANGE else STATIC_RANGE
		light.Brightness = math.clamp(light.Brightness * math.sqrt(factor), BRIGHTNESS_LIMITS[1], BRIGHTNESS_LIMITS[2])
		light.Range = math.clamp(RANGE_BASE + RANGE_PER_STUD * glass.Size.X, limits[1], limits[2])
	end
end

local function fitTv(model: Model, edge: Edge, atLow: boolean, otherLimit: number): (string, number, number)
	local axis = if edge.kind == "V" then Vector3.zAxis else Vector3.xAxis
	local c0 = edge.p0:Dot(axis)
	local c1 = edge.p1:Dot(axis)
	local basePivot = model:GetPivot()
	local baseScale = model:GetScale()
	local anchor = anchorOf(model)
	local factor = 1
	while factor >= MIN_SHRINK - 1e-6 do
		model:PivotTo(basePivot)
		model:ScaleTo(baseScale * factor)
		model:PivotTo(model:GetPivot() + (anchor - anchorOf(model)))
		local lo, hi = extent(model, axis)
		local deficit, room
		if atLow then
			deficit = (c0 + COLUMN_CLEARANCE) - lo
			room = (c1 - otherLimit) - hi
		else
			deficit = hi - (c1 - COLUMN_CLEARANCE)
			room = lo - (c0 + otherLimit)
		end
		if deficit <= 0 then
			if factor < 1 then
				refreshTv(model, factor)
			end
			return if factor < 1 then "shrunk" else "clear", factor, 0
		end
		if deficit <= MAX_SLIDE and room >= deficit then
			model:PivotTo(model:GetPivot() + axis * (if atLow then deficit else -deficit))
			refreshTv(model, factor)
			return "slid", factor, deficit
		end
		factor *= SHRINK_STEP
	end
	model:Destroy()
	return "removed", 0, 0
end

local function pose(part: BasePart, rng: Random)
	local size = part.Size
	for row = 0, 2 do
		for column = 0, 2 do
			local bone = part:FindFirstChild("Wall_" .. ROWS[row + 1] .. "_" .. COLUMNS[column + 1])
			if bone and bone:IsA("Bone") then
				local bind = Vector3.new((column - 1) * size.X * 0.4, (row - 1) * size.Y * 0.4, 0)
				local dx = if column ~= 1 then 0 else rng:NextNumber(-1, 1) * BONE_SHIFT
				local dy = if row ~= 1 then 0 else rng:NextNumber(-1, 1) * BONE_SHIFT
				bone.CFrame = CFrame.new(bind + Vector3.new(dx, dy, 0)) * CFrame.Angles(0, 0, rng:NextNumber(-1, 1) * BONE_ROLL)
				bone.Transform = CFrame.identity
			end
		end
	end
end

local function build(grid: Grid, walls: { [string]: boolean }, opened: { [string]: boolean })
	local root = grid.root
	local rng = Random.new(SEED)
	local report = {
		boxesSplit = 0,
		boxesAdded = 0,
		meshesRemoved = 0,
		meshesShortened = 0,
		tvsRemoved = 0,
		columnsAdded = 0,
		columnsRemoved = 0,
		tvFits = {},
	}

	local oneCell: { Model } = {}
	for model, keys in grid.meshEdges do
		if #keys == 1 and not opened[keys[1]] then
			table.insert(oneCell, model)
		end
	end
	table.sort(oneCell, function(a, b)
		return a.Name < b.Name
	end)
	assert(#oneCell > 0, "No one-cell wall to copy")

	local columnsFolder = root:FindFirstChild("FleshColumns") :: Model
	local collision = root:FindFirstChild("Collision") :: Model
	local columnTemplates: { Model } = {}
	for _, model in columnsFolder:GetChildren() do
		if model:IsA("Model") and string.match(model.Name, "^FleshColumn_") then
			table.insert(columnTemplates, model)
		end
	end
	table.sort(columnTemplates, function(a, b)
		return a.Name < b.Name
	end)
	local columnBox = collision:FindFirstChild("Column_Collision") :: BasePart
	assert(#columnTemplates > 0 and columnBox, "Column templates are missing")
	local columnTemplate = columnTemplates[1]:Clone()
	local boxTemplate = columnBox:Clone()
	local counter = highestIndex(root)

	local runsDone: { [BasePart]: boolean } = {}
	local openedKeys = {}
	for key in opened do
		table.insert(openedKeys, key)
	end
	table.sort(openedKeys)
	for _, key in openedKeys do
		local box = grid.runs[key]
		if not box or runsDone[box] then
			continue
		end
		runsDone[box] = true
		local kind, lineText, firstText, lastText = string.match(box.Name, "^([VH])(%d+)_(%d+)_(%d+)$")
		local line, first, last = tonumber(lineText) :: number, tonumber(firstText) :: number, tonumber(lastText) :: number
		local thick = math.min(box.Size.X, box.Size.Z)
		local start: number? = nil
		for k = first, last + 1 do
			local solid = k <= last and not opened[edgeKey(kind :: string, line, k)]
			if solid and start == nil then
				start = k
			elseif not solid and start ~= nil then
				local a = if kind == "V" then vertexAt(grid, line, start) else vertexAt(grid, start, line)
				local b = if kind == "V" then vertexAt(grid, line, k) else vertexAt(grid, k, line)
				local length = (b - a).Magnitude + thick
				local piece = box:Clone()
				piece.Name = kind .. line .. "_" .. start .. "_" .. (k - 1)
				piece.Size = if kind == "V" then Vector3.new(thick, box.Size.Y, length) else Vector3.new(length, box.Size.Y, thick)
				local middle = (a + b) / 2
				piece.CFrame = CFrame.new(middle.X, box.Position.Y, middle.Z)
				piece.Parent = box.Parent
				report.boxesAdded += 1
				start = nil
			end
		end
		box:Destroy()
		report.boxesSplit += 1
	end

	local meshes = {}
	for model in grid.meshEdges do
		table.insert(meshes, model)
	end
	table.sort(meshes, function(a, b)
		return a.Name < b.Name
	end)
	for _, model in meshes do
		local keys = grid.meshEdges[model]
		local cut = false
		local kept = {}
		for _, key in keys do
			if opened[key] then
				cut = true
			else
				table.insert(kept, key)
			end
		end
		if not cut then
			continue
		end
		local oldPart = model.PrimaryPart :: BasePart
		for _, key in kept do
			local edge = grid.edges[key]
			local template = oneCell[rng:NextInteger(1, #oneCell)]
			local copy = template:Clone()
			counter += 1
			copy.Name = string.format("FleshWall_%03d", counter)
			local part = copy.PrimaryPart :: BasePart
			local middle = (edge.p0 + edge.p1) / 2
			local offset = oldPart.CFrame:PointToObjectSpace(Vector3.new(middle.X, oldPart.Position.Y, middle.Z)).X
			part.Size = Vector3.new(part.Size.X, oldPart.Size.Y, oldPart.Size.Z * THIN)
			part.Color = oldPart.Color
			part.CFrame = oldPart.CFrame * CFrame.new(offset, 0, 0)
			pose(part, rng)
			copy:SetAttribute("ShortenedFrom", model.Name)
			copy.Parent = model.Parent
			grid.meshOf[key] = copy
			report.meshesShortened += 1
		end
		model:Destroy()
		report.meshesRemoved += 1
	end

	for _, key in openedKeys do
		for _, tv in grid.tvsOf[key] or {} do
			tv:Destroy()
			report.tvsRemoved += 1
		end
		grid.tvsOf[key] = nil
	end

	local touched: { [string]: { number } } = {}
	for _, key in openedKeys do
		local edge = grid.edges[key]
		touched[vertexKey(edge.v0[1], edge.v0[2])] = edge.v0
		touched[vertexKey(edge.v1[1], edge.v1[2])] = edge.v1
	end
	local hasColumn: { [string]: boolean } = {}
	local newColumns: { { number } } = {}
	local touchedKeys = {}
	for key in touched do
		table.insert(touchedKeys, key)
	end
	table.sort(touchedKeys)
	for _, key in touchedKeys do
		local ij = touched[key]
		local position = vertexAt(grid, ij[1], ij[2])
		local after = role(grid, walls, ij[1], ij[2])
		local models = {}
		for _, model in columnsFolder:GetChildren() do
			if model:IsA("Model") and string.match(model.Name, "^FleshColumn_") and nearVertex(model:GetPivot().Position, position, 2) then
				table.insert(models, model)
			end
		end
		local boxes = {}
		for _, box in collision:GetChildren() do
			if box:IsA("BasePart") and box.Name == "Column_Collision" and nearVertex(box.Position, position, 1) then
				table.insert(boxes, box)
			end
		end
		if after == "empty" then
			for _, model in models do
				model:Destroy()
				report.columnsRemoved += 1
			end
			for _, box in boxes do
				box:Destroy()
			end
		elseif after ~= "straight" then
			hasColumn[key] = true
			if #models == 0 then
				local column = columnTemplate:Clone()
				counter += 1
				column.Name = string.format("FleshColumn_%03d", counter)
				local height = columnTemplate:GetPivot().Position.Y
				column:PivotTo(CFrame.new(position.X, height, position.Z) * CFrame.Angles(0, math.rad(rng:NextNumber(COLUMN_YAW[1], COLUMN_YAW[2])), 0))
				column.Parent = columnsFolder
				report.columnsAdded += 1
				table.insert(newColumns, ij)
			end
			if #boxes == 0 then
				local box = boxTemplate:Clone()
				box.CFrame = CFrame.new(position.X, boxTemplate.Position.Y, position.Z)
				box.Parent = collision
			end
		elseif #models > 0 then
			hasColumn[key] = true
		end
	end

	for _, ij in newColumns do
		for _, key in incident(grid, ij[1], ij[2]) do
			if not walls[key] then
				continue
			end
			local edge = grid.edges[key]
			local atLow = edge.v0[1] == ij[1] and edge.v0[2] == ij[2]
			local other = if atLow then edge.v1 else edge.v0
			local otherRole = role(grid, walls, other[1], other[2])
			local otherLimit = if hasColumn[vertexKey(other[1], other[2])] or otherRole == "joint" or otherRole == "end" then COLUMN_CLEARANCE else 0
			for _, tv in grid.tvsOf[key] or {} do
				if tv.Parent then
					local result, factor, slide = fitTv(tv, edge, atLow, otherLimit)
					if result ~= "clear" then
						table.insert(report.tvFits, string.format("%s %s %.2f %.2f", tv.Name, result, factor, slide))
					end
				end
			end
		end
	end

	return report
end

local function counts(root: Model)
	local result = { parts = 0, bones = 0, lights = 0, screens = 0 }
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			result.parts += 1
		elseif d:IsA("Bone") then
			result.bones += 1
		elseif d:IsA("Light") then
			result.lights += 1
		end
		if d:IsA("Model") and d:HasTag(TV_TAG) then
			result.screens += 1
		end
	end
	return result
end

local function findMap(): (Folder, Model)
	local maps = ServerStorage:FindFirstChild(MAPS_FOLDER)
	assert(maps, "ServerStorage." .. MAPS_FOLDER .. " not found")
	local map = maps:FindFirstChild(MAP_NAME)
	assert(map and map:IsA("Model"), "ServerStorage.Maps.SignalMaze not found")
	return maps :: Folder, map
end

local function sourceMap(): Model
	local _, map = findMap()
	if map:GetAttribute("BuildVersion") == FROM_VERSION then
		return map
	end
	local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
	local saved = backup and backup:FindFirstChild(MAP_NAME)
	assert(saved and saved:IsA("Model") and saved:GetAttribute("BuildVersion") == FROM_VERSION, "Expected a version 15 map or its backup")
	return saved
end

local function summary(grid: Grid, before: { [string]: boolean }, walls: { [string]: boolean }, opened: { [string]: boolean }, openings: { Opening }, unresolved: { string })
	local lines = {}
	for _, o in openings do
		table.insert(lines, string.format("%s (bridge %s, side %d cells, loop %d, cost %.1f)", o.key, o.bridge, o.side, o.loop, o.cost))
	end
	local bridgesAfter = findBridges(grid, walls)
	return {
		before = render(grid, before),
		after = render(grid, walls, opened),
		deadEndsBefore = table.concat(deadEnds(grid, before), " "),
		deadEndsAfter = table.concat(deadEnds(grid, walls), " "),
		bridgesBefore = #findBridges(grid, before),
		bridgesAfter = #bridgesAfter,
		openings = lines,
		unresolved = unresolved,
		anomalies = grid.anomalies,
	}
end

return function(mode: string, options: { [string]: any }?)
	local settings = options or {}
	if mode == "plan" then
		local grid = readGrid(sourceMap())
		local walls, opened, openings, unresolved = plan(grid, settings.shortcutLoop or SHORTCUT_LOOP, settings.shortcutBudget or SHORTCUT_BUDGET)
		return summary(grid, grid.walls, walls, opened, openings, unresolved)
	elseif mode == "preview" then
		local container = workspace:FindFirstChild("LumenPreview")
		assert(container, "Workspace.LumenPreview not found; load this recipe with lumen load_modules first")
		local old = container:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local copy = sourceMap():Clone()
		copy.Name = PREVIEW_NAME
		local grid = readGrid(copy)
		local walls, opened, openings, unresolved = plan(grid, settings.shortcutLoop or SHORTCUT_LOOP, settings.shortcutBudget or SHORTCUT_BUDGET)
		local report = build(grid, walls, opened)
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
		local result = summary(grid, grid.walls, walls, opened, openings, unresolved)
		result.build = report
		result.counts = counts(copy)
		return result
	elseif mode == "apply" then
		local maps, map = findMap()
		local source = sourceMap()
		ChangeHistoryService:SetWaypoint("Before Signal Maze v16 braid")
		local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
		if not backup then
			assert(source == map, "Expected the version 15 map")
			backup = Instance.new("Folder")
			backup.Name = BACKUP_NAME
			backup.Parent = ServerStorage
			map:Clone().Parent = backup
		end
		if source ~= map then
			map:Destroy()
			map = source:Clone()
			map.Parent = maps
		end
		local grid = readGrid(map)
		local before = table.clone(grid.walls)
		local walls, opened, openings, unresolved = plan(grid, settings.shortcutLoop or SHORTCUT_LOOP, settings.shortcutBudget or SHORTCUT_BUDGET)
		local report = build(grid, walls, opened)
		local openedList = {}
		for _, o in openings do
			table.insert(openedList, o.key)
		end
		local totals = counts(map)
		map:SetAttribute("BuildVersion", BUILD_VERSION)
		map:SetAttribute("BraidSeed", SEED)
		map:SetAttribute("Openings", HttpService:JSONEncode(openedList))
		map:SetAttribute("PartCount", totals.parts)
		map:SetAttribute("BoneCount", totals.bones)
		map:SetAttribute("LightCount", totals.lights)
		map:SetAttribute("ScreenCount", totals.screens)
		map:SetAttribute("Design", "Seeded braided maze of bone-rigged flesh walls and columns with embedded TVs; every corridor lies on a loop, with no dead ends")
		ChangeHistoryService:SetWaypoint("After Signal Maze v16 braid")
		local result = summary(grid, before, walls, opened, openings, unresolved)
		result.build = report
		result.counts = totals
		return result
	end
	error("Unknown mode " .. tostring(mode) .. "; use plan, preview or apply")
end
