local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local VERSION = 2
local MODEL_NAME = "Saferoom"
local FURNISHINGS_NAME = "Furnishings"
local EYES_NAME = "Eyes"
local BACKUP_NAME = "Saferoom_EyelidBackup"
local PREVIEW_FOLDER = "LumenPreview"
local PREVIEW_NAME = "Eyelids_Preview"
local PREVIEW_ORIGIN = Vector3.new(-3400, 4300, 2600)
local ROOM_PREVIEW_NAME = "Eyelids_RoomPreview"
local ROOM_PREVIEW_OFFSET = Vector3.new(0, 600, 0)
local ROOM_TAG = "Saferoom"
local MESH_IDS = { Lids = "134525269855476", Lashes = "123738443825879", Socket = "96155498256254" }
local EYE_MESH = "rbxassetid://15266375179"
local EYE_TEXTURE = "rbxassetid://15266427873"
local EYE_CORRECTION = CFrame.Angles(0, math.pi, 0)
local SKIN_NAME = "FleshSkin"
local SKIN_MAPS = {
	ColorMapContent = "rbxassetid://105091535236701",
	NormalMapContent = "rbxassetid://82784481391315",
	RoughnessMapContent = "rbxassetid://124892855117012",
}
local LID_COLOR = Color3.fromRGB(178, 108, 96)
local LID_MATERIAL = Enum.Material.Salt
local LID_REFLECTANCE = 0.02
local SOCKET_TINT = Color3.fromRGB(240, 214, 210)
local LASH_COLOR = Color3.fromRGB(44, 30, 26)
local TINT_JITTER = 0.05
local TILT_DEGREES = 9
local EMBED = 0.28
local STEPS = 3
local BONES = { "LidRoot", "LidU1", "LidU2", "LidU3", "LidL1", "LidL2", "LidL3" }
local COLUMNS = 72
local LID_UV_SCALE = 1.8
local SOCKET_UV_SCALE = 0.9
local SEED = 20261213
local TAU = 2 * math.pi

local FISSURE = {
	Medial = 1.08,
	Lateral = 1.13,
	SeamCenter = -0.27,
	SeamMedial = -0.06,
	SeamLateral = 0.03,
	Upper = 0.63,
	UpperExponent = 0.72,
	UpperSkew = 0.17,
	UpperBias = 0.12,
	Lower = 0.15,
	LowerExponent = 0.8,
	LowerSkew = 0.15,
	LowerBias = -0.1,
}

local RING = {
	OuterLateral = 1.45,
	OuterSeam = -0.1,
	OuterUp = 1.7,
	OuterDown = 1.2,
	OuterPower = 0.85,
	Rows = 14,
	Power = 1.4,
}

local PROFILE = {
	Upper = {
		{ 0.26, 1.02 },
		{ 0.09, 1.02 },
		{ 0, 1.022 },
		{ -0.007, 1.045 },
		{ -0.011, 1.08 },
		{ -0.01, 1.115 },
		{ -0.004, 1.143 },
		{ 0.012, 1.162 },
		{ 0.036, 1.172 },
	},
	Lower = {
		{ 0.2, 1.02 },
		{ 0.07, 1.02 },
		{ 0, 1.022 },
		{ -0.006, 1.04 },
		{ -0.009, 1.068 },
		{ -0.008, 1.095 },
		{ -0.003, 1.117 },
		{ 0.01, 1.132 },
		{ 0.03, 1.14 },
	},
	Posterior = 3,
}

local CARUNCLE = {
	Inset = 0.085,
	Drop = -0.005,
	Height = 1.042,
	Radii = Vector3.new(0.075, 0.055, 0.03),
	Rings = 8,
	Segments = 10,
}

local SOCKET = {
	ShowCorner = 0.05,
	ShowUpper = 0.2,
	ShowLower = 0.1,
	UpperLip = {
		{ 0.11, 1.196 },
		{ 0.035, 1.199 },
		{ 0, 1.206 },
		{ -0.012, 1.226 },
		{ -0.01, 1.25 },
		{ 0.004, 1.268 },
		{ 0.028, 1.282 },
	},
	LowerLip = {
		{ 0.11, 1.165 },
		{ 0.035, 1.167 },
		{ 0, 1.17 },
		{ -0.004, 1.178 },
		{ 0.002, 1.187 },
		{ 0.014, 1.194 },
		{ 0.04, 1.2 },
	},
	EdgeSide = 1.62,
	EdgeUp = 1.56,
	EdgeDown = 1.42,
	EdgeHeight = -0.05,
	MinSkirt = 0.25,
	PuffUp = 0.55,
	PuffDown = 0.75,
	Clear = 1.21,
	Rows = 9,
	Power = 1.15,
	Lumps = 0.018,
	Skirt = { { 1.035, -0.18 }, { 1.05, -0.42 } },
}

