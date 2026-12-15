local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BUILD_VERSION = 5
local LIGHTING_FORMAT = 4
local SEED = 20261215
local PLACE_ID = 90032095634630
local MODEL_NAME = "HorrorSchool"
local KIT_NAME = "HorrorSchoolKit"
local MATERIAL_FOLDER = "HorrorSchoolMaterials"
local BACKUP_NAME = "HorrorSchool_LightingBackup"
local LIGHT_TAG = "SchoolLight"
local OWNED = "HorrorSchool"
local ORIGIN = Vector3.new(400, 2.5, -200)
local YAW = 90
local ROT = CFrame.new(ORIGIN) * CFrame.Angles(0, math.rad(YAW), 0) * CFrame.new(-ORIGIN)

local CEIL = 18
local PARAPET = 22
local WALL = 1
local INSET = WALL / 2
local OUTER = 1.4
local FACE = OUTER - INSET
local GROUND = -2.1
local SILL = 2.6
local WAIN = 4.75
local BASE_H = 0.6
local DOOR_SCALE = 1.4
local DOOR_GAP_W = 6
local DOOR_GAP_H = 11.6
local FRAME_MARGIN = 0.3
local WINDOW_KIND = "Window_B_Tall"
local WINDOW_PITCH = 16
local BAY = 14

local MATERIALS = {
	Plaster = {
		Name = "HS_Plaster",
		Base = Enum.Material.Plaster,
		Color = "rbxassetid://10960894634",
		Normal = "rbxassetid://10960879839",
		Roughness = "rbxassetid://10960879369",
		StudsPerTile = 10,
		Organic = true,
	},
	WoodFloor = {
		Name = "HS_WoodFloor",
		Base = Enum.Material.WoodPlanks,
		Color = "rbxassetid://10966178956",
		Normal = "rbxassetid://8387480942",
		Roughness = "rbxassetid://8387481676",
		Metalness = "rbxassetid://8378675659",
		StudsPerTile = 8,
		Organic = false,
	},
}

local KIT_MATERIALS = {
	Brick = { Name = "HS_Brick", Source = "Brick 3" },
	Concrete = { Name = "HS_Concrete", Source = "ConcreteZ" },
}

local COLORS = {
	Brick = Color3.fromRGB(168, 108, 92),
	Trim = Color3.fromRGB(176, 172, 164),
	DoorStain = Color3.fromRGB(104, 80, 70),
	Road = Color3.fromRGB(212, 212, 218),
	Walk = Color3.fromRGB(196, 196, 202),
	Curb = Color3.fromRGB(150, 150, 156),
	Plaster = Color3.fromRGB(184, 174, 150),
	HallPlaster = Color3.fromRGB(170, 166, 144),
	Ceiling = Color3.fromRGB(178, 172, 158),
	Floor = Color3.fromRGB(122, 92, 68),
	HallFloor = Color3.fromRGB(104, 80, 62),
	Roof = Color3.fromRGB(36, 34, 34),
	Lath = Color3.fromRGB(96, 74, 52),
	Base = Color3.fromRGB(64, 46, 34),
	Glass = Color3.fromRGB(150, 160, 166),
	Paper = Color3.fromRGB(224, 220, 206),
	Ink = Color3.fromRGB(38, 34, 32),
	Plaque = Color3.fromRGB(34, 34, 36),
	Engrave = Color3.fromRGB(226, 216, 196),
	Pole = Color3.fromRGB(150, 152, 156),
	Bulb = Color3.fromRGB(255, 206, 156),
	DeadBulb = Color3.fromRGB(70, 66, 60),
	RedBulb = Color3.fromRGB(255, 52, 44),
	SignBox = Color3.fromRGB(26, 24, 24),
	ExitText = Color3.fromRGB(255, 46, 40),
}

local LIGHTS = {
	Bulb = { Color = Color3.fromRGB(255, 186, 126), Brightness = 1.15, Range = 26 },
	Emergency = { Color = Color3.fromRGB(255, 34, 30), Brightness = 0.9, Range = 22 },
	Exit = { Color = Color3.fromRGB(255, 40, 34), Brightness = 0.7, Range = 11 },
	Desk = { Color = Color3.fromRGB(255, 176, 108), Brightness = 1.3, Range = 14 },
	Porch = { Color = Color3.fromRGB(255, 186, 120), Brightness = 0.9, Range = 22 },
	Street = { Brightness = 1.4, Range = 42 },
	Fill = { Color = Color3.fromRGB(176, 118, 156), Brightness = 0.6, Range = 80, Angle = 70 },
	Moon = { Color = Color3.fromRGB(255, 118, 128), Brightness = 0.55, Range = 26, Angle = 110 },
	MoonShaft = { Color = Color3.fromRGB(255, 120, 130), Brightness = 2.2, Range = 48, Angle = 26 },
}

local GRASS_COLORS = {
	Grass = Color3.fromRGB(0, 88, 0),
	LeafyGrass = Color3.fromRGB(107, 132, 110),
}

local LIGHTING_PROPS = {
	ClockTime = 23.75,
	GeographicLatitude = -49,
	Brightness = 0.5,
	Ambient = Color3.fromRGB(38, 26, 34),
	OutdoorAmbient = Color3.fromRGB(160, 110, 140),
	ColorShift_Top = Color3.fromRGB(255, 60, 70),
	ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 0,
	ExposureCompensation = -0.4,
	ShadowSoftness = 0.2,
	GlobalShadows = true,
	FogStart = 0,
	FogEnd = 100000,
}

local EFFECT_CLASSES = { "Sky", "Atmosphere", "Clouds", "PostEffect" }

local FACING = { Panel10 = -90, Panel5 = -90, PanelSM = -90, Bench = -90, PorchLamp = -90 }
local STRIP = { ClickTrigger = true, Seat = true, Candle_Tall_A = true, Furniture_Kitchen_Chair_Cushion = true }
local DECOR = {
	PuddleL = true,
	PuddleM = true,
	PuddleS = true,
	DirtL = true,
	DirtS = true,
	LeavesL = true,
	LeavesS = true,
	CobwebA = true,
	CobwebB = true,
	CobwebC = true,
	Paper = true,
	PaperStack = true,
	Book1 = true,
	Book2 = true,
	Book3 = true,
	BookOpen = true,
	Poster1 = true,
	Poster2 = true,
	Poster3 = true,
	IvyA = true,
	IvyB = true,
	IvyC = true,
	Weed1 = true,
	Weed2 = true,
	Grass1 = true,
	Grass2 = true,
	Clover = true,
	CeilingLight = true,
	CorkBoard = true,
	ChalkBoard = true,
	Frame = true,
}
local FLAT = { PuddleL = true, PuddleM = true, PuddleS = true, DirtL = true, DirtS = true, LeavesL = true, LeavesS = true, Clover = true }

type Spec = { [string]: any }

local RECTS: { Spec } = {
	{ Id = "Lobby", Kind = "Lobby", Hall = true, x0 = 0, x1 = 40, z0 = -18, z1 = 18, Lights = { "Flicker", "Dead" }, Windows = { W = { -13, 13 } } },
	{ Id = "FrontHall", Kind = "Corridor", Hall = true, x0 = 40, x1 = 64, z0 = -138, z1 = 138, Shadows = { 5, 14 }, Holes = { { 58, 33, 4.5, 6 }, { 46, -79, 4.5, 5 } } },
	{ Id = "NorthHall", Kind = "Corridor", Hall = true, x0 = 40, x1 = 220, z0 = 138, z1 = 162, Shadows = { 7 }, Holes = { { 124.5, 156, 5, 4.5 } } },
	{ Id = "SouthHall", Kind = "Corridor", Hall = true, x0 = 40, x1 = 220, z0 = -162, z1 = -138, Shadows = {}, Holes = { { 94.5, -144, 5, 4.5 } } },
	{ Id = "101", Kind = "Office", Label = "OFFICE", x0 = 0, x1 = 40, z0 = 18, z1 = 78, Door = { "S", 30 }, Lights = { "Dead", "Dead" } },
	{ Id = "102", Kind = "Class", x0 = 0, x1 = 40, z0 = 78, z1 = 138, Door = { "E", 88 }, Board = "S", Style = "Lesson", Text = "QUIZ FRIDAY", Lights = { "OnShadow", "Dead" } },
	{ Id = "103", Kind = "Class", x0 = 0, x1 = 40, z0 = -78, z1 = -18, Door = { "E", -68 }, Board = "S", Style = "Turned", Text = "WHO IS STILL HERE?", Lights = { "Dead", "Flicker" } },
	{ Id = "104", Kind = "Class", x0 = 0, x1 = 40, z0 = -138, z1 = -78, Door = { "E", -88 }, Board = "N", Style = "Wrecked", Text = "DON'T LET IT SEE YOU", Lights = { "Dead", "Dead" }, Holes = { { 12, -100, 5, 6 } } },
	{ Id = "105", Kind = "Class", x0 = 64, x1 = 104, z0 = 38, z1 = 98, Door = { "W", 88 }, Board = "N", Style = "Stacked", Text = "228", Lights = { "Dead", "On" } },
	{ Id = "Library", Kind = "Library", Label = "LIBRARY", x0 = 64, x1 = 104, z0 = -38, z1 = 38, Door = { "W", 0 }, Lights = { "Dead", "Flicker", "Dead" }, Windows = { E = { -28, -16, 16, 28 } } },
	{ Id = "106", Kind = "Class", x0 = 64, x1 = 104, z0 = -98, z1 = -38, Door = { "W", -88 }, Board = "S", Style = "Circle", Text = "IT KNOWS YOUR NAME", Lights = { "Flicker", "Dead" } },
	{ Id = "201", Kind = "Class", x0 = 40, x1 = 100, z0 = 162, z1 = 202, Door = { "S", 90 }, Board = "E", Style = "Lesson", Text = "STAY IN YOUR SEATS", Lights = { "On", "Dead" } },
	{ Id = "202", Kind = "Class", x0 = 100, x1 = 160, z0 = 162, z1 = 202, Door = { "S", 150 }, Board = "E", Style = "Pile", Text = "DON'T TURN AROUND", Lights = { "Dead", "Dead" } },
	{ Id = "203", Kind = "Class", x0 = 160, x1 = 220, z0 = 162, z1 = 202, Door = { "S", 170 }, Board = "W", Style = "Wrecked", Text = "THE BELL NEVER RANG", Lights = { "Dead", "Flicker" }, Holes = { { 196, 174, 6, 5 } } },
	{ Id = "204", Kind = "Class", x0 = 64, x1 = 124, z0 = 98, z1 = 138, Door = { "N", 114 }, Board = "E", Style = "Turned", Text = "COUNT THE DOORS", Lights = { "Dead", "Dead" } },
	{ Id = "205", Kind = "Class", x0 = 124, x1 = 184, z0 = 98, z1 = 138, Door = { "N", 174 }, Board = "E", Style = "Stacked", Text = "HOMEWORK: HIDE", Lights = { "Flicker", "Dead" } },
	{ Id = "206", Kind = "Storage", Label = "STORAGE", x0 = 184, x1 = 220, z0 = 98, z1 = 138, Door = { "N", 196 }, Lights = { "Dead" } },
	{ Id = "207", Kind = "Class", x0 = 40, x1 = 100, z0 = -202, z1 = -162, Door = { "N", 90 }, Board = "E", Style = "Circle", Text = "WE ARE STILL HERE", Lights = { "Dead", "Dead" } },
	{ Id = "208", Kind = "Class", x0 = 100, x1 = 160, z0 = -202, z1 = -162, Door = { "N", 150 }, Board = "E", Style = "Lesson", Text = "SPELLING TEST", Lights = { "Dead", "On" } },
	{ Id = "209", Kind = "Class", x0 = 160, x1 = 220, z0 = -202, z1 = -162, Door = { "N", 170 }, Board = "W", Style = "Pile", Text = "LET US OUT", Lights = { "Dead", "Dead" } },
	{ Id = "210", Kind = "Class", x0 = 64, x1 = 124, z0 = -138, z1 = -98, Door = { "S", 114 }, Board = "E", Style = "Wrecked", Text = "NO RUNNING IN THE HALLS", Lights = { "Flicker", "Dead" }, Holes = { { 100, -110, 6, 5 } } },
	{ Id = "211", Kind = "Class", x0 = 124, x1 = 184, z0 = -138, z1 = -98, Door = { "S", 174 }, Board = "E", Style = "Turned", Text = "WHERE DID EVERYONE GO?", Lights = { "Dead", "Dead" } },
	{ Id = "212", Kind = "Lounge", Label = "LOUNGE", x0 = 184, x1 = 220, z0 = -138, z1 = -98, Door = { "S", 196 }, Lights = { "Flicker" } },
}

local EXITS: { { any } } = {
	{ "Front", "Lobby", "W", 0 },
	{ "Exit", "NorthHall", "W", 150 },
	{ "Exit", "NorthHall", "E", 150 },
	{ "Exit", "SouthHall", "W", -150 },
	{ "Exit", "SouthHall", "E", -150 },
	{ "Yard", "Library", "E", 0 },
}

local MOON_SHAFTS = { "Library", "105", "106" }

local NOTES = {
	"MISSING\nHAVE YOU\nSEEN HER?",
	"DO NOT\nSTAY\nAFTER DARK",
	"MISSING\nLAST SEEN\nROOM 104",
	"MISSING\nCALL 228",
	"FIELD TRIP\nCANCELLED",
	"MISSING\nHAVE YOU\nSEEN HIM?",
	"LOCKDOWN\nDRILL\nFRIDAY",
	"THE NURSE\nIS NOT\nIN TODAY",
	"BAKE SALE\nROOM 205",
	"MISSING\nGRADE 3",
	"DO NOT\nUSE THE\nNORTH HALL",
	"LOST CAT\nPLEASE\nCALL",
}

local SMALL = { CanCollide = false, CanTouch = false, CastShadow = false }
local GHOST = { CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 1 }

