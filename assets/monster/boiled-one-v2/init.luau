local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local GeometryA = require(script.GeometryA)
local GeometryB = require(script.GeometryB)
local GeometryC = require(script.GeometryC)
local GeometryD = require(script.GeometryD)

local MESH_ID = "135502941116660"
local BUILD_VERSION = 5
local MODEL_NAME = "Boiled_One"
local MESH_NAME = "The Boiled One"
local STORAGE_NAME = "Monsters"
local ORIGINAL_NAME = "BoiledOne_Original"
local PREVIEW_NAME = "BoiledOne_V2_Preview"
local VERSION_ATTRIBUTE = "SkinVersion"
local SKIN_NAME = "BoiledSkin"

local TEXTURES = {
	Color = "129374752785534",
	Normal = "138670045644417",
	Roughness = "85002613372040",
	Emissive = "116908050652301",
}

local SKIN = {
	Color = Color3.new(1, 1, 1),
	EmissiveStrength = 1,
	EmissiveTint = Color3.new(1, 1, 1),
}

local LAYER_ATTRIBUTE = "SkinLayer"
local BASE_TRANSPARENCY_ATTRIBUTE = "SkinBaseTransparency"

type Layer = {
	name: string,
	faces: { Enum.NormalId },
	color: string,
	normal: string?,
	roughness: string?,
	emissive: string?,
	transparency: number,
	zIndex: number,
	uvScale: Vector2?,
	tint: Color3?,
	emissiveStrength: number?,
	emissiveTint: Color3?,
}

local LAYERS: { Layer } = {
	{
		name = "Ooze",
		faces = { Enum.NormalId.Front, Enum.NormalId.Back },
		color = "76241968322966",
		normal = "105970042727644",
		roughness = "81486904411179",
		transparency = 0.15,
		zIndex = 1,
		uvScale = Vector2.new(1, 3.4),
	},
	{
		name = "Static",
		faces = { Enum.NormalId.Front, Enum.NormalId.Back },
		color = "124230515802040",
		transparency = 1,
		zIndex = 2,
		uvScale = Vector2.new(3, 5.2),
		tint = Color3.fromRGB(170, 150, 150),
	},
	{
		name = "Slip",
		faces = { Enum.NormalId.Front },
		color = "109528283679638",
		emissive = "116905901113418",
		transparency = 1,
		zIndex = 3,
		emissiveStrength = 1.5,
	},
}

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DECODE: { [number]: number } = {}
for index = 1, #ALPHABET do
	DECODE[string.byte(ALPHABET, index)] = index - 1
end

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

local function content(id: string): Content
	return Content.fromUri("rbxassetid://" .. id)
end

local function findMesh(model: Instance): MeshPart
	local mesh = model:FindFirstChildWhichIsA("MeshPart")
	assert(mesh, model:GetFullName() .. " has no MeshPart")
	return mesh
end

local function resolve(path: string): Instance?
	local current: Instance = game
	for name in string.gmatch(path, "[^%.]+") do
		if name ~= "game" then
			local child = current:FindFirstChild(name)
			if not child then
				return nil
			end
			current = child
		end
	end
	return current
end

local function findSource(options: { [string]: any }): Model
	if type(options.source) == "string" then
		local found = resolve(options.source)
		assert(found and found:IsA("Model"), "source " .. options.source .. " is not a Model")
		return found
	end
	local original = ServerStorage:FindFirstChild(ORIGINAL_NAME)
	if original and original:IsA("Model") then
		return original
	end
	local storage = ServerStorage:FindFirstChild(STORAGE_NAME)
	local current = if storage then storage:FindFirstChild(MODEL_NAME) else nil
	assert(current and current:IsA("Model"), "no " .. MODEL_NAME .. " in ServerStorage." .. STORAGE_NAME)
	assert(current:GetAttribute(VERSION_ATTRIBUTE) == nil, "the original model is gone: restore ServerStorage." .. ORIGINAL_NAME)
	return current
end