local LASHES = {
	Upper = {
		Count = 72,
		Range = { -0.95, 0.86 },
		Rows = { { 0.008, 1.157 }, { 0.016, 1.164 }, { 0.024, 1.168 } },
		Length = { 0.24, 0.14 },
		Center = -0.15,
		Forward = 0.92,
		Start = -0.22,
		Bend = 1.1,
		Splay = 0.45,
		Radius = 0.0075,
	},
	Lower = {
		Count = 36,
		Range = { -0.9, 0.68 },
		Rows = { { 0.008, 1.128 }, { 0.016, 1.134 } },
		Length = { 0.09, 0.05 },
		Center = -0.2,
		Forward = 0.85,
		Start = 0.2,
		Bend = 0.45,
		Splay = 0.35,
		Radius = 0.0055,
	},
	Segments = 5,
	Tip = 0.0012,
	Jitter = { 0.85, 1.12 },
}

type Mesh = {
	positions: { Vector3 },
	uvs: { Vector2 },
	slots: { { number } },
	weights: { { number } },
	tris: { { number } },
	bones: { string },
}

local function newMesh(bones: { string }): Mesh
	return { positions = {}, uvs = {}, slots = {}, weights = {}, tris = {}, bones = bones }
end

local function addVertex(mesh: Mesh, position: Vector3, uv: Vector2, slots: { number }?, weights: { number }?): number
	table.insert(mesh.positions, position)
	table.insert(mesh.uvs, uv)
	table.insert(mesh.slots, slots or { 1, 1, 1, 1 })
	table.insert(mesh.weights, weights or { 1, 0, 0, 0 })
	return #mesh.positions
end

local function addTri(mesh: Mesh, a: number, b: number, c: number)
	table.insert(mesh.tris, { a, b, c })
end

local function addFacing(mesh: Mesh, a: number, b: number, c: number, hint: Vector3)
	local p = mesh.positions
	local normal = (p[b] - p[a]):Cross(p[c] - p[a])
	if normal:Dot(hint) < 0 then
		addTri(mesh, a, c, b)
	else
		addTri(mesh, a, b, c)
	end
end

local function smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function hermite(h0: number, m0: number, h1: number, m1: number, u: number): number
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * h0 + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * h1 + (u3 - u2) * m1
end

local function direction(a: number, e: number): Vector3
	return Vector3.new(math.sin(a), math.cos(a) * math.sin(e), -math.cos(a) * math.cos(e))
end

local function lateralAxis(a: number, e: number): Vector3
	return Vector3.new(math.cos(a), -math.sin(a) * math.sin(e), math.sin(a) * math.cos(e))
end

local function rollAxis(e: number): Vector3
	return Vector3.new(0, math.cos(e), math.sin(e))
end

local function lateral(x: number): number
	return x * (if x >= 0 then FISSURE.Medial else FISSURE.Lateral)
end

local function seam(x: number): number
	local mid = (FISSURE.SeamMedial + FISSURE.SeamLateral) / 2
	local tilt = (FISSURE.SeamMedial - FISSURE.SeamLateral) / 2
	return mid + tilt * x + FISSURE.SeamCenter * (1 - x * x)
end

local function upperHeight(x: number): number
	local base = math.max(1 - x * x, 0)
	return FISSURE.Upper * base ^ (FISSURE.UpperExponent - FISSURE.UpperSkew * x) * (1 + FISSURE.UpperBias * x)
end

local function lowerHeight(x: number): number
	local base = math.max(1 - x * x, 0)
	return FISSURE.Lower * base ^ (FISSURE.LowerExponent - FISSURE.LowerSkew * x) * (1 + FISSURE.LowerBias * x)
end

local function lidWeight(a: number, upper: boolean): number
	local x = a / (if a >= 0 then FISSURE.Medial else FISSURE.Lateral)
	if math.abs(x) >= 1 then
		return 0
	end
	local w = if upper then upperHeight(x) / FISSURE.Upper else lowerHeight(x) / FISSURE.Lower
	return math.clamp(w, 0, 1)
end

local function ladder(w: number, upper: boolean): ({ number }, { number })
	local scaled = math.clamp(w, 0, 1) * STEPS
	local step = math.min(math.floor(scaled), STEPS - 1)
	local frac = scaled - step
	local offset = if upper then 1 else 1 + STEPS
	local low = if step == 0 then 1 else offset + step
	local high = offset + step + 1
	return { low, high, 1, 1 }, { 1 - frac, frac, 0, 0 }
end

local function ringPoint(t: number): (number, number, boolean, number)
	local x = math.cos(t)
	local upper = math.sin(t) >= 0
	local e = if upper then seam(x) + upperHeight(x) else seam(x) - lowerHeight(x)
	return lateral(x), e, upper, x
end

local function outerPoint(t: number): (number, number)
	local s = math.sin(t)
	local reach = if s >= 0 then RING.OuterUp else -RING.OuterDown
	return RING.OuterLateral * math.cos(t), RING.OuterSeam + reach * math.abs(s) ^ RING.OuterPower
end

local function outward(a: number, e: number, ta: number, te: number): (number, number)
	local da, de = ta - a, te - e
	local c = math.cos(a)
	local length = math.sqrt(da * da + c * c * de * de)
	if length < 1e-6 then
		return 0, 1
	end
	return da / length, de / length
end

local function upperShare(t: number): number
	return smoothstep(-0.3, 0.3, math.sin(t))