type Rect = { u0: number, u1: number, v0: number, v1: number }
type Opening = { axis: string, fixed: number, u: number, kind: string, rect: Spec, side: string, gap: Rect }
type WindowSpec = { axis: string, fixed: number, u: number, side: string, rect: Spec, state: string }
type Frame = { origin: Vector3, into: Vector3, across: Vector3, depth: number, half: number, s: number, doorU: number, board: string, back: string, doorSide: string, otherSide: string }
local rng = Random.new(SEED)
local counts = { Parts = 0, Meshes = 0, Lights = 0, Shadows = 0 }
local kit: Folder
local windowSize = Vector3.zero

local function P(x: number, y: number, z: number): Vector3
	return ORIGIN + Vector3.new(x, y, z)
end

local function rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

local function chance(p: number): boolean
	return rng:NextNumber() < p
end

local function ensureMaterials(): Folder
	local folder = MaterialService:FindFirstChild(MATERIAL_FOLDER)
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = MATERIAL_FOLDER
	folder.Parent = MaterialService
	for _, spec in MATERIALS do
		local item = Instance.new("MaterialVariant")
		item.Name = spec.Name
		item.BaseMaterial = spec.Base
		item.ColorMap = spec.Color
		item.NormalMap = spec.Normal
		item.RoughnessMap = spec.Roughness
		item.MetalnessMap = (spec :: any).Metalness or ""
		item.StudsPerTile = spec.StudsPerTile
		item.MaterialPattern = if spec.Organic then Enum.MaterialPattern.Organic else Enum.MaterialPattern.Regular
		item.Parent = folder
	end
	local source = kit:FindFirstChild("Materials")
	for _, spec in KIT_MATERIALS do
		local template = source and source:FindFirstChild(spec.Source)
		assert(template and template:IsA("MaterialVariant"), "Missing kit material " .. spec.Source)
		local item = template:Clone()
		item.Name = spec.Name
		item.Parent = folder
	end
	return folder :: Folder
end

local function materialOf(key: string): (Enum.Material, string)
	local spec = MATERIALS[key]
	if spec then
		return spec.Base, spec.Name
	end
	local kitSpec = KIT_MATERIALS[key]
	local source = kit:FindFirstChild("Materials") :: Instance
	local variant = source:FindFirstChild(kitSpec.Source) :: MaterialVariant
	return variant.BaseMaterial, kitSpec.Name
end

local function block(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: any, extra: { [string]: any }?, shape: Enum.PartType?): BasePart
	local part = Instance.new("Part")
	if shape then
		part.Shape = shape
	end
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if typeof(material) == "EnumItem" then
		part.Material = material :: Enum.Material
	else
		local base, variant = materialOf(material)
		part.Material = base
		part.MaterialVariant = variant
	end
	if extra then
		for key, value in extra do
			(part :: any)[key] = value
		end
	end
	part.Parent = parent
	counts.Parts += 1
	return part
end

