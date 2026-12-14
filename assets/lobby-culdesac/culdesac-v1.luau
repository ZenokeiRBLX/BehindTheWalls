local GeometryService = game:GetService("GeometryService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local VERSION = 1
local BACKUP_NAME = "LobbyCulDeSac_Backup"
local MARK = "CulDeSac"
local ROLE = "CulDeSacRole"
local LAMP_KEY = "CulDeSacLamp"
local LAMP_PIVOT = "CulDeSacPivot"
local PLAZA_NAME = "CulDeSacPlaza"

local AXIS_X = -2.335
local CENTER_Z = -69.5
local ROAD_Y = -5.87

local GUTTER_INNER = 34.9
local CURB_INNER = 36.235
local CURB_OUTER = 37.2
local WALK_MID = 43.96
local WALK_OUTER = 50.725
local CRACK_LIMIT = GUTTER_INNER - 1.2
local JOINT = 0.09
local HALF_JOINT = JOINT / 2

local GUTTER_TOP = ROAD_Y + 0.04
local GUTTER_BOTTOM = ROAD_Y - 0.3
local CURB_TOP = -5.4
local WALK_TOP = -5.42
local WALK_BOTTOM = -6.62

local ARC_PANELS = 14
local ARC_FACETS = 3
local STRAIGHT_PANELS = 16
local STRAIGHT_END_Z = 85.81
local CORNER_END_Z = STRAIGHT_END_Z + (CURB_OUTER - CURB_INNER)
local NEAR_END_Z = 96.41
local NEAR_PANELS = 10
local NEAR_GUTTER_Z = STRAIGHT_END_Z - (CURB_INNER - GUTTER_INNER)

local WALK_COLOR = Color3.fromRGB(202, 203, 209)
local CURB_COLOR = Color3.fromRGB(218, 218, 222)
local GUTTER_COLOR = Color3.fromRGB(148, 148, 154)
local CONCRETE_VARIANT = "ConcreteZ"
local BRICK_VARIANT = "Brick 3"

type PadSpec = { name: string, slot: number }

local PAD_LINE_OFFSET = -3.5
local PAD_SPACING = 14.5

local PADS: { PadSpec } = {
	{ name = "Portal_1", slot = -2 },
	{ name = "Portal_2", slot = -1 },
	{ name = "Portal_3", slot = 0 },
	{ name = "Portal_4", slot = 1 },
	{ name = "Portal_5", slot = 2 },
}

local BILLBOARD_HEIGHT = 10.5

local POST_COUNT = 8
local HOLE_RADIUS = 3
local SHAFT_RADIUS = HOLE_RADIUS + 0.2
local FRAME_RADIUS = HOLE_RADIUS + 0.32
local SHAFT_DEPTH = 9.5
local LINING_HEIGHT = SHAFT_DEPTH - 0.15
local POST_RADIUS = 5.3
local BORDER_APOTHEM = 5.75
local KEEP_APOTHEM = POST_RADIUS * math.cos(math.pi / POST_COUNT)
local OCTAGON_SIDE = 2 * math.tan(math.pi / POST_COUNT)
local COVER_RADIUS = 2.3
local COVER_DISTANCE = POST_RADIUS + COVER_RADIUS + 0.8
local COVER_ANGLE = 160
local COVER_TILT = 4
local LADDER_ANGLE = 0
local ENTRANCE_SIDE = Vector3.zAxis
local SIGN_SIDE = Vector3.new(-1, 0, 1).Unit
local SIGN_STANDOFF = 0.2
local SIGN_HEIGHT = 2.3

local HOLE_GLOW = Color3.fromRGB(235, 238, 238)
local BEAM_COLOR = Color3.fromRGB(244, 247, 247)
local VOID_COLOR = Color3.fromRGB(226, 230, 230)
local LINING_COLOR = Color3.fromRGB(110, 92, 84)
local GROUND_FALLBACK = Color3.fromRGB(231, 231, 236)
local BEAM_TOP = 13
local BEAM_DEPTH = 2.5
local BEAM_SPEED = 0.25
local MOTE_HEIGHT = 10
local RUST_COLOR = Color3.fromRGB(96, 60, 42)
local POST_METAL = Color3.fromRGB(99, 95, 98)
local POST_FOOT_COLOR = Color3.fromRGB(58, 56, 58)
local ROCK_FALLBACK = Color3.fromRGB(139, 134, 138)
local ROCK_FOLDER = "Rocks"
local ROCK_KINDS = 5
local CRACK_COLOR = Color3.fromRGB(40, 38, 38)
local BORDER_COLOR = Color3.fromRGB(75, 151, 75)

local TAPE_TEXTURE = "rbxassetid://2796343480"
local TAPE_WIDTH = 0.32
local TAPE_ASPECT = 15
local COVER_DECAL = "rbxassetid://92526575"
local BEAM_TEXTURE = "rbxassetid://11184230637"
local MOTE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

type LampSpec = { key: string, found: Vector3, angle: number?, side: number? }

local LAMPS: { LampSpec } = {
	{ key = "BackLeft", found = Vector3.new(-18.42, 0, -109.81), angle = -54 },
	{ key = "BackRight", found = Vector3.new(24.0, 0, -105.4), angle = 54 },
	{ key = "SideLeft", found = Vector3.new(-49.0, 0, -65.9), side = -1 },
	{ key = "SideRight", found = Vector3.new(44.3, 0, -63.9), side = 1 },
}

local LAMP_RING = 44
local SIDE_LAMP_OFFSET = 46.65
local SIDE_LAMP_Z = -64.9

local TERRAIN_COPY = "TerrainCopy"
local CARVE_RADIUS = SHAFT_RADIUS + 2.4
local CARVE_TOP = ROAD_Y + 0.5
local CARVE_BOTTOM = ROAD_Y - SHAFT_DEPTH - 2

local BARRIER_SEGMENTS = 18
local BARRIER_THICKNESS = 1.4
local BARRIER_HEIGHT = 79
local BARRIER_Y = 33.63
local FAR_BARRIER_Z = -84.2

local ROT_UP = CFrame.Angles(0, 0, math.pi / 2)
local CSG_OPTIONS = {
	CollisionFidelity = Enum.CollisionFidelity.Box,
	RenderFidelity = Enum.RenderFidelity.Precise,
	SplitApart = false,
}
local BASE_OPTIONS = {
	CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
	RenderFidelity = Enum.RenderFidelity.Precise,
	SplitApart = false,
}

type Row = {
	name: string,
	inner: number,
	outer: number,
	bottom: number,
	top: number,
	color: Color3,
	collide: boolean,
}

local ROWS: { Row } = {
	{ name = "Gutter", inner = GUTTER_INNER, outer = CURB_INNER, bottom = GUTTER_BOTTOM, top = GUTTER_TOP, color = GUTTER_COLOR, collide = true },
	{ name = "Curb", inner = CURB_INNER, outer = CURB_OUTER, bottom = WALK_BOTTOM, top = CURB_TOP, color = CURB_COLOR, collide = false },
	{ name = "WalkInner", inner = CURB_OUTER + JOINT, outer = WALK_MID - HALF_JOINT, bottom = WALK_BOTTOM, top = WALK_TOP, color = WALK_COLOR, collide = false },
	{ name = "WalkOuter", inner = WALK_MID + HALF_JOINT, outer = WALK_OUTER, bottom = WALK_BOTTOM, top = WALK_TOP, color = WALK_COLOR, collide = false },
}

type Ground = { material: Enum.Material, variant: string, color: Color3 }
type PadKit = { lining: PartOperation, frame: PartOperation, rocks: { BasePart }, ground: Ground }

local function along(angle: number): Vector3
	return Vector3.new(math.sin(angle), 0, -math.cos(angle))
end

local function hub(y: number): Vector3
	return Vector3.new(AXIS_X, y, CENTER_Z)
end

local function onRing(phi: number, radius: number, height: number?): Vector3
	return Vector3.new(math.sin(phi) * radius, height or 0, -math.cos(phi) * radius)
end

local function seeded(key: string): Random
	local seed = 7
	for index = 1, #key do
		seed = (seed * 131 + string.byte(key, index)) % 2147483629
	end
	return Random.new(seed)
end

local function shade(color: Color3, key: string, amount: number): Color3
	local factor = 1 + (seeded(key):NextNumber() - 0.5) * amount
	return Color3.new(math.clamp(color.R * factor, 0, 1), math.clamp(color.G * factor, 0, 1), math.clamp(color.B * factor, 0, 1))
end

local function mirrored(cframe: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cframe:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

local function orient(position: Vector3, xAxis: Vector3, fallback: Vector3): CFrame
	local up = Vector3.yAxis - xAxis * xAxis:Dot(Vector3.yAxis)
	if up.Magnitude < 0.2 then
		up = fallback - xAxis * xAxis:Dot(fallback)
	end
	return CFrame.fromMatrix(position, xAxis, up.Unit)
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(MARK, VERSION)
	return instance
end

local function rockKinds(): { BasePart }
	local map = Workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild(ROCK_FOLDER)
	local byShape: { [string]: BasePart } = {}
	local keys = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") and child.Size.X > 0 then
				local key = string.format("%.2f:%.2f", child.Size.Y / child.Size.X, child.Size.Z / child.Size.X)
				if not byShape[key] then
					byShape[key] = child
					table.insert(keys, key)
				end
			end
		end
	end
	table.sort(keys)
	local kinds = {}
	local count = math.min(ROCK_KINDS, #keys)
	for index = 1, count do
		table.insert(kinds, byShape[keys[math.floor((index - 1) * #keys / count) + 1]])
	end
	return kinds
end

local function newPart(parent: Instance?, name: string, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	if shape then
		part.Shape = shape
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

local function newCylinder(parent: Instance?, name: string, cframe: CFrame, diameter: number, height: number, color: Color3, material: Enum.Material): Part
	return newPart(parent, name, cframe * ROT_UP, Vector3.new(height, diameter, diameter), color, material, Enum.PartType.Cylinder)
end

local function newRock(parent: Instance, kinds: { BasePart }, rng: Random, key: string, extent: number, place: (Vector3) -> CFrame): BasePart
	local source = if #kinds > 0 then kinds[rng:NextInteger(1, #kinds)] else nil
	if not source then
		local size = Vector3.new(extent, extent * 0.5, extent * 0.8)
		return newPart(parent, "Rock", place(size), size, shade(ROCK_FALLBACK, key, 0.12), Enum.Material.Slate)
	end
	local size = source.Size * (extent / math.max(source.Size.X, source.Size.Z))
	local rock = source:Clone()
	rock:ClearAllChildren()
	for attribute in rock:GetAttributes() do
		rock:SetAttribute(attribute, nil)
	end
	rock.Name = "Rock"
	rock.Anchored = true
	rock.CanCollide = false
	rock.CanQuery = false
	rock.CanTouch = false
	rock.Size = size
	rock.CFrame = place(size)
	rock.Color = shade(source.Color, key, 0.12)
	rock.Parent = parent
	return rock
end

local function newModel(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

local function destroyAll(parts: { BasePart })
	for _, part in parts do
		part:Destroy()
	end
end

local function newWedge(cframe: CFrame, size: Vector3): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Anchored = true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Size = size
	wedge.CFrame = cframe
	return wedge
end

local function tube(inner: number, outer: number, height: number): PartOperation
	local outside = newCylinder(nil, "Tube", CFrame.new(), outer * 2, height, Color3.new(1, 1, 1), Enum.Material.Plastic)
	local inside = newCylinder(nil, "Cut", CFrame.new(), inner * 2, height + 2, Color3.new(1, 1, 1), Enum.Material.Plastic)
	local result = GeometryService:SubtractAsync(outside, { inside }, CSG_OPTIONS)[1] :: PartOperation
	outside:Destroy()
	inside:Destroy()
	return result
end

local function finishPiece(piece: BasePart, parent: Instance, name: string, row: Row, key: string)
	piece.Name = name
	piece.Anchored = true
	piece.CanCollide = row.collide
	piece.CanTouch = false
	piece.CanQuery = true
	piece.CastShadow = true
	piece.Material = Enum.Material.Concrete
	piece.MaterialVariant = CONCRETE_VARIANT
	piece.Color = shade(row.color, row.name .. key, 0.06)
	if piece:IsA("PartOperation") then
		piece.UsePartColor = true
	end
	piece.Parent = parent
end

local function slabBox(parent: Instance, row: Row, name: string, centerX: number, centerZ: number, sizeX: number, sizeZ: number, key: string)
	local size = Vector3.new(sizeX, row.top - row.bottom, sizeZ)
	local part = newPart(nil, name, CFrame.new(centerX, (row.top + row.bottom) / 2, centerZ), size, row.color, Enum.Material.Concrete)
	finishPiece(part, parent, name, row, key)
end

local function buildFacet(parent: Instance, row: Row, t0: number, t1: number, key: string)
	local half = (t1 - t0) / 2
	local middle = (t0 + t1) / 2
	local radial = along(middle)
	local tangent = along(middle + math.pi / 2)
	local innerChord = 2 * row.inner * math.sin(half)
	local outerChord = 2 * row.outer * math.sin(half)
	local depth = row.outer * math.cos(half) - row.inner * math.cos(half)
	local near = row.inner * math.cos(half)
	local thickness = row.top - row.bottom
	local level = hub((row.top + row.bottom) / 2)
	local slab = newPart(nil, "Facet", CFrame.fromMatrix(level + radial * (near + depth / 2), tangent, Vector3.yAxis), Vector3.new(innerChord, thickness, depth), row.color, Enum.Material.Concrete)
	finishPiece(slab, parent, "Facet", row, key)
	local spread = (outerChord - innerChord) / 2
	for _, sign in { -1, 1 } do
		local side = tangent * sign
		local corner = level + radial * (near + depth) + side * (innerChord / 2)
		local yAxis = -radial
		local xAxis = yAxis:Cross(-side).Unit
		local wedge = newWedge(CFrame.fromMatrix(corner - radial * (depth / 2) + side * (spread / 2), xAxis, yAxis), Vector3.new(thickness, depth, spread))
		finishPiece(wedge, parent, "Edge", row, key)
	end
end

local function buildArc(parent: Instance): number
	local count = 0
	for _, row in ROWS do
		local inset = HALF_JOINT / ((row.inner + row.outer) / 2)
		for panel = 0, ARC_PANELS - 1 do
			local a0 = -math.pi / 2 + panel * math.pi / ARC_PANELS + inset
			local a1 = -math.pi / 2 + (panel + 1) * math.pi / ARC_PANELS - inset
			local key = "Arc" .. math.min(panel, ARC_PANELS - 1 - panel)
			local model = newModel(parent, ("Arc%s_%02d"):format(row.name, panel + 1))
			for facet = 0, ARC_FACETS - 1 do
				local t0 = a0 + (a1 - a0) * facet / ARC_FACETS
				local t1 = a0 + (a1 - a0) * (facet + 1) / ARC_FACETS
				buildFacet(model, row, t0, t1, key)
			end
			count += 1
		end
	end
	return count
end

local function buildStraights(parent: Instance): number
	local count = 0
	local length = (STRAIGHT_END_Z - CENTER_Z) / STRAIGHT_PANELS
	for _, row in ROWS do
		local isWalk = row.name == "WalkInner" or row.name == "WalkOuter"
		for panel = 0, STRAIGHT_PANELS - 1 do
			local z0 = CENTER_Z + panel * length + HALF_JOINT
			local z1 = CENTER_Z + (panel + 1) * length - HALF_JOINT
			if panel == STRAIGHT_PANELS - 1 then
				z1 = if isWalk then CORNER_END_Z else STRAIGHT_END_Z
			end
			for _, side in { -1, 1 } do
				local centerX = AXIS_X + side * (row.inner + row.outer) / 2
				local label = if side < 0 then "Left" else "Right"
				slabBox(parent, row, ("%s%s_%02d"):format(label, row.name, panel + 1), centerX, (z0 + z1) / 2, row.outer - row.inner, z1 - z0, "Straight" .. panel)
				count += 1
			end
		end
	end
	return count
end

local function buildNear(parent: Instance): number
	local count = 0
	local width = WALK_OUTER * 2 / NEAR_PANELS
	local walkMid = (CORNER_END_Z + JOINT + NEAR_END_Z) / 2
	local strips = {
		{ row = ROWS[1], z0 = NEAR_GUTTER_Z, z1 = STRAIGHT_END_Z, limit = GUTTER_INNER },
		{ row = ROWS[2], z0 = STRAIGHT_END_Z, z1 = CORNER_END_Z, limit = CURB_OUTER },
		{ row = ROWS[3], z0 = CORNER_END_Z + JOINT, z1 = walkMid - HALF_JOINT, limit = WALK_OUTER },
		{ row = ROWS[4], z0 = walkMid + HALF_JOINT, z1 = NEAR_END_Z, limit = WALK_OUTER },
	}
	for _, strip in strips do
		for panel = 0, NEAR_PANELS - 1 do
			local x0 = -WALK_OUTER + panel * width
			local x1 = x0 + width
			local low = math.max(x0, -strip.limit)
			local high = math.min(x1, strip.limit)
			if high - low > 0.2 then
				if low == x0 and panel > 0 then
					low += HALF_JOINT
				end
				if high == x1 and panel < NEAR_PANELS - 1 then
					high -= HALF_JOINT
				end
				local key = "Near" .. math.min(panel, NEAR_PANELS - 1 - panel)
				slabBox(parent, strip.row, ("Near%s_%02d"):format(strip.row.name, panel + 1), AXIS_X + (low + high) / 2, (strip.z0 + strip.z1) / 2, high - low, strip.z1 - strip.z0, key)
				count += 1
			end
		end
	end
	return count
end

local function padPoint(slot: number): Vector3
	return hub(ROAD_Y) + Vector3.new(slot * PAD_SPACING, 0, PAD_LINE_OFFSET)
end

local function padFrame(slot: number): CFrame
	local position = padPoint(slot)
	return CFrame.lookAt(position, position + Vector3.zAxis)
end

local function tapeSegment(parent: Instance, put: (CFrame) -> CFrame, from: Vector3, to: Vector3, side: Vector3)
	local offset = to - from
	local cframe = orient((from + to) / 2, offset.Unit, side)
	local part = newPart(parent, "Tape", put(cframe), Vector3.new(offset.Magnitude + 0.05, TAPE_WIDTH, 0.03), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	part.Transparency = 1
	part.CastShadow = false
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local texture = Instance.new("Texture")
		texture.Name = "Tape"
		texture.Texture = TAPE_TEXTURE
		texture.Face = face
		texture.StudsPerTileU = TAPE_WIDTH * TAPE_ASPECT
		texture.StudsPerTileV = TAPE_WIDTH
		texture.OffsetStudsU = (from.X * 7.3 + from.Z * 3.1) % (TAPE_WIDTH * TAPE_ASPECT)
		texture.Parent = part
	end
end

local function crackLine(parent: Instance, put: (CFrame) -> CFrame, rng: Random, start: Vector3, heading: number, segments: number, minLength: number, maxLength: number, wander: number, startWidth: number, endWidth: number)
	local point = start
	local angle = heading
	for index = 1, segments do
		angle += (rng:NextNumber() - 0.5) * 2 * wander
		local length = minLength + rng:NextNumber() * (maxLength - minLength)
		local direction = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		local nextPoint = point + direction * length
		local world = put(CFrame.new(nextPoint)).Position
		local dx = world.X - AXIS_X
		local dz = math.min(world.Z - CENTER_Z, 0)
		if dx * dx + dz * dz > CRACK_LIMIT * CRACK_LIMIT then
			break
		end
		local width = startWidth + (endWidth - startWidth) * (index - 1) / math.max(segments - 1, 1)
		local middle = (point + nextPoint) / 2
		local cframe = CFrame.lookAt(middle, middle + direction)
		newPart(parent, "Crack", put(cframe), Vector3.new(width, 0.02, length + width), CRACK_COLOR, Enum.Material.SmoothPlastic)
		point = nextPoint
	end
end

local function buildPad(spec: PadSpec, original: Instance?, kit: PadKit, parent: Instance): Model
	local frame = padFrame(spec.slot)
	local flip = spec.slot < 0
	local canonical = math.abs(spec.slot)
	local rng = seeded("Pad" .. canonical)
	local function put(localCFrame: CFrame): CFrame
		return frame * (if flip then mirrored(localCFrame) else localCFrame)
	end

	local model = Instance.new("Model")
	model.Name = spec.name
	mark(model)
	local hole = newModel(model, "Hole")
	local barricade = newModel(model, "Barricade")
	local debris = newModel(model, "Debris")
	local keep = newModel(model, "Keep")

	local lining = kit.lining:Clone()
	lining.Name = "Lining"
	lining.CFrame = put(CFrame.new(0, -(0.05 + LINING_HEIGHT / 2), 0)) * ROT_UP
	lining.Material = Enum.Material.Brick
	lining.MaterialVariant = BRICK_VARIANT
	lining.Color = LINING_COLOR
	lining.UsePartColor = true
	lining.CanCollide = false
	lining.CanQuery = false
	lining.CanTouch = false
	lining.Parent = hole

	local rim = kit.frame:Clone()
	rim.Name = "Frame"
	rim.CFrame = put(CFrame.new(0, -0.01, 0)) * ROT_UP
	rim.Material = kit.ground.material
	rim.MaterialVariant = kit.ground.variant
	rim.Color = kit.ground.color
	rim.UsePartColor = true
	rim.CanCollide = false
	rim.CanQuery = false
	rim.CanTouch = false
	rim.Parent = hole

	local void = newCylinder(hole, "Void", put(CFrame.new(0, -(SHAFT_DEPTH - 0.25), 0)), HOLE_RADIUS * 2, 0.1, VOID_COLOR, Enum.Material.Neon)
	void.CastShadow = false

	local ladder = math.rad(LADDER_ANGLE)
	local tangent = Vector3.new(math.cos(ladder), 0, math.sin(ladder))
	local radial = Vector3.new(math.sin(ladder), 0, -math.cos(ladder))
	for index = 0, 6 do
		local height = -1 - index * 1.1
		local center = onRing(ladder, HOLE_RADIUS - 0.28, height)
		newPart(hole, "Rung", put(CFrame.fromMatrix(center, tangent, Vector3.yAxis)), Vector3.new(1.15, 0.12, 0.12), RUST_COLOR, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
		for _, sign in { -1, 1 } do
			local stub = onRing(ladder, HOLE_RADIUS - 0.11, height) + tangent * sign * 0.5
			newPart(hole, "Rung", put(CFrame.fromMatrix(stub, radial, Vector3.yAxis)), Vector3.new(0.34, 0.1, 0.1), RUST_COLOR, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
		end
	end

	local glow = newPart(hole, "Glow", put(CFrame.new(0, -6.8, 0)), Vector3.new(0.4, 0.4, 0.4), HOLE_GLOW, Enum.Material.SmoothPlastic)
	glow.Transparency = 1
	glow.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = HOLE_GLOW
	light.Brightness = 5
	light.Range = 12
	light.Shadows = false
	light.Parent = glow
	local spillPoint = Instance.new("Attachment")
	spillPoint.Name = "Spill"
	spillPoint.Position = Vector3.new(0, 6.8 - 0.9, 0)
	spillPoint.Parent = glow
	local spill = Instance.new("PointLight")
	spill.Name = "Spill"
	spill.Color = HOLE_GLOW
	spill.Brightness = 1.6
	spill.Range = 13
	spill.Shadows = false
	spill.Parent = spillPoint
	local beamTop = Instance.new("Attachment")
	beamTop.Name = "BeamTop"
	beamTop.Position = Vector3.new(0, 6.8 + BEAM_TOP, 0)
	beamTop.Parent = glow
	local beamBase = Instance.new("Attachment")
	beamBase.Name = "BeamBase"
	beamBase.Position = Vector3.new(0, 6.8 - BEAM_DEPTH, 0)
	beamBase.Parent = glow
	local beam = Instance.new("Beam")
	beam.Name = "Column"
	beam.Attachment0 = beamTop
	beam.Attachment1 = beamBase
	beam.Texture = BEAM_TEXTURE
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = BEAM_SPEED
	beam.FaceCamera = true
	beam.Width0 = HOLE_RADIUS * 3.45
	beam.Width1 = HOLE_RADIUS * 1.6
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Segments = 10
	beam.Color = ColorSequence.new(BEAM_COLOR)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.6, 0.88),
		NumberSequenceKeypoint.new(1, 0.76),
	})
	beam.Parent = glow
	local moteSource = newPart(hole, "MoteSource", put(CFrame.new(0, MOTE_HEIGHT, 0)), Vector3.new(HOLE_RADIUS * 1.3, 0.2, HOLE_RADIUS * 1.3), BEAM_COLOR, Enum.Material.SmoothPlastic)
	moteSource.Transparency = 1
	moteSource.CastShadow = false
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = MOTE_TEXTURE
	motes.Color = ColorSequence.new(BEAM_COLOR)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.EmissionDirection = Enum.NormalId.Bottom
	motes.Rate = 5
	motes.Lifetime = NumberRange.new(5, 6.5)
	motes.Speed = NumberRange.new(1.6, 2.4)
	motes.SpreadAngle = Vector2.new(4, 4)
	motes.Acceleration = Vector3.new(0, -0.6, 0)
	motes.Drag = 0.2
	motes.Rotation = NumberRange.new(0, 360)
	motes.RotSpeed = NumberRange.new(-40, 40)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.5, 0.16),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Parent = moteSource

	local coverSpin = rng:NextNumber() * math.pi * 2
	local coverTilt = math.rad(COVER_TILT)
	local coverBase = CFrame.new(onRing(math.rad(COVER_ANGLE), COVER_DISTANCE, 0.1 + math.sin(coverTilt) * COVER_RADIUS)) * CFrame.Angles(0, coverSpin, 0)
	local cover = newCylinder(debris, "Cover", put(coverBase * CFrame.Angles(coverTilt, 0, 0)), COVER_RADIUS * 2, 0.2, Color3.fromRGB(58, 56, 53), Enum.Material.Metal)
	cover.CanCollide = true
	cover.CanQuery = true
	local coverDecal = Instance.new("Decal")
	coverDecal.Name = "Cover"
	coverDecal.Texture = COVER_DECAL
	coverDecal.Face = Enum.NormalId.Right
	coverDecal.Parent = cover
	local propTop = 2 * math.sin(coverTilt) * COVER_RADIUS + 0.04
	newRock(debris, kit.rocks, rng, "Prop" .. canonical, 0.95, function(size: Vector3): CFrame
		return put(coverBase * CFrame.new(0, -math.sin(coverTilt) * COVER_RADIUS - 0.1 + propTop - size.Y / 2, -(COVER_RADIUS - 0.5)) * CFrame.Angles(0, math.rad(25), 0))
	end)

	local rockAngles = { 200, 245, 290, 330, 15, 60, 95 }
	for index, base in rockAngles do
		local phi = math.rad(base + (rng:NextNumber() - 0.5) * 20)
		local radius = FRAME_RADIUS + 0.55 + rng:NextNumber() * 0.4
		local extent = 0.7 + rng:NextNumber() * 0.55
		local yaw = rng:NextNumber() * math.pi * 2
		local tilt = math.rad((rng:NextNumber() - 0.5) * 24)
		newRock(debris, kit.rocks, rng, "Rock" .. canonical .. index, extent, function(size: Vector3): CFrame
			return put(CFrame.new(onRing(phi, radius, size.Y * 0.3)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0))
		end)
	end

	for index = 1, 14 do
		local phi = rng:NextNumber() * math.pi * 2
		local radius = FRAME_RADIUS + 0.25 + rng:NextNumber() * (POST_RADIUS - FRAME_RADIUS - 0.4)
		local extent = 0.22 + rng:NextNumber() * 0.25
		local yaw = rng:NextNumber() * math.pi * 2
		local tilt = math.rad((rng:NextNumber() - 0.5) * 40)
		newRock(debris, kit.rocks, rng, "Pebble" .. canonical .. index, extent, function(size: Vector3): CFrame
			return put(CFrame.new(onRing(phi, radius, size.Y * 0.3)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0))
		end)
	end

	for _, base in { 250, 300, 20, 75 } do
		local phi = math.rad(base + (rng:NextNumber() - 0.5) * 16)
		crackLine(debris, put, rng, onRing(phi, FRAME_RADIUS + 0.1, 0.03), phi, 4, 0.9, 1.8, 0.45, 0.11, 0.05)
	end

	local function postFacing(direction: Vector3): number
		local found = 0
		local bestDot = -math.huge
		for post = 0, POST_COUNT - 1 do
			local phi = math.rad(post * 360 / POST_COUNT)
			local world = put(CFrame.new(onRing(phi, 1))).Position - frame.Position
			local dot = world:Dot(direction)
			if dot > bestDot + 1e-4 then
				bestDot = dot
				found = post
			end
		end
		return found
	end
	local entrancePost = postFacing(ENTRANCE_SIDE)
	local signPost = postFacing(SIGN_SIDE)

	local brokenGap = rng:NextInteger(2, 5)
	for post = 0, POST_COUNT - 1 do
		local phi = math.rad(post * 360 / POST_COUNT)
		if post ~= entrancePost then
			newCylinder(barricade, "PostBase", put(CFrame.new(onRing(phi, POST_RADIUS, 0.05))), 0.9, 0.1, POST_FOOT_COLOR, Enum.Material.Metal)
			newCylinder(barricade, "PostBase", put(CFrame.new(onRing(phi, POST_RADIUS, 0.16))), 0.42, 0.12, POST_FOOT_COLOR, Enum.Material.Metal)
			newCylinder(barricade, "Post", put(CFrame.new(onRing(phi, POST_RADIUS, 1.75))), 0.2, 3.3, POST_METAL, Enum.Material.Metal)
			newCylinder(barricade, "PostCollar", put(CFrame.new(onRing(phi, POST_RADIUS, 3.3))), 0.25, 0.12, POST_FOOT_COLOR, Enum.Material.Metal)
			newPart(barricade, "PostCap", put(CFrame.new(onRing(phi, POST_RADIUS, 3.42))), Vector3.new(0.25, 0.25, 0.25), POST_METAL, Enum.Material.Metal, Enum.PartType.Ball)
		end

		if post == entrancePost or (post + 1) % POST_COUNT == entrancePost then
			continue
		end
		local nextPhi = math.rad((post + 1) * 360 / POST_COUNT)
		for line, height in { 1.95, 2.8 } do
			local a = onRing(phi, POST_RADIUS, height)
			local b = onRing(nextPhi, POST_RADIUS, height)
			local direction = (b - a).Unit
			if line == 2 and post == brokenGap then
				local d1 = a + direction * 0.55 + Vector3.new(0, -0.2, 0)
				local d2 = d1 + direction * 0.12 + Vector3.new(0, -(height - 0.6), 0)
				tapeSegment(barricade, put, a, d1, direction)
				tapeSegment(barricade, put, d1, d2, direction)
				local e1 = b - direction * 0.55 + Vector3.new(0, -0.2, 0)
				local e2 = e1 - direction * 0.1 + Vector3.new(0, -(height - 0.85), 0)
				tapeSegment(barricade, put, b, e1, direction)
				tapeSegment(barricade, put, e1, e2, direction)
			else
				local sag = if line == 1 then 0.22 else 0.17
				local middle = (a + b) / 2 - Vector3.new(0, sag, 0)
				tapeSegment(barricade, put, a, middle, direction)
				tapeSegment(barricade, put, middle, b, direction)
			end
		end
	end

	local sign = original and original:FindFirstChild("Stop Sign", true)
	if sign and sign:IsA("Model") then
		local signPart = sign:FindFirstChild("Part")
		if signPart and signPart:IsA("BasePart") then
			local copy = sign:Clone()
			local copyPart = copy:FindFirstChild("Part") :: BasePart
			local offset = copyPart.CFrame:ToObjectSpace(copy:GetPivot())
			local phi = math.rad(signPost * 360 / POST_COUNT)
			local postPoint = put(CFrame.new(onRing(phi, POST_RADIUS, SIGN_HEIGHT))).Position
			local center = postPoint + ENTRANCE_SIDE * SIGN_STANDOFF
			copy:PivotTo(CFrame.lookAt(center, center + ENTRANCE_SIDE) * offset)
			for _, descendant in copy:GetDescendants() do
				if descendant:IsA("BasePart") then
					descendant.Anchored = true
					descendant.CanCollide = false
					descendant.CanQuery = false
					descendant.CanTouch = false
				end
			end
			copy.Parent = barricade
		end
	end

	for wall = 0, POST_COUNT - 1 do
		local psi = math.rad(22.5 + wall * 360 / POST_COUNT)
		local normal = onRing(psi, 1)
		local borderCenter = onRing(psi, BORDER_APOTHEM, 7.27)
		local border = newPart(model, "BORDER", put(CFrame.lookAt(borderCenter, borderCenter + normal)), Vector3.new(BORDER_APOTHEM * OCTAGON_SIDE + 0.5, 16, 1), BORDER_COLOR, Enum.Material.Neon)
		border.Transparency = 1
		border.CanCollide = true
		border.CanTouch = true
		border.CastShadow = false
		local keepCenter = onRing(psi, KEEP_APOTHEM, 6.1)
		local keepWall = newPart(keep, "Non-Border", put(CFrame.lookAt(keepCenter, keepCenter + normal)), Vector3.new(KEEP_APOTHEM * OCTAGON_SIDE + 0.3, 13.2, 0.6), BORDER_COLOR, Enum.Material.Neon)
		keepWall.Transparency = 1
		keepWall.CanCollide = true
		keepWall.CastShadow = false
	end

	local floor = newCylinder(model, "Floor", put(CFrame.new(0, -0.15, 0)), SHAFT_RADIUS * 2 + 0.5, 0.3, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	floor.Transparency = 1
	floor.CanCollide = true
	floor.CanQuery = true
	floor.CastShadow = false

	local teleport = newPart(model, "TELEPORT", put(CFrame.new(0, -0.03, 0)), Vector3.new(4, 1, 4), Color3.fromRGB(163, 162, 165), Enum.Material.Plastic)
	teleport.Transparency = 1
	teleport.CastShadow = false
	local originalTeleport = original and original:FindFirstChild("TELEPORT", true)
	local billboard = originalTeleport and originalTeleport:FindFirstChildWhichIsA("BillboardGui")
	if billboard then
		local copy = billboard:Clone()
		copy.StudsOffsetWorldSpace = Vector3.new(0, BILLBOARD_HEIGHT, 0)
		copy.Parent = teleport
	end

	model.WorldPivot = frame
	model.Parent = parent
	return model
end

local function lobbyFolder(): Instance
	local map = Workspace:FindFirstChild("Map")
	local lobby = map and map:FindFirstChild("Lobby")
	assert(lobby, "Workspace.Map.Lobby is missing")
	return lobby
end

local function barrierFolder(): Instance
	local folder = Workspace.Terrain:FindFirstChild("BARRIERS")
	assert(folder, "Workspace.Terrain.BARRIERS is missing")
	return folder
end

local function findFarBarrier(): BasePart?
	for _, child in barrierFolder():GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute(MARK) == nil and math.abs(child.Position.Z - FAR_BARRIER_Z) < 1 and child.Size.X > 60 then
			return child
		end
	end
	return nil
end

local function backupChild(backup: Instance, name: string, role: string?): Instance?
	for _, child in backup:GetChildren() do
		if role then
			if child:GetAttribute(ROLE) == role then
				return child
			end
		elseif child.Name == name and child:GetAttribute(ROLE) == nil then
			return child
		end
	end
	return nil
end

local function ensureBackup(report: { [string]: any }): Instance
	local existing = ServerStorage:FindFirstChild(BACKUP_NAME)
	if existing then
		return existing
	end
	local lobby = lobbyFolder()
	local portal = Workspace:FindFirstChild("Portal")
	local sidewalk = lobby:FindFirstChild("Sidewalk")
	local base = lobby:FindFirstChild("Base")
	local far = findFarBarrier()
	assert(portal and portal:GetAttribute(MARK) == nil, "Workspace.Portal is missing or already generated")
	assert(sidewalk and sidewalk:GetAttribute(MARK) == nil, "Workspace.Map.Lobby.Sidewalk is missing or already generated")
	assert(base and base:IsA("BasePart") and base:GetAttribute(MARK) == nil, "Workspace.Map.Lobby.Base is missing or already generated")
	assert(far, "The far barrier at z -84.2 was not found")
	local backup = Instance.new("Folder")
	backup.Name = BACKUP_NAME
	backup:SetAttribute(MARK, VERSION)
	backup.Parent = ServerStorage
	portal.Parent = backup
	sidewalk.Parent = backup
	base.Parent = backup
	far:SetAttribute(ROLE, "FarBarrier")
	far.Parent = backup
	report.backup = "created"
	return backup
end

local function clearGenerated()
	local lobby = lobbyFolder()
	local portal = Workspace:FindFirstChild("Portal")
	if portal and portal:GetAttribute(MARK) ~= nil then
		portal:Destroy()
	end
	for _, name in { "Sidewalk", "Base", PLAZA_NAME } do
		local child = lobby:FindFirstChild(name)
		while child and child:GetAttribute(MARK) ~= nil do
			child:Destroy()
			child = lobby:FindFirstChild(name)
		end
	end
	for _, child in barrierFolder():GetChildren() do
		if child:GetAttribute(MARK) ~= nil then
			child:Destroy()
		end
	end
end

local function cutBase(backup: Instance, report: { [string]: any })
	local original = backupChild(backup, "Base", nil) :: BasePart
	local base = original:Clone()
	local cutters = {}
	for _, spec in PADS do
		local position = padFrame(spec.slot).Position
		local cut = newCylinder(nil, "Shaft", CFrame.new(position.X, ROAD_Y + 0.5 - SHAFT_DEPTH / 2, position.Z), SHAFT_RADIUS * 2, SHAFT_DEPTH + 1, Color3.new(1, 1, 1), Enum.Material.Plastic)
		table.insert(cutters, cut)
	end
	local ok, results = pcall(function()
		return GeometryService:SubtractAsync(base, cutters, BASE_OPTIONS)
	end)
	destroyAll(cutters)
	local result: BasePart = base
	if ok and results and results[1] then
		local union = results[1] :: PartOperation
		union.UsePartColor = true
		for _, child in base:GetChildren() do
			child.Parent = union
		end
		base:Destroy()
		result = union
		report.baseCut = true
	else
		report.baseCut = false
		report.baseError = tostring(results)
	end
	result.Name = "Base"
	result.Anchored = true
	result.Color = original.Color
	result.Material = original.Material
	result.MaterialVariant = original.MaterialVariant
	result.CanCollide = original.CanCollide
	result.CanQuery = original.CanQuery
	result.CanTouch = original.CanTouch
	result.CastShadow = original.CastShadow
	mark(result)
	result.Parent = lobbyFolder()
end

local function buildSidewalk(report: { [string]: any })
	local folder = Instance.new("Folder")
	folder.Name = "Sidewalk"
	mark(folder)
	local arc = buildArc(folder)
	local straights = buildStraights(folder)
	local near = buildNear(folder)
	folder.Parent = lobbyFolder()
	report.sidewalk = { arc = arc, straights = straights, near = near }
end

local function groundLook(backup: Instance): Ground
	local base = backupChild(backup, "Base", nil)
	if base and base:IsA("BasePart") then
		return { material = base.Material, variant = base.MaterialVariant, color = base.Color }
	end
	return { material = Enum.Material.Concrete, variant = CONCRETE_VARIANT, color = GROUND_FALLBACK }
end

local function buildPads(backup: Instance, report: { [string]: any })
	local originals = backupChild(backup, "Portal", nil)
	local kit: PadKit = {
		lining = tube(HOLE_RADIUS, SHAFT_RADIUS, LINING_HEIGHT),
		frame = tube(HOLE_RADIUS, FRAME_RADIUS, 0.2),
		rocks = rockKinds(),
		ground = groundLook(backup),
	}
	local folder = Instance.new("Folder")
	folder.Name = "Portal"
	mark(folder)
	local pads = {}
	for _, spec in PADS do
		local original = originals and originals:FindFirstChild(spec.name)
		local model = buildPad(spec, original, kit, folder)
		local position = model:GetPivot().Position
		table.insert(pads, { name = spec.name, slot = spec.slot, x = math.round(position.X * 100) / 100, z = math.round(position.Z * 100) / 100, billboard = model:FindFirstChildWhichIsA("BillboardGui", true) ~= nil })
	end
	kit.lining:Destroy()
	kit.frame:Destroy()
	folder.Parent = Workspace
	report.pads = pads
end

local function buildPlaza(report: { [string]: any })
	local plaza = Instance.new("Model")
	plaza.Name = PLAZA_NAME
	mark(plaza)
	local origin = CFrame.new(hub(ROAD_Y))
	for _, spec in PADS do
		local canonical = math.abs(spec.slot)
		local flip = spec.slot < 0
		local rng = seeded("Plaza" .. canonical)
		local function put(localCFrame: CFrame): CFrame
			return origin * (if flip then mirrored(localCFrame) else localCFrame)
		end
		local center = padPoint(canonical) - hub(ROAD_Y) + Vector3.new(0, 0.03, 0)
		for _, crack in { { heading = math.pi - math.rad(14) * canonical, segments = 6, low = 1.2, high = 2.2 }, { heading = math.rad(22) * canonical, segments = 5, low = 1, high = 1.8 } } do
			local start = center + along(crack.heading) * (POST_RADIUS + 0.5)
			crackLine(plaza, put, rng, start, crack.heading, crack.segments, crack.low, crack.high, 0.3, 0.13, 0.05)
		end
	end
	plaza.Parent = lobbyFolder()
	report.plazaCracks = #plaza:GetChildren()
end

local function buildBarrier(backup: Instance, report: { [string]: any })
	local template = backupChild(backup, "", "FarBarrier") :: BasePart
	local folder = barrierFolder()
	local step = math.pi / BARRIER_SEGMENTS
	local radius = CURB_INNER + BARRIER_THICKNESS / 2
	local length = 2 * (CURB_INNER + BARRIER_THICKNESS) * math.tan(step / 2) + 0.2
	for index = 0, BARRIER_SEGMENTS - 1 do
		local angle = -math.pi / 2 + (index + 0.5) * step
		local position = hub(BARRIER_Y) + along(angle) * radius
		local wall = template:Clone()
		wall:SetAttribute(ROLE, nil)
		wall.Name = "Barriers"
		wall.Size = Vector3.new(length, BARRIER_HEIGHT, BARRIER_THICKNESS)
		wall.CFrame = CFrame.lookAt(position, hub(BARRIER_Y))
		mark(wall)
		wall.Parent = folder
	end
	report.barrierSegments = BARRIER_SEGMENTS
end

local function encodeCFrame(cframe: CFrame): string
	return HttpService:JSONEncode({ cframe:GetComponents() })
end

local function decodeCFrame(text: string): CFrame
	return CFrame.new(table.unpack(HttpService:JSONDecode(text)))
end

local function lampParts(model: Instance): (BasePart?, BasePart?)
	local mesh, light
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("MeshPart") and string.sub(descendant.Name, 1, 8) == "Lamppost" then
			mesh = descendant
		elseif descendant:IsA("BasePart") and descendant.Name == "Light" then
			light = descendant
		end
	end
	return mesh, light
end

local function placeLamp(model: Model, target: Vector3, arm: Vector3)
	local mesh, light = lampParts(model)
	if not mesh or not light then
		return false
	end
	local center = mesh.Position
	local current = Vector3.new(light.Position.X - center.X, 0, light.Position.Z - center.Z).Unit
	local turn = math.atan2(arm.X, arm.Z) - math.atan2(current.X, current.Z)
	local destination = Vector3.new(target.X, center.Y, target.Z)
	model:PivotTo(CFrame.new(destination) * CFrame.Angles(0, turn, 0) * CFrame.new(-center) * model:GetPivot())
	return true
end

local function lampTargets(spec: LampSpec): (Vector3, Vector3)
	if spec.angle then
		local direction = along(math.rad(spec.angle))
		return hub(0) + direction * LAMP_RING, -direction
	end
	local side = spec.side or 1
	return Vector3.new(AXIS_X + side * SIDE_LAMP_OFFSET, 0, SIDE_LAMP_Z), Vector3.new(-side, 0, 0)
end

local function findLamps(): { [string]: Model }
	local found: { [string]: Model } = {}
	local map = Workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild("StreetLights")
	if not folder then
		return found
	end
	for _, lamp in folder:GetChildren() do
		if lamp:IsA("Model") then
			local key = lamp:GetAttribute(LAMP_KEY)
			if typeof(key) == "string" then
				found[key] = lamp
			end
		end
	end
	for _, spec in LAMPS do
		if not found[spec.key] then
			for _, lamp in folder:GetChildren() do
				if lamp:IsA("Model") and lamp:GetAttribute(LAMP_KEY) == nil then
					local pivot = lamp:GetPivot().Position
					if Vector3.new(pivot.X - spec.found.X, 0, pivot.Z - spec.found.Z).Magnitude < 3 then
						found[spec.key] = lamp
						break
					end
				end
			end
		end
	end
	return found
end

local function placeLamps(report: { [string]: any })
	local lamps = findLamps()
	local placed = {}
	for _, spec in LAMPS do
		local lamp = lamps[spec.key]
		if lamp then
			local saved = lamp:GetAttribute(LAMP_PIVOT)
			if typeof(saved) == "string" then
				lamp:PivotTo(decodeCFrame(saved))
			else
				lamp:SetAttribute(LAMP_PIVOT, encodeCFrame(lamp:GetPivot()))
			end
			lamp:SetAttribute(LAMP_KEY, spec.key)
			local target, arm = lampTargets(spec)
			placed[spec.key] = placeLamp(lamp, target, arm)
		else
			placed[spec.key] = "missing"
		end
	end
	report.lamps = placed
end

local function restoreLamps(report: { [string]: any })
	local restored = {}
	for key, lamp in findLamps() do
		local saved = lamp:GetAttribute(LAMP_PIVOT)
		if typeof(saved) == "string" then
			lamp:PivotTo(decodeCFrame(saved))
			restored[key] = true
		end
		lamp:SetAttribute(LAMP_PIVOT, nil)
		lamp:SetAttribute(LAMP_KEY, nil)
	end
	report.lamps = restored
end

local function padCenters(): { Vector3 }
	local centers = {}
	for _, spec in PADS do
		table.insert(centers, padFrame(spec.slot).Position)
	end
	return centers
end

local function carveTerrain(backup: Instance, report: { [string]: any })
	local terrain = Workspace.Terrain
	local centers = padCenters()
	local previous = backup:FindFirstChild(TERRAIN_COPY)
	local corner = previous and previous:GetAttribute("Corner")
	if previous and previous:IsA("TerrainRegion") and typeof(corner) == "Vector3" then
		terrain:PasteRegion(previous, Vector3int16.new(corner.X, corner.Y, corner.Z), true)
		previous:Destroy()
	end
	local margin = CARVE_RADIUS + 4
	local regionLow = Vector3.new(math.huge, CARVE_BOTTOM - 4, math.huge)
	local regionHigh = Vector3.new(-math.huge, CARVE_TOP + 4, -math.huge)
	for _, center in centers do
		regionLow = Vector3.new(math.min(regionLow.X, center.X - margin), regionLow.Y, math.min(regionLow.Z, center.Z - margin))
		regionHigh = Vector3.new(math.max(regionHigh.X, center.X + margin), regionHigh.Y, math.max(regionHigh.Z, center.Z + margin))
	end
	local minCell = Vector3int16.new(math.floor(regionLow.X / 4), math.floor(regionLow.Y / 4), math.floor(regionLow.Z / 4))
	local maxCell = Vector3int16.new(math.ceil(regionHigh.X / 4), math.ceil(regionHigh.Y / 4), math.ceil(regionHigh.Z / 4))
	local copy = terrain:CopyRegion(Region3int16.new(minCell, maxCell))
	copy.Name = TERRAIN_COPY
	copy:SetAttribute("Corner", Vector3.new(minCell.X, minCell.Y, minCell.Z))
	copy.Parent = backup
	for _, center in centers do
		local low = Vector3.new(math.floor((center.X - CARVE_RADIUS) / 4) * 4, math.floor(CARVE_BOTTOM / 4) * 4, math.floor((center.Z - CARVE_RADIUS) / 4) * 4)
		local high = Vector3.new(math.ceil((center.X + CARVE_RADIUS) / 4) * 4, math.ceil(CARVE_TOP / 4) * 4, math.ceil((center.Z + CARVE_RADIUS) / 4) * 4)
		local cells = (high - low) / 4
		local materials, occupancies = {}, {}
		for x = 1, cells.X do
			materials[x], occupancies[x] = {}, {}
			for y = 1, cells.Y do
				materials[x][y], occupancies[x][y] = {}, {}
				for z = 1, cells.Z do
					materials[x][y][z] = Enum.Material.Air
					occupancies[x][y][z] = 0
				end
			end
		end
		terrain:WriteVoxels(Region3.new(low, high), 4, materials, occupancies)
	end
	report.terrainCarved = #centers
end

local function restoreTerrain(backup: Instance, report: { [string]: any })
	local copy = backup:FindFirstChild(TERRAIN_COPY)
	local corner = copy and copy:GetAttribute("Corner")
	if copy and copy:IsA("TerrainRegion") and typeof(corner) == "Vector3" then
		Workspace.Terrain:PasteRegion(copy, Vector3int16.new(corner.X, corner.Y, corner.Z), true)
		report.terrainRestored = true
	end
end

local function describe(): { [string]: any }
	local lobby = lobbyFolder()
	local portal = Workspace:FindFirstChild("Portal")
	local sidewalk = lobby:FindFirstChild("Sidewalk")
	local base = lobby:FindFirstChild("Base")
	local generatedBarriers = 0
	for _, child in barrierFolder():GetChildren() do
		if child:GetAttribute(MARK) ~= nil then
			generatedBarriers += 1
		end
	end
	local lamps = {}
	for key, lamp in findLamps() do
		local pivot = lamp:GetPivot().Position
		lamps[key] = { x = math.round(pivot.X * 10) / 10, z = math.round(pivot.Z * 10) / 10, tagged = lamp:GetAttribute(LAMP_KEY) ~= nil }
	end
	local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
	return {
		backup = backup ~= nil,
		terrainCopy = backup ~= nil and backup:FindFirstChild(TERRAIN_COPY) ~= nil,
		portalGenerated = portal ~= nil and portal:GetAttribute(MARK) ~= nil,
		portalModels = if portal then #portal:GetChildren() else 0,
		sidewalkGenerated = sidewalk ~= nil and sidewalk:GetAttribute(MARK) ~= nil,
		sidewalkParts = if sidewalk then #sidewalk:GetChildren() else 0,
		baseClass = if base then base.ClassName else "missing",
		baseGenerated = base ~= nil and base:GetAttribute(MARK) ~= nil,
		farBarrier = findFarBarrier() ~= nil,
		generatedBarriers = generatedBarriers,
		lamps = lamps,
	}
end

local function apply(): { [string]: any }
	local report: { [string]: any } = {}
	local backup = ensureBackup(report)
	clearGenerated()
	cutBase(backup, report)
	carveTerrain(backup, report)
	buildSidewalk(report)
	buildPads(backup, report)
	buildPlaza(report)
	buildBarrier(backup, report)
	placeLamps(report)
	return report
end

local function revert(): { [string]: any }
	local report: { [string]: any } = {}
	local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
	if not backup then
		report.error = "no backup"
		return report
	end
	clearGenerated()
	local lobby = lobbyFolder()
	local portal = backupChild(backup, "Portal", nil)
	local sidewalk = backupChild(backup, "Sidewalk", nil)
	local base = backupChild(backup, "Base", nil)
	local far = backupChild(backup, "", "FarBarrier")
	if portal then
		portal.Parent = Workspace
	end
	if sidewalk then
		sidewalk.Parent = lobby
	end
	if base then
		base.Parent = lobby
	end
	if far then
		far:SetAttribute(ROLE, nil)
		far.Parent = barrierFolder()
	end
	restoreLamps(report)
	restoreTerrain(backup, report)
	backup:Destroy()
	report.reverted = true
	return report
end

return function(mode: "plan" | "apply" | "revert"): string
	local report
	if mode == "apply" then
		report = apply()
	elseif mode == "revert" then
		report = revert()
	else
		report = {}
	end
	report.state = describe()
	return HttpService:JSONEncode(report)
end