end

local function blendProfile(k: number, share: number): (number, number)
	local u, l = PROFILE.Upper[k], PROFILE.Lower[k]
	return u[1] * share + l[1] * (1 - share), u[2] * share + l[2] * (1 - share)
end

local function lidDetail(dist: number, share: number, taper: number): number
	local upperBulge = 0.014 * math.exp(-((dist - 0.11) / 0.07) ^ 2)
	local lowerBulge = 0.008 * math.exp(-((dist - 0.07) / 0.05) ^ 2)
	return taper * (share * upperBulge + (1 - share) * lowerBulge)
end

local function columnUv(points: { Vector3 }, origin: number, scale: number): { Vector2 }
	local anchor = points[origin]
	local psi = math.atan2(anchor.Y, anchor.X)
	local phi = math.acos(math.clamp(-anchor.Unit.Z, -1, 1))
	local cumulative = { 0 }
	for k = 2, #points do
		cumulative[k] = cumulative[k - 1] + (points[k] - points[k - 1]).Magnitude
	end
	local uvs = {}
	for k, _ in points do
		local distance = phi + cumulative[k] - cumulative[origin]
		uvs[k] = Vector2.new(0.5 + distance * math.cos(psi) * scale, 0.5 + distance * math.sin(psi) * scale)
	end
	return uvs
end

local function stitch(mesh: Mesh, grid: { { number } }, rows: number, probe: Vector3, probeRow: number)
	local p = mesh.positions
	local quarter = math.floor(COLUMNS / 4)
	local a, b, c = grid[quarter][probeRow], grid[quarter + 1][probeRow], grid[quarter + 1][probeRow + 1]
	local normal = (p[b] - p[a]):Cross(p[c] - p[a])
	local flip = normal:Dot(probe) < 0
	for i = 0, COLUMNS - 1 do
		local j = (i + 1) % COLUMNS
		for k = 1, rows - 1 do
			local v00, v10, v11, v01 = grid[i][k], grid[j][k], grid[j][k + 1], grid[i][k + 1]
			if flip then
				addTri(mesh, v00, v11, v10)
				addTri(mesh, v00, v01, v11)
			else
				addTri(mesh, v00, v10, v11)
				addTri(mesh, v00, v11, v01)
			end
		end
	end
end

local function addCaruncle(mesh: Mesh)
	local x = 1
	local a = lateral(x) - CARUNCLE.Inset
	local e = seam(x) + CARUNCLE.Drop
	local center = direction(a, e) * CARUNCLE.Height
	local radial = direction(a, e)
	local across = lateralAxis(a, e)
	local up = rollAxis(e)
	local radii = CARUNCLE.Radii
	local rings, segments = CARUNCLE.Rings, CARUNCLE.Segments
	local function at(theta: number, phi: number): Vector3
		local lump = 1 + 0.09 * math.sin(3 * phi + 0.7) * math.sin(theta) + 0.05 * math.sin(5 * phi + 2 * theta)
		local s = math.sin(theta)
		return center + (across * radii.X * s * math.cos(phi) + up * radii.Y * s * math.sin(phi)) * lump + radial * radii.Z * math.cos(theta)
	end
	local uv = Vector2.new(0.5, 0.5)
	local top = addVertex(mesh, at(0, 0), uv)
	local bottom = addVertex(mesh, at(math.pi, 0), uv)
	local grid = {}
	for r = 1, rings - 1 do
		grid[r] = {}
		for s = 0, segments - 1 do
			grid[r][s] = addVertex(mesh, at(math.pi * r / rings, TAU * s / segments), uv)
		end
	end
	local p = mesh.positions
	for s = 0, segments - 1 do
		local n = (s + 1) % segments
		addFacing(mesh, top, grid[1][s], grid[1][n], p[top] - center)
		addFacing(mesh, bottom, grid[rings - 1][n], grid[rings - 1][s], p[bottom] - center)
		for r = 1, rings - 2 do
			local a0, b0, c0, d0 = grid[r][s], grid[r][n], grid[r + 1][n], grid[r + 1][s]
			local mid = (p[a0] + p[c0]) / 2 - center
			addFacing(mesh, a0, b0, c0, mid)
			addFacing(mesh, a0, c0, d0, mid)
		end
	end
end

