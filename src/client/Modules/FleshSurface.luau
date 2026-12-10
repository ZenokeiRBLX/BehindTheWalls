local FleshWallRelief = require(script.Parent:WaitForChild("FleshWallRelief"))

local FleshSurface = {}

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local LEVELS = 63
local LOCATE_STEPS = 3
local TANGENT_STEP = 0.4
local GRID_PRECISION = 1000

type FaceData = { Low: number, Range: number, Rows: { string } }
type ReliefData = {
	Size: Vector3,
	Step: number,
	Columns: number,
	Rows: number,
	Bones: { [string]: Vector3 },
	Front: FaceData,
	Back: FaceData,
}

export type Relief = {
	size: Vector3,
	step: number,
	columns: number,
	rows: number,
	faces: { [number]: { number } },
	names: { string },
	binds: { Vector3 },
	xs: { number },
	ys: { number },
	grid: { { number } }?,
}

export type Wall = {
	part: MeshPart,
	relief: Relief,
	bones: { Bone | false },
	deltas: { CFrame },
	scale: Vector3,
	stamp: number,
}

local levels: { [number]: number } = {}
for index = 1, #ALPHABET do
	levels[string.byte(ALPHABET, index)] = index - 1
end

local reliefs: { [string]: Relief | false } = {}
local walls: { [Instance]: Wall } = setmetatable({}, { __mode = "k" }) :: any

local function decodeFace(data: FaceData, columns: number, rows: number): { number }
	local depths = table.create(columns * rows, data.Low)
	for j = 1, rows do
		local row = data.Rows[j]
		if row then
			for i = 1, columns do
				depths[(j - 1) * columns + i] = data.Low + (levels[string.byte(row, i)] or 0) / LEVELS * data.Range
			end
		end
	end
	return depths
end

local function uniqueSorted(values: { number }): { number }
	local seen: { [number]: boolean } = {}
	local list: { number } = {}
	for _, value in values do
		local key = math.round(value * GRID_PRECISION)
		if not seen[key] then
			seen[key] = true
			table.insert(list, key / GRID_PRECISION)
		end
	end
	table.sort(list)
	return list
end

local function indexOf(list: { number }, value: number): number?
	local key = math.round(value * GRID_PRECISION)
	for index, entry in list do
		if math.round(entry * GRID_PRECISION) == key then
			return index
		end
	end
	return nil
end

local function buildGrid(binds: { Vector3 }): ({ number }, { number }, { { number } }?)
	local xValues, yValues = {}, {}
	for _, bind in binds do
		table.insert(xValues, bind.X)
		table.insert(yValues, bind.Y)
	end
	local xs, ys = uniqueSorted(xValues), uniqueSorted(yValues)
	if #binds == 0 or #xs * #ys ~= #binds then
		return xs, ys, nil
	end
	local grid: { { number } } = {}
	for row = 1, #ys do
		grid[row] = {}
	end
	for index, bind in binds do
		local column, row = indexOf(xs, bind.X), indexOf(ys, bind.Y)
		if not column or not row or grid[row][column] then
			return xs, ys, nil
		end
		grid[row][column] = index
	end
	return xs, ys, grid
end

local function loadRelief(id: string): Relief?
	local cached = reliefs[id]
	if cached ~= nil then
		return cached or nil
	end
	local data = (FleshWallRelief :: { [string]: ReliefData })[id]
	if not data then
		reliefs[id] = false
		return nil
	end
	local names: { string } = {}
	for name in data.Bones do
		table.insert(names, name)
	end
	table.sort(names)
	local binds: { Vector3 } = {}
	for index, name in names do
		binds[index] = data.Bones[name]
	end
	local xs, ys, grid = buildGrid(binds)
	local relief: Relief = {
		size = data.Size,
		step = data.Step,
		columns = data.Columns,
		rows = data.Rows,
		faces = {
			[1] = decodeFace(data.Front, data.Columns, data.Rows),
			[-1] = decodeFace(data.Back, data.Columns, data.Rows),
		},
		names = names,
		binds = binds,
		xs = xs,
		ys = ys,
		grid = grid,
	}
	reliefs[id] = relief
	return relief
end

local function segment(values: { number }, x: number): (number, number, number)
	local count = #values
	if count < 2 then
		return 1, 1, 0
	end
	local index = 1
	while index < count - 1 and x > values[index + 1] do
		index += 1
	end
	local t = math.clamp((x - values[index]) / (values[index + 1] - values[index]), 0, 1)
	return index, index + 1, t * t * (3 - 2 * t)
end

