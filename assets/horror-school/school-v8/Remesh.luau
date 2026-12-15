local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent.Kit)

local SEED = 20261218
local LOAD_BATCH = 12
local LOAD_TIMEOUT = 240

local REPLACED: { [string]: { [string]: boolean } } = {
	Shell = { InnerWall = true, Partition = true, BrickWall = true, Floor = true, Roof = true, Ceiling = true, Threshold = true, Plinth = true, SillCourse = true, HeadCourse = true, Cornice = true, Coping = true },
	Finish = { Baseboard = true, ChairRail = true, PictureRail = true },
	Doors = { Threshold = true, Step = true, Landing = true },
	Entrance = { Step = true, Landing = true, Threshold = true, Pilaster = true, CheekWall = true, CheekCap = true },
	Grounds = { Sidewalk = true, Walk = true, Curb = true, SignBase = true, SignCap = true, FlagBase = true, Road = true },
	Tower = { TowerBody = true, TowerBand = true, ClockSurround = true, LancetSill = true, LancetHead = true, Spire = true },
}
local ANYWHERE = { BoardFrame = true, ChalkTray = true }

local SURFACE_MATERIAL: { [string]: Enum.Material } = {
	WallUpper = Enum.Material.Plaster,
	WallLower = Enum.Material.Plaster,
	Plaster = Enum.Material.Plaster,
	RawPlaster = Enum.Material.Plaster,
	Floor = Enum.Material.WoodPlanks,
	Ceiling = Enum.Material.Plaster,
	CeilingStained = Enum.Material.Plaster,
	TileFace = Enum.Material.Plaster,
	Brick = Enum.Material.Brick,
	Concrete = Enum.Material.Concrete,
	Deck = Enum.Material.Concrete,
	Walk = Enum.Material.Pavement,
	Asphalt = Enum.Material.Asphalt,
	Trim = Enum.Material.Wood,
	Wood = Enum.Material.Wood,
	Roof = Enum.Material.Asphalt,
	Spire = Enum.Material.Slate,
	Paint = Enum.Material.Metal,
	Iron = Enum.Material.Metal,
}

local TUBE = {
	Lit = { Material = Enum.Material.Neon, Color = Color3.fromRGB(224, 240, 228) },
	Dim = { Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 170, 156) },
	Dead = { Material = Enum.Material.Glass, Color = Color3.fromRGB(92, 98, 92) },
}

local PROP_FACING: { [string]: number } = {}

local DUVALL_TINT = Color3.fromRGB(142, 134, 128)
local DUVALL_WOOD = { Enum.Material.Wood, Enum.Material.WoodPlanks }

type Ctx = { [string]: any }
type Entry = { Mesh: string, Material: string?, Maps: { [string]: string }?, Center: { number }, Size: { number } }

local templates: { [string]: MeshPart } = {}
local rng = Random.new(SEED)
local stats = { Meshes = 0, Retired = 0, Removed = 0, Swapped = 0, Placed = 0, Failed = 0 }

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

local function chance(p: number): boolean
	return rng:NextNumber() < p
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function allIds(): { string }
	local seen, list = {}, {}
	local function add(id: string)
		if not seen[id] then
			seen[id] = true
			table.insert(list, id)
		end
	end
	for _, entry in Kit.Architecture do
		add(entry.Mesh)
	end
	for _, model in Kit.Models do
		for _, entry in ipairs(model) do
			add(entry.Mesh)
		end
	end
	return list
end

local function preload(ids: { string }): { string }
	local failed = {}
	local index = 0
	local active = 0
	local start = os.clock()
	while (index < #ids or active > 0) and os.clock() - start < LOAD_TIMEOUT do
		while active < LOAD_BATCH and index < #ids do
			index += 1
			local id = ids[index]
			if templates[id] then
				continue
			end
			active += 1
			task.spawn(function()
				local ok, result = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(id), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
				end)
				if ok and result then
					templates[id] = result
				else
					table.insert(failed, id)
				end
				active -= 1
			end)
		end
		task.wait(0.05)
	end
	return failed
end