local function lidsMesh(): Mesh
	local mesh = newMesh(BONES)
	local profileCount = #PROFILE.Upper
	local rows = profileCount + RING.Rows
	local grid: { [number]: { number } } = {}
	for i = 0, COLUMNS - 1 do
		local t = TAU * i / COLUMNS
		local a0, e0, upper, x = ringPoint(t)
		local ta, te = outerPoint(t)
		local na, ne = outward(a0, e0, ta, te)
		local share = upperShare(t)
		local taper = math.sqrt(math.max(1 - x * x, 0))
		local coords = {}
		for k = 1, profileCount do
			local d, rho = blendProfile(k, share)
			table.insert(coords, { a0 + na * d, e0 + ne * d, rho })
		end
		local startD, startRho = blendProfile(profileCount, share)
		local startA, startE = a0 + na * startD, e0 + ne * startD
		local c = math.cos(startA)
		local span = math.sqrt((ta - startA) ^ 2 + c * c * (te - startE) ^ 2)
		for j = 1, RING.Rows do
			local s = (j / RING.Rows) ^ RING.Power
			local a = startA + (ta - startA) * s
			local e = startE + (te - startE) * s
			table.insert(coords, { a, e, startRho + lidDetail(startD + span * s, share, taper) })
		end
		local points = {}
		for k, coord in coords do
			points[k] = direction(coord[1], coord[2]) * coord[3]
		end
		local uvs = columnUv(points, PROFILE.Posterior, LID_UV_SCALE)
		grid[i] = {}
		for k, coord in coords do
			local slots, weights = ladder(lidWeight(coord[1], upper), upper)
			grid[i][k] = addVertex(mesh, points[k], uvs[k], slots, weights)
		end
	end
	local quarter = math.floor(COLUMNS / 4)
	stitch(mesh, grid, rows, mesh.positions[grid[quarter][rows - 2]], rows - 2)
	addCaruncle(mesh)
	return mesh
end

local function rotateToward(v: Vector3, target: Vector3, angle: number): Vector3
	local axis = v:Cross(target)
	if axis.Magnitude < 1e-6 then
		return v
	end
	return CFrame.fromAxisAngle(axis.Unit, angle):VectorToWorldSpace(v)
end

local function addLash(mesh: Mesh, spec: any, x: number, upper: boolean, row: number, rng: Random)
	local a0 = lateral(x)
	local e0 = if upper then seam(x) + upperHeight(x) else seam(x) - lowerHeight(x)
	local t = if upper then math.acos(x) else TAU - math.acos(x)
	local ta, te = outerPoint(t)
	local na, ne = outward(a0, e0, ta, te)
	local rowSpec = spec.Rows[row]
	local a = a0 + na * rowSpec[1]
	local e = e0 + ne * rowSpec[1]
	local radial = direction(a, e)
	local root = radial * (rowSpec[2] - 0.01)
	local away = (lateralAxis(a, e) * na + rollAxis(e) * ne * math.cos(a)).Unit
	local side = lateralAxis(a, e) * (if x >= 0 then 1 else -1)
	local slots, weights = ladder(lidWeight(a, upper), upper)
	local jitter = rng:NextNumber(LASHES.Jitter[1], LASHES.Jitter[2])
	local offset = x - spec.Center
	local length = (spec.Length[2] + spec.Length[1] * math.max(1 - offset * offset, 0.15)) * jitter
	local bend = spec.Bend * rng:NextNumber(0.85, 1.15)
	local v = (radial * spec.Forward + away * spec.Start + side * spec.Splay * x * x * math.abs(x)).Unit
	v = rotateToward(v, side, rng:NextNumber(-0.08, 0.08))
	local segments = LASHES.Segments
	local spine = { root }
	local tangents = { v }
	for s = 1, segments do
		v = rotateToward(v, away, bend / segments)
		spine[s + 1] = spine[s] + v * (length / segments)
		tangents[s + 1] = v
	end
	local uv = Vector2.new(0.5, 0.5)
	local ringsList = {}
	for s = 0, segments - 1 do
		local tangent = tangents[s + 1]
		local n1 = side - tangent * side:Dot(tangent)
		n1 = if n1.Magnitude > 1e-4 then n1.Unit else radial:Cross(tangent).Unit
		local n2 = tangent:Cross(n1)
		local radius = spec.Radius * (1 - s / segments) ^ 0.8 + LASHES.Tip
		local ring = {}
		for k = 0, 2 do
			local angle = TAU * k / 3
			ring[k] = addVertex(mesh, spine[s + 1] + (n1 * math.cos(angle) + n2 * math.sin(angle)) * radius, uv, slots, weights)
		end
		ringsList[s] = ring
	end
	local tip = addVertex(mesh, spine[segments + 1], uv, slots, weights)
	local p = mesh.positions
	for s = 0, segments - 2 do
		local center = (spine[s + 1] + spine[s + 2]) / 2
		for k = 0, 2 do
			local n = (k + 1) % 3
			local a1, b1, c1, d1 = ringsList[s][k], ringsList[s][n], ringsList[s + 1][n], ringsList[s + 1][k]
			local hint = (p[a1] + p[c1]) / 2 - center
			addFacing(mesh, a1, b1, c1, hint)
			addFacing(mesh, a1, c1, d1, hint)
		end
	end
	local last = ringsList[segments - 1]
	for k = 0, 2 do
		local n = (k + 1) % 3
		local hint = (p[last[k]] + p[last[n]]) / 2 - spine[segments]
		addFacing(mesh, last[k], last[n], tip, hint)
	end
end