local function group(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

local function addLight(className: string, host: BasePart, spec: { [string]: any }, shadows: boolean, face: Enum.NormalId?, scale: number?): Light
	local light = Instance.new(className) :: any
	light.Color = spec.Color
	light.Brightness = spec.Brightness * (scale or 1)
	light.Range = spec.Range
	if className ~= "PointLight" then
		light.Angle = spec.Angle or 90
		light.Face = face or Enum.NormalId.Front
	end
	light.Shadows = shadows
	light.Parent = host
	counts.Lights += 1
	if shadows then
		counts.Shadows += 1
	end
	return light
end

local function tagLight(host: Instance, state: string)
	host:SetAttribute(LIGHT_TAG, state)
	CollectionService:AddTag(host, LIGHT_TAG)
end

local function surfaceGui(part: BasePart, face: Enum.NormalId, pixelsPerStud: number, lightInfluence: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = lightInfluence
	gui.Parent = part
	return gui
end

local function label(parent: Instance, value: string, font: Font, color: Color3, transparency: number?): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Size = UDim2.fromScale(1, 1)
	item.FontFace = font
	item.TextScaled = true
	item.TextWrapped = true
	item.Text = value
	item.TextColor3 = color
	item.TextTransparency = transparency or 0
	item.Parent = parent
	return item
end

local function pad(parent: Instance, x: number, y: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(x, 0)
	padding.PaddingRight = UDim.new(x, 0)
	padding.PaddingTop = UDim.new(y, 0)
	padding.PaddingBottom = UDim.new(y, 0)
	padding.Parent = parent
end

local FONTS = {
	Serif = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold),
	Chalk = Font.new("rbxasset://fonts/families/IndieFlower.json"),
	Print = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
}

local function subtract(uFrom: number, uTo: number, vFrom: number, vTo: number, holes: { Rect }): { Rect }
	local cuts = { uFrom, uTo }
	for _, hole in holes do
		if hole.u1 > uFrom and hole.u0 < uTo then
			table.insert(cuts, math.clamp(hole.u0, uFrom, uTo))
			table.insert(cuts, math.clamp(hole.u1, uFrom, uTo))
		end
	end
	table.sort(cuts)
	local result = {}
	local open = {}
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		if b - a > 0.001 then
			local mid = (a + b) / 2
			local blocked = {}
			for _, hole in holes do
				if hole.u0 < mid and hole.u1 > mid and hole.v1 > vFrom and hole.v0 < vTo then
					table.insert(blocked, { math.max(hole.v0, vFrom), math.min(hole.v1, vTo) })
				end
			end
			table.sort(blocked, function(p, q)
				return p[1] < q[1]
			end)
			local v = vFrom
			local spans = {}
			for _, span in blocked do
				if span[1] > v + 0.001 then
					table.insert(spans, { v, span[1] })
				end
				v = math.max(v, span[2])
			end
			if vTo > v + 0.001 then
				table.insert(spans, { v, vTo })
			end
			for _, span in spans do
				local key = string.format("%.3f_%.3f", span[1], span[2])
				local rect = open[key]
				if rect and math.abs(rect.u1 - a) < 0.001 then
					rect.u1 = b
				else
					rect = { u0 = a, u1 = b, v0 = span[1], v1 = span[2] }
					open[key] = rect
					table.insert(result, rect)
				end
			end
		end
	end
	return result
end

local function wall(parent: Instance, name: string, axis: string, fixed: number, from: number, to: number, vFrom: number, vTo: number, thickness: number, openings: { Rect }, color: Color3, material: any)
	for _, r in subtract(from, to, vFrom, vTo, openings) do
		local du, dv = r.u1 - r.u0, r.v1 - r.v0
		local cu, cv = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
		local size = if axis == "X" then Vector3.new(du, dv, thickness) else Vector3.new(thickness, dv, du)
		local position = if axis == "X" then P(cu, cv, fixed) else P(fixed, cv, cu)
		block(parent, name, size, CFrame.new(position), color, material)
	end
end

local function strip(parent: Instance, name: string, axis: string, fixed: number, from: number, to: number, vFrom: number, vTo: number, thickness: number, openings: { Rect }, color: Color3, material: any)
	for _, r in subtract(from, to, vFrom, vTo, openings) do
		if r.v1 - r.v0 >= (vTo - vFrom) - 0.001 and r.u1 - r.u0 > 0.05 then
			local du, dv = r.u1 - r.u0, r.v1 - r.v0
			local cu, cv = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
			local size = if axis == "X" then Vector3.new(du, dv, thickness) else Vector3.new(thickness, dv, du)
			local position = if axis == "X" then P(cu, cv, fixed) else P(fixed, cv, cu)
			block(parent, name, size, CFrame.new(position), color, material, SMALL)
		end
	end
end

local function slab(parent: Instance, name: string, x0: number, x1: number, z0: number, z1: number, y: number, thickness: number, holes: { Rect }, color: Color3, material: any)
	for _, r in subtract(x0, x1, z0, z1, holes) do
		block(parent, name, Vector3.new(r.u1 - r.u0, thickness, r.v1 - r.v0), CFrame.new(P((r.u0 + r.u1) / 2, y, (r.v0 + r.v1) / 2)), color, material)
	end
end

local function bounds(item: Instance): (CFrame, Vector3)
	if item:IsA("Model") then
		return item:GetBoundingBox()
	end
	local part = item :: BasePart
	return part.CFrame, part.Size
end

local function extent(fix: CFrame, size: Vector3): Vector3
	local function along(axis: Vector3): number
		return math.abs(axis.X) * size.X + math.abs(axis.Y) * size.Y + math.abs(axis.Z) * size.Z
	end
	return Vector3.new(along(fix.RightVector), along(fix.UpVector), along(fix.LookVector))
end

local function partsOf(item: Instance): { BasePart }
	local list = {}
	if item:IsA("BasePart") then
		table.insert(list, item)
	end
	for _, d in item:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function corners(item: Instance): { Vector3 }
	local list = {}
	for _, part in partsOf(item) do
		local half = part.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					table.insert(list, part.CFrame * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))
				end
			end
		end
	end
	return list
end

local function moveBy(item: Instance, transform: CFrame)
	if item:IsA("Model") then
		item:PivotTo(transform * item:GetPivot())
	else
		local part = item :: BasePart
		part.CFrame = transform * part.CFrame
	end
end

local function settle(item: Instance, floorY: number)
	local lowest = math.huge
	for _, corner in corners(item) do
		lowest = math.min(lowest, corner.Y)
	end
	moveBy(item, CFrame.new(0, floorY - lowest, 0))
end

local function template(name: string): Instance
	local found = kit:FindFirstChild(name, true)
	assert(found and (found:IsA("Model") or found:IsA("BasePart")), "Missing kit item " .. name)
	return found
end

local function prepare(item: Instance, name: string)
	for _, d in item:GetDescendants() do
		if d.Parent and (d:IsA("Seat") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("LuaSourceContainer") or (d:IsA("BasePart") and STRIP[d.Name])) then
			d:Destroy()
		end
	end
	for _, part in partsOf(item) do
		part.Anchored = true
		part.CanTouch = false
		if DECOR[name] then
			part.CanCollide = false
		end
		if FLAT[name] then
			part.CastShadow = false
		end
		counts.Meshes += 1
	end
end

local ANCHORS: { [string]: (Vector3) -> Vector3 } = {
	Center = function(_: Vector3): Vector3
		return Vector3.zero
	end,
	Floor = function(e: Vector3): Vector3
		return Vector3.new(0, -e.Y / 2, 0)
	end,
	Top = function(e: Vector3): Vector3
		return Vector3.new(0, e.Y / 2, 0)
	end,
	Wall = function(e: Vector3): Vector3
		return Vector3.new(0, 0, e.Z / 2)
	end,
	WallBottom = function(e: Vector3): Vector3
		return Vector3.new(0, -e.Y / 2, e.Z / 2)
	end,
}

type PlaceOptions = { Scale: number?, Size: Vector3?, Ref: string? }

local function place(parent: Instance, name: string, target: CFrame, anchor: string, options: PlaceOptions?): Instance
	local source = template(name)
	local opts = options or {}
	local item: Instance
	if opts.Size then
		local part = if source:IsA("BasePart") then source else source:FindFirstChildWhichIsA("BasePart", true)
		assert(part, "Kit item " .. name .. " has no part to stretch")
		item = part:Clone();
		(item :: BasePart).Size = opts.Size
	else
		item = source:Clone()
	end
	item.Name = name
	prepare(item, name)
	if opts.Scale and opts.Scale ~= 1 then
		if item:IsA("Model") then
			item:ScaleTo(item:GetScale() * opts.Scale)
		else
			(item :: BasePart).Size *= opts.Scale
		end
	end
	local ref = if opts.Ref then item:FindFirstChild(opts.Ref, true) else item
	assert(ref, "Kit item " .. name .. " has no " .. tostring(opts.Ref))
	local cf, size = bounds(ref :: Instance)
	local fix = CFrame.Angles(0, math.rad(FACING[name] or 0), 0)
	local frame = cf * fix
	local offset = ANCHORS[anchor](extent(fix, size))
	moveBy(item, target * CFrame.new(-offset) * frame:Inverse())
	item.Parent = parent
	return item
end

local function facingAt(position: Vector3, facing: Vector3, yaw: number?): CFrame
	local flat = Vector3.new(facing.X, 0, facing.Z).Unit
	return CFrame.lookAt(position, position + flat) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

local function scatter(parent: Instance, names: { string }, count: number, x0: number, x1: number, z0: number, z1: number, y: number)
	for _ = 1, count do
		local name = names[rng:NextInteger(1, #names)]
		local item = place(parent, name, CFrame.new(P(rand(x0, x1), y, rand(z0, z1))) * CFrame.Angles(0, rand(0, math.pi * 2), 0), "Floor")
		if string.match(name, "^Book%d") then
			local cf = bounds(item)
			moveBy(item, cf * CFrame.Angles(math.pi / 2, 0, 0) * cf:Inverse())
			settle(item, P(0, y, 0).Y)
		end
	end
end

local function windowRect(u: number): Rect
	return { u0 = u - windowSize.X / 2 + FRAME_MARGIN, u1 = u + windowSize.X / 2 - FRAME_MARGIN, v0 = SILL + FRAME_MARGIN, v1 = SILL + windowSize.Y - FRAME_MARGIN }
end

local function doorRect(u: number): Rect
	return { u0 = u - DOOR_GAP_W / 2, u1 = u + DOOR_GAP_W / 2, v0 = 0, v1 = DOOR_GAP_H }
end

local function frontRect(): Rect
	local _, size = bounds(template("FrontDoor"))
	return { u0 = -size.X / 2 + FRAME_MARGIN, u1 = size.X / 2 - FRAME_MARGIN, v0 = 0, v1 = size.Y - FRAME_MARGIN }
end

local function clock(parent: Instance, cframe: CFrame)
	local part = block(parent, "Clock", Vector3.new(0.3, 2.4, 2.4), cframe, Color3.fromRGB(30, 28, 26), Enum.Material.Wood, SMALL, Enum.PartType.Cylinder)
	local gui = surfaceGui(part, Enum.NormalId.Right, 60, 1)
	local faceFrame = Instance.new("Frame")
	faceFrame.Size = UDim2.fromScale(0.84, 0.84)
	faceFrame.Position = UDim2.fromScale(0.08, 0.08)
	faceFrame.BackgroundColor3 = Color3.fromRGB(214, 206, 184)
	faceFrame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = faceFrame
	for _, hand in { { 0.26, 0.05, 102 }, { 0.38, 0.035, 214 } } do
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(1, 1)
		holder.Rotation = hand[3]
		holder.Parent = faceFrame
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(hand[2], hand[1])
		bar.Parent = holder
	end
end

local function dust(parent: Instance, center: Vector3, size: Vector3, rate: number)
	local host = block(parent, "Dust", size, CFrame.new(center), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(230, 220, 210))
	emitter.LightInfluence = 1
	emitter.LightEmission = 0
	emitter.Size = NumberSequence.new(0.05)
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(10, 16)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(0.05, 0.25)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Acceleration = Vector3.new(0, -0.01, 0)
	emitter.Parent = host
end

local function lamp(parent: Instance, position: Vector3, state: string)
	local item = place(parent, "CeilingLight", CFrame.new(position), "Top")
	local bulb = item:FindFirstChild("Bulb", true) :: BasePart?
	local spec = if state == "Emergency" then LIGHTS.Emergency else LIGHTS.Bulb
	local lit = state ~= "Dead"
	for _, light in item:GetDescendants() do
		if light:IsA("Light") then
			local target = light :: any
			target.Color = spec.Color
			target.Brightness = spec.Brightness * (if state == "Flicker" then 0.4 else 1)
			target.Range = spec.Range
			target.Shadows = state == "OnShadow"
			target.Enabled = lit
			if lit then
				counts.Lights += 1
				if state == "OnShadow" then
					counts.Shadows += 1
				end
			end
		end
	end
	if bulb then
		bulb.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		bulb.Color = if not lit then COLORS.DeadBulb elseif state == "Emergency" then COLORS.RedBulb else COLORS.Bulb
		tagLight(bulb, state)
	end
end

local function wainscot(parent: Instance, axis: string, fixed: number, from: number, to: number, facing: Vector3, gaps: { Rect })
	for _, r in subtract(from, to, 0, 1, gaps) do
		local length = r.u1 - r.u0
		if length >= 0.6 then
			local count = math.max(1, math.round(length / 10))
			local piece = length / count
			local name = if piece >= 7.5 then "Panel10" elseif piece >= 3.75 then "Panel5" else "PanelSM"
			for k = 0, count - 1 do
				local u = r.u0 + (k + 0.5) * piece
				local position = if axis == "X" then P(u, 0, fixed) else P(fixed, 0, u)
				place(parent, name, CFrame.lookAt(position, position + facing), "WallBottom", { Size = Vector3.new(0.56, WAIN, piece) })
			end
		end
	end
end

local function baseboard(parent: Instance, axis: string, fixed: number, from: number, to: number, facing: Vector3, gaps: { Rect })
	strip(parent, "Baseboard", axis, fixed + (if axis == "X" then facing.Z else facing.X) * 0.12, from, to, 0, BASE_H, 0.24, gaps, COLORS.Base, Enum.Material.Wood)
end

local function window(parent: Instance, center: Vector3, inward: Vector3, state: string, moon: number)
	local item = place(parent, WINDOW_KIND, CFrame.lookAt(center, center + inward), "Center")
	for _, part in partsOf(item) do
		if part.Name == "Window_C_Glass" then
			part.Material = Enum.Material.Glass
			part.Color = COLORS.Glass
			part.CastShadow = false
			if state == "Broken" then
				part.Transparency = 1
				part.CanCollide = false
				part.CanQuery = false
				local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
				if appearance then
					appearance:Destroy()
				end
			else
				part.Transparency = 0.6
			end
		end
	end
	local across = inward:Cross(Vector3.yAxis)
	local glow = block(parent, "MoonSpill", Vector3.new(windowSize.X - 1, windowSize.Y - 1, 0.1), CFrame.lookAt(center + inward * 0.9, center + inward * 2), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
	addLight("SurfaceLight", glow, LIGHTS.Moon, false, Enum.NormalId.Front, moon * (if state == "Boarded" then 0.35 else 1))
	local floorY = ORIGIN.Y
	if state == "Broken" then
		for _, side in { -1, 1 } do
			local base = center - Vector3.new(0, windowSize.Y / 2 - 1.2, 0) + across * side * rand(1.2, 3)
			local shard = Instance.new("WedgePart")
			shard.Name = "Shard"
			shard.Anchored = true
			shard.Size = Vector3.new(0.08, rand(1, 1.8), rand(1.2, 2.2))
			shard.CFrame = CFrame.lookAt(base, base + inward) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(if side > 0 then 0 else 180), 0, 0)
			shard.Color = COLORS.Glass
			shard.Material = Enum.Material.Glass
			shard.Transparency = 0.5
			shard.CastShadow = false
			shard.CanCollide = false
			shard.Parent = parent
			counts.Parts += 1
		end
		if center.Y - floorY < 20 then
			for _ = 1, 4 do
				local spot = Vector3.new(center.X, floorY + 0.03, center.Z) + inward * rand(1.5, 4.5) + across * rand(-4, 4)
				block(parent, "GlassBit", Vector3.new(rand(0.3, 0.7), 0.04, rand(0.3, 0.7)), CFrame.new(spot) * CFrame.Angles(0, rand(0, math.pi * 2), 0), COLORS.Glass, Enum.Material.Glass, { Transparency = 0.4, CanCollide = false, CastShadow = false, CanTouch = false })
			end
			place(parent, "LeavesS", CFrame.new(Vector3.new(center.X, floorY, center.Z) + inward * 3) * CFrame.Angles(0, rand(0, math.pi * 2), 0), "Floor")
		end
	elseif state == "Boarded" then
		for i, height in { -3.4, -0.4, 2.8 } do
			local tilt = if i == 2 then rand(-14, 14) else rand(-4, 4)
			local plank = CFrame.lookAt(center + inward * 0.95 + Vector3.new(0, height, 0), center + inward * 3 + Vector3.new(0, height, 0)) * CFrame.Angles(0, 0, math.rad(tilt))
			place(parent, "Beam10", plank, "Center", { Size = Vector3.new(windowSize.X + 0.8, 0.9, 0.24) }).Name = "Plank"
		end
	end
	return item
end

local function exteriorTrim(parent: Instance, axis: string, faceFixed: number, outward: number, u: number)
	local half = windowSize.X / 2
	local sill = if axis == "X" then P(u, SILL - 0.05, faceFixed + outward * 0.3) else P(faceFixed + outward * 0.3, SILL - 0.05, u)
	local sillSize = if axis == "X" then Vector3.new(windowSize.X + 0.8, 0.4, 0.9) else Vector3.new(0.9, 0.4, windowSize.X + 0.8)
	block(parent, "WindowSill", sillSize, CFrame.new(sill), COLORS.Trim, "Concrete")
	local top = SILL + windowSize.Y + 0.35
	local lintel = if axis == "X" then P(u, top, faceFixed + outward * 0.12) else P(faceFixed + outward * 0.12, top, u)
	local lintelSize = if axis == "X" then Vector3.new(half * 2 + 1.4, 0.9, 0.5) else Vector3.new(0.5, 0.9, half * 2 + 1.4)
	block(parent, "Lintel", lintelSize, CFrame.new(lintel), COLORS.Trim, "Concrete")
end

local function cobweb(parent: Instance, corner: Vector3, intoRoom: Vector3, name: string?)
	place(parent, name or "CobwebB", facingAt(corner + intoRoom.Unit * 2.4 - Vector3.new(0, 2.4, 0), intoRoom), "Center")
end

local function hole(parent: Instance, spec: { number })
	local x, z, w, d = spec[1], spec[2], spec[3], spec[4]
	block(parent, "HoleShadow", Vector3.new(w, 0.04, d), CFrame.new(P(x, CEIL + 0.33, z)), Color3.fromRGB(14, 12, 12), Enum.Material.SmoothPlastic, SMALL)
	for k = 0, 4 do
		local offset = -d / 2 + 0.5 + k * (d - 1) / 4
		local length = if k % 2 == 0 then w + 0.6 else rand(w * 0.35, w * 0.6)
		local shift = if k % 2 == 0 then 0 else (w - length) / 2 * (if chance(0.5) then 1 else -1)
		block(parent, "Lath", Vector3.new(length, 0.12, 0.32), CFrame.new(P(x + shift, CEIL + 0.2, z + offset)) * CFrame.Angles(0, 0, math.rad(if k % 2 == 0 then 0 else rand(-12, 12))), COLORS.Lath, Enum.Material.Wood, SMALL)
	end
	local hinge = P(x - w / 2, CEIL, z + d / 4)
	block(parent, "HangingPlaster", Vector3.new(2.4, 0.3, 1.8), CFrame.new(hinge) * CFrame.Angles(0, 0, math.rad(-58)) * CFrame.new(1.2, 0, 0), COLORS.Ceiling, "Plaster", SMALL)
	for _ = 1, 7 do
		local size = rand(0.35, 1.1)
		block(parent, "PlasterChunk", Vector3.new(size, rand(0.12, 0.3), size * rand(0.6, 1.3)), CFrame.new(P(x + rand(-w * 0.7, w * 0.7), 0.12, z + rand(-d * 0.7, d * 0.7))) * CFrame.Angles(math.rad(rand(-12, 12)), rand(0, math.pi * 2), math.rad(rand(-12, 12))), COLORS.Ceiling, "Plaster", SMALL)
	end
	place(parent, "DirtS", CFrame.new(P(x, 0, z)) * CFrame.Angles(0, rand(0, math.pi * 2), 0), "Floor")
end

local function notices(parent: Instance, board: CFrame, list: { { any } })
	for _, note in list do
		local cframe = board * CFrame.new(note[1], note[2], -0.38) * CFrame.Angles(0, 0, math.rad(rand(-8, 8)))
		local paper = block(parent, "Notice", Vector3.new(1.5, 1.9, 0.03), cframe, COLORS.Paper, Enum.Material.SmoothPlastic, SMALL)
		local gui = surfaceGui(paper, Enum.NormalId.Front, 70, 1)
		pad(gui, 0.1, 0.12)
		label(gui, note[3], FONTS.Print, COLORS.Ink)
	end
end

local function chalkboard(parent: Instance, center: Vector3, facing: Vector3, text: string)
	local across = facing:Cross(Vector3.yAxis).Unit
	local scale = 1.9
	local _, size = bounds(template("ChalkBoard"))
	local width = size.X * scale
	local height = size.Y * scale
	local boards = {}
	for _, k in { -1, 1 } do
		local spot = center + across * k * (width / 2 + 0.08)
		local board = place(parent, "ChalkBoard", CFrame.lookAt(spot, spot + facing), "Wall", { Scale = scale })
		table.insert(boards, board)
	end
	local total = width * 2 + 0.16
	local frameColor = Color3.fromRGB(70, 50, 36)
	for _, k in { -1, 1 } do
		block(parent, "BoardFrame", Vector3.new(total + 0.7, 0.35, 0.3), CFrame.lookAt(center + Vector3.new(0, k * (height / 2 + 0.17), 0) + facing * 0.15, center + Vector3.new(0, k * (height / 2 + 0.17), 0) + facing * 2), frameColor, Enum.Material.Wood)
		local side = center + across * k * (total / 2 + 0.17) + facing * 0.15
		block(parent, "BoardFrame", Vector3.new(0.35, height, 0.3), CFrame.lookAt(side, side + facing), frameColor, Enum.Material.Wood)
	end
	local tray = center - Vector3.new(0, height / 2 + 0.3, 0) + facing * 0.35
	block(parent, "ChalkTray", Vector3.new(total, 0.16, 0.7), CFrame.lookAt(tray, tray + facing), frameColor, Enum.Material.Wood, SMALL)
	for _ = 1, 3 do
		local stick = tray + across * rand(-total / 2.5, total / 2.5) + Vector3.new(0, 0.12, 0)
		block(parent, "Chalk", Vector3.new(0.6, 0.1, 0.1), CFrame.lookAt(stick, stick + facing) * CFrame.Angles(0, math.rad(90 + rand(-25, 25)), 0), Color3.fromRGB(236, 234, 226), Enum.Material.SmoothPlastic, SMALL)
	end
	local right = boards[1] :: BasePart
	local gui = surfaceGui(right, Enum.NormalId.Front, 40, 1)
	pad(gui, 0.12, 0.2)
	label(gui, text, FONTS.Chalk, Color3.fromRGB(236, 234, 226), 0.12)
end

local SIDES: { [string]: { axis: string, normal: Vector3, sign: number } } = {
	W = { axis = "Z", normal = Vector3.new(-1, 0, 0), sign = -1 },
	E = { axis = "Z", normal = Vector3.new(1, 0, 0), sign = 1 },
	S = { axis = "X", normal = Vector3.new(0, 0, -1), sign = -1 },
	N = { axis = "X", normal = Vector3.new(0, 0, 1), sign = 1 },
}
local OPPOSITE = { W = "E", E = "W", S = "N", N = "S" }
local SIDE_ORDER = { "W", "E", "S", "N" }

local BANDS = {
	{ name = "Plinth", y0 = GROUND - 1.5, y1 = 0.9, out = 0.3, coping = false },
	{ name = "Cornice", y0 = CEIL - 0.4, y1 = CEIL + 0.9, out = 0.4, coping = false },
	{ name = "Coping", y0 = PARAPET, y1 = PARAPET + 0.45, out = 0.3, coping = true },
}

type Segment = { from: number, to: number, other: Spec? }

local byId: { [string]: Spec } = {}
local openings: { Opening } = {}
local windows: { WindowSpec } = {}

local function sideLine(r: Spec, side: string): (number, number, number)
	if side == "W" then
		return r.x0, r.z0, r.z1
	elseif side == "E" then
		return r.x1, r.z0, r.z1
	elseif side == "S" then
		return r.z0, r.x0, r.x1
	end
	return r.z1, r.x0, r.x1
end

local function inside(x: number, z: number): Spec?
	for _, q in RECTS do
		if x > q.x0 and x < q.x1 and z > q.z0 and z < q.z1 then
			return q
		end
	end
	return nil
end

local function linePoint(axis: string, fixed: number, u: number, y: number): Vector3
	if axis == "X" then
		return P(u, y, fixed)
	end
	return P(fixed, y, u)
end

local function insideAlong(axis: string, along: number, across: number): Spec?
	if axis == "X" then
		return inside(along, across)
	end
	return inside(across, along)
end

local function segments(r: Spec, side: string): { Segment }
	local fixed, from, to = sideLine(r, side)
	local cuts = { from, to }
	local touching = {}
	for _, q in RECTS do
		if q ~= r then
			local qFixed, qFrom, qTo = sideLine(q, OPPOSITE[side])
			if math.abs(qFixed - fixed) < 0.01 and qTo > from + 0.01 and qFrom < to - 0.01 then
				table.insert(touching, q)
				table.insert(cuts, math.clamp(qFrom, from, to))
				table.insert(cuts, math.clamp(qTo, from, to))
			end
		end
	end
	table.sort(cuts)
	local list = {}
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		if b - a > 0.01 then
			local mid = (a + b) / 2
			local other = nil
			for _, q in touching do
				local _, qFrom, qTo = sideLine(q, OPPOSITE[side])
				if qFrom < mid and qTo > mid then
					other = q
				end
			end
			table.insert(list, { from = a, to = b, other = other })
		end
	end
	return list
end

local function hasWall(r: Spec, seg: Segment): boolean
	return seg.other == nil or not (r.Hall and (seg.other :: Spec).Hall)
end

local function convex(r: Spec, side: string, u: number, d: number): boolean
	local info = SIDES[side]
	local fixed = sideLine(r, side)
	return insideAlong(info.axis, u + d * 0.5, fixed - info.sign * 0.5) == nil
end

local function continues(r: Spec, side: string, u: number, d: number): boolean
	local info = SIDES[side]
	local fixed = sideLine(r, side)
	local q = insideAlong(info.axis, u + d * 0.25, fixed - info.sign * 1)
	if q == nil then
		return false
	end
	return q == r or (r.Hall and q.Hall)
end

local function openingsOn(axis: string, fixed: number, from: number, to: number): { Opening }
	local list = {}
	for _, o in openings do
		if o.axis == axis and math.abs(o.fixed - fixed) < 0.01 and o.u > from and o.u < to then
			table.insert(list, o)
		end
	end
	return list
end

local function windowsOn(axis: string, fixed: number, from: number, to: number): { WindowSpec }
	local list = {}
	for _, w in windows do
		if w.axis == axis and math.abs(w.fixed - fixed) < 0.01 and w.u > from and w.u < to then
			table.insert(list, w)
		end
	end
	return list
end

local function addOpening(kind: string, r: Spec, side: string, u: number)
	local info = SIDES[side]
	local fixed = sideLine(r, side)
	local gap = doorRect(u)
	if kind == "Front" then
		local front = frontRect()
		gap = { u0 = front.u0 + u, u1 = front.u1 + u, v0 = front.v0, v1 = front.v1 }
	end
	table.insert(openings, { axis = info.axis, fixed = fixed, u = u, kind = kind, rect = r, side = side, gap = gap })
end

local function planOpenings()
	openings = {}
	byId = {}
	for _, r in RECTS do
		byId[r.Id] = r
	end
	for _, r in RECTS do
		if r.Door then
			addOpening("Room", r, r.Door[1], r.Door[2])
		end
	end
	for _, e in EXITS do
		addOpening(e[1], byId[e[2]], e[3], e[4])
	end
end

local function planWindows()
	windows = {}
	for _, r in RECTS do
		r.Windowed = {}
		r.WindowList = {}
		if r.Kind ~= "Corridor" then
			for _, side in SIDE_ORDER do
				local info = SIDES[side]
				local fixed = sideLine(r, side)
				if side ~= r.Board then
					for _, seg in segments(r, side) do
						if seg.other == nil then
							local spots = {}
							if r.Windows and r.Windows[side] then
								for _, u in r.Windows[side] do
									if u > seg.from and u < seg.to then
										table.insert(spots, u)
									end
								end
							else
								local length = seg.to - seg.from
								local count = math.floor((length - 4) / WINDOW_PITCH)
								local mid = (seg.from + seg.to) / 2
								for k = 0, count - 1 do
									table.insert(spots, mid + (k - (count - 1) / 2) * WINDOW_PITCH)
								end
							end
							for _, u in spots do
								local clear = true
								for _, o in openingsOn(info.axis, fixed, seg.from, seg.to) do
									if math.abs(o.u - u) < (o.gap.u1 - o.gap.u0) / 2 + windowSize.X / 2 + 1 then
										clear = false
									end
								end
								if clear then
									local roll = rng:NextNumber()
									local state = if roll < 0.55 then "Glass" elseif roll < 0.75 then "Broken" else "Boarded"
									local spec = { axis = info.axis, fixed = fixed, u = u, side = side, rect = r, state = state }
									table.insert(windows, spec)
									table.insert(r.WindowList, spec)
									r.Windowed[side] = true
								end
							end
						end
					end
				end
			end
		end
	end
end

local function bands(model: Instance, side: string, fixed: number, from: number, to: number, ext0: boolean, ext1: boolean, doors: { Opening })
	local info = SIDES[side]
	for _, band in BANDS do
		local a = from - (if ext0 then band.out else 0)
		local b = to + (if ext1 then band.out else 0)
		local depth = if band.coping then 0.7 + band.out * 2 else band.out * 2
		local center = if band.coping then fixed + info.sign * 0.55 else fixed + info.sign * FACE
		local h = band.y1 - band.y0
		local cy = (band.y0 + band.y1) / 2
		local gaps = {}
		if band.name == "Plinth" then
			for _, o in doors do
				local extra = if o.kind == "Front" then 3.4 else 1.6
				table.insert(gaps, { u0 = o.gap.u0 - extra, u1 = o.gap.u1 + extra, v0 = band.y0 - 1, v1 = band.y1 + 1 })
			end
		end
		for _, r in subtract(a, b, band.y0, band.y1, gaps) do
			if r.v1 - r.v0 >= h - 0.001 then
				local length = r.u1 - r.u0
				local size = if info.axis == "X" then Vector3.new(length, h, depth) else Vector3.new(depth, h, length)
				block(model, band.name, size, CFrame.new(linePoint(info.axis, center, (r.u0 + r.u1) / 2, cy)), COLORS.Trim, "Concrete")
			end
		end
	end
end

local function structure(root: Instance)
	local model = group(root, "Shell")
	local glass = group(root, "Windows")
	for _, r in RECTS do
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		block(model, "Floor", Vector3.new(r.x1 - r.x0, 0.6, r.z1 - r.z0), CFrame.new(P(cx, -0.3, cz)), if r.Hall then COLORS.HallFloor else COLORS.Floor, "WoodFloor")
		local holes = {}
		for _, spec in r.Holes or {} do
			table.insert(holes, { u0 = spec[1] - spec[3] / 2, u1 = spec[1] + spec[3] / 2, v0 = spec[2] - spec[4] / 2, v1 = spec[2] + spec[4] / 2 })
		end
		slab(model, "Ceiling", r.x0, r.x1, r.z0, r.z1, CEIL + 0.15, 0.3, holes, COLORS.Ceiling, "Plaster")
		block(model, "Roof", Vector3.new(r.x1 - r.x0, 1, r.z1 - r.z0), CFrame.new(P(cx, CEIL + 0.8, cz)), COLORS.Roof, Enum.Material.Asphalt)
		for _, side in SIDE_ORDER do
			local info = SIDES[side]
			local fixed = sideLine(r, side)
			for _, seg in segments(r, side) do
				local doors = openingsOn(info.axis, fixed, seg.from, seg.to)
				local doorHoles = {}
				for _, o in doors do
					table.insert(doorHoles, o.gap)
				end
				if seg.other == nil then
					local cut = table.clone(doorHoles)
					local list = windowsOn(info.axis, fixed, seg.from, seg.to)
					for _, w in list do
						table.insert(cut, windowRect(w.u))
					end
					local ext0 = convex(r, side, seg.from, -1)
					local ext1 = convex(r, side, seg.to, 1)
					local from = seg.from - (if ext0 then FACE else 0)
					local to = seg.to + (if ext1 then FACE else 0)
					wall(model, "InnerWall", info.axis, fixed - info.sign * 0.15, seg.from, seg.to, 0, CEIL + 1.2, 0.7, cut, COLORS.Plaster, "Plaster")
					wall(model, "BrickWall", info.axis, fixed + info.sign * 0.55, from, to, GROUND - 3, PARAPET, 0.7, cut, COLORS.Brick, "Brick")
					bands(model, side, fixed, from, to, ext0, ext1, doors)
					for _, w in list do
						exteriorTrim(model, info.axis, fixed + info.sign * FACE, info.sign, w.u)
						local center = linePoint(info.axis, fixed + info.sign * 0.2, w.u, SILL + windowSize.Y / 2)
						window(glass, center, -info.normal, w.state, if info.normal.X > 0.5 then 1 else 0.5)
					end
				elseif hasWall(r, seg) and (side == "E" or side == "N") then
					wall(model, "Partition", info.axis, fixed, seg.from, seg.to, 0, CEIL, WALL, doorHoles, COLORS.Plaster, "Plaster")
				end
			end
		end
	end
end

local function finishWalls(root: Instance)
	local model = group(root, "Finish")
	for _, r in RECTS do
		for _, side in SIDE_ORDER do
			local info = SIDES[side]
			local fixed = sideLine(r, side)
			local face = fixed - info.sign * INSET
			for _, seg in segments(r, side) do
				if hasWall(r, seg) then
					local gaps = {}
					for _, o in openingsOn(info.axis, fixed, seg.from, seg.to) do
						local extra = if o.kind == "Front" then 0.6 else 1
						table.insert(gaps, { u0 = o.gap.u0 - extra, u1 = o.gap.u1 + extra, v0 = 0, v1 = 1 })
					end
					local from = seg.from + (if continues(r, side, seg.from, -1) then 0 else INSET)
					local to = seg.to - (if continues(r, side, seg.to, 1) then 0 else INSET)
					if #windowsOn(info.axis, fixed, seg.from, seg.to) > 0 then
						baseboard(model, info.axis, face, from, to, -info.normal, gaps)
					else
						wainscot(model, info.axis, face, from, to, -info.normal, gaps)
					end
				end
			end
		end
	end
end

local function exitSign(parent: Instance, point: Vector3, facing: Vector3)
	local spot = point + facing * 0.18
	local box = block(parent, "ExitSign", Vector3.new(3.4, 1.2, 0.35), CFrame.lookAt(spot, spot + facing), COLORS.SignBox, Enum.Material.Metal, SMALL)
	local gui = surfaceGui(box, Enum.NormalId.Front, 60, 0)
	gui.Brightness = 2
	pad(gui, 0.08, 0.12)
	label(gui, "EXIT", FONTS.Print, COLORS.ExitText)
	addLight("PointLight", box, LIGHTS.Exit, false)
	tagLight(box, "Exit")
end

local function roomPlaque(parent: Instance, point: Vector3, facing: Vector3, text: string)
	local spot = point + facing * 0.06
	local part = block(parent, "RoomPlaque", Vector3.new(2.4, 0.9, 0.1), CFrame.lookAt(spot, spot + facing), COLORS.Plaque, Enum.Material.Slate, SMALL)
	local gui = surfaceGui(part, Enum.NormalId.Front, 60, 1)
	pad(gui, 0.08, 0.14)
	label(gui, text, FONTS.Serif, COLORS.Engrave)
end

local function stoop(parent: Instance, base: Vector3, n: Vector3, width: number, depth: number)
	local function slabAt(offset: number, length: number, top: number, name: string)
		local center = base + n * (offset + length / 2) + Vector3.new(0, (top + GROUND - 1.6) / 2, 0)
		block(parent, name, Vector3.new(width, top - GROUND + 1.6, length), CFrame.lookAt(center, center + n), COLORS.Walk, "Concrete")
	end
	slabAt(0, depth, 0, "Landing")
	local rise = -GROUND / 4
	for step = 1, 3 do
		slabAt(depth + (step - 1) * 1.3, 1.3, -rise * step, "Step")
	end
end

local function porchLamp(parent: Instance, mount: Vector3, outward: Vector3, state: string)
	local porch = place(parent, "PorchLamp", facingAt(mount, outward), "Wall")
	for _, light in porch:GetDescendants() do
		if light:IsA("PointLight") then
			light.Color = LIGHTS.Porch.Color
			light.Brightness = LIGHTS.Porch.Brightness * (if state == "Flicker" then 0.5 else 1)
			light.Range = LIGHTS.Porch.Range
			light.Shadows = state == "OnShadow"
			light.Enabled = state ~= "Dead"
			if state ~= "Dead" then
				counts.Lights += 1
				if state == "OnShadow" then
					counts.Shadows += 1
				end
			end
			tagLight(light.Parent :: Instance, state)
		end
	end
	if state == "Dead" then
		for _, part in partsOf(porch) do
			if part.Material == Enum.Material.Neon then
				part.Material = Enum.Material.Glass
				part.Color = COLORS.DeadBulb
			end
		end
	end
end

local function doorFrames(root: Instance)
	local model = group(root, "Doors")
	for _, o in openings do
		local info = SIDES[o.side]
		local n = info.normal
		if o.kind == "Room" then
			local center = linePoint(o.axis, o.fixed, o.u, 0)
			place(model, "DoorOpen", CFrame.lookAt(center, center + n), "Floor", { Scale = DOOR_SCALE, Ref = "Door_Interior_Frame_A" })
			local hallFace = o.fixed + info.sign * INSET
			local text = o.rect.Label or ("ROOM " .. o.rect.Id)
			roomPlaque(model, linePoint(o.axis, hallFace, o.u + DOOR_GAP_W / 2 + 2.8, 8.4), n, text)
			if chance(0.45) then
				place(model, "CobwebA", facingAt(linePoint(o.axis, hallFace, o.u, 14.6), n, rand(-6, 6)), "Wall")
			end
		elseif o.kind == "Exit" or o.kind == "Yard" then
			local center = linePoint(o.axis, o.fixed + info.sign * 0.2, o.u, 0)
			place(model, if o.kind == "Yard" then "DoorOpen" else "Door", CFrame.lookAt(center, center - n), "Floor", { Scale = DOOR_SCALE, Ref = "Door_Interior_Frame_A" })
			exitSign(model, linePoint(o.axis, o.fixed - info.sign * INSET, o.u, DOOR_GAP_H + 2.1), -n)
			stoop(model, linePoint(o.axis, o.fixed + info.sign * FACE, o.u, 0), n, 9, 5)
			local state = if o.kind == "Yard" then "Flicker" elseif o.rect.Id == "NorthHall" and o.side == "E" then "Flicker" else "Dead"
			porchLamp(model, linePoint(o.axis, o.fixed + info.sign * (FACE + 0.05), o.u + 6, 9.4), n, state)
		end
	end
end

local function entrance(root: Instance)
	local model = group(root, "Entrance")
	local frontSpot = P(-0.2, 0, 0)
	local frame = place(model, "FrontDoor", CFrame.lookAt(frontSpot, frontSpot - Vector3.xAxis), "Floor")
	for _, part in partsOf(frame) do
		if part.Name == "Front_Door_Frame" then
			local finish = part:FindFirstChildOfClass("SurfaceAppearance")
			if finish then
				(finish :: any).Color = COLORS.DoorStain
			end
		elseif part.Name == "Window_C_Glass" then
			part.Material = Enum.Material.Glass
			part.Color = COLORS.Glass
			part.Transparency = 0.6
			part.CastShadow = false
		end
	end
	local _, frameSize = bounds(frame)
	for _, k in { -1, 1 } do
		block(model, "Pilaster", Vector3.new(0.5, frameSize.Y + 1.2, 1.6), CFrame.new(P(-FACE - 0.25, (frameSize.Y + 1.2) / 2, k * (frameSize.X / 2 + 0.8))), COLORS.Trim, "Concrete")
	end
	local band = block(model, "NameBand", Vector3.new(0.5, 1.3, 26), CFrame.new(P(-FACE - 0.62, CEIL + 0.25, 0)), COLORS.Plaque, Enum.Material.Slate)
	local gui = surfaceGui(band, Enum.NormalId.Left, 50, 1)
	pad(gui, 0.04, 0.12)
	label(gui, "WESTBROOK ELEMENTARY SCHOOL", FONTS.Serif, COLORS.Engrave)
	stoop(model, P(-FACE, 0, 0), -Vector3.xAxis, 18, 7)
	local cheekLength = 7 + 1.3 * 3
	for _, k in { -1, 1 } do
		block(model, "CheekWall", Vector3.new(cheekLength, -GROUND + 1.4, 1.4), CFrame.new(P(-FACE - cheekLength / 2, (GROUND + 1.4) / 2 - 0.2, k * 9.7)), COLORS.Brick, "Brick")
		block(model, "CheekCap", Vector3.new(cheekLength + 0.3, 0.35, 1.8), CFrame.new(P(-FACE - cheekLength / 2, 1.38, k * 9.7)), COLORS.Trim, "Concrete")
	end
	for _, k in { -1, 1 } do
		porchLamp(model, P(-FACE - 0.05, 9.2, k * (frameSize.X / 2 + 2.6)), -Vector3.xAxis, if k > 0 then "OnShadow" else "Dead")
	end
	exitSign(model, P(INSET, frameSize.Y + 1.3, 0), Vector3.xAxis)
	place(model, "LeavesS", CFrame.new(P(-FACE - 3, 0, 4)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	place(model, "LeavesS", CFrame.new(P(4, 0, -3)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	place(model, "LeavesL", CFrame.new(P(-FACE - 12, GROUND + 0.25, -2)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
end

local function lampSpots(r: Spec, count: number): { Vector3 }
	local spots = {}
	local alongX = (r.x1 - r.x0) >= (r.z1 - r.z0)
	for i = 1, count do
		local f = (i - 0.5) / count
		if alongX then
			table.insert(spots, P(r.x0 + (r.x1 - r.x0) * f, CEIL, (r.z0 + r.z1) / 2))
		else
			table.insert(spots, P((r.x0 + r.x1) / 2, CEIL, r.z0 + (r.z1 - r.z0) * f))
		end
	end
	return spots
end

local function hallState(): string
	local roll = rng:NextNumber()
	if roll < 0.46 then
		return "Dead"
	elseif roll < 0.64 then
		return "Emergency"
	elseif roll < 0.82 then
		return "Flicker"
	end
	return "On"
end

local function ceilingDamage(root: Instance)
	local model = group(root, "Damage")
	for _, r in RECTS do
		for _, spec in r.Holes or {} do
			hole(model, spec)
			if r.Hall then
				place(model, "PuddleM", CFrame.new(P(spec[1] + 0.5, 0, spec[2] - 0.5)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
			end
		end
	end
end

local function moonShafts(root: Instance)
	local model = group(root, "MoonShafts")
	for _, id in MOON_SHAFTS do
		local r = byId[id]
		local list = {}
		for _, w in r.WindowList do
			if w.side == "E" and w.state ~= "Boarded" then
				table.insert(list, w)
			end
		end
		local w = list[math.max(1, math.ceil(#list / 2))]
		if w then
			local info = SIDES[w.side]
			local mid = SILL + windowSize.Y / 2
			local center = linePoint(w.axis, w.fixed, w.u, mid)
			local from = center + info.normal * 16 + Vector3.new(0, 9, 0)
			local target = center - info.normal * 9 - Vector3.new(0, mid, 0)
			local rig = block(model, "MoonShaft", Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(from, target), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
			addLight("SpotLight", rig, LIGHTS.MoonShaft, true, Enum.NormalId.Front)
		end
	end
end

local function frameOf(r: Spec): Frame
	local board = r.Board
	local bInfo = SIDES[board]
	local fixed = sideLine(r, board)
	local face = fixed - bInfo.sign * INSET
	local into = -bInfo.normal
	local across = into:Cross(Vector3.yAxis)
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	local origin = if bInfo.axis == "Z" then P(face, 0, cz) else P(cx, 0, face)
	local extentInto = if bInfo.axis == "Z" then r.x1 - r.x0 else r.z1 - r.z0
	local extentAcross = if bInfo.axis == "Z" then r.z1 - r.z0 else r.x1 - r.x0
	local doorSide = r.Door[1]
	local s = if SIDES[doorSide].normal:Dot(across) > 0 then 1 else -1
	return {
		origin = origin,
		into = into,
		across = across,
		depth = extentInto - WALL,
		half = extentAcross / 2 - INSET,
		s = s,
		doorU = math.abs(r.Door[2] - fixed) - INSET,
		board = board,
		back = OPPOSITE[board],
		doorSide = doorSide,
		otherSide = OPPOSITE[doorSide],
	}
end

local function at(f: Frame, u: number, y: number, v: number): Vector3
	return f.origin + f.into * u + f.across * v + Vector3.new(0, y, 0)
end

local function tip(item: Instance, pivot: Vector3, axis: Vector3, angle: number)
	moveBy(item, CFrame.new(pivot) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-pivot))
	settle(item, ORIGIN.Y)
end

local function note(): string
	return NOTES[rng:NextInteger(1, #NOTES)]
end

local function corkBoard(parent: Instance, spot: Vector3, facing: Vector3)
	place(parent, "CorkBoard", facingAt(spot, facing), "WallBottom", { Scale = 1.3 })
	local _, size = bounds(template("CorkBoard"))
	notices(parent, facingAt(spot + Vector3.new(0, size.Y * 1.3 / 2, 0), facing), { { -1.5, 0.5, note() }, { 1.5, -0.5, note() } })
end

local function deskLamp(parent: Instance, cframe: CFrame, state: string)
	local item = place(parent, "DeskLamp", cframe, "Floor")
	for _, light in item:GetDescendants() do
		if light:IsA("Light") then
			local spec = light :: any
			local spot = light:IsA("SpotLight")
			spec.Color = LIGHTS.Desk.Color
			spec.Brightness = LIGHTS.Desk.Brightness * (if spot then 1 else 0.5) * (if state == "Flicker" then 0.5 else 1)
			spec.Range = LIGHTS.Desk.Range * (if spot then 1 else 0.6)
			spec.Shadows = false
			spec.Enabled = true
			counts.Lights += 1
			tagLight(light.Parent :: Instance, state)
		end
	end
end

local function wallClock(parent: Instance, point: Vector3, facing: Vector3)
	clock(parent, CFrame.fromMatrix(point + facing * 0.15, facing, Vector3.yAxis))
end

local function rowsStyle(model: Instance, f: Frame, style: string)
	local into, across, s = f.into, f.across, f.s
	local focus = at(f, f.depth - 2, 0, -s * (f.half - 2))
	for row = 0, 3 do
		for _, column in { -1, 1 } do
			local tableSpot = at(f, 19 + row * 10, 0, column * 8.5)
			local tableYaw = rand(-3, 3)
			local tipped = false
			if style == "Wrecked" then
				tableYaw = rand(-28, 28)
				tableSpot += into * rand(-2, 2) + across * rand(-2, 2)
				tipped = (row + column) % 3 == 0
			end
			local tableItem = place(model, "Table", facingAt(tableSpot, -into, tableYaw), "Floor")
			if tipped then
				tip(tableItem, tableSpot + Vector3.new(0, 1.5, 0), across, math.rad(if column > 0 then 90 else -90))
			end
			if style == "Lesson" and row == 1 and column == 1 then
				place(model, "BookOpen", facingAt(tableSpot + Vector3.new(0, 3.03, 0) - across, -into, 15), "Floor")
			elseif not tipped and chance(0.35) then
				place(model, "Paper", facingAt(tableSpot + Vector3.new(0, 3.03, 0) + into * rand(-1, 1) + across * rand(-3, 3), -into, rand(0, 360)), "Floor")
			end
			for seat = -1, 1 do
				local chairSpot = tableSpot + into * 3.4 + across * (seat * 3.2)
				if style == "Stacked" and not tipped then
					local chair = place(model, "WoodChair", facingAt(tableSpot + Vector3.new(0, 6, 0) + across * (seat * 3), into, rand(-6, 6)) * CFrame.Angles(0, 0, math.pi), "Center")
					settle(chair, ORIGIN.Y + 3.03)
				elseif style == "Turned" then
					place(model, "WoodChair", facingAt(chairSpot, focus - chairSpot, rand(-3, 3)), "Floor")
				elseif style == "Wrecked" then
					local spot = chairSpot + into * rand(-3, 3) + across * rand(-2.5, 2.5)
					local chair = place(model, "WoodChair", facingAt(spot, -into, rand(-90, 90)), "Floor")
					if chance(0.45) then
						tip(chair, spot + Vector3.new(0, 1, 0), into, math.rad(if chance(0.5) then 90 else -90))
					end
				else
					local yaw = rand(-6, 6)
					local spot = chairSpot
					if style == "Lesson" and row == 3 and column == -1 and seat == 0 then
						yaw = 38
						spot += into * 1.4 + across * 0.6
					end
					place(model, "WoodChair", facingAt(spot, -into, yaw), "Floor")
				end
			end
		end
	end
	if style == "Turned" then
		place(model, "WoodChair", facingAt(focus + into * 0.4 - across * (s * 0.4), into - across * s), "Floor")
	elseif style == "Stacked" then
		place(model, "WoodChair", facingAt(at(f, f.depth * 0.5, 0, 0), -into), "Floor")
	end
end

local function circleStyle(model: Instance, f: Frame)
	local into, across, s = f.into, f.across, f.s
	local center = at(f, f.depth * 0.55, 0, 0)
	for k = 0, 8 do
		local angle = k / 9 * math.pi * 2
		local spot = center + into * (math.cos(angle) * 6.8) + across * (math.sin(angle) * 6.8)
		place(model, "WoodChair", facingAt(spot, center - spot, rand(-4, 4)), "Floor")
	end
	place(model, "WoodChair", facingAt(center, into, 0), "Floor")
	place(model, "BookOpen", facingAt(center + into * 3.2 + across * 1.4, -into, rand(0, 360)), "Floor")
	for k = 0, 3 do
		local spot = at(f, 16 + k * 11, 0, -s * (f.half - 3))
		place(model, "Table", facingAt(spot, across * s, rand(-8, 8)), "Floor")
	end
	for k = 0, 1 do
		local spot = at(f, 40 + k * 11, 0, s * (f.half - 3))
		place(model, "Table", facingAt(spot, -across * s, rand(-8, 8)), "Floor")
	end
end

local function pileStyle(model: Instance, f: Frame)
	local into, across, s = f.into, f.across, f.s
	local base = at(f, f.depth - 8, 0, -s * (f.half - 8))
	local tops = {}
	for k = 1, 5 do
		local spot = base + into * rand(-5, 4) + across * rand(-5, 5)
		local item = place(model, "Table", facingAt(spot, into, rand(0, 360)), "Floor")
		if k % 2 == 0 then
			tip(item, spot + Vector3.new(0, 1.5, 0), across, math.rad(rand(70, 95)))
		else
			table.insert(tops, spot)
		end
	end
	for k = 1, 14 do
		local onTop = k % 3 == 0 and #tops > 0
		local spot = if onTop then tops[rng:NextInteger(1, #tops)] + into * rand(-2, 2) + across * rand(-3, 3) else base + into * rand(-7, 6) + across * rand(-7, 7)
		local chair = place(model, "WoodChair", CFrame.new(spot + Vector3.new(0, 3, 0)) * CFrame.Angles(rand(-1.5, 1.5), rand(0, math.pi * 2), rand(-1.5, 1.5)), "Center")
		settle(chair, ORIGIN.Y + (if onTop then 3.03 else 0))
	end
	for k = 0, 2 do
		local spot = at(f, 22 + k * 9, 0, rand(-6, 6))
		place(model, "WoodChair", facingAt(spot, -into, rand(-40, 40)), "Floor")
	end
end

local function classroom(root: Instance, r: Spec)
	local model = group(root, "Room_" .. r.Id)
	local f = frameOf(r)
	local style = r.Style
	local into, across, s = f.into, f.across, f.s
	chalkboard(model, at(f, 0, WAIN + 3.5, 0), into, r.Text)
	wallClock(model, at(f, 0, 14.8, 0), into)
	local desk = place(model, "StudyDesk", facingAt(at(f, 9, 0, 0), -into, rand(-3, 3)), "Floor")
	local backing = desk:FindFirstChild("Backing", true) :: BasePart?
	if backing then
		backing.Color = Color3.fromRGB(70, 48, 34)
	end
	local chairSpot = at(f, 5.6, 0, rand(-1.5, 1.5))
	local teacher = place(model, "OfficeChair", facingAt(chairSpot, into, rand(-30, 30)), "Floor")
	if style == "Wrecked" or style == "Pile" then
		tip(teacher, chairSpot + Vector3.new(0, 1.2, 0), across, math.rad(90))
	end
	place(model, "FilingCabinet", facingAt(at(f, 0.56, 0, s * 14), into), "WallBottom")
	place(model, "PaperStack", facingAt(at(f, 9.3, 3.03, 1.8), -into, rand(-20, 20)), "Floor")
	place(model, "CoatRack", facingAt(at(f, f.doorU + 5.5, 0, s * (f.half - 1.6)), -across * s), "Floor")
	corkBoard(model, at(f, 30, 5.6, s * f.half), -across * s)
	if not r.Windowed[f.back] then
		place(model, "BookshelfA", facingAt(at(f, f.depth - 0.56, 0, -8), -into), "WallBottom")
		place(model, "BookshelfB", facingAt(at(f, f.depth - 0.56, 0, 8), -into), "WallBottom")
		place(model, if chance(0.5) then "Poster1" else "Poster3", facingAt(at(f, f.depth, 6, 0), -into), "WallBottom")
	elseif not r.Windowed[f.otherSide] then
		place(model, "BookshelfA", facingAt(at(f, f.depth - 10, 0, -s * (f.half - 0.56)), across * s), "WallBottom")
		place(model, "BookshelfB", facingAt(at(f, f.depth - 16, 0, -s * (f.half - 0.56)), across * s), "WallBottom")
		place(model, "Poster2", facingAt(at(f, f.depth - 27, 6, -s * f.half), across * s), "WallBottom")
	end
	if style == "Circle" then
		circleStyle(model, f)
	elseif style == "Pile" then
		pileStyle(model, f)
	else
		rowsStyle(model, f, style)
	end
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	scatter(model, { "Paper", "Paper", "DirtS", "Book2" }, if style == "Wrecked" or style == "Pile" then 10 else 5, r.x0 + 4, r.x1 - 4, r.z0 + 4, r.z1 - 4, 0)
	cobweb(model, at(f, f.depth, CEIL, -s * f.half), -into + across * s)
	cobweb(model, at(f, 0, CEIL, s * f.half), into - across * s, "CobwebA")
	dust(model, P(cx, 8, cz), Vector3.new(r.x1 - r.x0 - 6, 11, r.z1 - r.z0 - 6), if style == "Stacked" then 2 else 5)
end

local function library(root: Instance, r: Spec)
	local model = group(root, "Room_Library")
	local zs, zn = r.z0 + INSET, r.z1 - INSET
	for k = 0, 5 do
		local x = r.x0 + 6 + k * 5.4
		place(model, if k % 2 == 0 then "BookshelfA" else "BookshelfB", facingAt(P(x, 0, zs + 0.56), Vector3.zAxis), "WallBottom")
		place(model, if k % 2 == 0 then "BookshelfB" else "BookshelfA", facingAt(P(x, 0, zn - 0.56), -Vector3.zAxis), "WallBottom")
	end
	for _, z in { -22, 22 } do
		local inward = if z > 0 then -1 else 1
		for k = 0, 3 do
			local x = r.x0 + 8 + k * 5.4
			local spot = P(x, 0, z)
			local first = if k % 2 == 0 then "BookshelfA" else "BookshelfB"
			place(model, first, facingAt(spot, Vector3.new(0, 0, -inward)), "WallBottom")
			local front = place(model, if first == "BookshelfA" then "BookshelfB" else "BookshelfA", facingAt(spot, Vector3.new(0, 0, inward)), "WallBottom")
			if (z > 0 and k == 2) or (z < 0 and k == 1) then
				tip(front, spot, Vector3.xAxis, math.rad(88 * inward))
				scatter(model, { "Book1", "Book2", "Book3", "BookOpen" }, 7, x - 4, x + 4, z + inward * 3 - 3, z + inward * 3 + 3, 0)
			end
		end
	end
	for _, z in { -5, 5 } do
		for _, x in { 80, 92 } do
			local spot = P(x, 0, z)
			local out = if z > 0 then 1 else -1
			place(model, "Table", facingAt(spot, Vector3.new(0, 0, out), rand(-3, 3)), "Floor")
			for seat = -1, 1 do
				local chairSpot = spot + Vector3.new(seat * 3.2 + rand(-0.3, 0.3), 0, out * rand(3.2, 4.4))
				local chair = place(model, "WoodChair", facingAt(chairSpot, Vector3.new(rand(-0.3, 0.3), 0, -out), rand(-12, 12)), "Floor")
				if chance(0.15) then
					tip(chair, chairSpot + Vector3.new(0, 1, 0), Vector3.xAxis, math.rad(90 * out))
				end
			end
			if chance(0.6) then
				place(model, if chance(0.5) then "BookOpen" else "Book1", facingAt(spot + Vector3.new(rand(-3, 3), 3.03, rand(-1, 1)), Vector3.zAxis, rand(0, 360)), "Floor")
			end
		end
	end
	local deskSpot = P(r.x0 + 7, 0, 13)
	place(model, "StudyDesk", facingAt(deskSpot, Vector3.xAxis), "Floor")
	place(model, "OfficeChair", facingAt(deskSpot + Vector3.new(3.4, 0, 0.6), -Vector3.xAxis, rand(-25, 25)), "Floor")
	deskLamp(model, facingAt(deskSpot + Vector3.new(-0.4, 3.03, 2.4), -Vector3.xAxis, 20), "On")
	place(model, "PaperStack", facingAt(deskSpot + Vector3.new(0, 3.03, -1.6), -Vector3.xAxis, rand(-20, 20)), "Floor")
	wallClock(model, P(84, 15, zn), -Vector3.zAxis)
	scatter(model, { "Book1", "Book2", "Book3", "BookOpen", "Paper" }, 16, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(r.x1 - INSET, CEIL, zn), Vector3.new(-1, 0, -1), "CobwebC")
	cobweb(model, P(r.x0 + INSET, CEIL, zs), Vector3.new(1, 0, 1))
	dust(model, P((r.x0 + r.x1) / 2, 8, 0), Vector3.new(r.x1 - r.x0 - 6, 12, r.z1 - r.z0 - 6), 7)
end

local function office(root: Instance, r: Spec)
	local model = group(root, "Room_Office")
	local zs, zn = r.z0 + INSET, r.z1 - INSET
	local xe = r.x1 - INSET
	for _, x in { 9, 19 } do
		place(model, "Table", facingAt(P(x, 0, r.z0 + 12), -Vector3.zAxis, rand(-2, 2)), "Floor")
	end
	place(model, "PaperStack", facingAt(P(12, 3.03, r.z0 + 12), -Vector3.zAxis, 10), "Floor")
	for i, spot in { { 10, 46 }, { 26, 46 }, { 10, 62 }, { 26, 62 } } do
		local deskSpot = P(spot[1], 0, spot[2])
		place(model, "StudyDesk", facingAt(deskSpot, Vector3.zAxis, rand(-3, 3)), "Floor")
		local chair = place(model, "OfficeChair", facingAt(deskSpot + Vector3.new(rand(-1, 1), 0, 3.6), -Vector3.zAxis, rand(-40, 40)), "Floor")
		if i == 4 then
			tip(chair, deskSpot + Vector3.new(0, 1.2, 4), Vector3.xAxis, math.rad(90))
		end
		place(model, "PaperStack", facingAt(deskSpot + Vector3.new(rand(-2, 2), 3.03, rand(-0.6, 0.6)), Vector3.zAxis, rand(-30, 30)), "Floor")
	end
	deskLamp(model, facingAt(P(7.4, 3.03, 46.4), -Vector3.zAxis, -20), "On")
	for k = 0, 6 do
		local x = 4 + k * 2.3
		local spot = P(x, 0, zn - 0.56)
		local item = place(model, "FilingCabinet", facingAt(spot, -Vector3.zAxis), "WallBottom")
		if k == 3 then
			moveBy(item, CFrame.new(0, 0, -1.6) * CFrame.new(spot) * CFrame.Angles(0, math.rad(9), 0) * CFrame.new(-spot))
		end
	end
	place(model, "BookshelfA", facingAt(P(xe - 0.56, 0, 56), -Vector3.xAxis), "WallBottom")
	place(model, "BookshelfB", facingAt(P(xe - 0.56, 0, 64), -Vector3.xAxis), "WallBottom")
	corkBoard(model, P(xe, 5.4, 34), -Vector3.xAxis)
	place(model, "CoatRack", facingAt(P(xe - 2, 0, zs + 3), -Vector3.zAxis), "Floor")
	place(model, "Frame", facingAt(P(30, 7.5, zn), -Vector3.zAxis), "WallBottom")
	wallClock(model, P(xe, 14.6, 46), -Vector3.xAxis)
	scatter(model, { "Paper", "Paper", "Paper", "PaperStack", "DirtS" }, 10, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(xe, CEIL, zn), Vector3.new(-1, 0, -1))
	dust(model, P(20, 8, 48), Vector3.new(34, 11, 54), 5)
end

local function storage(root: Instance, r: Spec)
	local model = group(root, "Room_" .. r.Id)
	local xw = r.x0 + INSET
	for k = 0, 4 do
		place(model, if k % 2 == 0 then "BookshelfA" else "BookshelfB", facingAt(P(xw + 0.56, 0, r.z0 + 6 + k * 6), Vector3.xAxis), "WallBottom")
	end
	for _ = 1, 7 do
		local base = P(rand(r.x0 + 10, r.x1 - 6), 0, rand(r.z0 + 7, r.z1 - 9))
		for level = 0, rng:NextInteger(0, 2) do
			place(model, "WoodBox", CFrame.new(base + Vector3.new(rand(-0.2, 0.2), level * 2.2, rand(-0.2, 0.2))) * CFrame.Angles(0, rand(0, 6), 0), "Floor", { Scale = 2 })
		end
	end
	for _ = 1, 5 do
		local spot = P(rand(r.x0 + 8, r.x1 - 4), 0, rand(r.z0 + 4, r.z1 - 6))
		local chair = place(model, "WoodChair", facingAt(spot, Vector3.new(rand(-1, 1), 0, rand(-1, 1)), 0), "Floor")
		if chance(0.6) then
			tip(chair, spot + Vector3.new(0, 1, 0), Vector3.xAxis, math.rad(if chance(0.5) then 90 else -90))
		end
	end
	local leaning = P(r.x1 - 10, 0, r.z1 - 3)
	local item = place(model, "Table", facingAt(leaning, -Vector3.zAxis), "Floor")
	tip(item, leaning + Vector3.new(0, 1.5, 0), Vector3.xAxis, math.rad(-85))
	scatter(model, { "Paper", "DirtS", "DirtL", "PaperStack" }, 6, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(xw, CEIL, r.z0 + INSET), Vector3.new(1, 0, 1), "CobwebC")
	cobweb(model, P(r.x1 - INSET, CEIL, r.z0 + INSET), Vector3.new(-1, 0, 1))
	dust(model, P((r.x0 + r.x1) / 2, 8, (r.z0 + r.z1) / 2), Vector3.new(r.x1 - r.x0 - 4, 11, r.z1 - r.z0 - 4), 9)
end

local function lounge(root: Instance, r: Spec)
	local model = group(root, "Room_" .. r.Id)
	local xw = r.x0 + INSET
	local center = P((r.x0 + r.x1) / 2 + 2, 0, (r.z0 + r.z1) / 2)
	place(model, "Table", facingAt(center, Vector3.zAxis, rand(-4, 4)), "Floor")
	for _, out in { -1, 1 } do
		for seat = -1, 1 do
			local spot = center + Vector3.new(seat * 3.2, 0, out * 3.6)
			local chair = place(model, "WoodChair", facingAt(spot, Vector3.new(0, 0, -out), rand(-15, 15)), "Floor")
			if out == 1 and seat == 1 then
				tip(chair, spot + Vector3.new(0, 1, 0), Vector3.xAxis, math.rad(90))
			end
		end
	end
	place(model, "PaperStack", facingAt(center + Vector3.new(-2, 3.03, 0.5), Vector3.zAxis, 25), "Floor")
	place(model, "BookOpen", facingAt(center + Vector3.new(2.4, 3.03, -0.4), Vector3.zAxis, -40), "Floor")
	place(model, "BookshelfA", facingAt(P(xw + 0.56, 0, center.Z - ORIGIN.Z), Vector3.xAxis), "WallBottom")
	place(model, "FilingCabinet", facingAt(P(xw + 0.56, 0, center.Z - ORIGIN.Z + 8), Vector3.xAxis), "WallBottom")
	place(model, "Frame", facingAt(P(xw, 7.5, center.Z - ORIGIN.Z - 9), Vector3.xAxis), "WallBottom")
	place(model, "CoatRack", facingAt(P(r.x0 + 4.5, 0, r.z0 + 4), Vector3.zAxis), "Floor")
	local side = P(r.x0 + 4, 0, r.z1 - 4)
	place(model, "SideTable", facingAt(side, Vector3.xAxis), "Floor")
	deskLamp(model, facingAt(side + Vector3.new(0, 2.26, 0), Vector3.xAxis, 30), "Flicker")
	scatter(model, { "Paper", "DirtS", "Book3" }, 5, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(xw, CEIL, r.z1 - INSET), Vector3.new(1, 0, -1))
	dust(model, P((r.x0 + r.x1) / 2, 8, (r.z0 + r.z1) / 2), Vector3.new(r.x1 - r.x0 - 4, 11, r.z1 - r.z0 - 4), 5)
end

local function corridor(root: Instance, r: Spec)
	local model = group(root, "Hall_" .. r.Id)
	local alongX = (r.x1 - r.x0) > (r.z1 - r.z0)
	local axis = if alongX then "X" else "Z"
	local start = if alongX then r.x0 else r.z0
	local stop = if alongX then r.x1 else r.z1
	local c = if alongX then (r.z0 + r.z1) / 2 else (r.x0 + r.x1) / 2
	local width = if alongX then r.z1 - r.z0 else r.x1 - r.x0
	local dir = if alongX then Vector3.xAxis else Vector3.zAxis
	local function point(a: number, y: number, b: number): Vector3
		return linePoint(axis, c + b, a, y)
	end
	local k = 0
	while start + 7 + k * BAY < stop - 1 do
		local a = start + 7 + k * BAY
		local left = insideAlong(axis, a, c - width / 2 - 0.6)
		local right = insideAlong(axis, a, c + width / 2 + 0.6)
		if not ((left and left.Hall) or (right and right.Hall)) then
			local spot = point(a, CEIL, 0)
			place(model, "Beam10", CFrame.lookAt(spot, spot + dir), "Top", { Size = Vector3.new(width - WALL + 0.4, 1.04, 1.11) })
		end
		k += 1
	end
	local index = 0
	local a = start + BAY
	while a < stop - 3 do
		index += 1
		lamp(model, point(a, CEIL, 0), if table.find(r.Shadows, index) then "OnShadow" else hallState())
		a += BAY
	end
	local pattern = { "Cork", "Empty", "Poster", "Bench", "Empty", "Clock", "Box", "Empty", "Poster", "Cork" }
	local longSides: { string } = if alongX then { "S", "N" } else { "W", "E" }
	for _, side in longSides do
		local info = SIDES[side]
		local fixed = sideLine(r, side)
		local face = fixed - info.sign * INSET
		local inward = -info.normal
		local segs = segments(r, side)
		local doors = openingsOn(info.axis, fixed, start, stop)
		local spot = start + 6 + rand(0, 4)
		while spot < stop - 6 do
			local free = false
			for _, seg in segs do
				if spot > seg.from + 4 and spot < seg.to - 4 and hasWall(r, seg) then
					free = true
				end
			end
			for _, o in doors do
				if math.abs(o.u - spot) < 8 then
					free = false
				end
			end
			if free then
				local kind = pattern[rng:NextInteger(1, #pattern)]
				local base = linePoint(info.axis, face, spot, 0)
				if kind == "Cork" then
					corkBoard(model, base + Vector3.new(0, 5.2, 0), inward)
				elseif kind == "Poster" then
					place(model, "Poster" .. rng:NextInteger(1, 3), facingAt(base + Vector3.new(0, 5.8, 0), inward), "WallBottom")
				elseif kind == "Bench" then
					place(model, "Bench", facingAt(base + inward * 0.56, inward), "WallBottom")
				elseif kind == "Clock" then
					wallClock(model, base + Vector3.new(0, 13.5, 0), inward)
				elseif kind == "Box" then
					place(model, "WoodBox", facingAt(base + inward * 1.6, inward, rand(-30, 30)), "Floor", { Scale = 2 })
				end
			end
			spot += 9 + rand(0, 5)
		end
	end
	local endSides: { string } = if alongX then { "W", "E" } else { "S", "N" }
	for _, side in endSides do
		local info = SIDES[side]
		local fixed = sideLine(r, side)
		local segs = segments(r, side)
		if #segs == 1 and segs[1].other == nil then
			for _, b in { -1, 1 } do
				cobweb(model, linePoint(info.axis, fixed - info.sign * INSET, c + b * (width / 2 - INSET), CEIL), -info.normal - (if alongX then Vector3.zAxis else Vector3.xAxis) * b, if b > 0 then "CobwebB" else "CobwebC")
			end
			place(model, "LeavesS", CFrame.new(linePoint(info.axis, fixed - info.sign * 4, c + rand(-3, 3), 0)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
		end
	end
	if r.Id == "FrontHall" then
		for _, z in { -124, 124 } do
			local hang = P(c, CEIL - 1.6, z)
			local facing = Vector3.new(0, 0, if z > 0 then -1 else 1)
			block(model, "SignRod", Vector3.new(0.12, 1.2, 0.12), CFrame.new(hang + Vector3.new(0, 1.2, 0)), COLORS.Pole, Enum.Material.Metal, SMALL)
			exitSign(model, hang - facing * 0.18, facing)
		end
	end
	local length = stop - start
	scatter(model, { "Paper", "Paper", "Paper", "PaperStack", "BookOpen", "Book1", "Book3" }, math.floor(length / 9), r.x0 + 1.5, r.x1 - 1.5, r.z0 + 1.5, r.z1 - 1.5, 0)
	scatter(model, { "DirtS", "DirtS", "DirtL" }, math.floor(length / 28), r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	local pieces = math.max(1, math.floor(length / 60))
	for p = 0, pieces - 1 do
		local a0 = start + p * length / pieces
		local a1 = a0 + length / pieces
		local size = if alongX then Vector3.new(a1 - a0 - 4, 12, width - 4) else Vector3.new(width - 4, 12, a1 - a0 - 4)
		dust(model, point((a0 + a1) / 2, 8, 0), size, 7)
	end
end

local function lobby(root: Instance, r: Spec)
	local model = group(root, "Lobby")
	local zs, zn = r.z0 + INSET, r.z1 - INSET
	for _, x in { 8, 18 } do
		place(model, "Bench", facingAt(P(x, 0, zn - 0.56), -Vector3.zAxis), "WallBottom")
	end
	for _, x in { 10, 26 } do
		place(model, "Bench", facingAt(P(x, 0, zs + 0.56), Vector3.zAxis), "WallBottom")
	end
	place(model, "Frame", facingAt(P(13, 7.8, zn), -Vector3.zAxis), "WallBottom")
	place(model, "Frame", facingAt(P(18, 7.8, zs), Vector3.zAxis), "WallBottom")
	local bannerAt = P(18, 14.4, zs + 0.06)
	local banner = block(model, "Banner", Vector3.new(17, 2.2, 0.05), CFrame.lookAt(bannerAt, bannerAt + Vector3.zAxis) * CFrame.Angles(0, 0, math.rad(-3)), COLORS.Paper, Enum.Material.Fabric, SMALL)
	local gui = surfaceGui(banner, Enum.NormalId.Front, 40, 1)
	pad(gui, 0.04, 0.12)
	label(gui, "WELCOME BACK STUDENTS", FONTS.Print, Color3.fromRGB(120, 34, 30))
	wallClock(model, P(30, 15, zn), -Vector3.zAxis)
	place(model, "PuddleS", CFrame.new(P(6, 0, -4)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	scatter(model, { "LeavesS", "Paper", "DirtS" }, 6, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(r.x0 + INSET, CEIL, zn), Vector3.new(1, 0, -1))
	cobweb(model, P(r.x0 + INSET, CEIL, zs), Vector3.new(1, 0, 1), "CobwebC")
	dust(model, P(20, 8, 0), Vector3.new(34, 12, 30), 6)
end

local function rooms(root: Instance)
	for _, r in RECTS do
		local model = group(root, "Lights_" .. r.Id)
		if r.Lights then
			for i, spot in lampSpots(r, #r.Lights) do
				lamp(model, spot, r.Lights[i])
			end
		end
		if r.Kind == "Class" then
			classroom(root, r)
		elseif r.Kind == "Library" then
			library(root, r)
		elseif r.Kind == "Office" then
			office(root, r)
		elseif r.Kind == "Storage" then
			storage(root, r)
		elseif r.Kind == "Lounge" then
			lounge(root, r)
		elseif r.Kind == "Lobby" then
			lobby(root, r)
		elseif r.Kind == "Corridor" then
			corridor(root, r)
		end
	end
end

local function streetLight(parent: Instance, base: Vector3, toward: Vector3, state: string)
	local item = template("StreetLight"):Clone()
	prepare(item, "StreetLight")
	local head = item:FindFirstChild("Light", true) :: BasePart
	local cf = item:GetBoundingBox()
	local dir = Vector3.new(head.Position.X - cf.Position.X, 0, head.Position.Z - cf.Position.Z).Unit
	local want = Vector3.new(toward.X, 0, toward.Z).Unit
	local angle = math.atan2(-want.Z, want.X) - math.atan2(-dir.Z, dir.X)
	moveBy(item, CFrame.new(cf.Position) * CFrame.Angles(0, angle, 0) * CFrame.new(-cf.Position))
	local lowest, back = math.huge, math.huge
	local backPoint = Vector3.zero
	for _, corner in corners(item) do
		lowest = math.min(lowest, corner.Y)
		local d = corner:Dot(want)
		if d < back then
			back = d
			backPoint = corner
		end
	end
	local post = Vector3.new(backPoint.X, lowest, backPoint.Z)
	moveBy(item, CFrame.new(base - post + want * 0.5))
	for _, light in item:GetDescendants() do
		if light:IsA("Light") then
			local spot = light :: any
			spot.Brightness = LIGHTS.Street.Brightness
			spot.Range = LIGHTS.Street.Range
			spot.Enabled = state ~= "Dead"
			if state ~= "Dead" then
				counts.Lights += 1
			end
			tagLight(light.Parent :: Instance, state)
		end
	end
	if state == "Dead" then
		head.Material = Enum.Material.Glass
		head.Color = COLORS.DeadBulb
	end
	item.Parent = parent
end

local function sign(parent: Instance, center: Vector3, facing: Vector3)
	local across = facing:Cross(Vector3.yAxis).Unit
	local height = 4.6
	block(parent, "SignBase", Vector3.new(1.8, height + 1, 11), CFrame.lookAt(center + Vector3.new(0, height / 2 - 0.5, 0), center + Vector3.new(0, height / 2 - 0.5, 0) + across), COLORS.Brick, "Brick")
	block(parent, "SignCap", Vector3.new(2.4, 0.45, 11.6), CFrame.lookAt(center + Vector3.new(0, height + 0.22, 0), center + Vector3.new(0, height + 0.22, 0) + across), COLORS.Trim, "Concrete")
	local plaqueAt = center + Vector3.new(0, height / 2 + 0.3, 0) + facing * 0.95
	local plaque = block(parent, "SignPlaque", Vector3.new(8.8, 2.9, 0.12), CFrame.lookAt(plaqueAt, plaqueAt + facing), COLORS.Plaque, Enum.Material.Slate)
	local gui = surfaceGui(plaque, Enum.NormalId.Front, 50, 1)
	pad(gui, 0.06, 0.1)
	label(gui, "WESTBROOK\nELEMENTARY SCHOOL\nEST. 1931", FONTS.Serif, COLORS.Engrave)
end

local STREET_Z = 276

local function grounds(root: Instance)
	local model = group(root, "Grounds")
	local walkTop = GROUND + 0.25
	local walkStart = -FACE - 7 - 3.9
	local walkSlab = (walkStart + 58) / 4
	for k = 0, 3 do
		block(model, "Walk", Vector3.new(walkSlab - 0.12, 1.75, 10), CFrame.new(P(walkStart - (k + 0.5) * walkSlab, walkTop - 0.875, 0)), COLORS.Walk, "Concrete")
	end
	local slabLength = 8
	local slabs = math.floor(STREET_Z * 2 / slabLength)
	for k = 0, slabs - 1 do
		local z = -STREET_Z + (k + 0.5) * slabLength
		block(model, "Sidewalk", Vector3.new(8, 1.75, slabLength - 0.12), CFrame.new(P(-62, walkTop - 0.875, z)), COLORS.Walk, "Concrete")
	end
	for _, x in { -66.4, -92.4 } do
		block(model, "Curb", Vector3.new(0.8, 2, STREET_Z * 2), CFrame.new(P(x, GROUND + 0.45 - 1, 0)), COLORS.Curb, "Concrete")
	end
	block(model, "Road", Vector3.new(25.2, 1.5, STREET_Z * 2), CFrame.new(P(-79.4, GROUND + 0.05 - 0.75, 0)), COLORS.Road, "Concrete")
	for _, spot in { { -78, 22, "PuddleL" }, { -84, -38, "PuddleM" }, { -74, 140, "PuddleL" }, { -86, -170, "PuddleM" }, { -80, 230, "PuddleS" } } do
		place(model, spot[3], CFrame.new(P(spot[1], GROUND + 0.06, spot[2])) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	place(model, "PuddleS", CFrame.new(P(-30, walkTop, 1)) * CFrame.Angles(0, 1.2, 0), "Floor")
	for _, spot in { { -40, -2 }, { -61, 18 }, { -63, -26 }, { -20, 3 }, { -61, 120 }, { -63, -150 } } do
		place(model, if chance(0.5) then "LeavesL" else "LeavesS", CFrame.new(P(spot[1], walkTop, spot[2])) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for k = 0, 9 do
		streetLight(model, P(-64.6, walkTop, -252 + k * 56), Vector3.new(-1, 0, 0), if k == 2 or k == 7 then "Dead" else "On")
	end
	for k = 0, 8 do
		streetLight(model, P(-94.2, GROUND, -224 + k * 56), Vector3.new(1, 0, 0), if k == 4 then "Dead" else "On")
	end
	local trees: { { any } } = {}
	for k = 0, 11 do
		table.insert(trees, { -112 + rand(-6, 6), -250 + k * 45.5, if k % 2 == 0 then "TreeTall" else "Tree", rand(0.9, 1.15) })
	end
	for _, z in { -60, 60, -128, 128, -196, 196, -246, 246 } do
		table.insert(trees, { -30 + rand(-5, 5), z + rand(-5, 5), if chance(0.5) then "TreeTall" else "Tree", rand(0.9, 1.15) })
	end
	for _, x in { 20, 70, 120, 170, 220 } do
		for _, side in { -1, 1 } do
			table.insert(trees, { x + rand(-8, 8), side * (240 + rand(-6, 6)), if chance(0.5) then "TreeTall" else "Tree", rand(0.9, 1.2) })
		end
	end
	for k = 0, 8 do
		table.insert(trees, { 264 + rand(-6, 6), -200 + k * 50, if k % 2 == 0 then "Tree" else "TreeTall", rand(0.9, 1.15) })
	end
	table.insert(trees, { 168, 6, "TreeTall", 1.05 })
	table.insert(trees, { 136, -58, "Tree", 0.95 })
	table.insert(trees, { 196, 62, "Tree", 1 })
	for _, spec in trees do
		place(model, spec[3], CFrame.new(P(spec[1], GROUND - 0.2, spec[2])) * CFrame.Angles(0, rand(0, math.pi * 2), 0), "Floor", { Scale = spec[4] })
	end
	for _, side in { 1, -1 } do
		for k = 0, 14 do
			place(model, "HedgeLong", facingAt(P(-FACE - 1.6, GROUND, side * (15 + k * 8.2)), Vector3.zAxis), "Floor", { Scale = 0.42 })
		end
	end
	local ivy: { { any } } = {
		{ "IvyA", "Z", -FACE, 29, -1 },
		{ "IvyB", "Z", -FACE, -42.5, -1 },
		{ "IvyC", "Z", -FACE, 96, -1 },
		{ "IvyA", "Z", -FACE, -118, -1 },
		{ "IvyB", "X", 202 + FACE, 70, 1 },
		{ "IvyA", "X", -202 - FACE, 130, -1 },
		{ "IvyC", "Z", 220 + FACE, 120, 1 },
		{ "IvyB", "Z", 104 + FACE, -60, 1 },
		{ "IvyA", "X", 98 - FACE, 150, -1 },
	}
	for _, spec in ivy do
		local position, facing
		if spec[2] == "Z" then
			position = P(spec[3], GROUND, spec[4])
			facing = Vector3.new(spec[5], 0, 0)
		else
			position = P(spec[4], GROUND, spec[3])
			facing = Vector3.new(0, 0, spec[5])
		end
		place(model, spec[1], facingAt(position, facing), "WallBottom")
	end
	for _, spot in { { -8, 146 }, { -8, -146 }, { 230, 212 }, { 230, -212 }, { 111, 90 }, { 111, -90 }, { 160, 90 }, { 160, -90 } } do
		place(model, "Shrub", CFrame.new(P(spot[1], GROUND, spot[2])) * CFrame.Angles(0, rand(0, 6), 0), "Floor", { Scale = 0.8 })
	end
	for _, spec in { { 150, -18, Vector3.xAxis }, { 186, 24, -Vector3.xAxis } } do
		place(model, "Bench", facingAt(P(spec[1], GROUND, spec[2]), spec[3]), "Floor")
	end
	for _ = 1, 12 do
		place(model, if chance(0.5) then "LeavesL" else "LeavesS", CFrame.new(P(rand(110, 214), GROUND + 0.02, rand(-90, 90))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	place(model, "PuddleL", CFrame.new(P(132, GROUND + 0.06, 40)) * CFrame.Angles(0, 0.4, 0), "Floor")
	for _ = 1, 40 do
		local z = rand(-200, 200)
		if math.abs(z) > 10 then
			place(model, if chance(0.5) then "Weed1" else "Weed2", CFrame.new(P(-FACE - rand(0.3, 3.4), GROUND, z)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
		end
	end
	for _ = 1, 16 do
		place(model, if chance(0.5) then "Weed1" else "Weed2", CFrame.new(P(104 + FACE + rand(0.3, 3), GROUND, rand(-94, 94))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for _ = 1, 12 do
		place(model, if chance(0.5) then "Grass1" else "Grass2", CFrame.new(P(rand(-56, -14), GROUND, (if chance(0.5) then 1 else -1) * rand(5.6, 7.5))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for _ = 1, 10 do
		place(model, "Clover", CFrame.new(P(rand(-54, -14), GROUND + 0.02, (if chance(0.5) then 1 else -1) * rand(14, 120))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	sign(model, P(-34, GROUND, 14), -Vector3.xAxis)
	for _, z in { -120, -60, 0, 60, 120 } do
		local from = P(-44, 24, z * 1.1)
		local rig = block(model, "FacadeFill", Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(from, P(-FACE, 7, z)), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
		addLight("SpotLight", rig, LIGHTS.Fill, false, Enum.NormalId.Front)
	end
	local pole = P(-24, GROUND, -13)
	block(model, "FlagBase", Vector3.new(2.4, 0.8, 2.4), CFrame.new(pole + Vector3.new(0, 0.4, 0)), COLORS.Trim, "Concrete")
	block(model, "FlagPole", Vector3.new(30, 0.4, 0.4), CFrame.new(pole + Vector3.new(0, 15.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), COLORS.Pole, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	block(model, "FlagBall", Vector3.new(0.8, 0.8, 0.8), CFrame.new(pole + Vector3.new(0, 31.1, 0)), Color3.fromRGB(176, 150, 86), Enum.Material.Metal, nil, Enum.PartType.Ball)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SchoolSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.lookAt(P(-46, walkTop + 0.1, 0), P(0, walkTop + 0.1, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = model
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
end

local function lawnRegion(): (Vector3, Vector3)
	return P(-132, GROUND - 8, -STREET_Z), P(292, GROUND, STREET_Z)
end
local function worldBox(low: Vector3, high: Vector3): (Vector3, Vector3)
	local a = ROT * low
	local b = ROT * high
	return Vector3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)), Vector3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end

local function encode(value: any): any
	if typeof(value) == "Color3" then
		return { "Color3", value.R, value.G, value.B }
	end
	return value
end

local function decode(value: any): any
	if type(value) == "table" and value[1] == "Color3" then
		return Color3.new(value[2], value[3], value[4])
	end
	return value
end

local function isEffect(instance: Instance): boolean
	for _, className in EFFECT_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function revertLighting(): string
	local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
	if not backup then
		return "no backup"
	end
	local saved = HttpService:JSONDecode(backup:GetAttribute("Values") :: string)
	if backup:GetAttribute("Format") == LIGHTING_FORMAT then
		for key, value in saved do
			(Lighting :: any)[key] = decode(value)
		end
		for _, child in Lighting:GetChildren() do
			if child:GetAttribute(OWNED) then
				child:Destroy()
			end
		end
		local stored = backup:FindFirstChild("Effects")
		if stored then
			for _, child in stored:GetChildren() do
				child.Parent = Lighting
			end
		end
		local terrain = Workspace.Terrain
		local low, high = backup:GetAttribute("TerrainMin"), backup:GetAttribute("TerrainMax")
		if typeof(low) == "Vector3" and typeof(high) == "Vector3" then
			terrain:FillBlock(CFrame.new((low + high) / 2), high - low + Vector3.new(0, 12, 0), Enum.Material.Air)
		end
		for materialName, value in { Grass = backup:GetAttribute("GrassColor"), LeafyGrass = backup:GetAttribute("LeafyGrassColor") } do
			if typeof(value) == "Color3" then
				terrain:SetMaterialColor((Enum.Material :: any)[materialName], value)
			end
		end
	else
		for key, value in saved.Lighting do
			(Lighting :: any)[key] = decode(value)
		end
		for name, values in saved.Effects do
			local instance = Lighting:FindFirstChild(name)
			if instance then
				for key, value in values do
					(instance :: any)[key] = decode(value)
				end
			end
		end
		for _, name in saved.Created do
			local instance = Lighting:FindFirstChild(name)
			if instance then
				instance:Destroy()
			end
		end
	end
	backup:Destroy()
	return "restored"
end

local function applyLighting(): string
	revertLighting()
	local backup = Instance.new("Folder")
	backup.Name = BACKUP_NAME
	backup:SetAttribute("Format", LIGHTING_FORMAT)
	local values = {}
	local target = Lighting :: any
	for key, value in LIGHTING_PROPS do
		values[key] = encode(target[key])
		target[key] = value
	end
	backup:SetAttribute("Values", HttpService:JSONEncode(values))
	local stored = Instance.new("Folder")
	stored.Name = "Effects"
	stored.Parent = backup
	for _, child in Lighting:GetChildren() do
		if isEffect(child) then
			child.Parent = stored
		end
	end
	for _, child in (kit:FindFirstChild("Lighting") :: Instance):GetChildren() do
		local copy = child:Clone()
		copy:SetAttribute(OWNED, true)
		copy.Parent = Lighting
	end
	local terrain = Workspace.Terrain
	local low, high = lawnRegion()
	local worldLow, worldHigh = worldBox(low, high)
	local region = Region3.new(worldLow - Vector3.new(0, 4, 0), worldHigh + Vector3.new(0, 4, 0)):ExpandToGrid(4)
	local materials = terrain:ReadVoxels(region, 4)
	local occupied = false
	for x = 1, materials.Size.X do
		for y = 1, materials.Size.Y do
			for z = 1, materials.Size.Z do
				if materials[x][y][z] ~= Enum.Material.Air then
					occupied = true
				end
			end
		end
	end
	local terrainNote = "lawn skipped (terrain already there)"
	if not occupied then
		backup:SetAttribute("TerrainMin", worldLow)
		backup:SetAttribute("TerrainMax", worldHigh)
		backup:SetAttribute("GrassColor", terrain:GetMaterialColor(Enum.Material.Grass))
		backup:SetAttribute("LeafyGrassColor", terrain:GetMaterialColor(Enum.Material.LeafyGrass))
		terrain:SetMaterialColor(Enum.Material.Grass, GRASS_COLORS.Grass)
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, GRASS_COLORS.LeafyGrass)
		terrain:FillBlock(ROT * CFrame.new((low + high) / 2), high - low, Enum.Material.Grass)
		for _ = 1, 24 do
			local spot = Vector3.new(rand(low.X + 10, high.X - 10), high.Y - 1, rand(low.Z + 10, high.Z - 10))
			terrain:FillBlock(ROT * CFrame.new(spot) * CFrame.Angles(0, rand(0, math.pi), 0), Vector3.new(rand(10, 24), 2, rand(10, 24)), Enum.Material.LeafyGrass)
		end
		terrain:FillBlock(ROT * CFrame.new(P(-79.4, GROUND - 2, 0)), Vector3.new(27, 8, high.Z - low.Z), Enum.Material.Air)
		for _, r in RECTS do
			terrain:FillBlock(ROT * CFrame.new(P((r.x0 + r.x1) / 2, GROUND - 2, (r.z0 + r.z1) / 2)), Vector3.new(r.x1 - r.x0 + FACE * 2, 8, r.z1 - r.z0 + FACE * 2), Enum.Material.Air)
		end
		for _, spec in { { -62, 0, 8.6, high.Z - low.Z }, { -34, 0, 50, 10.4 }, { -FACE - 7, 0, 18, 18.4 } } do
			terrain:FillBlock(ROT * CFrame.new(P(spec[1], GROUND - 2, spec[2])), Vector3.new(spec[3], 8, spec[4]), Enum.Material.Air)
		end
		terrainNote = "lawn filled"
	end
	backup.Parent = ServerStorage
	return terrainNote
end

return function(mode: "plan" | "apply" | "revert"): string
	assert(game.PlaceId == PLACE_ID, "This recipe targets Jxsonxn's Place (" .. PLACE_ID .. ")")
	local found = ServerStorage:FindFirstChild(KIT_NAME)
	if mode == "plan" then
		local lines = { "Horror school v" .. BUILD_VERSION .. " plan" }
		table.insert(lines, "Kit: " .. tostring(found ~= nil))
		if found then
			for _, folder in found:GetChildren() do
				table.insert(lines, string.format("  %s: %d items", folder.Name, #folder:GetChildren()))
			end
		end
		local kinds = {}
		for _, r in RECTS do
			kinds[r.Kind] = (kinds[r.Kind] or 0) + 1
		end
		for kind, count in kinds do
			table.insert(lines, string.format("  %s x%d", kind, count))
		end
		table.insert(lines, "Existing model: " .. tostring(Workspace:FindFirstChild(MODEL_NAME) ~= nil))
		local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
		table.insert(lines, "Lighting backup: " .. (if backup then "format " .. tostring(backup:GetAttribute("Format") or 3) else "none"))
		return table.concat(lines, "\n")
	end
	if mode == "revert" then
		local model = Workspace:FindFirstChild(MODEL_NAME)
		if model then
			model:Destroy()
		end
		local folder = MaterialService:FindFirstChild(MATERIAL_FOLDER)
		if folder then
			folder:Destroy()
		end
		return "Removed school: " .. tostring(model ~= nil) .. ", materials removed: " .. tostring(folder ~= nil) .. ", lighting: " .. revertLighting()
	end
	assert(mode == "apply", "Unknown mode " .. tostring(mode))
	assert(found and found:IsA("Folder"), "Missing ServerStorage." .. KIT_NAME)
	kit = found
	rng = Random.new(SEED)
	counts = { Parts = 0, Meshes = 0, Lights = 0, Shadows = 0 }
	local _, size = bounds(template(WINDOW_KIND))
	windowSize = size
	ensureMaterials()
	local existing = Workspace:FindFirstChild(MODEL_NAME)
	if existing then
		existing:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = MODEL_NAME
	root:SetAttribute("BuildVersion", BUILD_VERSION)
	planOpenings()
	planWindows()
	structure(root)
	finishWalls(root)
	doorFrames(root)
	entrance(root)
	ceilingDamage(root)
	rooms(root)
	moonShafts(root)
	grounds(root)
	root:PivotTo(ROT * root:GetPivot())
	root.Parent = Workspace
	local terrainNote = applyLighting()
	return string.format("Built %s v%d: %d rooms, %d parts, %d mesh parts, %d lights (%d with shadows), %d windows, %s", MODEL_NAME, BUILD_VERSION, #RECTS, counts.Parts, counts.Meshes, counts.Lights, counts.Shadows, #windows, terrainNote)
end