local function surface(part: MeshPart, key: string): boolean
	local tile = Kit.Tiling[key]
	if tile then
		local sa = Instance.new("SurfaceAppearance")
		sa.ColorMap = tile.Color
		sa.NormalMap = tile.Normal
		sa.RoughnessMap = tile.Rough
		if tile.Tint then
			sa.Color = rgb(tile.Tint)
		end
		sa.Parent = part
		part.Material = SURFACE_MATERIAL[key] or Enum.Material.Plastic
		return true
	end
	local plain = Kit.Plain[key]
	if plain then
		part.Material = (Enum.Material :: any)[plain.Material]
		part.Color = rgb(plain.Color)
		part.Transparency = plain.Transparency
		if plain.Transparency > 0 then
			part.CastShadow = false
		end
		return true
	end
	return false
end

local function dress(part: MeshPart, entry: Entry, keys: { [string]: string }?)
	if entry.Material then
		local key = if keys and keys[entry.Material] then keys[entry.Material] else entry.Material
		surface(part, key :: string)
		return
	end
	local maps = entry.Maps
	if maps then
		local sa = Instance.new("SurfaceAppearance")
		if maps.Color then
			sa.ColorMap = maps.Color
		end
		if maps.Normal then
			sa.NormalMap = maps.Normal
		end
		if maps.Rough then
			sa.RoughnessMap = maps.Rough
		end
		if maps.Metal then
			sa.MetalnessMap = maps.Metal
		end
		sa.Parent = part
	end
end

local function spawnMesh(id: string, parent: Instance, cframe: CFrame, size: Vector3?, name: string): MeshPart?
	local source = templates[id]
	if not source then
		stats.Failed += 1
		return nil
	end
	local part = source:Clone()
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if size then
		part.Size = size
	end
	part.CFrame = cframe
	part.Parent = parent
	stats.Meshes += 1
	return part
end

local function prop(parent: Instance, name: string, frame: CFrame, scale: (number | Vector3)?, keys: { [string]: string }?, query: boolean?): Model
	local spec = Kit.Models[name]
	assert(spec, "Unknown kit model " .. name)
	local s: Vector3 = if typeof(scale) == "Vector3" then scale elseif typeof(scale) == "number" then Vector3.one * scale else Vector3.one
	local model = Instance.new("Model")
	model.Name = name
	local turned = frame * CFrame.Angles(0, math.rad(PROP_FACING[name] or 0), 0)
	for _, entry in ipairs(spec) do
		local part = spawnMesh(entry.Mesh, model, turned * CFrame.new(vec(entry.Center) * s), vec(entry.Size) * s, name)
		if part then
			dress(part, entry, keys)
			if query then
				part.CanQuery = true
			end
		end
	end
	model.Parent = parent
	return model
end

local function lowest(item: Instance): number
	local low = math.huge
	local parts = if item:IsA("BasePart") then { item } else item:GetDescendants()
	for _, part in parts do
		if part:IsA("BasePart") then
			local half = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						low = math.min(low, (part.CFrame * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)).Y)
					end
				end
			end
		end
	end
	return low
end