local function lashesMesh(): Mesh
	local mesh = newMesh(BONES)
	local rng = Random.new(SEED + 2)
	for _, entry in { { LASHES.Upper, true }, { LASHES.Lower, false } } do
		local spec, upper = entry[1], entry[2]
		for i = 1, spec.Count do
			local f = (i - 0.5 + rng:NextNumber(-0.35, 0.35)) / spec.Count
			local x = spec.Range[1] + (spec.Range[2] - spec.Range[1]) * math.clamp(f, 0, 1)
			addLash(mesh, spec, x, upper, (i - 1) % #spec.Rows + 1, rng)
		end
	end
	return mesh
end

local function socketMesh(): Mesh
	local mesh = newMesh({})
	local lipCount = #SOCKET.UpperLip
	local rows = lipCount + SOCKET.Rows + #SOCKET.Skirt
	local grid: { [number]: { number } } = {}
	for i = 0, COLUMNS - 1 do
		local t = TAU * i / COLUMNS
		local a0, e0, _, x = ringPoint(t)
		local ta, te = outerPoint(t)
		local na, ne = outward(a0, e0, ta, te)
		local share = upperShare(t)
		local rimD = blendProfile(#PROFILE.Upper, share)
		local root = math.sqrt(math.max(1 - x * x, 0))
		local show = SOCKET.ShowCorner + (SOCKET.ShowUpper * share + SOCKET.ShowLower * (1 - share)) * root
		local lipA, lipE = a0 + na * (rimD + show), e0 + ne * (rimD + show)
		local points = {}
		for k, upperQ in SOCKET.UpperLip do
			local lowerQ = SOCKET.LowerLip[k]
			local d = upperQ[1] * share + lowerQ[1] * (1 - share)
			local rho = upperQ[2] * share + lowerQ[2] * (1 - share)
			table.insert(points, direction(lipA + na * d, lipE + ne * d) * rho)
		end
		local last = points[lipCount]
		local planar = Vector2.new(last.X, last.Y)
		local r6 = planar.Magnitude
		local heading = if r6 > 1e-4 then planar.Unit else Vector2.new(0, 1)
		local h6 = -last.Z - EMBED
		local psi = math.atan2(heading.Y, heading.X)
		local ry = if heading.Y >= 0 then SOCKET.EdgeUp else SOCKET.EdgeDown
		local edgeR = 1 / math.sqrt((math.cos(psi) / SOCKET.EdgeSide) ^ 2 + (math.sin(psi) / ry) ^ 2)
		edgeR = math.max(edgeR, r6 + SOCKET.MinSkirt)
		local edge = heading * edgeR
		local length = edgeR - r6
		local slope = math.clamp(-r6 / math.max(-last.Z, 0.12), -3.2, 0) * (SOCKET.PuffUp * share + SOCKET.PuffDown * (1 - share))
		for j = 1, SOCKET.Rows do
			local u = (j / SOCKET.Rows) ^ SOCKET.Power
			local q = planar + (edge - planar) * u
			local r = q.Magnitude
			local h = hermite(h6, length * slope, SOCKET.EdgeHeight, 0, u)
			if r < SOCKET.Clear then
				h = math.max(h, math.sqrt(SOCKET.Clear * SOCKET.Clear - r * r) - EMBED + 0.005)
			end
			h += SOCKET.Lumps * math.noise(q.X * 2.6, q.Y * 2.6, 3.7) * smoothstep(0.1, 0.3, u) * (1 - smoothstep(0.75, 1, u))
			table.insert(points, Vector3.new(q.X, q.Y, -(EMBED + h)))
		end
		for _, skirt in SOCKET.Skirt do
			local q = edge * skirt[1]
			table.insert(points, Vector3.new(q.X, q.Y, -(EMBED + skirt[2])))
		end
		local uvs = columnUv(points, 3, SOCKET_UV_SCALE)
		grid[i] = {}
		for k, point in points do
			grid[i][k] = addVertex(mesh, point, uvs[k])
		end
	end
	local probeRow = lipCount + 3
	stitch(mesh, grid, rows, Vector3.new(0, 0, -1), probeRow)
	return mesh
end

local function bounds(mesh: Mesh): (Vector3, Vector3)
	local minV = Vector3.one * math.huge
	local maxV = -Vector3.one * math.huge
	for _, p in mesh.positions do
		minV = minV:Min(p)
		maxV = maxV:Max(p)
	end
	return (minV + maxV) / 2, maxV - minV
end

local function toEditable(mesh: Mesh): EditableMesh
	local center = bounds(mesh)
	local editable = AssetService:CreateEditableMesh({ FixedSize = false })
	assert(editable, "EditableMesh creation failed")
	local boneIds = {}
	for index, name in mesh.bones do
		boneIds[index] = editable:AddBone({ Name = name, CFrame = CFrame.new(-center), Virtual = false })
	end
	local vertexIds = {}
	local uvIds = {}
	for index, p in mesh.positions do
		local id = editable:AddVertex(p - center)
		vertexIds[index] = id
		uvIds[index] = editable:AddUV(mesh.uvs[index])
		if #boneIds > 0 then
			local slots = mesh.slots[index]
			editable:SetVertexBones(id, { boneIds[slots[1]], boneIds[slots[2]], boneIds[slots[3]], boneIds[slots[4]] })
			editable:SetVertexBoneWeights(id, mesh.weights[index])
		end
	end
	for _, t in mesh.tris do
		local face = editable:AddTriangle(vertexIds[t[1]], vertexIds[t[2]], vertexIds[t[3]])
		editable:SetFaceUVs(face, { uvIds[t[1]], uvIds[t[2]], uvIds[t[3]] })
	end
	editable:RemoveUnused()
	return editable
end

local BUILDERS = { Lids = lidsMesh, Lashes = lashesMesh, Socket = socketMesh }
local ORDER = { "Socket", "Lids", "Lashes" }

type Template = { part: MeshPart, center: Vector3, bones: { string } }

local function makeTemplate(name: string, useUploaded: boolean): Template
	local mesh = BUILDERS[name]()
	local center = bounds(mesh)
	local content
	if useUploaded then
		assert(MESH_IDS[name] ~= "", "run upload first and set MESH_IDS." .. name)
		content = Content.fromUri("rbxassetid://" .. MESH_IDS[name])
	else
		content = Content.fromObject(toEditable(mesh))
	end
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	return { part = part, center = center, bones = mesh.bones }
end

local function makeSkin(): SurfaceAppearance
	local skin = Instance.new("SurfaceAppearance")
	skin.Name = SKIN_NAME
	skin.AlphaMode = Enum.AlphaMode.Overlay
	for key, uri in SKIN_MAPS do
		(skin :: any)[key] = Content.fromUri(uri)
	end
	return skin
end

local function findSkin(root: Instance): SurfaceAppearance?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("SurfaceAppearance") and descendant.Name == SKIN_NAME then
			return descendant
		end
	end
	return nil
end

local function jitterTint(color: Color3, rng: Random): Color3
	local f = 1 + rng:NextNumber(-TINT_JITTER, TINT_JITTER)
	return Color3.new(math.clamp(color.R * f, 0, 1), math.clamp(color.G * f, 0, 1), math.clamp(color.B * f, 0, 1))
end

type Look = { skin: SurfaceAppearance?, color: Color3, material: Enum.Material, reflectance: number }

local function placePart(template: Template, name: string, rest: CFrame, radius: number, parent: Instance, look: Look): MeshPart
	local part = template.part:Clone()
	part.Name = name
	part.Size = template.part.Size * radius
	part.CFrame = rest * CFrame.new(template.center * radius)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = look.material
	part.Reflectance = look.reflectance
	if look.skin then
		part.Color = Color3.new(1, 1, 1)
		local copy = look.skin:Clone()
		copy.Color = look.color
		copy.Parent = part
	else
		part.Color = look.color
	end
	for _, boneName in template.bones do
		local bone = Instance.new("Bone")
		bone.Name = boneName
		bone.Position = -template.center * radius
		bone.Parent = part
	end
	part.Parent = parent
	return part
end

local function upgradeEye(eye: Model, templates: { [string]: Template }, skin: SurfaceAppearance, rng: Random): boolean
	local ball = eye:FindFirstChild("Ball")
	if not ball or not ball:IsA("BasePart") then
		return false
	end
	local correction = eye:GetAttribute("Correction")
	local correctionFrame = if typeof(correction) == "CFrame" then correction else EYE_CORRECTION
	local radius = eye:GetAttribute("Radius")
	local r = if type(radius) == "number" then radius else ball.Size.X / 2
	local rest = ball.CFrame * correctionFrame:Inverse()
	if eye:GetAttribute("EyelidVersion") == nil then
		rest = rest * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-TILT_DEGREES, TILT_DEGREES)))
		ball.CFrame = rest * correctionFrame
	end
	for _, name in { "Socket", "UpperLid", "LowerLid", "Lids", "Lashes" } do
		local old = eye:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	placePart(templates.Socket, "Socket", rest, r, eye, {
		skin = skin,
		color = jitterTint(SOCKET_TINT, rng),
		material = Enum.Material.SmoothPlastic,
		reflectance = 0,
	})
	placePart(templates.Lids, "Lids", rest, r, eye, {
		color = jitterTint(LID_COLOR, rng),
		material = LID_MATERIAL,
		reflectance = LID_REFLECTANCE,
	})
	placePart(templates.Lashes, "Lashes", rest, r, eye, {
		color = LASH_COLOR,
		material = Enum.Material.SmoothPlastic,
		reflectance = 0,
	})
	eye:SetAttribute("EyelidVersion", VERSION)
	eye:SetAttribute("UpperLidDegrees", math.deg(FISSURE.Upper))
	eye:SetAttribute("LowerLidDegrees", math.deg(FISSURE.Lower))
	eye:SetAttribute("LidSteps", STEPS)
	return true
