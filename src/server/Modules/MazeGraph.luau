local MazeGraph = {}

export type Graph = {
	origin: Vector3,
	cell: number,
	n: number,
	half: number,
	walls: { [string]: boolean },
}

local RUN_PATTERN = "^([VH])(%d+)_(%d+)_(%d+)$"
local EPSILON = 0.001

local function edgeKey(kind: string, line: number, k: number): string
	return kind .. line .. "_" .. k
end

local function flat(vector: Vector3): Vector3
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > EPSILON then value.Unit else Vector3.zero
end

function MazeGraph.build(root: Instance, collision: Instance?): Graph?
	local origin = root:GetAttribute("Origin")
	local cell = root:GetAttribute("CellSize")
	local n = root:GetAttribute("GridSize")
	if typeof(origin) ~= "Vector3" or type(cell) ~= "number" or type(n) ~= "number" or not collision then
		return nil
	end
	local walls: { [string]: boolean } = {}
	local runs = 0
	for _, box in collision:GetChildren() do
		local kind, line, first, last = string.match(box.Name, RUN_PATTERN)
		if kind and box:IsA("BasePart") then
			runs += 1
			for k = tonumber(first) :: number, tonumber(last) :: number do
				walls[edgeKey(kind, tonumber(line) :: number, k)] = true
			end
		end
	end
	if runs == 0 then
		return nil
	end
	return {
		origin = origin,
		cell = cell,
		n = n,
		half = n * cell / 2,
		walls = walls,
	}
end

function MazeGraph.cellAt(graph: Graph, position: Vector3): number?
	local i = math.floor((position.X - graph.origin.X + graph.half) / graph.cell)
	local j = math.floor((position.Z - graph.origin.Z + graph.half) / graph.cell)
	if i < 0 or j < 0 or i >= graph.n or j >= graph.n then
		return nil
	end
	return i * graph.n + j
end

function MazeGraph.center(graph: Graph, id: number): Vector3
	local i, j = id // graph.n, id % graph.n
	return graph.origin + Vector3.new((i + 0.5) * graph.cell - graph.half, 0, (j + 0.5) * graph.cell - graph.half)
end

function MazeGraph.door(graph: Graph, a: number, b: number): Vector3
	return (MazeGraph.center(graph, a) + MazeGraph.center(graph, b)) / 2
end

function MazeGraph.neighbours(graph: Graph, id: number): { number }
	local n = graph.n
	local i, j = id // n, id % n
	local walls = graph.walls
	local list: { number } = {}
	if i > 0 and not walls[edgeKey("V", i, j)] then
		table.insert(list, id - n)
	end
	if i < n - 1 and not walls[edgeKey("V", i + 1, j)] then
		table.insert(list, id + n)
	end
	if j > 0 and not walls[edgeKey("H", j, i)] then
		table.insert(list, id - 1)
	end
	if j < n - 1 and not walls[edgeKey("H", j + 1, i)] then
		table.insert(list, id + 1)
	end
	return list
end

function MazeGraph.route(graph: Graph, from: number, to: number, blocked: { [number]: boolean }?, limit: number?): { number }?
	if from == to then
		return { from }
	end
	local previous: { [number]: number } = { [from] = from }
	local depth: { [number]: number } = { [from] = 0 }
	local queue = { from }
	local head = 1
	local maximum = limit or math.huge
	while head <= #queue do
		local current = queue[head]
		head += 1
		if depth[current] >= maximum then
			continue
		end
		for _, nextCell in MazeGraph.neighbours(graph, current) do
			if previous[nextCell] ~= nil or (blocked and blocked[nextCell] and nextCell ~= to) then
				continue
			end
			previous[nextCell] = current
			depth[nextCell] = depth[current] + 1
			if nextCell == to then
				local path = { to }
				local walk = to
				while walk ~= from do
					walk = previous[walk]
					table.insert(path, 1, walk)
				end
				return path
			end
			table.insert(queue, nextCell)
		end
	end
	return nil
end

function MazeGraph.distance(graph: Graph, from: number, to: number, limit: number?): number?
	local path = MazeGraph.route(graph, from, to, nil, limit)
	return if path then #path - 1 else nil
end

function MazeGraph.predict(graph: Graph, from: number, heading: Vector3, depth: number): { number }
	local path = { from }
	local intent = flat(heading)
	local direction = intent
	local previous: number? = nil
	local current = from
	for _ = 1, depth do
		local here = MazeGraph.center(graph, current)
		local best: number? = nil
		local bestScore = -math.huge
		for _, nextCell in MazeGraph.neighbours(graph, current) do
			if nextCell ~= previous and not table.find(path, nextCell) then
				local step = flat(MazeGraph.center(graph, nextCell) - here)
				local score = step:Dot(direction) + step:Dot(intent) * 0.5
				if score > bestScore then
					best = nextCell
					bestScore = score
				end
			end
		end
		if not best then
			break
		end
		direction = flat(MazeGraph.center(graph, best) - here)
		previous = current
		current = best
		table.insert(path, best)
	end
	return path
end

return MazeGraph
