local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SEED = 20261209
local MESH_ID = "136591987042793"
local SOURCE_NAME = "Pot_For_Flesh_World"
local BACKUP_NAME = "FleshPot_Original"
local PREVIEW_NAME = "FleshPot_Preview"
local MAP_CENTER = Vector3.new(147, 0, 54)
local FACING_DEGREES = -90
local STOVE_SCALE = 1.25
local POT_WIDTH_SCALE = 2.6
local POT_HEIGHT_SCALE = 3.1
local POT_OUTER = 0.555
local POT_HEIGHT = 0.5394 * POT_HEIGHT_SCALE
local TAG = "FleshPot"
local BUILD_VERSION = 13
local FLESH_TINT = Color3.fromRGB(246, 222, 214)
local FLESH_VARIANT = "Flesh_WetFolds_V9"
local FLESH_PART_COLOR = Color3.fromRGB(255, 215, 208)

local R_OUT = POT_OUTER * POT_WIDTH_SCALE
local R_LIP = R_OUT + 0.035
local EDGE_Y = 0.05
local PEAK = 0.62
local ROLL = 0.1
local SKIN = 0.085
local TILE = 4
local UV_WARP = 0.35
local BLEND = 0.1
local NR = 30
local NT = 120
local NS = 9
local TAU = 2 * math.pi

type Bell = { x: number, z: number, rx: number, rz: number, c: number, s: number, h: number }
type Tube = { points: { Vector2 }, radius: number, lift: number }
type Tongue = { angle: number, depth: number, width: number }
type BoneSpec = { name: string, position: Vector3, sigma: number }
type Geometry = {
	positions: { Vector3 },
	uvs: { Vector2 },
	tris: { { number } },
	triUvs: { { number } },
	bones: { BoneSpec },
	sites: { CFrame },
	eyeSites: { CFrame },
	tips: { Vector3 },
	offset: Vector3,
	size: Vector3,
	heightAt: (number, number) -> number,
}

local SOUNDS = {
	Pot_Boil = { id = "rbxassetid://9120500364", volume = 2.5, looped = true, region = NumberRange.new(4.5, 23.5) },
	Pot_Bloops = { id = "rbxassetid://9112752575", volume = 1.4, looped = true },
	Stove_Burner = { id = "rbxassetid://88154193884025", volume = 0.35, looped = true, region = NumberRange.new(3, 58) },
	Pot_Pop_1 = { id = "rbxassetid://9125337817", volume = 0.6 },
	Pot_Pop_2 = { id = "rbxassetid://9113604746", volume = 1.2 },
	Pot_Pop_3 = { id = "rbxassetid://9113602677", volume = 0.45 },
	Pot_Pop_4 = { id = "rbxassetid://9114622480", volume = 0.6 },
	Pot_Spurt = { id = "rbxassetid://9113464670", volume = 0.7 },
}

local GUTS = {
	{ name = "Gut_1", startAngle = 2.55, endAngle = 3.2, depth = 1.05, radius = 0.13, segments = 16, color = Color3.fromRGB(255, 222, 216) },
	{ name = "Gut_2", startAngle = 3.95, endAngle = 4.45, depth = 0.75, radius = 0.105, segments = 12, color = Color3.fromRGB(240, 190, 180) },
}
local FRONT_ANGLE = 0
local PROPS = {
	Eye = { mesh = "rbxassetid://15266375179", texture = "rbxassetid://15266427873", diameter = 0.5 },
	Jaw = { mesh = "rbxassetid://478328728", width = 0.92, color = Color3.fromRGB(200, 186, 148) },
	Femur = { mesh = "rbxassetid://16593126598", length = 1.25, color = Color3.fromRGB(184, 164, 128) },
}
local EYE_CORRECTION = CFrame.Angles(0, math.pi, 0)

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function smax(a: number, b: number, k: number): number
	local h = math.max(k - math.abs(a - b), 0) / k
	return math.max(a, b) + h * h * k * 0.25
end

local function angleDiff(a: number, b: number): number
	return (a - b + math.pi) % TAU - math.pi
end

local function bell(b: Bell, x: number, z: number): number
	local dx = x - b.x
	local dz = z - b.z
	local u = (dx * b.c + dz * b.s) / b.rx
	local v = (-dx * b.s + dz * b.c) / b.rz
	local d2 = u * u + v * v
	if d2 >= 1 then
		return 0
	end
	local f = 1 - d2
	return b.h * f * f
end

local function tubeHeight(tube: Tube, x: number, z: number): number
	local best = math.huge
	local p = Vector2.new(x, z)
	local points = tube.points
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local ab = b - a
		local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local d = (p - (a + ab * t)).Magnitude
		if d < best then
			best = d
		end
	end
	if best >= tube.radius then
		return 0
	end
	local q = best / tube.radius
	return tube.radius * math.sqrt(1 - q * q) + tube.lift
end

local function diskPoint(rng: Random, radius: number): (number, number)
	local r = math.sqrt(rng:NextNumber()) * radius
	local a = rng:NextNumber(0, TAU)
	return r * math.cos(a), r * math.sin(a)
end

