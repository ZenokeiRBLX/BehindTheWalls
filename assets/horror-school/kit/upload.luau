local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DECODE: { [number]: number } = {}
for index = 1, #ALPHABET do
	DECODE[string.byte(ALPHABET, index)] = index - 1
end

type Geometry = {
	Name: string,
	Material: string,
	VertexCount: number,
	UvCount: number,
	NormalCount: number,
	TriangleCount: number,
	Min: { number },
	Max: { number },
	Chunks: number,
	Offsets: { Positions: number, Uvs: number, Normals: number, Triangles: number, Bytes: number },
}

local function decode(text: string): buffer
	local length = #text
	local padding = if string.sub(text, -2) == "==" then 2 elseif string.sub(text, -1) == "=" then 1 else 0
	local size = length / 4 * 3 - padding
	local out = buffer.create(size)
	local offset = 0
	for index = 1, length, 4 do
		local a, b, c, d = string.byte(text, index, index + 3)
		local value = DECODE[a] * 262144 + DECODE[b] * 4096 + (DECODE[c] or 0) * 64 + (DECODE[d] or 0)
		if offset < size then
			buffer.writeu8(out, offset, bit32.rshift(value, 16))
		end
		if offset + 1 < size then
			buffer.writeu8(out, offset + 1, bit32.band(bit32.rshift(value, 8), 255))
		end
		if offset + 2 < size then
			buffer.writeu8(out, offset + 2, bit32.band(value, 255))
		end
		offset += 3
	end
	return out
end

local function build(module: ModuleScript): (EditableMesh, Geometry)
	local geometry = require(module) :: any
	local pieces = table.create(geometry.Chunks)
	for index = 1, geometry.Chunks do
		pieces[index] = require(module:FindFirstChild("Chunk" .. index) :: ModuleScript) :: any
	end
	local blob = decode(table.concat(pieces))
	assert(buffer.len(blob) == geometry.Offsets.Bytes, "geometry size mismatch for " .. geometry.Name)
	local mesh = AssetService:CreateEditableMesh({ FixedSize = false })
	assert(mesh, "EditableMesh creation failed for " .. geometry.Name)
	local offsets = geometry.Offsets
	local vertexIds = table.create(geometry.VertexCount)
	for index = 0, geometry.VertexCount - 1 do
		local at = offsets.Positions + index * 12
		vertexIds[index + 1] = mesh:AddVertex(Vector3.new(buffer.readf32(blob, at), buffer.readf32(blob, at + 4), buffer.readf32(blob, at + 8)))
	end
	local uvIds = table.create(geometry.UvCount)
	for index = 0, geometry.UvCount - 1 do
		local at = offsets.Uvs + index * 8
		uvIds[index + 1] = mesh:AddUV(Vector2.new(buffer.readf32(blob, at), buffer.readf32(blob, at + 4)))
	end
	local normalIds = table.create(geometry.NormalCount)
	for index = 0, geometry.NormalCount - 1 do
		local at = offsets.Normals + index * 6
		local normal = Vector3.new(buffer.readi16(blob, at), buffer.readi16(blob, at + 2), buffer.readi16(blob, at + 4))
		normalIds[index + 1] = mesh:AddNormal(if normal.Magnitude > 0 then normal.Unit else Vector3.yAxis)
	end
	for at = offsets.Triangles, offsets.Bytes - 18, 18 do
		local face = mesh:AddTriangle(
			vertexIds[buffer.readu16(blob, at) + 1],
			vertexIds[buffer.readu16(blob, at + 2) + 1],
			vertexIds[buffer.readu16(blob, at + 4) + 1]
		)
		mesh:SetFaceUVs(face, {
			uvIds[buffer.readu16(blob, at + 6) + 1],
			uvIds[buffer.readu16(blob, at + 8) + 1],
			uvIds[buffer.readu16(blob, at + 10) + 1],
		})
		mesh:SetFaceNormals(face, {
			normalIds[buffer.readu16(blob, at + 12) + 1],
			normalIds[buffer.readu16(blob, at + 14) + 1],
			normalIds[buffer.readu16(blob, at + 16) + 1],
		})
	end
	return mesh, geometry
end

local function modules(folder: Instance, only: { string }?): { ModuleScript }
	local list = {}
	for _, child in folder:GetDescendants() do
		if child:IsA("ModuleScript") and child:FindFirstChild("Chunk1") and (only == nil or table.find(only, child.Name)) then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

return function(mode: string, options: { [string]: any }): string
	local folder = options.folder :: Instance
	assert(folder, "options.folder is required")
	local only = options.only :: { string }?
	local report: { [string]: any } = {}
	if mode == "preview" then
		local parent = Workspace:FindFirstChild("LumenPreview") or Workspace
		local holder = parent:FindFirstChild("KitPreview")
		if holder and not options.keep then
			holder:Destroy()
			holder = nil
		end
		if not holder then
			holder = Instance.new("Model")
			holder.Name = "KitPreview"
			holder.Parent = parent
		end
		local origin = options.origin or Vector3.new(0, 3000, 0)
		local x = 0
		for _, module in modules(folder, only) do
			local mesh, geometry = build(module)
			local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Precise,
			})
			part.Name = geometry.Name
			part.Anchored = true
			if options.inPlace then
				local low = Vector3.new(geometry.Min[1], geometry.Min[2], geometry.Min[3])
				local high = Vector3.new(geometry.Max[1], geometry.Max[2], geometry.Max[3])
				part.CFrame = CFrame.new((low + high) / 2)
			else
				local width = geometry.Max[1] - geometry.Min[1]
				part.CFrame = CFrame.new(origin + Vector3.new(x + width / 2, part.Size.Y / 2, 0))
				x += width + 2
			end
			if options.decorate then
				options.decorate(part, geometry)
			end
			part.Parent = holder
			report[geometry.Name] = { size = tostring(part.Size), triangles = geometry.TriangleCount }
		end
		return HttpService:JSONEncode(report)
	end
	if mode == "upload" then
		for _, module in modules(folder, only) do
			local mesh, geometry = build(module)
			local ok, result, assetId = pcall(function()
				return AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
					CreatorId = game.CreatorId,
					CreatorType = if game.CreatorType == Enum.CreatorType.Group then Enum.AssetCreatorType.Group else Enum.AssetCreatorType.User,
					Name = string.sub("HS_" .. geometry.Name, 1, 50),
					Description = "Horror school kit mesh " .. geometry.Name,
				})
			end)
			mesh:Destroy()
			report[geometry.Name] = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else ("failed: " .. tostring(result))
		end
		return HttpService:JSONEncode(report)
	end
	error("unknown mode " .. mode)
end