local function lift(model: Model, dy: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = CFrame.new(0, dy, 0) * part.CFrame
		end
	end
end

local function retire(part: BasePart)
	local keep = part.CanCollide
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceGui") or child:IsA("Light") or child:IsA("Decal") or child:IsA("ParticleEmitter") or child:IsA("Attachment") then
			keep = true
		end
	end
	if keep then
		part.Transparency = 1
		part.CastShadow = false
		part.MaterialVariant = ""
		part:SetAttribute("MeshProxy", true)
		stats.Retired += 1
	else
		part:Destroy()
		stats.Removed += 1
	end
end

local function architecture(root: Model)
	local model = Instance.new("Model")
	model.Name = "Architecture"
	for _, entry in Kit.Architecture do
		local part = spawnMesh(entry.Mesh, model, CFrame.new(vec(entry.Center)), nil, entry.Name)
		if part then
			surface(part, entry.Material)
		end
	end
	model.Parent = root
	for _, top in root:GetChildren() do
		local names = REPLACED[top.Name]
		for _, d in top:GetDescendants() do
			if d:IsA("BasePart") and d.Parent and ((names and names[d.Name]) or ANYWHERE[d.Name]) then
				retire(d)
			end
		end
	end
end

local function troffers(root: Model)
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d.Name == "Troffer" then
			table.insert(list, d)
		end
	end
	for _, model in list do
		local housing = model:FindFirstChild("Housing") :: BasePart?
		local diffuser = model:FindFirstChild("Diffuser") :: BasePart?
		if not housing or not diffuser then
			continue
		end
		local pose = housing.CFrame * CFrame.new(0, 0.05, 0)
		local state = diffuser:GetAttribute("SchoolLight")
		local lit = diffuser.Material == Enum.Material.Neon
		local tube = if not lit then TUBE.Dead elseif state == "Flicker" or state == "Swung" then TUBE.Dim else TUBE.Lit
		local fixture = prop(model, "Troffer", pose)
		for _, part in fixture:GetChildren() do
			if part:IsA("MeshPart") and part.Material == Enum.Material.Neon then
				part.Material = tube.Material
				part.Color = tube.Color
				part.CastShadow = false
			end
		end
		housing:Destroy()
		diffuser.Transparency = 1
		diffuser.CastShadow = false
		local box = model:FindFirstChild("EmergencyBox") :: BasePart?
		if box then
			prop(model, "Emergency", box.CFrame)
			prop(model, "EmergencyLens", box.CFrame)
			box:Destroy()
			local lens = model:FindFirstChild("EmergencyLens") :: BasePart?
			if lens and lens:IsA("BasePart") then
				lens.Transparency = 1
				lens.CastShadow = false
			end
		end
		stats.Swapped += 1
	end
end

local function exits(root: Model)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "ExitSign" then
			prop(d.Parent :: Instance, "ExitHousing", d.CFrame)
			d.CFrame = d.CFrame * CFrame.new(0, 0, 0.07)
			d.Size = Vector3.new(d.Size.X, d.Size.Y, 0.3)
			d.Transparency = 1
			d.CastShadow = false
			stats.Swapped += 1
		end
	end
end

local function variantKey(part: BasePart): string?
	return string.match(part.MaterialVariant, "^HS_(.+)$")
end

type Swap = { Models: { string }, Rotate: CFrame?, Map: ((Vector3) -> Vector3)?, Keys: ((BasePart) -> { [string]: string }?)? }

local function swapRules(): { [string]: Swap }
	local upright: CFrame = CFrame.Angles(-math.pi / 2, 0, 0)
	local sideways: CFrame = CFrame.Angles(0, 0, math.pi / 2)
	return {
		PlasterChunk = {
			Models = { "PlasterChunk1", "PlasterChunk2", "PlasterChunk3" },
			Keys = function(part)
				local key = variantKey(part)
				if key == "Concrete" then
					return { Plaster = "RawPlaster" }
				end
				return { Plaster = key or "Plaster" }
			end,
		},
		BrokenEdge = {
			Models = { "PlasterChunk1", "PlasterChunk2", "PlasterChunk3" },
			Rotate = upright,
			Map = function(s)
				return Vector3.new(s.X, s.Z, s.Y)
			end,
			Keys = function(part)
				return { Plaster = variantKey(part) or "Plaster" }
			end,
		},
		TileChunk = { Models = { "TileChunk1", "TileChunk2" } },
		HangingTile = {
			Models = { "CeilingTile" },
			Keys = function()
				return { TileFace = "CeilingStained" }
			end,
		},
		GridBar = { Models = { "TBar" } },
		Wire = {
			Models = { "Cable" },
			Map = function(s)
				return Vector3.new(s.X * 2.2, s.Y, s.Z * 2.2)
			end,
		},
		SnappedCord = {
			Models = { "Cable" },
			Map = function(s)
				return Vector3.new(s.X * 2.2, s.Y, s.Z * 2.2)
			end,
		},
		GlassBit = {
			Models = { "Shard1", "Shard2", "Shard3" },
			Map = function(s)
				return Vector3.new(s.X, math.max(s.Y, 0.04), s.Z)
			end,
		},
		Shard = {
			Models = { "Shard1", "Shard2", "Shard3" },
			Rotate = sideways,
			Map = function(s)
				return Vector3.new(s.Y, s.X, s.Z)
			end,
		},
		Lath = { Models = { "Lath" } },
		BrokenStud = {
			Models = { "Stud" },
			Rotate = sideways,
			Map = function(s)
				return Vector3.new(s.Y, s.X, s.Z)
			end,
		},
		FallenRail = {
			Models = { "Lath" },
			Keys = function()
				return { Wood = "Trim" }
			end,
		},
	}
end

local function debris(root: Model)
	local rules = swapRules()
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and (rules[d.Name] or d.Name == "FallenTile") then
			table.insert(list, d)
		end
	end
	for _, part in list do
		local name = part.Name
		local s = part.Size
		local cframe = part.CFrame
		local model: string
		local size = s
		local keys: { [string]: string }? = nil
		if name == "FallenTile" then
			model = if s.X > 4.5 and s.Z > 4.5 then "CeilingTile" else "BrokenTile"
			if chance(0.5) then
				cframe *= CFrame.Angles(math.pi, 0, 0)
			end
			cframe *= CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
		elseif name == "GridBar" then
			model = "TBar"
			if s.Z > s.X then
				cframe *= CFrame.Angles(0, math.pi / 2, 0)
				size = Vector3.new(s.Z, s.Y, s.X)
			end
		else
			local rule = rules[name]
			model = pick(rule.Models)
			if rule.Rotate then
				cframe *= rule.Rotate
			end
			if rule.Map then
				size = rule.Map(s)
			end
			if rule.Keys then
				keys = rule.Keys(part)
			end
		end
		local item = prop(part.Parent :: Instance, model, cframe, size, keys)
		item.Name = name
		if part.CanCollide then
			retire(part)
		else
			part:Destroy()
		end
		stats.Swapped += 1
	end
end

local function clocks(root: Model)
	local spec = Kit.Models.wall_clock
	local height = spec[1].Size[2]
	local back = 0.084
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Clock" and d.Size.Y < 6 then
			local facing = d.CFrame.RightVector
			local scale = d.Size.Y / height
			local wallPoint = d.Position - facing * (d.Size.X / 2)
			local origin = wallPoint + facing * back * scale - Vector3.new(0, height * scale / 2, 0)
			local item = prop(d.Parent :: Instance, "wall_clock", CFrame.lookAt(origin, origin + Vector3.new(facing.X, 0, facing.Z)), scale)
			item.Name = "Clock"
			d:Destroy()
			stats.Swapped += 1
		end
	end
end

local function replaceModel(old: Instance, name: string, frames: { CFrame }, scale: number, query: boolean): { Model }
	local floor = lowest(old)
	local made = {}
	for _, frame in frames do
		local item = prop(old.Parent :: Instance, name, frame, scale, nil, query)
		lift(item, floor - lowest(item))
		table.insert(made, item)
	end
	old:Destroy()
	stats.Swapped += 1
	return made
end

local FURNITURE = { WoodChair = true, Table = true, StudyDesk = true, OfficeChair = true, WoodBox = true, Frame = true }

local function height(name: string): number
	local top, bottom = -math.huge, math.huge
	for _, entry in ipairs(Kit.Models[name]) do
		top = math.max(top, entry.Center[2] + entry.Size[2] / 2)
		bottom = math.min(bottom, entry.Center[2] - entry.Size[2] / 2)
	end
	return top - bottom
end

local function furniture(root: Model, ctx: Ctx)
	local classrooms = {}
	for _, r in ctx.RECTS do
		if r.Kind == "Class" then
			classrooms["Room_" .. r.Id] = true
		end
	end
	local list = {}
	for _, d in root:GetDescendants() do
		if FURNITURE[d.Name] and (d:IsA("Model") or (d:IsA("BasePart") and d.Name == "Frame")) then
			table.insert(list, d)
		end
	end
	for _, item in list do
		local room = item.Parent
		local classroom = room ~= nil and classrooms[room.Name] == true
		local cf: CFrame, size: Vector3
		if item:IsA("Model") then
			cf, size = item:GetBoundingBox()
		else
			local part = item :: BasePart
			cf, size = part.CFrame, part.Size
		end
		local base = cf * CFrame.new(0, -size.Y / 2, 0)
		if item.Name == "WoodChair" and classroom then
			replaceModel(item, "SchoolChair_01", { base }, 1, true)
		elseif item.Name == "Table" and classroom then
			replaceModel(item, "SchoolDesk_01", { base * CFrame.new(-3.2, 0, 0), base, base * CFrame.new(3.2, 0, 0) }, 3.03 / height("SchoolDesk_01"), true)
		elseif item.Name == "StudyDesk" then
			replaceModel(item, "metal_office_desk", { base }, 3.03 / height("metal_office_desk"), true)
		elseif item.Name == "OfficeChair" then
			replaceModel(item, "GreenChair_01", { base }, 1, true)
		elseif item.Name == "WoodBox" then
			local name = pick({ "cardboard_box_01", "cardboard_box_01", "wooden_crate_01" })
			replaceModel(item, name, { base * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90 + rand(-6, 6)), 0) }, size.Y / height(name), true)
		elseif item.Name == "Frame" then
			local name = pick({ "hanging_picture_frame_01", "hanging_picture_frame_02" })
			local scale = math.min(size.Y / height(name), size.X / Kit.Models[name][1].Size[1])
			local depth = Kit.Models[name][1].Size[3] * scale
			replaceModel(item, name, { base * CFrame.new(0, 0, size.Z / 2 - depth / 2) }, scale, false)
		end
	end
