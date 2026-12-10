local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local MAPS_FOLDER = "Maps"
local MAP_NAME = "SignalMaze"
local WALLS_NAME = "FleshWalls"
local PART_NAME = "Wall"
local STEP = 1
local LEVELS = 63
local EDGE_NUDGE = 0.02
local REACH = 40
local ROTATION_TOLERANCE = 1e-3
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

type Face = { rows: { string }, low: number, range: number, misses: number }
type Entry = { id: string, size: Vector3, columns: number, rows: number, bones: { { name: string, position: Vector3 } }, front: Face, back: Face, warnings: { string } }

local function number(value: number): string
	local text = string.format("%.4f", value)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	if text == "-0" then
		return "0"
	end
	return text
end

local function vector(value: Vector3): string
	return "Vector3.new(" .. number(value.X) .. ", " .. number(value.Y) .. ", " .. number(value.Z) .. ")"
end

local function coordinate(index: number, count: number, extent: number): number
	local value = -extent / 2 + index * STEP
	return math.clamp(value, -extent / 2 + EDGE_NUDGE, extent / 2 - EDGE_NUDGE)
end

local function sampleFace(mesh: EditableMesh, size: Vector3, sign: number, columns: number, rows: number): Face
	local depths: { { number? } } = {}
	local low, high = math.huge, -math.huge
	local misses = 0
	for j = 0, rows - 1 do
		local row: { number? } = {}
		local y = coordinate(j, rows, size.Y)
		for i = 0, columns - 1 do
			local x = coordinate(i, columns, size.X)
			local _, hit = mesh:RaycastLocal(Vector3.new(x, y, sign * REACH / 2), Vector3.new(0, 0, -sign * REACH))
			if hit then
				local depth = hit.Z * sign
				row[i + 1] = depth
				low = math.min(low, depth)
				high = math.max(high, depth)
			else
				misses += 1
			end
		end
		depths[j + 1] = row
	end
	local range = math.max(high - low, 1e-3)
	local encoded: { string } = {}
	for j = 1, rows do
		local row = depths[j]
		local chars = table.create(columns)
		local last: number? = nil
		for i = 1, columns do
			local depth = row[i] or last
			if not depth then
				for k = i + 1, columns do
					if row[k] then
						depth = row[k]
						break
					end
				end
			end
			local value = depth or low
			last = value
			local level = math.clamp(math.round((value - low) / range * LEVELS), 0, LEVELS)
			chars[i] = string.sub(ALPHABET, level + 1, level + 1)
		end
		encoded[j] = table.concat(chars)
	end
	return { rows = encoded, low = low, range = range, misses = misses }
end

local function bake(id: string): Entry
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromUri(id))
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, vertex in mesh:GetVertices() do
		local position = mesh:GetPosition(vertex)
		low = low:Min(position)
		high = high:Max(position)
	end
	local size = high - low
	size = Vector3.new(math.round(size.X * 100) / 100, math.round(size.Y * 100) / 100, math.round(size.Z * 100) / 100)
	local columns = math.floor(size.X / STEP + 1e-6) + 1
	local rows = math.floor(size.Y / STEP + 1e-6) + 1
	local warnings: { string } = {}
	local bones: { { name: string, position: Vector3 } } = {}
	for _, bone in mesh:GetBones() do
		local frame = mesh:GetBoneCFrame(bone)
		local _, angle = frame:ToAxisAngle()
		if math.abs(angle) > ROTATION_TOLERANCE then
			table.insert(warnings, id .. " bone " .. mesh:GetBoneName(bone) .. " has a rotated bind pose")
		end
		table.insert(bones, { name = mesh:GetBoneName(bone), position = frame.Position })
	end
	table.sort(bones, function(a, b)
		return a.name < b.name
	end)
	local entry = {
		id = id,
		size = size,
		columns = columns,
		rows = rows,
		bones = bones,
		front = sampleFace(mesh, size, 1, columns, rows),
		back = sampleFace(mesh, size, -1, columns, rows),
		warnings = warnings,
	}
	mesh:Destroy()
	return entry
end

local function faceSource(name: string, face: Face, lines: { string })
	table.insert(lines, "\t\t" .. name .. " = {")
	table.insert(lines, "\t\t\tLow = " .. number(face.low) .. ",")
	table.insert(lines, "\t\t\tRange = " .. number(face.range) .. ",")
	table.insert(lines, "\t\t\tRows = {")
	for _, row in face.rows do
		table.insert(lines, '\t\t\t\t"' .. row .. '",')
	end
	table.insert(lines, "\t\t\t},")
	table.insert(lines, "\t\t},")
end

local function source(entries: { Entry }): string
	local lines = { "return {" }
	for _, entry in entries do
		table.insert(lines, '\t["' .. entry.id .. '"] = {')
		table.insert(lines, "\t\tSize = " .. vector(entry.size) .. ",")
		table.insert(lines, "\t\tStep = " .. number(STEP) .. ",")
		table.insert(lines, "\t\tColumns = " .. entry.columns .. ",")
		table.insert(lines, "\t\tRows = " .. entry.rows .. ",")
		table.insert(lines, "\t\tBones = {")
		for _, bone in entry.bones do
			table.insert(lines, "\t\t\t" .. bone.name .. " = " .. vector(bone.position) .. ",")
		end
		table.insert(lines, "\t\t},")
		faceSource("Front", entry.front, lines)
		faceSource("Back", entry.back, lines)
		table.insert(lines, "\t},")
	end
	table.insert(lines, "}")
	return table.concat(lines, "\n") .. "\n"
end

local function collect(): { string }
	local maps = ServerStorage:FindFirstChild(MAPS_FOLDER)
	local map = maps and maps:FindFirstChild(MAP_NAME)
	local walls = map and map:FindFirstChild(WALLS_NAME)
	assert(walls, "ServerStorage." .. MAPS_FOLDER .. "." .. MAP_NAME .. "." .. WALLS_NAME .. " not found")
	local seen: { [string]: boolean } = {}
	local ids: { string } = {}
	for _, descendant in walls:GetDescendants() do
		if descendant:IsA("MeshPart") and descendant.Name == PART_NAME and not seen[descendant.MeshId] then
			seen[descendant.MeshId] = true
			table.insert(ids, descendant.MeshId)
		end
	end
	table.sort(ids)
	return ids
end

return function(mode: string): string
	local entries: { Entry } = {}
	for _, id in collect() do
		table.insert(entries, bake(id))
	end
	if mode == "source" then
		return source(entries)
	end
	local report = {}
	for _, entry in entries do
		table.insert(
			report,
			string.format(
				"%s size %s grid %dx%d bones %d front %.2f..%.2f (%d misses) back %.2f..%.2f (%d misses)",
				entry.id,
				tostring(entry.size),
				entry.columns,
				entry.rows,
				#entry.bones,
				entry.front.low,
				entry.front.low + entry.front.range,
				entry.front.misses,
				entry.back.low,
				entry.back.low + entry.back.range,
				entry.back.misses
			)
		)
		for _, message in entry.warnings do
			table.insert(report, "  warning: " .. message)
		end
	end
	return table.concat(report, "\n")
end