local function bindFrames(source: MeshPart): { [string]: CFrame }
	local frames: { [string]: CFrame } = {}
	local previous: { [Bone]: CFrame } = {}
	for _, descendant in source:GetDescendants() do
		if descendant:IsA("Bone") then
			previous[descendant] = descendant.Transform
			descendant.Transform = CFrame.identity
		end
	end
	for bone in previous do
		frames[bone.Name] = source.CFrame:ToObjectSpace(bone.WorldCFrame)
	end
	for bone, transform in previous do
		bone.Transform = transform
	end
	return frames
end

local function toEditable(frames: { [string]: CFrame }): EditableMesh
	local mesh = AssetService:CreateEditableMesh({ FixedSize = false })
	assert(mesh, "EditableMesh creation failed")
	local positions = decode(GeometryA.Positions)
	local skin = decode(GeometryA.Skin)
	local uvs = decode(GeometryB.Uvs)
	local normals = decode(GeometryB.Normals)
	local trianglesA = decode(GeometryC.TrianglesA)
	local trianglesB = decode(GeometryD.TrianglesB)

	local boneIds: { number } = {}
	for index, name in GeometryA.Bones do
		local frame = frames[name]
		assert(frame, "the source model has no bone named " .. name)
		local parent = GeometryA.BoneParents[index]
		boneIds[index] = mesh:AddBone({
			Name = name,
			CFrame = frame,
			ParentId = if parent > 0 then boneIds[parent] else nil,
			Virtual = false,
		})
	end

	local vertexIds = table.create(GeometryA.VertexCount)
	for index = 0, GeometryA.VertexCount - 1 do
		local at = index * 12
		local id = mesh:AddVertex(Vector3.new(buffer.readf32(positions, at), buffer.readf32(positions, at + 4), buffer.readf32(positions, at + 8)))
		vertexIds[index + 1] = id
		local skinAt = index * 8
		mesh:SetVertexBones(id, {
			boneIds[buffer.readu8(skin, skinAt) + 1],
			boneIds[buffer.readu8(skin, skinAt + 1) + 1],
			boneIds[buffer.readu8(skin, skinAt + 2) + 1],
			boneIds[buffer.readu8(skin, skinAt + 3) + 1],
		})
		mesh:SetVertexBoneWeights(id, {
			buffer.readu8(skin, skinAt + 4) / 255,
			buffer.readu8(skin, skinAt + 5) / 255,
			buffer.readu8(skin, skinAt + 6) / 255,
			buffer.readu8(skin, skinAt + 7) / 255,
		})
	end

	local uvIds = table.create(GeometryA.UvCount)
	for index = 0, GeometryA.UvCount - 1 do
		local at = index * 8
		uvIds[index + 1] = mesh:AddUV(Vector2.new(buffer.readf32(uvs, at), buffer.readf32(uvs, at + 4)))
	end

	local normalIds = table.create(GeometryA.NormalCount)
	for index = 0, GeometryA.NormalCount - 1 do
		local at = index * 6
		local normal = Vector3.new(buffer.readi16(normals, at), buffer.readi16(normals, at + 2), buffer.readi16(normals, at + 4))
		normalIds[index + 1] = mesh:AddNormal(normal.Unit)
	end

	local function addTriangles(data: buffer)
		for at = 0, buffer.len(data) - 18, 18 do
			local face = mesh:AddTriangle(
				vertexIds[buffer.readu16(data, at) + 1],
				vertexIds[buffer.readu16(data, at + 2) + 1],
				vertexIds[buffer.readu16(data, at + 4) + 1]
			)
			mesh:SetFaceUVs(face, {
				uvIds[buffer.readu16(data, at + 6) + 1],
				uvIds[buffer.readu16(data, at + 8) + 1],
				uvIds[buffer.readu16(data, at + 10) + 1],
			})
			mesh:SetFaceNormals(face, {
				normalIds[buffer.readu16(data, at + 12) + 1],
				normalIds[buffer.readu16(data, at + 14) + 1],
				normalIds[buffer.readu16(data, at + 16) + 1],
			})
		end
	end
	addTriangles(trianglesA)
	addTriangles(trianglesB)
	return mesh