end

local function tint(root: Model)
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") and table.find(DUVALL_WOOD, d.Material) then
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			if sa and sa.Color == Color3.new(1, 1, 1) then
				sa.Color = DUVALL_TINT
			end
		end
	end
end

local function blocked(cframe: CFrame, size: Vector3, filter: { Instance }): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = filter
	return #Workspace:GetPartBoundsInBox(cframe, size, params) > 0
end

local function furnish(root: Model, ctx: Ctx)
	local ROT: CFrame = ctx.ROT
	local SIDES = ctx.SIDES
	local filter = {}
	for _, top in root:GetChildren() do
		if not (top.Name == "Shell" or top.Name == "Finish" or top.Name == "Architecture" or top.Name == "Grounds" or top.Name == "Tower" or top.Name == "MoonShafts") then
			table.insert(filter, top)
		end
	end
	local function containerFor(r: any): Instance
		local name = if r.Kind == "Corridor" then "Hall_" .. r.Id elseif r.Kind == "Lobby" then "Lobby" elseif r.Kind == "Library" then "Room_Library" elseif r.Kind == "Office" then "Room_Office" else "Room_" .. r.Id
		return root:FindFirstChild(name) or root
	end
	local function wallFrame(r: any, side: string, u: number, y: number, out: number): (CFrame, Vector3)
		local info = SIDES[side]
		local face = ctx.sideLine(r, side) - info.sign * ctx.INSET
		local inward = -info.normal
		local point = ctx.linePoint(info.axis, face, u, y) + inward * out
		local local_ = CFrame.lookAt(point, point + inward)
		return ROT * local_, ROT:VectorToWorldSpace(inward)
	end
	local function place(parent: Instance, name: string, frame: CFrame, scale: (number | Vector3)?, box: Vector3?): Model?
		if box then
			local check = frame * CFrame.new(0, box.Y / 2 + 0.05, 0)
			if blocked(check, box, filter) then
				return nil
			end
		end
		local item = prop(parent, name, frame, scale, nil, true)
		stats.Placed += 1
		return item
	end
	local function longSides(r: any): ({ string }, number, number)
		local alongX = (r.x1 - r.x0) > (r.z1 - r.z0)
		if alongX then
			return { "S", "N" }, r.x0, r.x1
		end
		return { "W", "E" }, r.z0, r.z1
	end
	for _, r in ctx.RECTS do
		if r.Kind ~= "Corridor" then
			continue
		end
		local parent = containerFor(r)
		local sides, start, stop = longSides(r)
		for _, side in sides do
			local u = start + rand(10, 24)
			while u < stop - 14 do
				local units = rng:NextInteger(2, 4)
				local width = units * 5.08
				local mid = u + width / 2
				local frame = wallFrame(r, side, mid, 0, 0.78)
				if ctx.wallFree(r, side, mid, width / 2 + 1) and not blocked(frame * CFrame.new(0, 3.5, 0), Vector3.new(width, 6.8, 1.4), filter) then
					local open = rng:NextInteger(0, units * 3)
					for k = 1, units do
						local unitFrame = wallFrame(r, side, u + (k - 0.5) * 5.08, 0, 0.78)
						prop(parent, if k == open then "LockersOpen" else "Lockers", unitFrame, 1, nil, true)
						stats.Placed += 1
					end
					u += width + rand(26, 60)
				else
					u += rand(6, 12)
				end
			end
			local count = math.max(2, math.floor((stop - start) / 70))
			for _ = 1, count * 3 do
				if count <= 0 then
					break
				end
				local spot = rand(start + 8, stop - 8)
				if ctx.wallFree(r, side, spot, 2) then
					local roll = rng:NextNumber()
					local made: Model?
					if roll < 0.35 then
						made = place(parent, pick({ "TrashCan", "TrashCanRust", "TrashCanDented" }), wallFrame(r, side, spot, 0, 1.3) * CFrame.Angles(0, rand(-1, 1), 0), 1.25, Vector3.new(2.6, 3.8, 2.6))
					elseif roll < 0.6 then
						made = place(parent, "korean_fire_extinguisher_01", wallFrame(r, side, spot, 0, 0.75) * CFrame.Angles(0, rand(-0.4, 0.4), 0), 1, Vector3.new(1.2, 2.4, 1.4))
					elseif roll < 0.8 then
						made = place(parent, "fire_alarm", wallFrame(r, side, spot, 5.2, 0.06), 1.6, Vector3.new(0.6, 0.9, 0.2))
					else
						made = place(parent, "trashbag", wallFrame(r, side, spot, 0, 1.2) * CFrame.Angles(0, rand(0, math.pi * 2), 0), 1.2, Vector3.new(2.2, 2.4, 2.2))
					end
					if made then
						count -= 1
					end
				end
			end
		end
		local endSides = if sides[1] == "S" then { "W", "E" } else { "S", "N" }
		for _, side in endSides do
			local info = SIDES[side]
			local c = if info.axis == "X" then (r.x0 + r.x1) / 2 else (r.z0 + r.z1) / 2
			local frame = wallFrame(r, side, c + rand(-12, 12), ctx.CEIL - 4, 0.02)
			prop(parent, "security_camera_01", frame * CFrame.Angles(math.rad(-25), 0, 0) * CFrame.new(0, 0, -0.99), 2.2, nil, true)
			stats.Placed += 1
		end
		if r.Id == "SouthHall" or r.Id == "FrontHall" then
			local _, a0, a1 = longSides(r)
			local along = rand(a0 + 40, a1 - 40)
			local spot = if r.Id == "SouthHall" then ctx.P(along, 0, (r.z0 + r.z1) / 2 + rand(-6, 6)) else ctx.P((r.x0 + r.x1) / 2 + rand(-6, 6), 0, along)
			local frame = ROT * CFrame.new(spot) * CFrame.Angles(0, rand(0, math.pi * 2), 0)
			place(parent, if r.Id == "SouthHall" then "wheelchair_01" else "WetFloorSign_01", frame, 1.2, Vector3.new(3, 3, 3))
		end
	end
	for _, w in ctx.windows do
		local r = w.rect
		if r.Kind == "Corridor" or r.Kind == "Lobby" or not chance(0.85) then
			continue
		end
		local frame = wallFrame(r, w.side, w.u, 0, 0.34)
		local item = place(containerFor(r), "Radiator", frame * CFrame.new(rand(-0.4, 0.4), 0, 0), 1.15, Vector3.new(5.6, 3.2, 0.9))
		if item then
			item.Name = "Radiator"
		end
	end
	for _, r in ctx.RECTS do
		local parent = containerFor(r)
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		if r.Kind == "Storage" then
			for k = 0, 2 do
				place(parent, "steel_frame_shelves_01", wallFrame(r, "E", r.z0 + 12 + k * 9, 0, 1.0), 0.105, Vector3.new(4.2, 7.8, 1.8))
			end
			for _ = 1, 9 do
				local spot = ROT * CFrame.new(ctx.P(rand(r.x0 + 12, r.x1 - 8), 0, rand(r.z0 + 6, r.z1 - 8))) * CFrame.Angles(0, rand(0, math.pi * 2), 0)
				local name = pick({ "cardboard_box_01", "cardboard_box_01", "plastic_crate_01", "wooden_crate_01" })
				local item = place(parent, name, spot, 1.7, Vector3.new(3, 2, 3))
				if item and chance(0.4) then
					place(parent, "cardboard_box_01", spot * CFrame.new(0, 2.05, 0) * CFrame.Angles(0, rand(-0.5, 0.5), 0), 1.5)
				end
			end
			place(parent, "plastic_broom", wallFrame(r, "N", cx + rand(-10, 10), 0, 1.4) * CFrame.Angles(math.rad(-14), 0, 0), 1.3)
			for _ = 1, 3 do
				place(parent, "bleach_bottle", ROT * CFrame.new(ctx.P(rand(r.x0 + 8, r.x1 - 8), 0, rand(r.z0 + 6, r.z1 - 8))) * CFrame.Angles(0, rand(0, 6), 0), 1.4, Vector3.new(0.6, 1.4, 0.6))
			end
			place(parent, "WetFloorSign_01", ROT * CFrame.new(ctx.P(cx, 0, r.z1 - 6)) * CFrame.Angles(0, rand(0, 6), 0), 1.2, Vector3.new(1.6, 2.8, 1.8))
		elseif r.Kind == "Lounge" then
			local center = ROT * CFrame.new(ctx.P(cx + 2, 0, cz))
			place(parent, "ArmChair_01", center * CFrame.new(-11, 0, 9) * CFrame.Angles(0, math.rad(200), 0), 1.2, Vector3.new(3.6, 4.4, 3.4))
			place(parent, "ArmChair_01", center * CFrame.new(10, 0, 10) * CFrame.Angles(0, math.rad(150), 0), 1.2, Vector3.new(3.6, 4.4, 3.4))
			local stand = place(parent, "WoodenTable_02", center * CFrame.new(0, 0, -12), 1.6, Vector3.new(1.8, 2.4, 1.8))
			if stand then
				place(parent, "television_02", center * CFrame.new(0, 1.49 * 1.6, -12) * CFrame.Angles(0, math.pi, 0), 1.5)
			end
		elseif r.Kind == "Library" then
			for _ = 1, 4 do
				local spot = ROT * CFrame.new(ctx.P(pick({ 112, 128, 144 }) + rand(-3, 3), 3.03, pick({ -10, 10 }) + rand(-1, 1))) * CFrame.Angles(0, rand(0, 6), 0)
				place(parent, "book_encyclopedia_set_01", spot, 1.4, Vector3.new(2.6, 1.1, 0.8))
			end
		end
	end
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d.Name == "metal_office_desk" and chance(0.6) then
			local cf, size = d:GetBoundingBox()
			local top = cf * CFrame.new(rand(-2, 2), size.Y / 2, rand(-0.6, 0.6)) * CFrame.Angles(0, rand(0, math.pi * 2), 0)
			prop(d.Parent :: Instance, pick({ "binder_notebook", "clipboard" }), top, 1.3)
			stats.Placed += 1
		end
	end
	local grounds = root:FindFirstChild("Grounds")
	if grounds then
		local walks = {}
		for _, d in grounds:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Sidewalk" and d.Size.Magnitude > 20 then
				table.insert(walks, d)
			end
		end
		for _, name in { "fire_hydrant", "fire_hydrant", "utility_box_01", "utility_box_01" } do
			if #walks == 0 then
				break
			end
			local slab = table.remove(walks, rng:NextInteger(1, #walks)) :: BasePart
			local top = slab.CFrame * CFrame.new(rand(-slab.Size.X / 3, slab.Size.X / 3), slab.Size.Y / 2, rand(-slab.Size.Z / 3, slab.Size.Z / 3))
			place(grounds, name, CFrame.new(top.Position) * CFrame.Angles(0, rand(0, math.pi * 2), 0), 1.3)
		end
	end
end

local function run(root: Model, ctx: Ctx): string
	rng = Random.new(SEED)
	stats = { Meshes = 0, Retired = 0, Removed = 0, Swapped = 0, Placed = 0, Failed = 0 }
	local failed = preload(allIds())
	architecture(root)
	troffers(root)
	exits(root)
	debris(root)
	clocks(root)
	furniture(root, ctx)
	furnish(root, ctx)
	tint(root)
	return string.format("%d meshes, %d swapped, %d placed, %d proxies kept, %d parts removed, %d mesh loads failed", stats.Meshes, stats.Swapped, stats.Placed, stats.Retired, stats.Removed, #failed + stats.Failed)
end

local function summary(): string
	local models = 0
	for _ in Kit.Models do
		models += 1
	end
	return string.format("%d architecture meshes, %d models, %d mesh ids", #Kit.Architecture, models, #allIds())
end

return {
	run = run,
	summary = summary,
	preload = function(): number
		return #preload(allIds())
	end,
	prop = prop,
	facing = PROP_FACING,
}