local function makeField(rng: Random): (number, number) -> number
	local lumps: { Bell } = {}
	local pits: { Bell } = {}
	local function add(list: { Bell }, count: number, rMin: number, rMax: number, lift: number, reach: number)
		for _ = 1, count do
			local r = rng:NextNumber(rMin, rMax)
			local stretch = rng:NextNumber(1, 1.9)
			local angle = rng:NextNumber(0, math.pi)
			local x, z = diskPoint(rng, reach)
			table.insert(list, {
				x = x,
				z = z,
				rx = r * math.sqrt(stretch),
				rz = r / math.sqrt(stretch),
				c = math.cos(angle),
				s = math.sin(angle),
				h = r * lift,
			})
		end
	end
	add(lumps, 3, 0.55, 0.8, 0.8, 0.75)
	add(lumps, 12, 0.22, 0.4, 0.65, 1.3)
	add(lumps, 30, 0.08, 0.18, 0.7, 1.4)
	add(pits, 12, 0.06, 0.14, 0.7, 1.3)
	local function walk(count: number, rMin: number, rMax: number, steps: { number }, turn: number, lift: { number }): { Tube }
		local list: { Tube } = {}
		for _ = 1, count do
			local x, z = diskPoint(rng, 1)
			local heading = rng:NextNumber(0, TAU)
			local points = { Vector2.new(x, z) }
			for _ = 1, rng:NextInteger(steps[1], steps[2]) do
				local last = points[#points]
				if last.Magnitude > 1.2 then
					heading = math.atan2(-last.Y, -last.X) + rng:NextNumber(-0.5, 0.5)
				else
					heading += rng:NextNumber(-turn, turn)
				end
				table.insert(points, last + Vector2.new(math.cos(heading), math.sin(heading)) * 0.08)
			end
			table.insert(list, { points = points, radius = rng:NextNumber(rMin, rMax), lift = rng:NextNumber(lift[1], lift[2]) })
		end
		return list
	end
	local tubes = walk(8, 0.1, 0.16, { 18, 30 }, 0.75, { 0.03, 0.12 })
	local creases = walk(6, 0.035, 0.06, { 8, 16 }, 0.5, { 0, 0 })
	return function(x: number, z: number): number
		local value = 0
		for _, b in lumps do
			local h = bell(b, x, z)
			if h > 0 then
				value = smax(value, h, BLEND)
			end
		end
		for _, crease in creases do
			value -= tubeHeight(crease, x, z) * 1.4
		end
		for _, b in pits do
			value -= bell(b, x, z)
		end
		local coil = 0
		for _, tube in tubes do
			coil = math.max(coil, tubeHeight(tube, x, z))
		end
		return math.max(value, -0.12) + coil
	end
end

local function buildGeometry(): Geometry
	local rng = Random.new(SEED)
	local field = makeField(rng)
	local p1, p2, p3, p4 = rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), rng:NextNumber(0, TAU)
	local tongues: { Tongue } = {}
	for index = 1, 7 do
		table.insert(tongues, {
			angle = (index - 1) / 7 * TAU + rng:NextNumber(-0.25, 0.25),
			depth = rng:NextNumber(0.35, math.min(1.2, POT_HEIGHT - 0.4)),
			width = rng:NextNumber(0.09, 0.2),
		})
	end
	local function shape(theta: number): number
		return 1 + 0.16 * math.sin(2 * theta + p1) + 0.09 * math.sin(3 * theta + p2)
	end
	local function heightAt(x: number, z: number): number
		local s = math.min(math.sqrt(x * x + z * z) / R_LIP, 1)
		local theta = math.atan2(z, x)
		local dome = (1 - s * s) ^ 0.65
		local fade = 0.4 + 0.6 * (1 - smoothstep(0.8, 1, s))
		return EDGE_Y + (PEAK - EDGE_Y) * dome * shape(theta) + field(x, z) * fade
	end
	local function drape(theta: number): number
		local depth = 0
		for _, tongue in tongues do
			local q = angleDiff(theta, tongue.angle) / tongue.width
			if math.abs(q) < 1 then
				depth += tongue.depth * (1 - q * q) ^ 1.5
			end
		end
		return math.min(depth, POT_HEIGHT - 0.35)
	end
	local function thickness(theta: number, u: number): number
		local wobble = 0.5 * math.sin(5 * theta + p3) + 0.5 * math.sin(11 * theta + p4)
		local blister = math.max(0, math.sin(23 * theta + 9 * u + p1) * math.sin(13 * u + 4 * theta + p2)) ^ 2
		return SKIN * (1 + 0.4 * wobble + 1.1 * blister) * (1 - u ^ 2.4) + 0.006
	end

	local positions: { Vector3 } = {}
	local uvs: { Vector2 } = {}
	local function domeUv(p: Vector3): Vector2
		return Vector2.new(
			(p.X + UV_WARP * math.sin(p.Z * 2.3 + p1)) / TILE,
			(p.Z + UV_WARP * math.sin(p.X * 1.9 + p2) + p.Y * 0.4) / TILE
		)
	end
	local function addVertex(p: Vector3): number
		table.insert(positions, p)
		table.insert(uvs, domeUv(p))
		return #positions
	end
	local center = addVertex(Vector3.new(0, heightAt(0, 0), 0))
	local dome: { { number } } = {}
	for j = 1, NR do
		dome[j] = {}
		local r = j / NR * R_LIP
		for i = 0, NT - 1 do
			local theta = i / NT * TAU
			local x, z = r * math.cos(theta), r * math.sin(theta)
			dome[j][i] = addVertex(Vector3.new(x, heightAt(x, z), z))
		end
	end
	local skirt: { { number } } = { [0] = dome[NR] }
	local edgeY: { number } = {}
	for i = 0, NT - 1 do
		edgeY[i] = positions[dome[NR][i]].Y
	end
	for k = 1, NS do
		skirt[k] = {}
		local u = k / NS
		for i = 0, NT - 1 do
			local theta = i / NT * TAU
			local y = edgeY[i] - (ROLL + drape(theta)) * u ^ 1.15
			local r = R_OUT + thickness(theta, u)
			skirt[k][i] = addVertex(Vector3.new(r * math.cos(theta), y, r * math.sin(theta)))
		end
	end
	local skirtUv: { { number } } = {}
	for k = 0, NS do
		skirtUv[k] = {}
		for i = 0, NT do
			local theta = i / NT * TAU
			local p = positions[skirt[k][i % NT]]
			table.insert(uvs, Vector2.new(theta * R_OUT / TILE + UV_WARP * math.sin(p.Y * 3.1 + p3) / TILE, (edgeY[i % NT] - p.Y) / TILE + 0.37))
			skirtUv[k][i] = #uvs
		end
	end

	local tris: { { number } } = {}
	local triUvs: { { number } } = {}
	local function tri(p: { number }, u: { number }, outward: Vector3)
		local n = (positions[p[2]] - positions[p[1]]):Cross(positions[p[3]] - positions[p[1]])
		if n:Dot(outward) < 0 then
			p = { p[1], p[3], p[2] }
			u = { u[1], u[3], u[2] }
		end
		table.insert(tris, p)
		table.insert(triUvs, u)
	end
	local up = Vector3.yAxis
	for i = 0, NT - 1 do
		local i2 = (i + 1) % NT
		local p = { center, dome[1][i], dome[1][i2] }
		tri(p, p, up)
	end
	for j = 1, NR - 1 do
		for i = 0, NT - 1 do
			local i2 = (i + 1) % NT
			local a, b, c, d = dome[j][i], dome[j][i2], dome[j + 1][i2], dome[j + 1][i]
			tri({ a, b, c }, { a, b, c }, up)
			tri({ a, c, d }, { a, c, d }, up)
		end
	end
	for k = 0, NS - 1 do
		for i = 0, NT - 1 do
			local i2 = (i + 1) % NT
			local theta = (i + 0.5) / NT * TAU
			local out = Vector3.new(math.cos(theta), 0, math.sin(theta))
			local a, b, c, d = skirt[k][i], skirt[k][i2], skirt[k + 1][i2], skirt[k + 1][i]
			local ua, ub, uc, ud = skirtUv[k][i], skirtUv[k][i + 1], skirtUv[k + 1][i + 1], skirtUv[k + 1][i]
			tri({ a, b, c }, { ua, ub, uc }, out)
			tri({ a, c, d }, { ua, uc, ud }, out)
		end
	end

	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in positions do
		minV = minV:Min(p)
		maxV = maxV:Max(p)
	end
	local offset = (minV + maxV) / 2
	for index, p in positions do
		positions[index] = p - offset
	end

	local function base(r: number): number
		local s = math.min(r / R_LIP, 1)
		return EDGE_Y + (PEAK - EDGE_Y) * (1 - s * s) ^ 0.65
	end
	local bones: { BoneSpec } = {
		{ name = "Pot_Core", position = Vector3.new(0, base(0) * 0.75, 0), sigma = 0.8 },
	}
	for index = 1, 5 do
		local a = (index - 1) / 5 * TAU + 0.3
		table.insert(bones, { name = "Pot_Inner_" .. index, position = Vector3.new(0.6 * math.cos(a), base(0.6) * 0.9, 0.6 * math.sin(a)), sigma = 0.5 })
	end
	for index = 1, 8 do
		local a = (index - 1) / 8 * TAU
		table.insert(bones, { name = "Pot_Outer_" .. index, position = Vector3.new(1.1 * math.cos(a), base(1.1) * 0.9, 1.1 * math.sin(a)), sigma = 0.42 })
	end
	for index = 1, 8 do
		local a = (index - 0.5) / 8 * TAU
		local r = R_OUT + 0.06
		table.insert(bones, { name = "Pot_Lip_" .. index, position = Vector3.new(r * math.cos(a), EDGE_Y - 0.4, r * math.sin(a)), sigma = 0.45 })
	end
	for _, bone in bones do
		bone.position -= offset
	end

	local function surface(x: number, z: number): CFrame
		local e = 0.02
		local y = heightAt(x, z)
		local dx = (heightAt(x + e, z) - heightAt(x - e, z)) / (2 * e)
		local dz = (heightAt(x, z + e) - heightAt(x, z - e)) / (2 * e)
		local normal = Vector3.new(-dx, 1, -dz).Unit
		local radial = Vector3.new(x, 0, z)
		local tangent = if radial.Magnitude > 1e-3 then radial.Unit:Cross(normal) else Vector3.xAxis
		if tangent.Magnitude < 1e-3 then
			tangent = Vector3.xAxis
		end
		tangent = tangent.Unit
		return CFrame.fromMatrix(Vector3.new(x, y, z) - offset, tangent, normal)
	end
	local sites: { CFrame } = {}
	local siteRng = Random.new(SEED + 7)
	for _ = 1, 72 do
		local s = siteRng:NextNumber(0.12, 0.9)
		local a = siteRng:NextNumber(0, TAU)
		table.insert(sites, surface(s * R_LIP * math.cos(a), s * R_LIP * math.sin(a)))
	end
	local eyeSites: { CFrame } = {}
	for index = 1, 6 do
		local a = (index - 1) / 6 * TAU + 0.2
		table.insert(eyeSites, surface(0.74 * R_LIP * math.cos(a), 0.74 * R_LIP * math.sin(a)))
	end
	local tips: { Vector3 } = {}
	for _, tongue in tongues do
		local i = math.round(tongue.angle / TAU * NT) % NT
		table.insert(tips, positions[skirt[NS][i]])
	end

	return {
		positions = positions,
		uvs = uvs,
		tris = tris,
		triUvs = triUvs,
		bones = bones,
		sites = sites,
		eyeSites = eyeSites,
		tips = tips,
		offset = offset,
		size = maxV - minV,
		heightAt = heightAt,
	}