end

local function partFromAsset(): MeshPart
	assert(MESH_ID ~= "", "MESH_ID is empty: run the upload mode first")
	return AssetService:CreateMeshPartAsync(content(MESH_ID), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
end

local function setMaps(skin: SurfaceAppearance)
	skin.ColorMap = "rbxassetid://" .. TEXTURES.Color
	if TEXTURES.Normal ~= "" then
		skin.NormalMap = "rbxassetid://" .. TEXTURES.Normal
	end
	if TEXTURES.Roughness ~= "" then
		skin.RoughnessMap = "rbxassetid://" .. TEXTURES.Roughness
	end
	if TEXTURES.Emissive ~= "" then
		skin.EmissiveMaskContent = content(TEXTURES.Emissive)
	end
end

local function retexture(options: { [string]: any }): { [string]: any }
	assert(TEXTURES.Color ~= "", "TEXTURES.Color is empty: upload the reviewed maps and fill in their ids before retexture")
	local target: Instance?
	if type(options.target) == "string" then
		target = resolve(options.target)
	else
		local storage = ServerStorage:FindFirstChild(STORAGE_NAME)
		target = if storage then storage:FindFirstChild(MODEL_NAME) else nil
	end
	assert(target and target:IsA("Model"), "retexture target is not a Model")
	local skin = findMesh(target):FindFirstChild(SKIN_NAME)
	assert(skin and skin:IsA("SurfaceAppearance"), target:GetFullName() .. " has no " .. SKIN_NAME .. ": run apply instead")
	local previous = skin.ColorMap
	setMaps(skin)
	target:SetAttribute(VERSION_ATTRIBUTE, BUILD_VERSION)
	return {
		target = target:GetFullName(),
		previousColor = previous,
		color = skin.ColorMap,
		version = BUILD_VERSION,
	}
end

local function applySkin(part: MeshPart)
	if TEXTURES.Color == "" then
		part.Color = Color3.fromRGB(150, 70, 70)
		return
	end
	local skin = Instance.new("SurfaceAppearance")
	skin.Name = SKIN_NAME
	setMaps(skin)
	if TEXTURES.Emissive ~= "" then
		skin.EmissiveStrength = SKIN.EmissiveStrength
		skin.EmissiveTint = SKIN.EmissiveTint
	end
	skin.Color = SKIN.Color
	skin.Parent = part
	for _, layer in LAYERS do
		if layer.color == "" then
			continue
		end
		for _, face in layer.faces do
			local decal = Instance.new("Decal")
			decal.Name = layer.name .. face.Name
			decal.Face = face
			decal.ColorMapContent = content(layer.color)
			if layer.normal then
				decal.NormalMapContent = content(layer.normal)
			end
			if layer.roughness then
				decal.RoughnessMapContent = content(layer.roughness)
			end
			if layer.emissive then
				decal.EmissiveMaskContent = content(layer.emissive)
				decal.EmissiveStrength = layer.emissiveStrength or 1
				decal.EmissiveTint = layer.emissiveTint or Color3.new(1, 1, 1)
			end
			decal.Transparency = layer.transparency
			decal.ZIndex = layer.zIndex
			decal.UVScale = layer.uvScale or Vector2.one
			decal.Color3 = layer.tint or Color3.new(1, 1, 1)
			decal:SetAttribute(LAYER_ATTRIBUTE, layer.name)
			decal:SetAttribute(BASE_TRANSPARENCY_ATTRIBUTE, layer.transparency)
			decal.Parent = part
		end
	end
end

local function assemble(part: MeshPart, source: Model, parent: Instance, name: string): Model
	local sourceMesh = findMesh(source)
	local model = Instance.new("Model")
	model.Name = name
	part.Name = MESH_NAME
	part.Size = Vector3.new(GeometryA.Size[1], GeometryA.Size[2], GeometryA.Size[3])
	part.CFrame = sourceMesh.CFrame
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = sourceMesh.CanQuery
	part.CanTouch = sourceMesh.CanTouch
	part.Massless = true
	part.CastShadow = true
	part.DoubleSided = true
	for _, child in sourceMesh:GetChildren() do
		if child:IsA("Attachment") then
			child:Clone().Parent = part
		end
	end
	for _, descendant in part:GetDescendants() do
		if descendant:IsA("Bone") then
			descendant.Transform = CFrame.identity
		end
	end
	applySkin(part)
	for key, value in source:GetAttributes() do
		model:SetAttribute(key, value)
	end
	for _, tag in CollectionService:GetTags(source) do
		CollectionService:AddTag(model, tag)
	end
	part.Parent = model
	model.WorldPivot = source.WorldPivot
	model:SetAttribute(VERSION_ATTRIBUTE, BUILD_VERSION)
	model.Parent = parent
	return model
end

return function(mode: "preview" | "upload" | "apply" | "retexture", options: { [string]: any }?): string
	local opts = options or {}
	if mode == "retexture" then
		return HttpService:JSONEncode(retexture(opts))
	end
	local source = findSource(opts)
	local sourceMesh = findMesh(source)
	local report: { [string]: any } = {
		source = source:GetFullName(),
		vertices = GeometryA.VertexCount,
		triangles = GeometryA.TriangleCount,
		bones = #GeometryA.Bones,
		meshId = MESH_ID,
	}
	if mode == "upload" then
		local mesh = toEditable(bindFrames(sourceMesh))
		local creatorId = if type(opts.creatorId) == "number" then opts.creatorId else game.CreatorId
		local isGroup = if type(opts.creatorType) == "string"
			then opts.creatorType == "Group"
			else game.CreatorType == Enum.CreatorType.Group
		local ok, result, assetId = pcall(function()
			return AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
				CreatorId = creatorId,
				CreatorType = if isGroup then Enum.AssetCreatorType.Group else Enum.AssetCreatorType.User,
				Name = "BoiledOne_V2",
				Description = "Boiled One monster mesh with the version 2 UV atlas and the original 49 bone skin.",
			})
		end)
		mesh:Destroy()
		report.ok = ok
		report.result = tostring(result)
		report.assetId = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else nil
		return HttpService:JSONEncode(report)
	end
	if mode == "preview" then
		local parent = if type(opts.parent) == "string" then resolve(opts.parent) else ServerStorage
		assert(parent, "preview parent not found")
		local name = if type(opts.name) == "string" then opts.name else PREVIEW_NAME
		local old = parent:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local part = if MESH_ID ~= "" and not opts.editable
			then partFromAsset()
			else AssetService:CreateMeshPartAsync(Content.fromObject(toEditable(bindFrames(sourceMesh))))
		local model = assemble(part, source, parent, name)
		report.parent = model:GetFullName()
		report.size = tostring(part.Size)
		report.meshSize = tostring(part.MeshSize)
		return HttpService:JSONEncode(report)
	end
	assert(TEXTURES.Color ~= "", "TEXTURES.Color is empty: upload the reviewed maps and fill in their ids before apply")
	local storage = ServerStorage:FindFirstChild(STORAGE_NAME)
	assert(storage, "ServerStorage." .. STORAGE_NAME .. " not found")
	local current = storage:FindFirstChild(MODEL_NAME)
	if current and current:GetAttribute(VERSION_ATTRIBUTE) == nil and not ServerStorage:FindFirstChild(ORIGINAL_NAME) then
		current.Name = ORIGINAL_NAME
		current.Parent = ServerStorage
	elseif current then
		current:Destroy()
	end
	local model = assemble(partFromAsset(), source, storage, MODEL_NAME)
	report.parent = model:GetFullName()
	report.original = ORIGINAL_NAME
	return HttpService:JSONEncode(report)
end