local function depthAt(relief: Relief, side: number, x: number, y: number): number
	local depths = relief.faces[side]
	local columns, rows = relief.columns, relief.rows
	local gx = math.clamp((x + relief.size.X / 2) / relief.step, 0, columns - 1)
	local gy = math.clamp((y + relief.size.Y / 2) / relief.step, 0, rows - 1)
	local i0 = math.min(math.floor(gx), columns - 2)
	local j0 = math.min(math.floor(gy), rows - 2)
	local tx, ty = gx - i0, gy - j0
	local base = j0 * columns + i0 + 1
	local low = depths[base] + (depths[base + 1] - depths[base]) * tx
	local high = depths[base + columns] + (depths[base + columns + 1] - depths[base + columns]) * tx
	return low + (high - low) * ty
end

local function refresh(wall: Wall, stamp: number)
	if wall.stamp == stamp then
		return
	end
	wall.stamp = stamp
	local part = wall.part
	local frame = part.CFrame
	local relief = wall.relief
	local scale = part.Size / relief.size
	wall.scale = scale
	for index, bone in wall.bones do
		if bone and bone.Parent then
			wall.deltas[index] = frame:ToObjectSpace(bone.TransformedWorldCFrame) * CFrame.new(-relief.binds[index] * scale)
		else
			wall.deltas[index] = CFrame.identity
		end
	end
end

local function deform(wall: Wall, side: number, x: number, y: number): Vector3
	local relief = wall.relief
	local scale = wall.scale
	local point = Vector3.new(x * scale.X, y * scale.Y, side * depthAt(relief, side, x, y) * scale.Z)
	local grid = relief.grid
	if not grid then
		return point
	end
	local c0, c1, tx = segment(relief.xs, x)
	local r0, r1, ty = segment(relief.ys, y)
	local deltas = wall.deltas
	local low = (deltas[grid[r0][c0]] * point):Lerp(deltas[grid[r0][c1]] * point, tx)
	local high = (deltas[grid[r1][c0]] * point):Lerp(deltas[grid[r1][c1]] * point, tx)
	return low:Lerp(high, ty)
end

function FleshSurface.get(instance: Instance): Wall?
	local cached = walls[instance]
	if cached then
		return cached
	end
	if not instance:IsA("MeshPart") then
		return nil
	end
	local relief = loadRelief(instance.MeshId)
	if not relief then
		return nil
	end
	local bones: { Bone | false } = {}
	local deltas: { CFrame } = {}
	for index, name in relief.names do
		local bone = instance:FindFirstChild(name, true)
		bones[index] = if bone and bone:IsA("Bone") then bone else false
		deltas[index] = CFrame.identity
	end
	local wall: Wall = {
		part = instance,
		relief = relief,
		bones = bones,
		deltas = deltas,
		scale = instance.Size / relief.size,
		stamp = -1,
	}
	walls[instance] = wall
	return wall
end

function FleshSurface.extent(wall: Wall): Vector2
	return Vector2.new(wall.relief.size.X / 2, wall.relief.size.Y / 2)
end

function FleshSurface.side(wall: Wall, point: Vector3): number
	return if wall.part.CFrame:PointToObjectSpace(point).Z >= 0 then 1 else -1
end

function FleshSurface.outward(wall: Wall, side: number): Vector3
	return wall.part.CFrame:VectorToWorldSpace(Vector3.zAxis * side)
end

function FleshSurface.locate(wall: Wall, side: number, point: Vector3, stamp: number): Vector2
	refresh(wall, stamp)
	local scale = wall.scale
	local extent = FleshSurface.extent(wall)
	local target = wall.part.CFrame:PointToObjectSpace(point)
	local x, y = target.X / scale.X, target.Y / scale.Y
	for _ = 1, LOCATE_STEPS do
		local surface = deform(wall, side, x, y)
		x = math.clamp(x - (surface.X - target.X) / scale.X, -extent.X, extent.X)
		y = math.clamp(y - (surface.Y - target.Y) / scale.Y, -extent.Y, extent.Y)
	end
	return Vector2.new(x, y)
end

function FleshSurface.evaluate(wall: Wall, side: number, at: Vector2, heading: Vector2, stamp: number): (Vector3, Vector3, Vector3)
	refresh(wall, stamp)
	local x, y = at.X, at.Y
	local position = deform(wall, side, x, y)
	local across = deform(wall, side, x + TANGENT_STEP, y) - deform(wall, side, x - TANGENT_STEP, y)
	local rise = deform(wall, side, x, y + TANGENT_STEP) - deform(wall, side, x, y - TANGENT_STEP)
	local normal = across:Cross(rise) * side
	local forward = across.Unit * heading.X + rise.Unit * heading.Y
	local frame = wall.part.CFrame
	return frame * position, frame:VectorToWorldSpace(normal.Unit), frame:VectorToWorldSpace(forward)
end

return FleshSurface