end

local function weightsFor(bones: { BoneSpec }, p: Vector3): ({ number }, { number })
	local scored = {}
	for index, bone in bones do
		local d = (p - bone.position).Magnitude / bone.sigma
		table.insert(scored, { index = index, w = math.exp(-d * d) })
	end
	table.sort(scored, function(a, b)
		return a.w > b.w
	end)
	local slots, weights = {}, {}
	local total = 0
	for k = 1, 4 do
		slots[k] = scored[k].index
		weights[k] = scored[k].w
		total += scored[k].w
	end
	if total < 1e-6 then
		return { slots[1], slots[2], slots[3], slots[4] }, { 1, 0, 0, 0 }
	end
	for k = 1, 4 do
		weights[k] /= total
	end
	return slots, weights
end

local function toEditable(geometry: Geometry): EditableMesh
	local mesh = AssetService:CreateEditableMesh({ FixedSize = false })
	assert(mesh, "EditableMesh creation failed")
	local boneIds = {}
	for index, bone in geometry.bones do
		boneIds[index] = mesh:AddBone({ Name = bone.name, CFrame = CFrame.new(bone.position), Virtual = false })
	end
	local vertexIds = {}
	for index, p in geometry.positions do
		local id = mesh:AddVertex(p)
		vertexIds[index] = id
		local slots, weights = weightsFor(geometry.bones, p)
		mesh:SetVertexBones(id, { boneIds[slots[1]], boneIds[slots[2]], boneIds[slots[3]], boneIds[slots[4]] })
		mesh:SetVertexBoneWeights(id, weights)
	end
	local uvIds = {}
	for index, uv in geometry.uvs do
		uvIds[index] = mesh:AddUV(uv)
	end
	for index, t in geometry.tris do
		local face = mesh:AddTriangle(vertexIds[t[1]], vertexIds[t[2]], vertexIds[t[3]])
		local u = geometry.triUvs[index]
		mesh:SetFaceUVs(face, { uvIds[u[1]], uvIds[u[2]], uvIds[u[3]] })
	end
	mesh:RemoveUnused()
	return mesh
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function newPart(name: string, props: { [string]: any }, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	quiet(part)
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

local function ellipsoid(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = newPart(name, {
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.08,
	}, parent)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function meshProp(name: string, meshId: string, textureId: string?, parent: Instance): MeshPart
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Name = name
	if textureId then
		part.TextureID = textureId
	end
	part.Material = Enum.Material.SmoothPlastic
	part.CastShadow = true
	quiet(part)
	part.Parent = parent
	return part
end

local function sequence(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(keys)
end

local function colors(points: { { any } }): ColorSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, ColorSequenceKeypoint.new(p[1], p[2]))
	end
	return ColorSequence.new(keys)
end

local function emitter(name: string, props: { [string]: any }, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function gutPoint(def: any, t: number): Vector3
	local e = math.min(t, 1 - t)
	local over = smoothstep(0, 0.14, e)
	local hang = math.sin(math.pi / 2 * math.clamp((e - 0.1) / 0.4, 0, 1))
	local theta = def.startAngle + (def.endAngle - def.startAngle) * t
	local r = (R_LIP - 0.25) + (R_OUT + def.radius + 0.04 - (R_LIP - 0.25)) * over
	local y = EDGE_Y + 0.1 + def.radius - def.depth * hang
	return Vector3.new(r * math.cos(theta), y, r * math.sin(theta))
end

local function buildGut(def: any, rim: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = def.name
	model:SetAttribute("StartAngle", def.startAngle)
	model:SetAttribute("EndAngle", def.endAngle)
	model:SetAttribute("Depth", def.depth)
	model:SetAttribute("Radius", def.radius)
	model:SetAttribute("Segments", def.segments)
	local color = def.color
	local points = {}
	for index = 0, def.segments do
		points[index] = rim:PointToWorldSpace(gutPoint(def, index / def.segments))
	end
	for index = 0, def.segments do
		local d = def.radius * 2
		local joint = newPart(("Joint_%02d"):format(index), {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(d, d, d),
			CFrame = CFrame.new(points[index]),
			Color = color,
			Material = Enum.Material.Salt,
			MaterialVariant = FLESH_VARIANT,
		}, model)
		joint.CastShadow = true
	end
	for index = 1, def.segments do
		local a, b = points[index - 1], points[index]
		local length = (b - a).Magnitude
		newPart(("Segment_%02d"):format(index), {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(length, def.radius * 2, def.radius * 2),
			CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0),
			Color = color,
			Material = Enum.Material.Salt,
			MaterialVariant = FLESH_VARIANT,
		}, model)
	end
	model.Parent = parent
	return model
end

local function buildEye(site: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Eye"
	local outward = Vector3.new(site.UpVector.X, 0, site.UpVector.Z)
	local facing = (site.UpVector + (if outward.Magnitude > 1e-3 then outward.Unit * 0.9 else Vector3.zero)).Unit
	local base = CFrame.lookAt(site.Position, site.Position + facing) * CFrame.new(0, 0, 0.08)
	local ball = meshProp("Ball", PROPS.Eye.mesh, PROPS.Eye.texture, model)
	ball.Size = ball.Size * (PROPS.Eye.diameter / math.max(ball.Size.X, ball.Size.Y, ball.Size.Z))
	ball.CFrame = base * EYE_CORRECTION
	ball.Reflectance = 0.12
	model.PrimaryPart = ball
	model:SetAttribute("Correction", EYE_CORRECTION)
	local glint = Instance.new("Attachment")
	glint.Name = "Glint"
	glint.Position = Vector3.new(0, 0, 0.55)
	glint.Parent = ball
	local glintLight = Instance.new("PointLight")
	glintLight.Color = Color3.fromRGB(255, 226, 210)
	glintLight.Brightness = 0.9
	glintLight.Range = 1.8
	glintLight.Shadows = false
	glintLight.Parent = glint
	model.Parent = parent
	local lids = Instance.new("Model")
	lids.Name = "Lids"
	local lidFrame = CFrame.lookAt(base.Position, base.Position + facing)
	local upper = ellipsoid("UpperLid", Vector3.new(0.56, 0.18, 0.44), lidFrame * CFrame.new(0, 0.15, -0.02) * CFrame.Angles(math.rad(-18), 0, 0), FLESH_PART_COLOR, lids)
	upper.Material = Enum.Material.Salt
	upper.MaterialVariant = FLESH_VARIANT
	local lower = ellipsoid("LowerLid", Vector3.new(0.53, 0.13, 0.41), lidFrame * CFrame.new(0, -0.16, -0.02) * CFrame.Angles(math.rad(14), 0, 0), FLESH_PART_COLOR, lids)
	lower.Material = Enum.Material.Salt
	lower.MaterialVariant = FLESH_VARIANT
	lids.PrimaryPart = upper
	lids.Parent = parent
	return model
end

local function shred(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = ellipsoid(name, size, cframe, FLESH_PART_COLOR, parent)
	part.Material = Enum.Material.Salt
	part.MaterialVariant = FLESH_VARIANT
	return part
end

local function buildJaw(site: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Jaw"
	local outward = Vector3.new(site.UpVector.X, 0, site.UpVector.Z)
	local facing = if outward.Magnitude > 1e-3 then outward.Unit else Vector3.zAxis
	local frame = CFrame.lookAt(site.Position, site.Position + facing) * CFrame.Angles(math.rad(-28), math.pi, math.rad(9))
	local jaw = meshProp("Bone", PROPS.Jaw.mesh, nil, model)
	jaw.Size = jaw.Size * (PROPS.Jaw.width / jaw.Size.X)
	jaw.Color = PROPS.Jaw.color
	jaw.Reflectance = 0.05
	jaw.CFrame = frame * CFrame.new(0, -0.16, 0)
	model.PrimaryPart = jaw
	shred("Shred", Vector3.new(0.5, 0.08, 0.28), site * CFrame.new(0, -0.02, 0), model)
	model.Parent = parent
	return model
end

local function buildFemur(site: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Femur"
	local axis = site * CFrame.Angles(0, 0, math.rad(40))
	local bone = meshProp("Bone", PROPS.Femur.mesh, nil, model)
	bone.Color = PROPS.Femur.color
	bone.Size = bone.Size * (PROPS.Femur.length / bone.Size.Y)
	bone.CFrame = axis * CFrame.new(0, PROPS.Femur.length * 0.12, 0)
	bone.Reflectance = 0
	model.PrimaryPart = bone
	shred("Shred", Vector3.new(0.42, 0.15, 0.4), axis * CFrame.new(0, 0.02, 0), model)
	model.Parent = parent
	return model
end

local function buildFat(sites: { CFrame }, parent: Instance)
	local rng = Random.new(SEED + 11)
	for index, site in sites do
		local d = rng:NextNumber(0.075, 0.15)
		local part = ellipsoid(("Fat_%d"):format(index), Vector3.new(d * 1.3, d * 0.7, d), site * CFrame.new(0, -d * 0.2, 0) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), Color3.fromRGB(176, 150, 92), parent)
		part.Reflectance = 0.25
	end
end

local function pickSite(sites: { CFrame }, offset: Vector3, rMin: number, rMax: number, angle: number, used: { [CFrame]: boolean }): CFrame
	local best, bestScore = sites[1], math.huge
	for _, site in sites do
		local p = site.Position + offset
		local r = Vector2.new(p.X, p.Z).Magnitude
		if r >= rMin and r <= rMax and not used[site] then
			local score = math.abs(angleDiff(math.atan2(p.Z, p.X), angle))
			if score < bestScore then
				best, bestScore = site, score
			end
		end
	end
	used[best] = true
	return best
end

local function findSkin(): SurfaceAppearance?
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild("SignalMaze")
	local roots = { map, Workspace:FindFirstChild("SignalMaze") }
	for _, root in roots do
		if root then
			for _, descendant in root:GetDescendants() do
				if descendant:IsA("SurfaceAppearance") and descendant.Name == "FleshSkin" then
					return descendant
				end
			end
		end
	end
	return nil
end

local function ensureSounds(): number
	local count = 0
	for name, spec in SOUNDS do
		local sound = SoundService:FindFirstChild(name)
		if not (sound and sound:IsA("Sound")) then
			sound = Instance.new("Sound")
			sound.Name = name
			sound.Parent = SoundService
		end
		local s = sound :: Sound
		s.SoundId = spec.id
		s.Volume = spec.volume
		s.Looped = spec.looped == true
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 8
		s.RollOffMaxDistance = 90
		if spec.region then
			s.PlaybackRegionsEnabled = true
			s.LoopRegion = spec.region
			s.PlaybackRegion = spec.region
		else
			s.PlaybackRegionsEnabled = false
		end
		count += 1
	end
	return count
end

local function massFromAsset(): MeshPart
	assert(MESH_ID ~= "", "MESH_ID is empty: run the upload mode first")
	return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. MESH_ID), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
end

local function sourceModel(): Model
	local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
	if not backup then
		local original = Workspace:FindFirstChild(SOURCE_NAME)
		assert(original and original:IsA("Model"), "Workspace." .. SOURCE_NAME .. " not found and no backup exists")
		backup = original:Clone()
		backup.Name = BACKUP_NAME
		backup.Parent = ServerStorage
	end
	return backup :: Model
end

local function assemble(geometry: Geometry, mass: MeshPart, parent: Instance, floor: Vector3, yaw: number): Model
	local model = sourceModel():Clone()
	model.Name = SOURCE_NAME
	local stove, burners, body
	for _, child in model:GetChildren() do
		if child:IsA("MeshPart") then
			if not stove or child.Size.Magnitude > stove.Size.Magnitude then
				burners = stove
				stove = child
			else
				burners = child
			end
		end
	end
	local potModel = model:FindFirstChild("Pot")
	body = potModel and potModel:FindFirstChildWhichIsA("MeshPart")
	assert(stove and burners and body, "stove, burner, or pot mesh missing")
	stove.Name = "Stove"
	burners.Name = "Burners"
	body.Name = "Body"
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	local pivot = model:GetPivot()
	model:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, math.rad(yaw), 0) * pivot.Rotation)
	model:ScaleTo(model:GetScale() * STOVE_SCALE)
	local function bounds(part: BasePart): (Vector3, Vector3)
		local cf, size = part.CFrame, part.Size
		local half = Vector3.new(
			math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z,
			math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z,
			math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z
		) / 2
		return cf.Position - half, cf.Position + half
	end
	local sMin, sMax = bounds(stove)
	local stoveCenter = (sMin + sMax) / 2
	model:PivotTo(model:GetPivot() + Vector3.new(floor.X - stoveCenter.X, floor.Y - sMin.Y, floor.Z - stoveCenter.Z))
	local bMin, bMax = bounds(burners)
	local cooktop = bMax.Y
	local burnerCenter = (bMin + bMax) / 2
	local originalPot = sourceModel():FindFirstChild("Pot") :: Instance
	local original = originalPot:FindFirstChildWhichIsA("MeshPart") :: MeshPart
	body.Size = Vector3.new(original.Size.X * POT_WIDTH_SCALE, original.Size.Y * POT_HEIGHT_SCALE, original.Size.Z * POT_WIDTH_SCALE)
	body.CFrame = CFrame.new(burnerCenter.X, cooktop + body.Size.Y / 2, burnerCenter.Z) * body.CFrame.Rotation
	body.CollisionFidelity = Enum.CollisionFidelity.Box
	local rimY = cooktop + body.Size.Y
	local rim = CFrame.new(burnerCenter.X, rimY, burnerCenter.Z) * CFrame.Angles(0, math.rad(yaw), 0)

	local contents = Instance.new("Model")
	contents.Name = "Contents"
	contents.Parent = model
	mass.Name = "FleshMass"
	mass.Size = geometry.size
	mass.CFrame = rim * CFrame.new(geometry.offset)
	mass.Material = Enum.Material.SmoothPlastic
	mass.Color = Color3.new(1, 1, 1)
	quiet(mass)
	mass.CastShadow = true
	mass:SetAttribute("RimOffset", geometry.offset)
	mass:SetAttribute("RimRadius", R_OUT)
	mass:SetAttribute("LipRadius", R_LIP)
	mass:SetAttribute("EdgeY", EDGE_Y)
	local skin = findSkin()
	if skin then
		local copy = skin:Clone()
		copy.Color = FLESH_TINT
		copy.Parent = mass
	else
		warn("FleshSkin SurfaceAppearance not found; the flesh will be untextured")
		mass.Color = Color3.fromRGB(150, 70, 70)
	end
	for _, spec in geometry.bones do
		local bone = Instance.new("Bone")
		bone.Name = spec.name
		bone.CFrame = CFrame.new(spec.position)
		bone:SetAttribute("Sigma", spec.sigma)
		bone.Parent = mass
	end
	for _, site in geometry.sites do
		local attachment = Instance.new("Attachment")
		attachment.Name = "Site"
		attachment.CFrame = site
		attachment.Parent = mass
	end
	for _, site in geometry.eyeSites do
		local attachment = Instance.new("Attachment")
		attachment.Name = "EyeSite"
		attachment.CFrame = site
		attachment.Parent = mass
	end
	for index, tip in geometry.tips do
		local attachment = Instance.new("Attachment")
		attachment.Name = "DripTip_" .. index
		attachment.Position = tip + Vector3.new(0, -0.02, 0)
		attachment.Parent = mass
		emitter("Drip", {
			Texture = "rbxasset://textures/particles/fire_sparks_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(96, 10, 14)),
			LightEmission = 0,
			LightInfluence = 1,
			Size = sequence({ { 0, 0.07 }, { 1, 0.05 } }),
			Squash = sequence({ { 0, -0.6 }, { 1, -1.2 } }),
			Transparency = sequence({ { 0, 0 }, { 0.8, 0 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.5, 0.75),
			Rate = 0.8,
			Speed = NumberRange.new(0, 0.2),
			Acceleration = Vector3.new(0, -26, 0),
			EmissionDirection = Enum.NormalId.Bottom,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			SpreadAngle = Vector2.new(4, 4),
		}, attachment)
	end
	mass.Parent = contents

	local siteFrame = function(cf: CFrame): CFrame
		return mass.CFrame * cf
	end
	local used: { [CFrame]: boolean } = {}
	local eyeSite = pickSite(geometry.eyeSites, geometry.offset, 0, math.huge, FRONT_ANGLE, used)
	buildEye(siteFrame(eyeSite), contents)
	local bits = Instance.new("Model")
	bits.Name = "Bits"
	bits.Parent = contents
	buildJaw(siteFrame(pickSite(geometry.sites, geometry.offset, 0.6, 0.95, FRONT_ANGLE - 0.75, used)), bits)
	buildFemur(siteFrame(pickSite(geometry.sites, geometry.offset, 0.15, 0.55, FRONT_ANGLE + 1.1, used)), bits)
	local fatSites = {}
	for index = 1, 4 do
		table.insert(fatSites, siteFrame(pickSite(geometry.sites, geometry.offset, 0.2, 1.25, FRONT_ANGLE + index * 1.4, used)))
	end
	buildFat(fatSites, bits)
	for _, def in GUTS do
		buildGut(def, rim, contents)
	end

	local fx = Instance.new("Model")
	fx.Name = "Fx"
	fx.Parent = model
	local anchor = newPart("Anchor", {
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = rim,
		Transparency = 1,
		CastShadow = false,
	}, fx)
	local boilAudio = Instance.new("Attachment")
	boilAudio.Name = "BoilAudio"
	boilAudio.Position = Vector3.new(0, 0.4, 0)
	boilAudio.Parent = anchor
	local heatLight = Instance.new("Attachment")
	heatLight.Name = "HeatLight"
	heatLight.Position = Vector3.new(0.4, 2.4, 0.9)
	heatLight.Parent = anchor
	local heat = Instance.new("PointLight")
	heat.Name = "Heat"
	heat.Color = Color3.fromRGB(255, 132, 96)
	heat.Brightness = 1.4
	heat.Range = 8
	heat.Shadows = false
	heat.Parent = heatLight
	local spatter = Instance.new("Attachment")
	spatter.Name = "Spatter"
	spatter.Position = Vector3.new(0, 0.8, 0)
	spatter.Parent = anchor
	emitter("Spatter", {
		Enabled = false,
		Texture = "rbxasset://textures/particles/fire_sparks_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(120, 12, 16), Color3.fromRGB(70, 6, 10)),
		LightEmission = 0,
		LightInfluence = 1,
		Size = sequence({ { 0, 0.12 }, { 1, 0.06 } }),
		Squash = sequence({ { 0, -0.5 }, { 1, -0.9 } }),
		Transparency = sequence({ { 0, 0 }, { 0.85, 0 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.45, 0.9),
		Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(38, 38),
		Acceleration = Vector3.new(0, -32, 0),
		Drag = 0.6,
		EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Rate = 0,
	}, spatter)
	emitter("Puff", {
		Enabled = false,
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(214, 184, 180)),
		LightEmission = 0.05,
		LightInfluence = 0.7,
		Size = sequence({ { 0, 0.8 }, { 1, 3.4 } }),
		Transparency = sequence({ { 0, 1 }, { 0.15, 0.55 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 2.4),
		Speed = NumberRange.new(2.5, 4.5),
		SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 1, 0),
		Drag = 1.2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
		EmissionDirection = Enum.NormalId.Top,
		Rate = 0,
	}, spatter)
	local steam = newPart("Steam", {
		Size = Vector3.new(R_OUT * 1.6, 0.4, R_OUT * 1.6),
		CFrame = rim * CFrame.new(0, PEAK * 0.7, 0),
		Transparency = 1,
		CastShadow = false,
	}, fx)
	emitter("Steam", {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(206, 180, 176)),
		LightEmission = 0,
		LightInfluence = 0.8,
		Size = sequence({ { 0, 1.1 }, { 0.5, 3.2 }, { 1, 5.5 } }),
		Transparency = sequence({ { 0, 1 }, { 0.12, 0.72 }, { 0.6, 0.82 }, { 1, 1 } }),
		Lifetime = NumberRange.new(3.5, 5.5),
		Rate = 5,
		Speed = NumberRange.new(1.8, 3.2),
		SpreadAngle = Vector2.new(14, 14),
		Acceleration = Vector3.new(0, 0.5, 0),
		Drag = 0.35,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-18, 18),
		EmissionDirection = Enum.NormalId.Top,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}, steam)
	local flames = newPart("Flames", {
		Size = Vector3.new(R_OUT * 2.18, 0.06, R_OUT * 2.18),
		CFrame = CFrame.new(burnerCenter.X, cooktop + 0.06, burnerCenter.Z),
		Transparency = 1,
		CastShadow = false,
	}, fx)
	emitter("Flames", {
		Texture = "rbxasset://textures/particles/fire_main.dds",
		Color = colors({
			{ 0, Color3.fromRGB(70, 120, 255) },
			{ 0.25, Color3.fromRGB(120, 150, 255) },
			{ 0.45, Color3.fromRGB(255, 160, 70) },
			{ 1, Color3.fromRGB(200, 60, 20) },
		}),
		LightEmission = 1,
		LightInfluence = 0,
		Size = sequence({ { 0, 0.6 }, { 0.4, 0.5 }, { 1, 0.08 } }),
		Transparency = sequence({ { 0, 0.35 }, { 0.6, 0.45 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.35, 0.6),
		Rate = 90,
		Speed = NumberRange.new(1, 1.8),
		Brightness = 2,
		Acceleration = Vector3.new(0, 7, 0),
		Rotation = NumberRange.new(-20, 20),
		RotSpeed = NumberRange.new(-60, 60),
		EmissionDirection = Enum.NormalId.Top,
		Shape = Enum.ParticleEmitterShape.Disc,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapePartial = 0.9,
		ZOffset = 0.2,
	}, flames)
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(255, 136, 64)
	glow.Brightness = 1.6
	glow.Range = 13
	glow.Shadows = false
	glow.Parent = flames
	local burnerAudio = Instance.new("Attachment")
	burnerAudio.Name = "BurnerAudio"
	burnerAudio.Parent = flames

	model:SetAttribute("Boiling", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, TAG)
	model.Parent = parent
	return model
end

return function(mode: "preview" | "upload" | "apply", options: { [string]: any }?): string
	local opts = options or {}
	local geometry = buildGeometry()
	local report: { [string]: any } = {
		vertices = #geometry.positions,
		triangles = #geometry.tris,
		bones = #geometry.bones,
		size = tostring(geometry.size),
		offset = tostring(geometry.offset),
	}
	if mode == "upload" then
		local mesh = toEditable(geometry)
		local ok, result, assetId = pcall(function()
			return AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
				CreatorId = game.CreatorId,
				CreatorType = if game.CreatorType == Enum.CreatorType.Group
					then Enum.AssetCreatorType.Group
					else Enum.AssetCreatorType.User,
				Name = "FleshPot_Mass_V13",
				Description = "Flesh mass boiling over the Flesh World pot, with 22 Pot_* bones.",
			})
		end)
		mesh:Destroy()
		report.ok = ok
		report.result = tostring(result)
		report.assetId = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else nil
		return HttpService:JSONEncode(report)
	end
	report.sounds = ensureSounds()
	if mode == "preview" then
		local mass = if MESH_ID ~= "" and not opts.editable
			then massFromAsset()
			else AssetService:CreateMeshPartAsync(Content.fromObject(toEditable(geometry)))
		local old = Workspace:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local model = assemble(geometry, mass, Workspace, opts.floor or Vector3.new(-6.3, -5.7, -170), opts.yaw or FACING_DEGREES)
		model.Name = PREVIEW_NAME
		CollectionService:RemoveTag(model, TAG)
		report.parent = model:GetFullName()
		return HttpService:JSONEncode(report)
	end
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild("SignalMaze")
	assert(map, "ServerStorage.Maps.SignalMaze not found")
	local old = map:FindFirstChild(SOURCE_NAME)
	if old then
		old:Destroy()
	end
	local origin = map:GetAttribute("Origin")
	local center = if typeof(origin) == "Vector3" then Vector3.new(origin.X, 0, origin.Z) else MAP_CENTER
	local model = assemble(geometry, massFromAsset(), map, center, FACING_DEGREES)
	map:SetAttribute("BuildVersion", BUILD_VERSION)
	map:SetAttribute("FleshPotMesh", MESH_ID)
	local live = Workspace:FindFirstChild(SOURCE_NAME)
	if live and live ~= model and ServerStorage:FindFirstChild(BACKUP_NAME) then
		live:Destroy()
	end
	report.parent = model:GetFullName()
	report.pivot = tostring(model:GetPivot().Position)
	return HttpService:JSONEncode(report)
end