end

local function pose(root: Instance, closed: number, upperOffset: number?, lowerOffset: number?)
	local gu = upperOffset or 0
	local gl = lowerOffset or 0
	local upper = FISSURE.Upper * closed + gu * (1 - closed)
	local lower = FISSURE.Lower * closed ^ 1.6 + gl * (1 - closed)
	for _, bone in root:GetDescendants() do
		if bone:IsA("Bone") then
			local half, step = string.match(bone.Name, "^Lid([UL])(%d)$")
			if half then
				local f = tonumber(step) / STEPS
				bone.Transform = CFrame.Angles(if half == "U" then -upper * f else lower * f, 0, 0)
			end
		end
	end
end

local function previewEye(index: number, spec: { [string]: any }, origin: Vector3, parent: Instance, templates: { [string]: Template }, skin: SurfaceAppearance, rng: Random): Model
	local r = spec.r
	local normal = Vector3.zAxis
	local surface = origin + Vector3.new(spec.x, spec.y, 0)
	local base = CFrame.lookAt(surface - normal * r * EMBED, surface - normal * r * EMBED + normal, Vector3.yAxis)
	local model = Instance.new("Model")
	model.Name = ("Eye_%02d"):format(index)
	local ball = AssetService:CreateMeshPartAsync(Content.fromUri(EYE_MESH), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	ball.Name = "Ball"
	ball.TextureID = EYE_TEXTURE
	ball.Material = Enum.Material.SmoothPlastic
	ball.Anchored = true
	ball.CanCollide = false
	ball.CastShadow = false
	ball.Reflectance = 0.12
	ball.Size = ball.Size * (r * 2 / math.max(ball.Size.X, ball.Size.Y, ball.Size.Z))
	ball.CFrame = base * EYE_CORRECTION
	ball.Parent = model
	model.PrimaryPart = ball
	model:SetAttribute("Radius", r)
	model:SetAttribute("Correction", EYE_CORRECTION)
	model.Parent = parent
	upgradeEye(model, templates, skin, rng)
	local look = spec.look
	if look then
		local rest = ball.CFrame * EYE_CORRECTION:Inverse()
		ball.CFrame = rest * CFrame.Angles(look.Y, look.X, 0) * EYE_CORRECTION
	end
	pose(model, spec.closed or 0, spec.upper, spec.lower)
	return model
end

local DEFAULT_PREVIEW = {
	{ x = -10.5, y = 0, r = 2.6 },
	{ x = -3.5, y = 0, r = 2.6, closed = 0.5 },
	{ x = 3.5, y = 0, r = 2.6, closed = 1 },
	{ x = 10.5, y = 0, r = 2.6, upper = 0.3, lower = -0.08, look = Vector2.new(0, -0.35) },
	{ x = -7, y = 6.2, r = 1.4 },
	{ x = -2, y = 6.6, r = 0.9 },
	{ x = 2.5, y = 6.4, r = 1.6, closed = 0.25 },
	{ x = 8, y = 6.2, r = 1.2, upper = -0.1, look = Vector2.new(0.3, 0.2) },
}

local function stats(mesh: Mesh): { [string]: number }
	local _, size = bounds(mesh)
	return { vertices = #mesh.positions, triangles = #mesh.tris, bones = #mesh.bones, sizeX = size.X, sizeY = size.Y, sizeZ = size.Z }
end

local function eyesFolder(): Model?
	local room = Workspace:FindFirstChild(MODEL_NAME)
	local furnishings = room and room:FindFirstChild(FURNISHINGS_NAME)
	local eyes = furnishings and furnishings:FindFirstChild(EYES_NAME)
	return if eyes and eyes:IsA("Model") then eyes else nil
end

return function(mode: "plan" | "preview" | "pose" | "upload" | "apply" | "revert", options: { [string]: any }?): string
	local opts = options or {}
	local report: { [string]: any } = { mode = mode, version = VERSION }
	if mode == "plan" then
		for _, name in ORDER do
			report[name] = stats(BUILDERS[name]())
		end
		local eyes = eyesFolder()
		report.eyes = if eyes then #eyes:GetChildren() else 0
		report.meshIds = MESH_IDS
		return HttpService:JSONEncode(report)
	end
	if mode == "upload" then
		local results = {}
		for _, name in ORDER do
			if opts.only and opts.only ~= name then
				continue
			end
			local mesh = BUILDERS[name]()
			local editable = toEditable(mesh)
			local ok, result, assetId = pcall(function()
				return AssetService:CreateAssetAsync(editable, Enum.AssetType.Mesh, {
					CreatorId = game.CreatorId,
					CreatorType = if game.CreatorType == Enum.CreatorType.Group
						then Enum.AssetCreatorType.Group
						else Enum.AssetCreatorType.User,
					Name = "Saferoom_Eye" .. name .. "_V" .. VERSION,
					Description = "Eye " .. string.lower(name) .. " for the Flesh World saferoom wall eyes.",
				})
			end)
			editable:Destroy()
			results[name] = {
				ok = ok,
				result = tostring(result),
				assetId = if ok and result == Enum.CreateAssetResult.Success then tostring(assetId) else nil,
				triangles = #mesh.tris,
			}
		end
		report.results = results
		return HttpService:JSONEncode(report)
	end
	if mode == "pose" then
		local container = Workspace:FindFirstChild(PREVIEW_FOLDER)
		local preview = container and container:FindFirstChild(PREVIEW_NAME)
		local target = opts.target or preview
		assert(target, "nothing to pose")
		pose(target, opts.closed or 0, opts.upper, opts.lower)
		return HttpService:JSONEncode(report)
	end
	if mode == "preview" then
		local container = Workspace:FindFirstChild(PREVIEW_FOLDER)
		assert(container, "Workspace." .. PREVIEW_FOLDER .. " not found; load the recipe with lumen load_modules first")
		if opts.room then
			local source = Workspace:FindFirstChild(MODEL_NAME)
			assert(source and source:IsA("Model"), "Workspace." .. MODEL_NAME .. " not found")
			local previous = container:FindFirstChild(ROOM_PREVIEW_NAME)
			if previous then
				previous:Destroy()
			end
			local copy = source:Clone()
			copy.Name = ROOM_PREVIEW_NAME
			CollectionService:RemoveTag(copy, ROOM_TAG)
			copy:PivotTo(copy:GetPivot() + (opts.offset or ROOM_PREVIEW_OFFSET))
			copy.Parent = container
			local skin = findSkin(copy) or makeSkin()
			local templates = {}
			for _, name in ORDER do
				templates[name] = makeTemplate(name, opts.uploaded == true)
			end
			local rng = Random.new(SEED + 1)
			local eyes = copy:FindFirstChild(FURNISHINGS_NAME) and copy[FURNISHINGS_NAME]:FindFirstChild(EYES_NAME)
			local upgraded = 0
			for _, eye in if eyes then eyes:GetChildren() else {} do
				if eye:IsA("Model") and upgradeEye(eye, templates, skin, rng) then
					upgraded += 1
				end
			end
			report.parent = copy:GetFullName()
			report.upgraded = upgraded
			return HttpService:JSONEncode(report)
		end
		local old = container:FindFirstChild(PREVIEW_NAME)
		if old then
			old:Destroy()
		end
		local origin = opts.origin or PREVIEW_ORIGIN
		local root = Instance.new("Model")
		root.Name = PREVIEW_NAME
		local wall = Instance.new("Part")
		wall.Name = "Wall"
		wall.Anchored = true
		wall.Size = Vector3.new(34, 18, 2)
		wall.CFrame = CFrame.new(origin + Vector3.new(0, 3, -1))
		wall.Color = opts.wallColor or Color3.fromRGB(190, 118, 112)
		wall.Material = opts.wallMaterial or Enum.Material.Slate
		if opts.wallVariant then
			wall.MaterialVariant = opts.wallVariant
		end
		wall.Parent = root
		for index, offset in { Vector3.new(-9, 8, 14), Vector3.new(9, 4, 16), Vector3.new(0, -4, 12) } do
			local holder = Instance.new("Part")
			holder.Name = "Light" .. index
			holder.Anchored = true
			holder.Transparency = 1
			holder.CanCollide = false
			holder.Size = Vector3.one
			holder.CFrame = CFrame.new(origin + offset)
			local light = Instance.new("PointLight")
			light.Brightness = (if index == 1 then 2.4 else 1.2) * (opts.lightScale or 1)
			light.Range = 40
			light.Color = opts.lightColor or Color3.fromRGB(255, 226, 214)
			light.Parent = holder
			holder.Parent = root
		end
		local skin = opts.skin or makeSkin()
		local templates = {}
		for _, name in ORDER do
			templates[name] = makeTemplate(name, opts.uploaded == true)
		end
		local rng = Random.new(SEED)
		local eyes = Instance.new("Model")
		eyes.Name = EYES_NAME
		eyes.Parent = root
		for index, spec in opts.eyes or DEFAULT_PREVIEW do
			previewEye(index, spec, origin, eyes, templates, skin, rng)
		end
		root.Parent = container
		report.parent = root:GetFullName()
		report.origin = tostring(origin)
		return HttpService:JSONEncode(report)
	end
	if mode == "revert" then
		local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
		assert(backup, "ServerStorage." .. BACKUP_NAME .. " not found")
		local eyes = eyesFolder()
		assert(eyes, "Workspace.Saferoom.Furnishings.Eyes not found")
		local parent = eyes.Parent
		eyes:Destroy()
		local restored = backup:Clone()
		restored.Name = EYES_NAME
		restored.Parent = parent
		report.restored = #restored:GetChildren()
		return HttpService:JSONEncode(report)
	end
	assert(mode == "apply", "unknown mode " .. tostring(mode))
	for _, name in ORDER do
		assert(MESH_IDS[name] ~= "", "run upload first and set MESH_IDS." .. name)
	end
	local eyes = eyesFolder()
	assert(eyes, "Workspace.Saferoom.Furnishings.Eyes not found")
	if not ServerStorage:FindFirstChild(BACKUP_NAME) then
		local backup = eyes:Clone()
		backup.Name = BACKUP_NAME
		backup.Parent = ServerStorage
	end
	local room = Workspace:FindFirstChild(MODEL_NAME) :: Model
	local skin = findSkin(room) or makeSkin()
	local templates = {}
	for _, name in ORDER do
		templates[name] = makeTemplate(name, true)
	end
	local rng = Random.new(SEED + 1)
	local upgraded = 0
	for _, eye in eyes:GetChildren() do
		if eye:IsA("Model") and upgradeEye(eye, templates, skin, rng) then
			upgraded += 1
		end
	end
	report.upgraded = upgraded
	return HttpService:JSONEncode(report)
end
