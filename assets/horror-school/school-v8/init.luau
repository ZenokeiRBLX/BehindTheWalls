local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Remesh = require(script.Remesh)

local BUILD_VERSION = 8
local LIGHTING_FORMAT = 5
local SEED = 20261216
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

local CEIL = 34
local PARAPET = 40
local WALL = 1
local INSET = WALL / 2
local OUTER = 1.4
local FACE = OUTER - INSET
local GROUND = -2.1
local SILL = 4
local DADO = 8
local RAIL = 20
local BASE_H = 0.9
local DOOR_SCALE = 3
local DOOR_GAP_W = 6 / 1.4 * DOOR_SCALE
local DOOR_GAP_H = 11.6 / 1.4 * DOOR_SCALE
local DOOR_FRAME_W = 5.72 * DOOR_SCALE
local DOOR_FRAME_H = 8.86 * DOOR_SCALE
local FRONT_SCALE = 1.75
local FRAME_MARGIN = 0.3
local WINDOW_KIND = "Window_B_Tall"
local WINDOW_SCALE = 1.8
local WINDOW_PITCH = 28
local BAY = 20
local TILE = 5
local CEIL_PERIOD = TILE * 6
local STAIN_CHANCE = 0.4
local COBWEB_SCALE = 1.8
local CLOCK_SIZE = 3.2
local BREACH_W = 15
local BREACH_H = 23
local ENTITY_HEIGHT = 24
local ENTITY_WIDTH = 12
local TOWER = { X0 = 4, X1 = 28, Half = 12, Top = 76, ClockY = 63, ClockSize = 12, Band = 53, LancetY = 46, Spire = 24 }

local MATERIALS = {
	WallUpper = { Name = "HS_WallUpper", Base = Enum.Material.Plaster, Color = "rbxassetid://135140186986304", Normal = "rbxassetid://105103098383088", Roughness = "rbxassetid://110525821696210", StudsPerTile = 12, Organic = true },
	WallLower = { Name = "HS_WallLower", Base = Enum.Material.Plaster, Color = "rbxassetid://115159668005096", Normal = "rbxassetid://99164511644585", Roughness = "rbxassetid://122846618111245", StudsPerTile = 10, Organic = true },
	Floor = { Name = "HS_Floor", Base = Enum.Material.WoodPlanks, Color = "rbxassetid://81153564489975", Normal = "rbxassetid://104651960700208", Roughness = "rbxassetid://121157442387473", StudsPerTile = 14, Organic = false },
	Ceiling = { Name = "HS_Ceiling", Base = Enum.Material.Plaster, Color = "rbxassetid://84561312613931", Normal = "rbxassetid://118514838508649", Roughness = "rbxassetid://113500599056401", StudsPerTile = CEIL_PERIOD, Organic = false },
	CeilingStained = { Name = "HS_CeilingStained", Base = Enum.Material.Plaster, Color = "rbxassetid://74694956509848", Normal = "rbxassetid://118514838508649", Roughness = "rbxassetid://113500599056401", StudsPerTile = CEIL_PERIOD, Organic = false },
	Brick = { Name = "HS_Brick", Base = Enum.Material.Brick, Color = "rbxassetid://121954877699232", Normal = "rbxassetid://98913893153108", Roughness = "rbxassetid://89047412553482", StudsPerTile = 6, Organic = false },
	Concrete = { Name = "HS_Concrete", Base = Enum.Material.Concrete, Color = "rbxassetid://118412914533145", Normal = "rbxassetid://84015467822437", Roughness = "rbxassetid://138293066756799", StudsPerTile = 10, Organic = true },
	Walk = { Name = "HS_Walk", Base = Enum.Material.Pavement, Color = "rbxassetid://114758215045954", Normal = "rbxassetid://103894874353535", Roughness = "rbxassetid://121978463638863", StudsPerTile = 14, Organic = true },
	Asphalt = { Name = "HS_Asphalt", Base = Enum.Material.Asphalt, Color = "rbxassetid://113757385742286", Normal = "rbxassetid://134704620255399", Roughness = "rbxassetid://110057873713180", StudsPerTile = 16, Organic = true },
	Trim = { Name = "HS_Trim", Base = Enum.Material.Wood, Color = "rbxassetid://111822518478499", Normal = "rbxassetid://81296245561227", Roughness = "rbxassetid://106092541126873", StudsPerTile = 6, Organic = false },
	Roof = { Name = "HS_Roof", Base = Enum.Material.Asphalt, Color = "rbxassetid://125507992610368", Normal = "rbxassetid://105036168764779", Roughness = "rbxassetid://93317580309470", StudsPerTile = 12, Organic = true },
}

local COLORS = {
	Brick = Color3.fromRGB(226, 216, 212),
	Trim = Color3.fromRGB(232, 228, 220),
	DoorStain = Color3.fromRGB(104, 80, 70),
	Road = Color3.fromRGB(196, 196, 202),
	Walk = Color3.fromRGB(214, 212, 208),
	Curb = Color3.fromRGB(196, 194, 190),
	WallUpper = Color3.fromRGB(188, 204, 194),
	WallLower = Color3.fromRGB(204, 216, 208),
	Ceiling = Color3.fromRGB(168, 170, 162),
	Floor = Color3.fromRGB(236, 226, 216),
	HallFloor = Color3.fromRGB(206, 196, 188),
	Roof = Color3.fromRGB(190, 190, 190),
	Lath = Color3.fromRGB(96, 74, 52),
	Base = Color3.fromRGB(236, 226, 214),
	Glass = Color3.fromRGB(150, 160, 166),
	Paper = Color3.fromRGB(224, 220, 206),
	Ink = Color3.fromRGB(38, 34, 32),
	Plaque = Color3.fromRGB(34, 34, 36),
	Engrave = Color3.fromRGB(226, 216, 196),
	Pole = Color3.fromRGB(150, 152, 156),
	Tube = Color3.fromRGB(224, 240, 228),
	DimTube = Color3.fromRGB(150, 170, 156),
	DeadTube = Color3.fromRGB(92, 98, 92),
	Housing = Color3.fromRGB(168, 170, 164),
	DeadBulb = Color3.fromRGB(70, 66, 60),
	RedBulb = Color3.fromRGB(255, 52, 44),
	SignBox = Color3.fromRGB(26, 24, 24),
	ExitText = Color3.fromRGB(255, 46, 40),
	Gouge = Color3.fromRGB(30, 22, 20),
	RawPlaster = Color3.fromRGB(214, 204, 184),
	Paint = Color3.fromRGB(110, 14, 12),
	Scrape = Color3.fromRGB(40, 30, 24),
	Belfry = Color3.fromRGB(10, 8, 8),
	Spire = Color3.fromRGB(30, 28, 30),
	ChartWood = Color3.fromRGB(198, 176, 134),
	Pencil = Color3.fromRGB(56, 52, 48),
	Cord = Color3.fromRGB(24, 22, 20),
	Void = Color3.fromRGB(8, 8, 8),
}

local LIGHTS = {
	Tube = { Color = Color3.fromRGB(222, 238, 226), Brightness = 3.2, Range = 60, Angle = 105 },
	TubeGlow = { Color = Color3.fromRGB(222, 238, 226), Brightness = 0.7, Range = 28 },
	Emergency = { Color = Color3.fromRGB(255, 34, 30), Brightness = 1.1, Range = 34 },
	Exit = { Color = Color3.fromRGB(255, 40, 34), Brightness = 0.8, Range = 14 },
	Desk = { Color = Color3.fromRGB(255, 176, 108), Brightness = 1.3, Range = 14 },
	Porch = { Color = Color3.fromRGB(255, 186, 120), Brightness = 1, Range = 28 },
	Street = { Brightness = 1.4, Range = 42 },
	Fill = { Color = Color3.fromRGB(150, 144, 172), Brightness = 0.6, Range = 90, Angle = 70 },
	Moon = { Color = Color3.fromRGB(226, 130, 136), Brightness = 0.45, Range = 34, Angle = 110 },
	MoonShaft = { Color = Color3.fromRGB(255, 128, 134), Brightness = 1.8, Range = 60, Angle = 24 },
}

local GRASS_COLORS = {
	Grass = Color3.fromRGB(0, 88, 0),
	LeafyGrass = Color3.fromRGB(107, 132, 110),
}

local LIGHTING_PROPS = {
	ClockTime = 23.75,
	GeographicLatitude = -49,
	Brightness = 1.6,
	Ambient = Color3.fromRGB(20, 26, 24),
	OutdoorAmbient = Color3.fromRGB(205, 176, 196),
	ColorShift_Top = Color3.fromRGB(255, 96, 100),
	ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
	EnvironmentDiffuseScale = 0.5,
	EnvironmentSpecularScale = 0.2,
	ExposureCompensation = 0.2,
	ShadowSoftness = 0.25,
	GlobalShadows = true,
	FogStart = 0,
	FogEnd = 100000,
}

local EFFECTS: { [string]: { [string]: any } } = {
	Atmosphere = { Density = 0.2, Offset = 0, Color = Color3.fromRGB(70, 60, 74), Decay = Color3.fromRGB(40, 30, 40), Glare = 0, Haze = 1 },
	ColorCorrectionEffect = { Brightness = 0, Contrast = 0.16, Saturation = -0.22, TintColor = Color3.fromRGB(236, 246, 240), Enabled = true },
	BloomEffect = { Intensity = 0.35, Size = 28, Threshold = 1.4, Enabled = true },
	BlurEffect = { Enabled = false },
	DepthOfFieldEffect = { Enabled = false },
	SunRaysEffect = { Enabled = false },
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
	{ Id = "Lobby", Kind = "Lobby", Hall = true, x0 = 0, x1 = 60, z0 = -27, z1 = 27, Lights = { "On", "Flicker", "Emergency" }, Windows = { W = {} } },
	{ Id = "FrontHall", Kind = "Corridor", Hall = true, x0 = 60, x1 = 100, z0 = -207, z1 = 207, Shadows = { 6, 15 }, Holes = { { 87, 50, 7, 9 }, { 69, -127, 7, 8 } } },
	{ Id = "NorthHall", Kind = "Corridor", Hall = true, x0 = 60, x1 = 330, z0 = 207, z1 = 247, Shadows = { 7 }, Holes = { { 178, 237, 8, 7 } } },
	{ Id = "SouthHall", Kind = "Corridor", Hall = true, x0 = 60, x1 = 330, z0 = -247, z1 = -207, Shadows = {}, Holes = { { 141, -217, 8, 7 } } },
	{ Id = "101", Kind = "Office", Label = "OFFICE", x0 = 0, x1 = 60, z0 = 27, z1 = 117, Door = { "S", 45 }, Lights = { "Dead", "Dead", "Dead" } },
	{ Id = "102", Kind = "Class", x0 = 0, x1 = 60, z0 = 117, z1 = 207, Door = { "E", 132 }, Board = "S", Style = "Lesson", Text = "QUIZ FRIDAY", Lights = { "OnShadow", "Dead", "Dead" } },
	{ Id = "103", Kind = "Class", x0 = 0, x1 = 60, z0 = -117, z1 = -27, Door = { "E", -102 }, Board = "S", Style = "Turned", Text = "WHO IS STILL HERE?", Lights = { "Dead", "Flicker", "Dead" } },
	{ Id = "104", Kind = "Class", x0 = 0, x1 = 60, z0 = -207, z1 = -117, Door = { "E", -132 }, Board = "N", Style = "Wrecked", Text = "DON'T LET IT SEE YOU", Scrawl = "IT FITS NOW", Lights = { "Dead", "Dead", "Fallen" }, Holes = { { 18, -150, 8, 9 } } },
	{ Id = "105", Kind = "Class", x0 = 100, x1 = 160, z0 = 57, z1 = 147, Door = { "W", 132 }, Board = "N", Style = "Stacked", Text = "228", Chart = true, Lights = { "Dead", "Emergency", "Dead" } },
	{ Id = "Library", Kind = "Library", Label = "LIBRARY", x0 = 100, x1 = 160, z0 = -57, z1 = 57, Door = { "W", 0 }, Lights = { "Dead", "Flicker", "Dead", "Dead" }, Windows = { E = { -44, -20, 20, 44 } } },
	{ Id = "106", Kind = "Class", x0 = 100, x1 = 160, z0 = -147, z1 = -57, Door = { "W", -132 }, Board = "S", Style = "Circle", Text = "IT KNOWS YOUR NAME", Lights = { "Flicker", "Dead", "Swung" } },
	{ Id = "201", Kind = "Class", x0 = 60, x1 = 150, z0 = 247, z1 = 307, Door = { "S", 135 }, Board = "E", Style = "Lesson", Text = "STAY IN YOUR SEATS", Lights = { "On", "Dead", "Dead" } },
	{ Id = "202", Kind = "Class", x0 = 150, x1 = 240, z0 = 247, z1 = 307, Door = { "S", 225 }, Board = "E", Style = "Pile", Text = "DON'T TURN AROUND", Lights = { "Dead", "Dead", "Emergency" } },
	{ Id = "203", Kind = "Class", x0 = 240, x1 = 330, z0 = 247, z1 = 307, Door = { "S", 255 }, Board = "W", Style = "Wrecked", Text = "THE BELL NEVER RANG", Scrawl = "IT GREW", Lights = { "Dead", "Fallen", "Flicker" }, Holes = { { 294, 270, 9, 8 } } },
	{ Id = "204", Kind = "Class", x0 = 100, x1 = 180, z0 = 147, z1 = 207, Door = { "N", 165 }, Board = "E", Style = "Turned", Text = "IT GREW AGAIN", Lights = { "Dead", "Swung", "Dead" } },
	{ Id = "205", Kind = "Class", x0 = 180, x1 = 260, z0 = 147, z1 = 207, Door = { "N", 245 }, Board = "E", Style = "Stacked", Text = "HOMEWORK: HIDE", Lights = { "Flicker", "Dead", "Dead" } },
	{ Id = "206", Kind = "Storage", Label = "STORAGE", x0 = 260, x1 = 330, z0 = 147, z1 = 207, Door = { "N", 280 }, Lights = { "Dead", "Dead" } },
	{ Id = "207", Kind = "Class", x0 = 60, x1 = 150, z0 = -307, z1 = -247, Door = { "N", 135 }, Board = "E", Style = "Circle", Text = "WE ARE STILL HERE", Lights = { "Dead", "Emergency", "Dead" } },
	{ Id = "208", Kind = "Class", x0 = 150, x1 = 240, z0 = -307, z1 = -247, Door = { "N", 225 }, Board = "E", Style = "Lesson", Text = "SPELLING TEST", Lights = { "Dead", "On", "Dead" } },
	{ Id = "209", Kind = "Class", x0 = 240, x1 = 330, z0 = -307, z1 = -247, Door = { "N", 255 }, Board = "W", Style = "Pile", Text = "LET US OUT", Lights = { "Dead", "Dead", "Dead" } },
	{ Id = "210", Kind = "Class", x0 = 100, x1 = 180, z0 = -207, z1 = -147, Door = { "S", 165 }, Board = "E", Style = "Wrecked", Text = "NO RUNNING IN THE HALLS", Scrawl = "DON'T LOOK UP", Lights = { "Flicker", "Dead", "Fallen" }, Holes = { { 150, -170, 9, 8 } } },
	{ Id = "211", Kind = "Class", x0 = 180, x1 = 260, z0 = -207, z1 = -147, Door = { "S", 245 }, Board = "E", Style = "Turned", Text = "WHERE DID EVERYONE GO?", Lights = { "Dead", "Dead", "Swung" } },
	{ Id = "212", Kind = "Lounge", Label = "LOUNGE", x0 = 260, x1 = 330, z0 = -207, z1 = -147, Door = { "S", 280 }, Lights = { "Flicker", "Dead" } },
}

local EXITS: { { any } } = {
	{ "Front", "Lobby", "W", 0 },
	{ "Exit", "NorthHall", "W", 227 },
	{ "Exit", "NorthHall", "E", 227 },
	{ "Exit", "SouthHall", "W", -227 },
	{ "Exit", "SouthHall", "E", -227 },
	{ "Yard", "Library", "E", 0 },
}

local BREACHES: { { any } } = {
	{ "103", "E", -60 },
	{ "202", "S", 190 },
	{ "211", "S", 205 },
	{ "204", "N", 125 },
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
	"IT CAN'T FIT\nTHROUGH THE\nDOORS",
	"MISSING\nGRADE 3",
	"DO NOT\nUSE THE\nNORTH HALL",
	"THEY MADE\nTHE DOORS\nBIGGER",
	"IT WAS\nTALLER THAN\nTHE CEILING",
	"LOST CAT\nPLEASE\nCALL",
}

local WRITING = {
	"IT GREW",
	"IT FITS NOW",
	"THEY MADE THE DOORS BIGGER",
	"DON'T LOOK UP",
	"IT CAN HEAR YOU",
	"STAY UNDER THE DESKS",
	"IT IS STILL HERE",
	"THE CEILINGS WERE NEVER THIS HIGH",
}

local SMALL = { CanCollide = false, CanTouch = false, CastShadow = false }
local GHOST = { CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 1 }

type Rect = { u0: number, u1: number, v0: number, v1: number }
type Opening = { axis: string, fixed: number, u: number, kind: string, rect: Spec, side: string, gap: Rect }
type WindowSpec = { axis: string, fixed: number, u: number, side: string, rect: Spec, state: string }
type Frame = { origin: Vector3, into: Vector3, across: Vector3, depth: number, half: number, s: number, doorU: number, board: string, back: string, doorSide: string, otherSide: string }
local rng = Random.new(SEED)
local counts = { Parts = 0, Meshes = 0, Lights = 0, Shadows = 0 }
local writingIndex = 0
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
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = MATERIAL_FOLDER
		folder.Parent = MaterialService
	end
	local wanted = {}
	for _, spec in MATERIALS do
		wanted[spec.Name] = true
		local found = folder:FindFirstChild(spec.Name)
		if found and not found:IsA("MaterialVariant") then
			found:Destroy()
			found = nil
		end
		local item = found or Instance.new("MaterialVariant")
		local target = item :: any
		local values: { [string]: any } = {
			Name = spec.Name,
			BaseMaterial = spec.Base,
			ColorMap = spec.Color,
			NormalMap = spec.Normal,
			RoughnessMap = spec.Roughness,
			MetalnessMap = "",
			StudsPerTile = spec.StudsPerTile,
			MaterialPattern = if spec.Organic then Enum.MaterialPattern.Organic else Enum.MaterialPattern.Regular,
		}
		for key, value in values do
			if target[key] ~= value then
				target[key] = value
			end
		end
		item.Parent = folder
	end
	for _, child in folder:GetChildren() do
		if not wanted[child.Name] then
			child:Destroy()
		end
	end
	return folder :: Folder
end

local function materialOf(key: string): (Enum.Material, string)
	local spec = MATERIALS[key]
	assert(spec, "Unknown material " .. key)
	return spec.Base, spec.Name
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
	Marker = Font.fromEnum(Enum.Font.PermanentMarker),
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
	local _, unscaled = bounds(template("FrontDoor"))
	local size = unscaled * FRONT_SCALE
	return { u0 = -size.X / 2 + FRAME_MARGIN, u1 = size.X / 2 - FRAME_MARGIN, v0 = 0, v1 = size.Y - FRAME_MARGIN }
end

local function clock(parent: Instance, cframe: CFrame, diameter: number?, glow: boolean?)
	local d = diameter or CLOCK_SIZE
	local part = block(parent, "Clock", Vector3.new(0.3 + d * 0.02, d, d), cframe, Color3.fromRGB(30, 28, 26), Enum.Material.Wood, SMALL, Enum.PartType.Cylinder)
	local gui = surfaceGui(part, Enum.NormalId.Right, math.clamp(150 / d, 12, 60), if glow then 0.2 else 1)
	if glow then
		gui.Brightness = 1.3
	end
	local faceFrame = Instance.new("Frame")
	faceFrame.Size = UDim2.fromScale(0.84, 0.84)
	faceFrame.Position = UDim2.fromScale(0.08, 0.08)
	faceFrame.BackgroundColor3 = Color3.fromRGB(214, 206, 184)
	faceFrame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = faceFrame
	if d > 6 then
		for k = 0, 11 do
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = UDim2.fromScale(0.5, 0.5)
			holder.Size = UDim2.fromScale(1, 1)
			holder.Rotation = k * 30
			holder.Parent = faceFrame
			local mark = Instance.new("Frame")
			mark.BorderSizePixel = 0
			mark.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
			mark.AnchorPoint = Vector2.new(0.5, 0)
			mark.Position = UDim2.fromScale(0.5, 0.04)
			mark.Size = UDim2.fromScale(if k % 3 == 0 then 0.05 else 0.025, 0.09)
			mark.Parent = holder
		end
	end
	for _, hand in { { 0.26, 0.05, 106 }, { 0.38, 0.035, 198 } } do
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

local function snapLine(value: number, anchor: number): number
	return anchor + math.round((value - anchor) / TILE) * TILE
end

local function snapCell(value: number, anchor: number): number
	return anchor + (math.floor((value - anchor) / TILE) + 0.5) * TILE
end

local function troffer(parent: Instance, r: Spec, x: number, z: number, longX: boolean, state: string)
	local cx = if longX then snapLine(x, r.x1) else snapCell(x, r.x1)
	local cz = if longX then snapCell(z, r.z0) else snapLine(z, r.z0)
	local hx = if longX then TILE else TILE / 2
	local hz = if longX then TILE / 2 else TILE
	for _, h in r.CeilingHoles do
		if h.u1 > cx - hx + 0.01 and h.u0 < cx + hx - 0.01 and h.v1 > cz - hz + 0.01 and h.v0 < cz + hz - 0.01 then
			return
		end
	end
	local model = group(parent, "Troffer")
	local base = CFrame.new(P(cx, CEIL, cz)) * CFrame.Angles(0, if longX then 0 else math.rad(90), 0)
	local fallen = state == "Fallen"
	local hanging = state == "Swung"
	local dim = state == "Flicker" or hanging
	local lit = dim or state == "On" or state == "OnShadow"
	local pose = base
	if hanging then
		local s = if chance(0.5) then 1 else -1
		local angle = math.rad(rand(16, 28))
		pose = base * CFrame.new(s * TILE, 0, 0) * CFrame.Angles(0, 0, s * angle) * CFrame.new(-s * TILE, 0, 0)
		local drop = 2 * TILE * math.sin(angle)
		block(parent, "SnappedCord", Vector3.new(0.12, drop, 0.12), base * CFrame.new(-s * (TILE - 0.6), -drop / 2, 0), COLORS.Cord, Enum.Material.Fabric, SMALL)
	elseif fallen then
		local floor = P(cx + rand(-3, 3), 0.5, cz + rand(-3, 3))
		pose = CFrame.new(floor) * CFrame.Angles(0, rand(0, math.pi * 2), 0) * CFrame.Angles(math.rad(rand(3, 8)), 0, math.rad(180 + rand(-5, 5)))
		for _, k in { -1, 1 } do
			local length = rand(3, 7)
			block(parent, "SnappedCord", Vector3.new(0.12, length, 0.12), base * CFrame.new(k * TILE * 0.6, -length / 2, 0) * CFrame.Angles(math.rad(rand(-6, 6)), 0, math.rad(rand(-6, 6))), COLORS.Cord, Enum.Material.Fabric, SMALL)
		end
		for _ = 1, 6 do
			local spot = floor + Vector3.new(rand(-5, 5), -0.47, rand(-5, 5))
			block(parent, "GlassBit", Vector3.new(rand(0.2, 0.6), 0.04, rand(0.2, 0.6)), CFrame.new(spot) * CFrame.Angles(0, rand(0, math.pi * 2), 0), COLORS.Glass, Enum.Material.Glass, { Transparency = 0.4, CanCollide = false, CastShadow = false, CanTouch = false })
		end
	end
	if hanging or fallen then
		block(parent, "TrofferGap", Vector3.new(TILE * 2 - 0.1, 0.08, TILE - 0.1), base * CFrame.new(0, -0.04, 0), COLORS.Void, Enum.Material.SmoothPlastic, SMALL)
	end
	block(model, "Housing", Vector3.new(TILE * 2 - 0.1, 0.5, TILE - 0.1), pose * CFrame.new(0, -0.05, 0), COLORS.Housing, Enum.Material.Metal, SMALL)
	local tube = if not lit then COLORS.DeadTube elseif dim then COLORS.DimTube else COLORS.Tube
	local diffuser = block(model, "Diffuser", Vector3.new(TILE * 2 - 0.7, 0.1, TILE - 0.7), pose * CFrame.new(0, -0.32, 0), tube, if lit then Enum.Material.Neon else Enum.Material.Glass, SMALL)
	if fallen then
		settle(model, ORIGIN.Y)
	end
	if lit then
		addLight("SurfaceLight", diffuser, LIGHTS.Tube, state == "OnShadow", Enum.NormalId.Bottom, if dim then 0.45 else 1)
		local glow = block(model, "Glow", Vector3.new(0.4, 0.4, 0.4), pose * CFrame.new(0, -4, 0), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
		addLight("PointLight", glow, LIGHTS.TubeGlow, false, nil, if dim then 0.5 else 1)
	end
	tagLight(diffuser, if state == "Emergency" then "Dead" else state)
	if state == "Emergency" then
		block(model, "EmergencyBox", Vector3.new(2.6, 0.8, 1.1), base * CFrame.new(0, -0.4, TILE), COLORS.SignBox, Enum.Material.Metal, SMALL)
		local lens = block(model, "EmergencyLens", Vector3.new(2, 0.4, 0.7), base * CFrame.new(0, -0.95, TILE), COLORS.RedBulb, Enum.Material.Neon, SMALL)
		addLight("PointLight", lens, LIGHTS.Emergency, false)
		tagLight(lens, "Emergency")
	end
end

local function window(parent: Instance, center: Vector3, inward: Vector3, state: string, moon: number)
	local item = place(parent, WINDOW_KIND, CFrame.lookAt(center, center + inward), "Center", { Scale = WINDOW_SCALE })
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
			local base = center - Vector3.new(0, windowSize.Y / 2 - 1.2 * WINDOW_SCALE, 0) + across * side * rand(1.2, 3) * WINDOW_SCALE
			local shard = Instance.new("WedgePart")
			shard.Name = "Shard"
			shard.Anchored = true
			shard.Size = Vector3.new(0.08, rand(1, 1.8) * WINDOW_SCALE, rand(1.2, 2.2) * WINDOW_SCALE)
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
		for i, height in { -3.4, -1.2, 0.9, 2.8 } do
			local tilt = if i == 2 then rand(-14, 14) else rand(-4, 4)
			local y = height * WINDOW_SCALE
			local plank = CFrame.lookAt(center + inward * 0.95 + Vector3.new(0, y, 0), center + inward * 3 + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(tilt))
			place(parent, "Beam10", plank, "Center", { Size = Vector3.new(windowSize.X + 0.8, 1.5, 0.32) }).Name = "Plank"
		end
	end
	return item
end

local function cobweb(parent: Instance, corner: Vector3, intoRoom: Vector3, name: string?)
	local reach = 2.4 * COBWEB_SCALE
	place(parent, name or "CobwebB", facingAt(corner + intoRoom.Unit * reach - Vector3.new(0, reach, 0), intoRoom), "Center", { Scale = COBWEB_SCALE })
end

local function hole(parent: Instance, h: any)
	local w, d = h.u1 - h.u0, h.v1 - h.v0
	local x, z = (h.u0 + h.u1) / 2, (h.v0 + h.v1) / 2
	block(parent, "HoleShadow", Vector3.new(w, 0.04, d), CFrame.new(P(x, CEIL + 0.33, z)), COLORS.Void, Enum.Material.SmoothPlastic, SMALL)
	if h.kind == "Gap" then
		if chance(0.6) then
			local spot = P(x + rand(-4, 4), 0.12, z + rand(-4, 4))
			block(parent, "FallenTile", Vector3.new(TILE - 0.2, 0.2, TILE - 0.2), CFrame.new(spot) * CFrame.Angles(math.rad(rand(-3, 3)), rand(0, math.pi * 2), math.rad(rand(-3, 3))), COLORS.Ceiling, "Ceiling", SMALL)
		end
		return
	end
	for k = 1, math.round(w / TILE) - 1 do
		block(parent, "GridBar", Vector3.new(0.16, 0.16, d), CFrame.new(P(h.u0 + k * TILE, CEIL + 0.08, z)), COLORS.Housing, Enum.Material.Metal, SMALL)
	end
	for k = 1, math.round(d / TILE) - 1 do
		block(parent, "GridBar", Vector3.new(w, 0.16, 0.16), CFrame.new(P(x, CEIL + 0.08, h.v0 + k * TILE)), COLORS.Housing, Enum.Material.Metal, SMALL)
	end
	local barLength = rand(4, 7)
	block(parent, "GridBar", Vector3.new(0.16, 0.16, barLength), CFrame.new(P(h.u0 + rand(0.5, w - 0.5), CEIL, h.v0)) * CFrame.Angles(math.rad(rand(35, 60)), 0, 0) * CFrame.new(0, 0, barLength / 2), COLORS.Housing, Enum.Material.Metal, SMALL)
	local tile = TILE - 0.2
	block(parent, "HangingTile", Vector3.new(tile, 0.2, tile), CFrame.new(P(h.u0, CEIL, h.v0 + TILE / 2)) * CFrame.Angles(0, 0, math.rad(-rand(50, 70))) * CFrame.new(tile / 2, 0, 0), COLORS.Ceiling, "CeilingStained", SMALL)
	for _ = 1, 2 do
		local length = rand(3, 8)
		block(parent, "Wire", Vector3.new(0.1, length, 0.1), CFrame.new(P(x + rand(-w / 2 + 0.5, w / 2 - 0.5), CEIL + 0.3 - length / 2, z + rand(-d / 2 + 0.5, d / 2 - 0.5))) * CFrame.Angles(math.rad(rand(-5, 5)), 0, math.rad(rand(-5, 5))), COLORS.Cord, Enum.Material.Fabric, SMALL)
	end
	for _ = 1, 2 do
		block(parent, "FallenTile", Vector3.new(rand(2, tile), 0.2, rand(2, tile)), CFrame.new(P(x + rand(-w * 0.7, w * 0.7), 0.12, z + rand(-d * 0.7, d * 0.7))) * CFrame.Angles(math.rad(rand(-4, 4)), rand(0, math.pi * 2), math.rad(rand(-4, 4))), COLORS.Ceiling, "Ceiling", SMALL)
	end
	for _ = 1, 6 do
		local size = rand(0.35, 1.1)
		block(parent, "TileChunk", Vector3.new(size, rand(0.12, 0.2), size * rand(0.6, 1.3)), CFrame.new(P(x + rand(-w * 0.7, w * 0.7), 0.1, z + rand(-d * 0.7, d * 0.7))) * CFrame.Angles(math.rad(rand(-12, 12)), rand(0, math.pi * 2), math.rad(rand(-12, 12))), COLORS.Ceiling, "Ceiling", SMALL)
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
	local scale = 2.4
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
	for _, k in { -1, 1 } do
		block(parent, "BoardFrame", Vector3.new(total + 0.7, 0.35, 0.3), CFrame.lookAt(center + Vector3.new(0, k * (height / 2 + 0.17), 0) + facing * 0.15, center + Vector3.new(0, k * (height / 2 + 0.17), 0) + facing * 2), COLORS.Base, "Trim")
		local side = center + across * k * (total / 2 + 0.17) + facing * 0.15
		block(parent, "BoardFrame", Vector3.new(0.35, height, 0.3), CFrame.lookAt(side, side + facing), COLORS.Base, "Trim")
	end
	local tray = center - Vector3.new(0, height / 2 + 0.3, 0) + facing * 0.35
	block(parent, "ChalkTray", Vector3.new(total, 0.16, 0.7), CFrame.lookAt(tray, tray + facing), COLORS.Base, "Trim", SMALL)
	for _ = 1, 3 do
		local stick = tray + across * rand(-total / 2.5, total / 2.5) + Vector3.new(0, 0.12, 0)
		block(parent, "Chalk", Vector3.new(0.6, 0.1, 0.1), CFrame.lookAt(stick, stick + facing) * CFrame.Angles(0, math.rad(90 + rand(-25, 25)), 0), Color3.fromRGB(236, 234, 226), Enum.Material.SmoothPlastic, SMALL)
	end
	local right = boards[1] :: BasePart
	local gui = surfaceGui(right, Enum.NormalId.Front, 40, 1)
	pad(gui, 0.12, 0.2)
	label(gui, text, FONTS.Chalk, Color3.fromRGB(236, 234, 226), 0.12)
end

local function clawMarks(parent: Instance, center: Vector3, facing: Vector3, length: number)
	local across = facing:Cross(Vector3.yAxis).Unit
	local angle = math.rad(rand(55, 80)) * (if chance(0.5) then 1 else -1)
	local dir = across * math.cos(angle) + Vector3.yAxis * math.sin(angle)
	local perp = across * -math.sin(angle) + Vector3.yAxis * math.cos(angle)
	for k = -1.5, 1.5 do
		local size = length * rand(0.75, 1)
		local mid = center + perp * (k * 1.5) + dir * rand(-0.8, 0.8)
		local base = CFrame.fromMatrix(mid + facing * 0.05, perp, dir)
		block(parent, "Gouge", Vector3.new(0.34, size, 0.1), base, COLORS.Gouge, Enum.Material.SmoothPlastic, SMALL)
		block(parent, "GougeEdge", Vector3.new(0.12, size * 0.9, 0.1), base * CFrame.new(0.26, 0, 0.01), COLORS.RawPlaster, "Concrete", SMALL)
	end
end

local function scrawl(parent: Instance, center: Vector3, facing: Vector3, text: string, height: number)
	local width = math.max(10, #text * height * 0.42)
	local spot = center + facing * 0.06
	local part = block(parent, "Scrawl", Vector3.new(width, height, 0.05), CFrame.lookAt(spot, spot + facing) * CFrame.Angles(0, 0, math.rad(rand(-4, 4))), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
	local gui = surfaceGui(part, Enum.NormalId.Front, 24, 1)
	label(gui, text, FONTS.Marker, COLORS.Paint, 0.1)
end

local function nextWriting(): string
	writingIndex = writingIndex % #WRITING + 1
	return WRITING[writingIndex]
end

local function scrapes(parent: Instance, center: Vector3, dir: Vector3, length: number)
	local flat = Vector3.new(dir.X, 0, dir.Z).Unit
	local side = flat:Cross(Vector3.yAxis).Unit
	for k = -1.5, 1.5 do
		local spot = center + side * (k * 1.6) + flat * rand(-1.5, 1.5) + Vector3.new(0, 0.02, 0)
		local cf = CFrame.lookAt(spot, spot + flat) * CFrame.Angles(0, math.rad(rand(-3, 3)), 0)
		block(parent, "Scrape", Vector3.new(0.3, 0.04, length * rand(0.7, 1)), cf, COLORS.Scrape, Enum.Material.SmoothPlastic, { CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 0.25 })
	end
end

local function chartLabel(parent: Instance, spot: Vector3, facing: Vector3, size: Vector2, text: string, font: Font, color: Color3)
	local part = block(parent, "ChartLabel", Vector3.new(size.X, size.Y, 0.05), CFrame.lookAt(spot, spot + facing), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
	local gui = surfaceGui(part, Enum.NormalId.Front, 40, 1)
	local item = label(gui, text, font, color, 0.05)
	item.TextXAlignment = Enum.TextXAlignment.Left
end

local function heightChart(parent: Instance, wallPoint: Vector3, facing: Vector3)
	local model = group(parent, "HeightChart")
	local across = facing:Cross(Vector3.yAxis).Unit
	local floor = wallPoint + Vector3.new(0, 0.8, 0)
	local board = floor + facing * 0.35 + Vector3.new(0, 12.6, 0)
	block(model, "ChartStrip", Vector3.new(1.3, 25.2, 0.7), CFrame.lookAt(board, board + facing), COLORS.ChartWood, Enum.Material.Wood, SMALL)
	local front = floor + facing * 0.72
	for y = 1, 25 do
		local width = if y % 5 == 0 then 0.9 else 0.45
		local spot = front + Vector3.new(0, y, 0) - across * (0.65 - width / 2)
		block(model, "Tick", Vector3.new(width, 0.07, 0.03), CFrame.lookAt(spot, spot + facing), COLORS.Pencil, Enum.Material.SmoothPlastic, SMALL)
	end
	for _, mark in { { 3.5, "AMY" }, { 3.9, "JOSH" }, { 4.3, "MIA" }, { 4.8, "SAM" } } do
		local spot = front + Vector3.new(0, mark[1], 0)
		block(model, "Mark", Vector3.new(1.5, 0.05, 0.03), CFrame.lookAt(spot, spot + facing) * CFrame.Angles(0, 0, math.rad(rand(-3, 3))), COLORS.Pencil, Enum.Material.SmoothPlastic, SMALL)
		chartLabel(model, spot + across * 1.75 + Vector3.new(0, 0.05, 0), facing, Vector2.new(2, 0.42), mark[2], FONTS.Chalk, COLORS.Pencil)
	end
	for _, mark in { { 9.2, "IT - MARCH" }, { 15.6, "IT - APRIL" }, { 23.8, "IT - MAY" } } do
		local spot = front + Vector3.new(0, mark[1], 0)
		block(model, "Mark", Vector3.new(3.4, 0.16, 0.03), CFrame.lookAt(spot, spot + facing) * CFrame.Angles(0, 0, math.rad(rand(-6, 6))), COLORS.Paint, Enum.Material.SmoothPlastic, SMALL)
		chartLabel(model, spot + across * 3.6 + Vector3.new(0, 0.1, 0), facing, Vector2.new(4.4, 1), mark[2], FONTS.Marker, COLORS.Paint)
	end
end

local SIDES: { [string]: { axis: string, normal: Vector3, sign: number } } = {
	W = { axis = "Z", normal = Vector3.new(-1, 0, 0), sign = -1 },
	E = { axis = "Z", normal = Vector3.new(1, 0, 0), sign = 1 },
	S = { axis = "X", normal = Vector3.new(0, 0, -1), sign = -1 },
	N = { axis = "X", normal = Vector3.new(0, 0, 1), sign = 1 },
}
local OPPOSITE = { W = "E", E = "W", S = "N", N = "S" }
local SIDE_ORDER = { "W", "E", "S", "N" }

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
	elseif kind == "Breach" then
		gap = { u0 = u - BREACH_W / 2, u1 = u + BREACH_W / 2, v0 = 0, v1 = BREACH_H }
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
	for _, b in BREACHES do
		addOpening("Breach", byId[b[1]], b[2], b[3])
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

local function planCeilings()
	for _, r in RECTS do
		local list: { any } = {}
		local function add(x: number, z: number, w: number, d: number, kind: string)
			local u1 = r.x1 - math.round((r.x1 - (x + w / 2)) / TILE) * TILE
			local u0 = u1 - math.max(1, math.round(w / TILE)) * TILE
			local v0 = r.z0 + math.round((z - d / 2 - r.z0) / TILE) * TILE
			local v1 = v0 + math.max(1, math.round(d / TILE)) * TILE
			if u0 >= r.x0 and u1 <= r.x1 and v0 >= r.z0 and v1 <= r.z1 then
				table.insert(list, { u0 = u0, u1 = u1, v0 = v0, v1 = v1, kind = kind })
			end
		end
		for _, spec in r.Holes or {} do
			add(spec[1], spec[2], spec[3], spec[4], "Hole")
		end
		if r.Kind == "Corridor" then
			local alongX = (r.x1 - r.x0) > (r.z1 - r.z0)
			local length = if alongX then r.x1 - r.x0 else r.z1 - r.z0
			for _ = 1, math.floor(length / 40) do
				local along = rand(8, length - 8)
				local across = (if chance(0.5) then 1 else -1) * rand(11, 17)
				if alongX then
					add(r.x0 + along, (r.z0 + r.z1) / 2 + across, TILE, TILE, "Gap")
				else
					add((r.x0 + r.x1) / 2 + across, r.z0 + along, TILE, TILE, "Gap")
				end
			end
		end
		r.CeilingHoles = list
	end
end

type Run = { side: string, fixed: number, from: number, to: number, ext0: boolean, ext1: boolean }

local function headLine(): number
	return SILL + windowSize.Y - FRAME_MARGIN + 0.5
end

local function bands(model: Instance, run: Run, from: number, to: number, doors: { Opening })
	local info = SIDES[run.side]
	local head = headLine()
	local list = {
		{ name = "Plinth", y0 = GROUND - 1.5, y1 = 0.9, inner = FACE - 0.3, outer = FACE + 0.3, cut = true, gap = 1.6, front = 3.4 },
		{ name = "SillCourse", y0 = SILL - 0.45, y1 = SILL + 0.25, inner = FACE - 0.3, outer = FACE + 0.75, cut = true, gap = 2.2, front = 2.8 },
		{ name = "HeadCourse", y0 = head - 0.5, y1 = head + 0.6, inner = 0.2, outer = FACE + 0.4, cut = false, gap = 0, front = 0 },
		{ name = "Cornice", y0 = CEIL - 0.4, y1 = CEIL + 0.9, inner = FACE - 0.4, outer = FACE + 0.4, cut = false, gap = 0, front = 0 },
		{ name = "Coping", y0 = PARAPET, y1 = PARAPET + 0.45, inner = -0.1, outer = FACE + 0.3, cut = false, gap = 0, front = 0 },
	}
	for _, band in list do
		local out = band.outer - FACE
		local a = from - (if run.ext0 then out else 0)
		local b = to + (if run.ext1 then out else 0)
		local depth = band.outer - band.inner
		local center = run.fixed + info.sign * (band.inner + band.outer) / 2
		local h = band.y1 - band.y0
		local gaps = {}
		if band.cut then
			for _, o in doors do
				local extra = if o.kind == "Front" then band.front else band.gap
				table.insert(gaps, { u0 = o.gap.u0 - extra, u1 = o.gap.u1 + extra, v0 = band.y0 - 1, v1 = band.y1 + 1 })
			end
		end
		for _, r in subtract(a, b, band.y0, band.y1, gaps) do
			if r.v1 - r.v0 >= h - 0.001 then
				local length = r.u1 - r.u0
				local size = if info.axis == "X" then Vector3.new(length, h, depth) else Vector3.new(depth, h, length)
				block(model, band.name, size, CFrame.new(linePoint(info.axis, center, (r.u0 + r.u1) / 2, (band.y0 + band.y1) / 2)), COLORS.Trim, "Concrete")
			end
		end
	end
end

local function facade(model: Instance, run: Run)
	local info = SIDES[run.side]
	local from = run.from - (if run.ext0 then FACE else 0)
	local to = run.to + (if run.ext1 then FACE else 0)
	local sill, head = SILL + 0.15, headLine()
	local doors = openingsOn(info.axis, run.fixed, run.from, run.to)
	local low: { Rect } = {}
	local all: { Rect } = {}
	for _, o in doors do
		local gap = { u0 = o.gap.u0, u1 = o.gap.u1, v0 = o.gap.v0, v1 = head }
		table.insert(low, gap)
		table.insert(all, gap)
	end
	for _, w in windowsOn(info.axis, run.fixed, run.from, run.to) do
		local rect = windowRect(w.u)
		table.insert(all, { u0 = rect.u0, u1 = rect.u1, v0 = sill, v1 = head })
	end
	local center = run.fixed + info.sign * 0.55
	wall(model, "BrickWall", info.axis, center, from, to, GROUND - 3, sill, 0.7, low, COLORS.Brick, "Brick")
	wall(model, "BrickWall", info.axis, center, from, to, sill, head, 0.7, all, COLORS.Brick, "Brick")
	wall(model, "BrickWall", info.axis, center, from, to, head, PARAPET, 0.7, {}, COLORS.Brick, "Brick")
	bands(model, run, from, to, doors)
end

local function mergeRuns(runs: { Run }): { Run }
	table.sort(runs, function(a, b)
		if a.side ~= b.side then
			return a.side < b.side
		end
		if math.abs(a.fixed - b.fixed) > 0.01 then
			return a.fixed < b.fixed
		end
		return a.from < b.from
	end)
	local merged: { Run } = {}
	for _, run in runs do
		local last = merged[#merged]
		if last and last.side == run.side and math.abs(last.fixed - run.fixed) < 0.01 and math.abs(last.to - run.from) < 0.01 then
			last.to = run.to
			last.ext1 = run.ext1
		else
			table.insert(merged, table.clone(run))
		end
	end
	return merged
end

local function ceiling(model: Instance, r: Spec)
	local x1 = r.x1
	while x1 > r.x0 + 0.01 do
		local x0 = math.max(r.x0, x1 - CEIL_PERIOD)
		local z0 = r.z0
		while z0 < r.z1 - 0.01 do
			local z1 = math.min(r.z1, z0 + CEIL_PERIOD)
			local whole = x1 - x0 > CEIL_PERIOD - 0.01 and z1 - z0 > CEIL_PERIOD - 0.01
			for _, h in r.CeilingHoles do
				if h.u1 > x0 and h.u0 < x1 and h.v1 > z0 and h.v0 < z1 then
					whole = false
				end
			end
			if whole then
				local material = if chance(STAIN_CHANCE) then "CeilingStained" else "Ceiling"
				local turn = CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0)
				block(model, "Ceiling", Vector3.new(CEIL_PERIOD, 0.3, CEIL_PERIOD), CFrame.new(P((x0 + x1) / 2, CEIL + 0.15, (z0 + z1) / 2)) * turn, COLORS.Ceiling, material)
			else
				slab(model, "Ceiling", x0, x1, z0, z1, CEIL + 0.15, 0.3, r.CeilingHoles, COLORS.Ceiling, "Ceiling")
			end
			z0 = z1
		end
		x1 = x0
	end
end

local function structure(root: Instance)
	local model = group(root, "Shell")
	local glass = group(root, "Windows")
	local runs: { Run } = {}
	for _, r in RECTS do
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		local dx, dz = r.x1 - r.x0, r.z1 - r.z0
		local floorColor = if r.Hall then COLORS.HallFloor else COLORS.Floor
		if dz > dx then
			block(model, "Floor", Vector3.new(dz, 0.6, dx), CFrame.new(P(cx, -0.3, cz)) * CFrame.Angles(0, math.rad(90), 0), floorColor, "Floor")
		else
			block(model, "Floor", Vector3.new(dx, 0.6, dz), CFrame.new(P(cx, -0.3, cz)), floorColor, "Floor")
		end
		ceiling(model, r)
		block(model, "Roof", Vector3.new(dx, 1, dz), CFrame.new(P(cx, CEIL + 0.8, cz)), COLORS.Roof, "Roof")
		for _, side in SIDE_ORDER do
			local info = SIDES[side]
			local fixed = sideLine(r, side)
			for _, seg in segments(r, side) do
				local doorHoles = {}
				for _, o in openingsOn(info.axis, fixed, seg.from, seg.to) do
					table.insert(doorHoles, o.gap)
				end
				if seg.other == nil then
					local cut = table.clone(doorHoles)
					local list = windowsOn(info.axis, fixed, seg.from, seg.to)
					for _, w in list do
						table.insert(cut, windowRect(w.u))
					end
					local inner = fixed - info.sign * 0.15
					wall(model, "InnerWall", info.axis, inner, seg.from, seg.to, 0, DADO, 0.7, cut, COLORS.WallLower, "WallLower")
					wall(model, "InnerWall", info.axis, inner, seg.from, seg.to, DADO, CEIL + 1.2, 0.7, cut, COLORS.WallUpper, "WallUpper")
					table.insert(runs, { side = side, fixed = fixed, from = seg.from, to = seg.to, ext0 = convex(r, side, seg.from, -1), ext1 = convex(r, side, seg.to, 1) })
					for _, w in list do
						local center = linePoint(info.axis, fixed + info.sign * 0.2, w.u, SILL + windowSize.Y / 2)
						window(glass, center, -info.normal, w.state, if info.normal.X > 0.5 then 1 else 0.5)
					end
				elseif side == "E" or side == "N" then
					if hasWall(r, seg) then
						wall(model, "Partition", info.axis, fixed, seg.from, seg.to, 0, DADO, WALL, doorHoles, COLORS.WallLower, "WallLower")
						wall(model, "Partition", info.axis, fixed, seg.from, seg.to, DADO, CEIL, WALL, doorHoles, COLORS.WallUpper, "WallUpper")
					else
						local length = seg.to - seg.from
						local size = if info.axis == "X" then Vector3.new(length, 0.08, 1.4) else Vector3.new(1.4, 0.08, length)
						block(model, "Threshold", size, CFrame.new(linePoint(info.axis, fixed, (seg.from + seg.to) / 2, 0.04)), COLORS.Base, "Trim", SMALL)
					end
				end
			end
		end
	end
	for _, run in mergeRuns(runs) do
		facade(model, run)
	end
end

local function finishWalls(root: Instance)
	local model = group(root, "Finish")
	for _, r in RECTS do
		for _, side in SIDE_ORDER do
			local info = SIDES[side]
			local fixed = sideLine(r, side)
			local face = fixed - info.sign * INSET
			local inward = if info.axis == "X" then -info.normal.Z else -info.normal.X
			for _, seg in segments(r, side) do
				if hasWall(r, seg) then
					local low, mid, high = {}, {}, {}
					for _, o in openingsOn(info.axis, fixed, seg.from, seg.to) do
						local frame = if o.kind == "Front" or o.kind == "Breach" then 0.6 else (DOOR_FRAME_W - DOOR_GAP_W) / 2
						local extra = if o.kind == "Front" then 0.6 elseif o.kind == "Breach" then 0 else 1
						table.insert(low, { u0 = o.gap.u0 - extra, u1 = o.gap.u1 + extra, v0 = -1, v1 = BASE_H + 1 })
						table.insert(mid, { u0 = o.gap.u0 - frame, u1 = o.gap.u1 + frame, v0 = DADO - 1, v1 = DADO + 1 })
						if o.gap.v1 > RAIL - 1 then
							table.insert(high, { u0 = o.gap.u0 - frame, u1 = o.gap.u1 + frame, v0 = RAIL - 1, v1 = RAIL + 1 })
						end
					end
					for _, w in windowsOn(info.axis, fixed, seg.from, seg.to) do
						local rect = windowRect(w.u)
						table.insert(mid, { u0 = rect.u0 - 0.6, u1 = rect.u1 + 0.6, v0 = DADO - 1, v1 = DADO + 1 })
						if rect.v1 > RAIL - 1 then
							table.insert(high, { u0 = rect.u0 - 0.6, u1 = rect.u1 + 0.6, v0 = RAIL - 1, v1 = RAIL + 1 })
						end
					end
					local from = seg.from + (if continues(r, side, seg.from, -1) then 0 else INSET)
					local to = seg.to - (if continues(r, side, seg.to, 1) then 0 else INSET)
					strip(model, "Baseboard", info.axis, face + inward * 0.12, from, to, 0, BASE_H, 0.24, low, COLORS.Base, "Trim")
					strip(model, "ChairRail", info.axis, face + inward * 0.14, from, to, DADO - 0.3, DADO + 0.3, 0.28, mid, COLORS.Base, "Trim")
					strip(model, "PictureRail", info.axis, face + inward * 0.15, from, to, RAIL - 0.35, RAIL + 0.35, 0.3, high, COLORS.Base, "Trim")
				end
			end
		end
	end
end

local function exitSign(parent: Instance, point: Vector3, facing: Vector3)
	local spot = point + facing * 0.22
	local box = block(parent, "ExitSign", Vector3.new(5, 1.8, 0.44), CFrame.lookAt(spot, spot + facing), COLORS.SignBox, Enum.Material.Metal, SMALL)
	local gui = surfaceGui(box, Enum.NormalId.Front, 60, 0)
	gui.Brightness = 2
	pad(gui, 0.08, 0.12)
	label(gui, "EXIT", FONTS.Print, COLORS.ExitText)
	addLight("PointLight", box, LIGHTS.Exit, false)
	tagLight(box, "Exit")
end

local function roomPlaque(parent: Instance, point: Vector3, facing: Vector3, text: string)
	local spot = point + facing * 0.06
	local part = block(parent, "RoomPlaque", Vector3.new(3.6, 1.35, 0.1), CFrame.lookAt(spot, spot + facing), COLORS.Plaque, Enum.Material.Slate, SMALL)
	local gui = surfaceGui(part, Enum.NormalId.Front, 60, 1)
	pad(gui, 0.08, 0.14)
	label(gui, text, FONTS.Serif, COLORS.Engrave)
end

local function stoop(parent: Instance, base: Vector3, n: Vector3, width: number, depth: number)
	local function slabAt(offset: number, length: number, top: number, name: string)
		local center = base + n * (offset + length / 2) + Vector3.new(0, (top + GROUND - 1.6) / 2, 0)
		block(parent, name, Vector3.new(width, top - GROUND + 1.6, length), CFrame.lookAt(center, center + n), COLORS.Trim, "Concrete")
	end
	slabAt(0, depth, 0, "Landing")
	local rise = -GROUND / 4
	for step = 1, 3 do
		slabAt(depth + (step - 1) * 1.3, 1.3, -rise * step, "Step")
	end
end

local function porchLamp(parent: Instance, mount: Vector3, outward: Vector3, state: string)
	local porch = place(parent, "PorchLamp", facingAt(mount, outward), "Wall", { Scale = 1.8 })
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

local function breach(parent: Instance, o: Opening)
	local model = group(parent, "Breach_" .. o.rect.Id)
	local info = SIDES[o.side]
	local n = info.normal
	local along = if o.axis == "X" then Vector3.xAxis else Vector3.zAxis
	local u0, u1, top = o.gap.u0, o.gap.u1, o.gap.v1
	local function wallAt(u: number, y: number): Vector3
		return linePoint(o.axis, o.fixed, u, y)
	end
	for _, edge in { u0, u1 } do
		local inward = if edge == u0 then 1 else -1
		for k = 0, 5 do
			local y = 1.2 + k * (top - 2.4) / 5 + rand(-0.8, 0.8)
			local spot = wallAt(edge + inward * rand(0.2, 1.2), y)
			block(model, "BrokenEdge", Vector3.new(rand(1.2, 2.8), rand(2, 4.5), WALL + 0.3), CFrame.lookAt(spot, spot + n) * CFrame.Angles(0, 0, math.rad(rand(-45, 45))), if y < DADO then COLORS.WallLower else COLORS.WallUpper, if y < DADO then "WallLower" else "WallUpper")
		end
	end
	for k = 0, 5 do
		local u = u0 + (k + 0.5) * (u1 - u0) / 6 + rand(-0.6, 0.6)
		local spot = wallAt(u, top - rand(0.2, 1.2))
		block(model, "BrokenEdge", Vector3.new(rand(1.6, 3), rand(1.4, 3), WALL + 0.3), CFrame.lookAt(spot, spot + n) * CFrame.Angles(0, 0, math.rad(rand(-35, 35))), COLORS.WallUpper, "WallUpper")
	end
	for k = 1, 4 do
		local length = rand(3, 7)
		local u = if k % 2 == 0 then u0 + length / 2 - 0.4 else u1 - length / 2 + 0.4
		local spot = wallAt(u, top - 0.6 - k * 0.8)
		block(model, "Lath", Vector3.new(length, 0.14, 0.34), CFrame.lookAt(spot, spot + n) * CFrame.Angles(0, 0, math.rad(rand(-12, 12))), COLORS.Lath, Enum.Material.Wood, SMALL)
	end
	for _ = 1, 2 do
		local length = rand(4, 7)
		local anchor = wallAt(rand(u0 + 2, u1 - 2), top)
		block(model, "BrokenStud", Vector3.new(0.5, length, 0.5), CFrame.lookAt(anchor, anchor + n) * CFrame.Angles(math.rad(rand(-20, 20)), 0, math.rad(rand(-35, 35))) * CFrame.new(0, -length / 2, 0), COLORS.Lath, Enum.Material.Wood, SMALL)
	end
	for _, side in { -1, 1 } do
		for _ = 1, 16 do
			local dist = 0.6 + rand(0, 1) ^ 2 * 9
			local spot = wallAt(rand(u0 - 3, u1 + 3), 0) + n * side * dist
			local s = rand(0.4, 1.8) * (1 - dist / 14)
			local raw = chance(0.3)
			block(model, "PlasterChunk", Vector3.new(s, s * rand(0.3, 0.6), s * rand(0.6, 1.3)), CFrame.new(spot + Vector3.new(0, s * 0.2, 0)) * CFrame.Angles(math.rad(rand(-20, 20)), rand(0, math.pi * 2), math.rad(rand(-20, 20))), if raw then COLORS.RawPlaster else COLORS.WallUpper, if raw then "Concrete" else "WallUpper", SMALL)
		end
		for _ = 1, 3 do
			local spot = wallAt(rand(u0, u1), 0.1) + n * side * rand(1, 6)
			block(model, "Lath", Vector3.new(rand(2, 5), 0.14, 0.34), CFrame.new(spot) * CFrame.Angles(0, rand(0, math.pi * 2), math.rad(rand(-8, 8))), COLORS.Lath, Enum.Material.Wood, SMALL)
		end
		local spot = wallAt(rand(u0 + 2, u1 - 2), 0) + n * side * rand(2.5, 5)
		block(model, "FallenRail", Vector3.new(rand(4, 8), 0.28, 0.6), CFrame.new(spot + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, rand(0, math.pi * 2), math.rad(rand(-3, 3))), COLORS.Base, "Trim", SMALL)
	end
	place(model, "DirtL", CFrame.new(wallAt((u0 + u1) / 2, 0) + n * 3) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	dust(model, wallAt((u0 + u1) / 2, 9), Vector3.new(16, 16, 16), 10)
	local face = o.fixed + info.sign * (INSET + 0.02)
	clawMarks(model, linePoint(o.axis, face, u1 + rand(4, 6), rand(13, 19)), n, rand(9, 13))
	local drag = (n + along * rand(-0.5, 0.5)).Unit
	scrapes(model, wallAt((u0 + u1) / 2, 0) + drag * 12, drag, rand(14, 20))
end

local function doorFrames(root: Instance)
	local model = group(root, "Doors")
	for _, o in openings do
		local info = SIDES[o.side]
		local n = info.normal
		if o.kind == "Room" then
			local center = linePoint(o.axis, o.fixed, o.u, 0)
			place(model, "DoorOpen", CFrame.lookAt(center, center + n), "Floor", { Scale = DOOR_SCALE, Ref = "Door_Interior_Frame_A" })
			block(model, "Threshold", if o.axis == "X" then Vector3.new(DOOR_GAP_W, 0.08, WALL + 0.6) else Vector3.new(WALL + 0.6, 0.08, DOOR_GAP_W), CFrame.new(linePoint(o.axis, o.fixed, o.u, 0.04)), COLORS.Base, "Trim", SMALL)
			local hallFace = o.fixed + info.sign * INSET
			local text = o.rect.Label or ("ROOM " .. o.rect.Id)
			roomPlaque(model, linePoint(o.axis, hallFace, o.u + DOOR_FRAME_W / 2 + 2.6, 10), n, text)
			if chance(0.45) then
				place(model, "CobwebA", facingAt(linePoint(o.axis, hallFace, o.u, DOOR_FRAME_H + 2.4), n, rand(-6, 6)), "Wall", { Scale = 1.6 })
			end
		elseif o.kind == "Exit" or o.kind == "Yard" then
			local center = linePoint(o.axis, o.fixed + info.sign * 0.2, o.u, 0)
			place(model, if o.kind == "Yard" then "DoorOpen" else "Door", CFrame.lookAt(center, center - n), "Floor", { Scale = DOOR_SCALE, Ref = "Door_Interior_Frame_A" })
			block(model, "Threshold", if o.axis == "X" then Vector3.new(DOOR_GAP_W, 0.08, 1.7) else Vector3.new(1.7, 0.08, DOOR_GAP_W), CFrame.new(linePoint(o.axis, o.fixed + info.sign * 0.2, o.u, 0.04)), COLORS.Base, "Trim", SMALL)
			exitSign(model, linePoint(o.axis, o.fixed - info.sign * INSET, o.u, DOOR_FRAME_H + 1.6), -n)
			stoop(model, linePoint(o.axis, o.fixed + info.sign * FACE, o.u, 0), n, DOOR_FRAME_W + 3, 7)
			local state = if o.kind == "Yard" then "Flicker" elseif o.rect.Id == "NorthHall" and o.side == "E" then "Flicker" else "Dead"
			porchLamp(model, linePoint(o.axis, o.fixed + info.sign * (FACE + 0.05), o.u + DOOR_FRAME_W / 2 + 3, 15), n, state)
		elseif o.kind == "Breach" then
			breach(model, o)
		end
	end
end

local function entrance(root: Instance)
	local model = group(root, "Entrance")
	local frontSpot = P(-0.2, 0, 0)
	local frame = place(model, "FrontDoor", CFrame.lookAt(frontSpot, frontSpot - Vector3.xAxis), "Floor", { Scale = FRONT_SCALE })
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
	block(model, "Threshold", Vector3.new(1.7, 0.08, frameSize.X - 0.8), CFrame.new(P(-0.2, 0.04, 0)), COLORS.Base, "Trim", SMALL)
	for _, k in { -1, 1 } do
		block(model, "Pilaster", Vector3.new(0.7, frameSize.Y + 2, 2.4), CFrame.new(P(-FACE - 0.35, (frameSize.Y + 2) / 2, k * (frameSize.X / 2 + 1.2))), COLORS.Trim, "Concrete")
	end
	local band = block(model, "NameBand", Vector3.new(0.5, 3, 46), CFrame.new(P(-FACE - 0.62, CEIL + 2.6, 0)), COLORS.Plaque, Enum.Material.Slate)
	local gui = surfaceGui(band, Enum.NormalId.Left, 30, 1)
	pad(gui, 0.04, 0.12)
	label(gui, "WESTBROOK ELEMENTARY SCHOOL", FONTS.Serif, COLORS.Engrave)
	local width = frameSize.X + 6
	local depth = 9
	stoop(model, P(-FACE, 0, 0), -Vector3.xAxis, width, depth)
	local cheekLength = depth + 1.3 * 3
	for _, k in { -1, 1 } do
		block(model, "CheekWall", Vector3.new(cheekLength, -GROUND + 1.4, 1.4), CFrame.new(P(-FACE - cheekLength / 2, (GROUND + 1.4) / 2 - 0.2, k * (width / 2 + 0.7))), COLORS.Brick, "Brick")
		block(model, "CheekCap", Vector3.new(cheekLength + 0.3, 0.35, 1.8), CFrame.new(P(-FACE - cheekLength / 2, 1.38, k * (width / 2 + 0.7))), COLORS.Trim, "Concrete")
	end
	for _, k in { -1, 1 } do
		porchLamp(model, P(-FACE - 0.05, 15, k * (frameSize.X / 2 + 4.2)), -Vector3.xAxis, if k > 0 then "OnShadow" else "Dead")
	end
	exitSign(model, P(INSET, frameSize.Y + 1.6, 0), Vector3.xAxis)
	place(model, "LeavesS", CFrame.new(P(-FACE - 3, 0, 6)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	place(model, "LeavesS", CFrame.new(P(5, 0, -4)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	place(model, "LeavesL", CFrame.new(P(-FACE - 16, GROUND + 0.25, -3)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
end

local function tower(root: Instance)
	local model = group(root, "Tower")
	local x0, x1, half = TOWER.X0, TOWER.X1, TOWER.Half
	local cx = (x0 + x1) / 2
	local depth = x1 - x0
	local base = CEIL + 0.8
	local top = TOWER.Top
	block(model, "TowerBody", Vector3.new(depth, top - base, half * 2), CFrame.new(P(cx, (base + top) / 2, 0)), COLORS.Brick, "Brick")
	for _, band in { { TOWER.Band, 1.2, 0.35 }, { top - 0.5, 1, 0.5 }, { PARAPET + 2, 0.9, 0.3 } } do
		block(model, "TowerBand", Vector3.new(depth + band[3] * 2, band[2], half * 2 + band[3] * 2), CFrame.new(P(cx, band[1], 0)), COLORS.Trim, "Concrete")
	end
	local faces = {
		{ normal = -Vector3.xAxis, center = P(x0, 0, 0), across = Vector3.zAxis, clock = true },
		{ normal = Vector3.xAxis, center = P(x1, 0, 0), across = Vector3.zAxis, clock = false },
		{ normal = -Vector3.zAxis, center = P(cx, 0, -half), across = Vector3.xAxis, clock = true },
		{ normal = Vector3.zAxis, center = P(cx, 0, half), across = Vector3.xAxis, clock = true },
	}
	for _, f in faces do
		for _, k in { -1, 1 } do
			local spot = f.center + f.across * (k * 4.5) + Vector3.new(0, TOWER.LancetY, 0) + f.normal * 0.06
			block(model, "Lancet", Vector3.new(3.2, 9, 0.12), CFrame.lookAt(spot, spot + f.normal), COLORS.Belfry, Enum.Material.SmoothPlastic)
			local sill = spot - Vector3.new(0, 4.7, 0) + f.normal * 0.25
			block(model, "LancetSill", Vector3.new(4, 0.4, 0.6), CFrame.lookAt(sill, sill + f.normal), COLORS.Trim, "Concrete")
			local head = spot + Vector3.new(0, 4.8, 0) + f.normal * 0.2
			block(model, "LancetHead", Vector3.new(4, 0.6, 0.5), CFrame.lookAt(head, head + f.normal), COLORS.Trim, "Concrete")
		end
		if f.clock then
			local spot = f.center + Vector3.new(0, TOWER.ClockY, 0)
			local surround = spot + f.normal * 0.25
			block(model, "ClockSurround", Vector3.new(TOWER.ClockSize + 2.2, TOWER.ClockSize + 2.2, 0.5), CFrame.lookAt(surround, surround + f.normal), COLORS.Trim, "Concrete")
			clock(model, CFrame.fromMatrix(spot + f.normal * 0.65, f.normal, Vector3.yAxis), TOWER.ClockSize, true)
		end
	end
	local a = half
	local h = TOWER.Spire
	local spireBase = top
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local center = P(cx + sx * a / 2, spireBase + h / 2, sz * a / 2)
			local right = if sz == -sx then Vector3.xAxis * -sx else Vector3.zAxis * -sz
			local wedge = Instance.new("CornerWedgePart")
			wedge.Name = "Spire"
			wedge.Anchored = true
			wedge.Size = Vector3.new(a, h, a)
			wedge.CFrame = CFrame.fromMatrix(center, right, Vector3.yAxis)
			wedge.Color = COLORS.Spire
			wedge.Material = Enum.Material.Slate
			wedge.Parent = model
			counts.Parts += 1
		end
	end
	local apex = P(cx, spireBase + h, 0)
	block(model, "Finial", Vector3.new(6, 0.35, 0.35), CFrame.new(apex + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), COLORS.Pole, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	block(model, "FinialBall", Vector3.new(0.9, 0.9, 0.9), CFrame.new(apex + Vector3.new(0, 5.7, 0)), COLORS.Pole, Enum.Material.Metal, nil, Enum.PartType.Ball)
end

local function fixtureSpots(r: Spec, count: number): { { { number } } }
	local rows = {}
	local alongX = (r.x1 - r.x0) >= (r.z1 - r.z0)
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	local offset = (if alongX then r.z1 - r.z0 else r.x1 - r.x0) / 4
	for i = 1, count do
		local f = (i - 0.5) / count
		local pair = {}
		for _, k in { -1, 1 } do
			if alongX then
				table.insert(pair, { r.x0 + (r.x1 - r.x0) * f, cz + k * offset })
			else
				table.insert(pair, { cx + k * offset, r.z0 + (r.z1 - r.z0) * f })
			end
		end
		table.insert(rows, pair)
	end
	return rows
end

local function hallState(): string
	local roll = rng:NextNumber()
	if roll < 0.4 then
		return "Dead"
	elseif roll < 0.62 then
		return "Flicker"
	elseif roll < 0.82 then
		return "On"
	elseif roll < 0.9 then
		return "Swung"
	elseif roll < 0.95 then
		return "Fallen"
	end
	return "Emergency"
end

local function ceilingDamage(root: Instance)
	local model = group(root, "Damage")
	for _, r in RECTS do
		for _, h in r.CeilingHoles do
			hole(model, h)
			if r.Hall and h.kind == "Hole" then
				place(model, "PuddleM", CFrame.new(P((h.u0 + h.u1) / 2 + 0.5, 0, (h.v0 + h.v1) / 2 - 0.5)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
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
			local from = center + info.normal * 22 + Vector3.new(0, 14, 0)
			local target = center - info.normal * 13 - Vector3.new(0, mid, 0)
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
	clock(parent, CFrame.fromMatrix(point + facing * 0.15, facing, Vector3.yAxis), CLOCK_SIZE)
end

local function rowsStyle(model: Instance, f: Frame, style: string)
	local into, across, s = f.into, f.across, f.s
	local focus = at(f, f.depth - 2, 0, -s * (f.half - 2))
	local columns = if f.half >= 26 then { -15, 0, 15 } else { -8.5, 8.5 }
	local rows = math.clamp(math.floor((f.depth - 32) / 12) + 1, 3, 5)
	for row = 0, rows - 1 do
		for index, column in columns do
			local tableSpot = at(f, 20 + row * 12, 0, column)
			local tableYaw = rand(-3, 3)
			local tipped = false
			if style == "Wrecked" then
				tableYaw = rand(-28, 28)
				tableSpot += into * rand(-2, 2) + across * rand(-2, 2)
				tipped = (row + index) % 3 == 0
			end
			local tableItem = place(model, "Table", facingAt(tableSpot, -into, tableYaw), "Floor")
			if tipped then
				tip(tableItem, tableSpot + Vector3.new(0, 1.5, 0), across, math.rad(if column >= 0 then 90 else -90))
			end
			if style == "Lesson" and row == 1 and index == #columns then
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
					if style == "Lesson" and row == rows - 2 and index == 1 and seat == 0 then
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
	for k = 0, 10 do
		local angle = k / 11 * math.pi * 2
		local spot = center + into * (math.cos(angle) * 9) + across * (math.sin(angle) * 9)
		place(model, "WoodChair", facingAt(spot, center - spot, rand(-4, 4)), "Floor")
	end
	place(model, "WoodChair", facingAt(center, into, 0), "Floor")
	place(model, "BookOpen", facingAt(center + into * 3.2 + across * 1.4, -into, rand(0, 360)), "Floor")
	for k = 0, 4 do
		local spot = at(f, 16 + k * 13, 0, -s * (f.half - 3))
		place(model, "Table", facingAt(spot, across * s, rand(-8, 8)), "Floor")
	end
	for k = 0, 2 do
		local spot = at(f, 44 + k * 12, 0, s * (f.half - 3))
		place(model, "Table", facingAt(spot, -across * s, rand(-8, 8)), "Floor")
	end
end

local function pileStyle(model: Instance, f: Frame)
	local into, across, s = f.into, f.across, f.s
	local base = at(f, f.depth - 12, 0, -s * (f.half - 12))
	local tops = {}
	for k = 1, 7 do
		local spot = base + into * rand(-7, 6) + across * rand(-7, 7)
		local item = place(model, "Table", facingAt(spot, into, rand(0, 360)), "Floor")
		if k % 2 == 0 then
			tip(item, spot + Vector3.new(0, 1.5, 0), across, math.rad(rand(70, 95)))
		else
			table.insert(tops, spot)
		end
	end
	for k = 1, 20 do
		local onTop = k % 3 == 0 and #tops > 0
		local spot = if onTop then tops[rng:NextInteger(1, #tops)] + into * rand(-2, 2) + across * rand(-3, 3) else base + into * rand(-9, 8) + across * rand(-9, 9)
		local chair = place(model, "WoodChair", CFrame.new(spot + Vector3.new(0, 3, 0)) * CFrame.Angles(rand(-1.5, 1.5), rand(0, math.pi * 2), rand(-1.5, 1.5)), "Center")
		settle(chair, ORIGIN.Y + (if onTop then 3.03 else 0))
	end
	for k = 0, 3 do
		local spot = at(f, 24 + k * 10, 0, rand(-8, 8))
		place(model, "WoodChair", facingAt(spot, -into, rand(-40, 40)), "Floor")
	end
end

local function classroom(root: Instance, r: Spec)
	local model = group(root, "Room_" .. r.Id)
	local f = frameOf(r)
	local style = r.Style
	local into, across, s = f.into, f.across, f.s
	local _, boardSize = bounds(template("ChalkBoard"))
	local boardHeight = boardSize.Y * 2.4
	chalkboard(model, at(f, 0, DADO + 1 + boardHeight / 2, 0), into, r.Text)
	wallClock(model, at(f, 0, DADO + boardHeight + 2.7, 0), into)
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
	place(model, "FilingCabinet", facingAt(at(f, 0.56, 0, s * 18), into), "WallBottom")
	place(model, "PaperStack", facingAt(at(f, 9.3, 3.03, 1.8), -into, rand(-20, 20)), "Floor")
	place(model, "CoatRack", facingAt(at(f, f.doorU + DOOR_FRAME_W / 2 + 3, 0, s * (f.half - 1.6)), -across * s), "Floor")
	corkBoard(model, at(f, math.max(f.doorU + DOOR_FRAME_W / 2 + 5, f.depth * 0.33), DADO + 1, s * f.half), -across * s)
	if not r.Windowed[f.back] then
		place(model, "BookshelfA", facingAt(at(f, f.depth - 0.56, 0, -10), -into), "WallBottom")
		place(model, "BookshelfB", facingAt(at(f, f.depth - 0.56, 0, 10), -into), "WallBottom")
		place(model, if chance(0.5) then "Poster1" else "Poster3", facingAt(at(f, f.depth, DADO + 1.5, 0), -into), "WallBottom")
		if r.Chart then
			heightChart(model, at(f, f.depth, 0, -s * (f.half - 6)), -into)
		end
	elseif not r.Windowed[f.otherSide] then
		place(model, "BookshelfA", facingAt(at(f, f.depth - 12, 0, -s * (f.half - 0.56)), across * s), "WallBottom")
		place(model, "BookshelfB", facingAt(at(f, f.depth - 18, 0, -s * (f.half - 0.56)), across * s), "WallBottom")
		place(model, "Poster2", facingAt(at(f, f.depth - 30, DADO + 1.5, -s * f.half), across * s), "WallBottom")
	end
	if style == "Circle" then
		circleStyle(model, f)
	elseif style == "Pile" then
		pileStyle(model, f)
	else
		rowsStyle(model, f, style)
	end
	if r.Scrawl then
		scrawl(model, at(f, f.depth, 13, rand(-6, 6)), -into, r.Scrawl, 5)
	end
	if style == "Wrecked" then
		clawMarks(model, at(f, f.depth, rand(15, 22), s * rand(10, 20)), -into, rand(10, 14))
		scrapes(model, at(f, f.depth * 0.6, 0, rand(-6, 6)), into + across * rand(-0.4, 0.4), rand(16, 24))
	end
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	scatter(model, { "Paper", "Paper", "DirtS", "Book2" }, if style == "Wrecked" or style == "Pile" then 14 else 8, r.x0 + 4, r.x1 - 4, r.z0 + 4, r.z1 - 4, 0)
	cobweb(model, at(f, f.depth, CEIL, -s * f.half), -into + across * s)
	cobweb(model, at(f, 0, CEIL, s * f.half), into - across * s, "CobwebA")
	dust(model, P(cx, 12, cz), Vector3.new(r.x1 - r.x0 - 6, 20, r.z1 - r.z0 - 6), if style == "Stacked" then 3 else 6)
end

local function library(root: Instance, r: Spec)
	local model = group(root, "Room_Library")
	local zs, zn = r.z0 + INSET, r.z1 - INSET
	for k = 0, 9 do
		local x = r.x0 + 5 + k * 5.2
		place(model, if k % 2 == 0 then "BookshelfA" else "BookshelfB", facingAt(P(x, 0, zs + 0.56), Vector3.zAxis), "WallBottom", { Scale = 1.25 })
		place(model, if k % 2 == 0 then "BookshelfB" else "BookshelfA", facingAt(P(x, 0, zn - 0.56), -Vector3.zAxis), "WallBottom", { Scale = 1.25 })
	end
	for _, z in { -34, 34 } do
		local inward = if z > 0 then -1 else 1
		for k = 0, 6 do
			local x = r.x0 + 8 + k * 5.4
			local spot = P(x, 0, z)
			local first = if k % 2 == 0 then "BookshelfA" else "BookshelfB"
			place(model, first, facingAt(spot, Vector3.new(0, 0, -inward)), "WallBottom", { Scale = 1.25 })
			local front = place(model, if first == "BookshelfA" then "BookshelfB" else "BookshelfA", facingAt(spot, Vector3.new(0, 0, inward)), "WallBottom", { Scale = 1.25 })
			if (z > 0 and k == 4) or (z < 0 and k == 2) then
				tip(front, spot, Vector3.xAxis, math.rad(88 * inward))
				scatter(model, { "Book1", "Book2", "Book3", "BookOpen" }, 9, x - 5, x + 5, z + inward * 4 - 4, z + inward * 4 + 4, 0)
			end
		end
	end
	for _, z in { -10, 10 } do
		for _, x in { 112, 128, 144 } do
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
	local deskSpot = P(r.x0 + 8, 0, 22)
	place(model, "StudyDesk", facingAt(deskSpot, Vector3.xAxis), "Floor")
	place(model, "OfficeChair", facingAt(deskSpot + Vector3.new(3.4, 0, 0.6), -Vector3.xAxis, rand(-25, 25)), "Floor")
	deskLamp(model, facingAt(deskSpot + Vector3.new(-0.4, 3.03, 2.4), -Vector3.xAxis, 20), "On")
	place(model, "PaperStack", facingAt(deskSpot + Vector3.new(0, 3.03, -1.6), -Vector3.xAxis, rand(-20, 20)), "Floor")
	wallClock(model, P(r.x0 + 30, 24, zn), -Vector3.zAxis)
	scatter(model, { "Book1", "Book2", "Book3", "BookOpen", "Paper" }, 22, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(r.x1 - INSET, CEIL, zn), Vector3.new(-1, 0, -1), "CobwebC")
	cobweb(model, P(r.x0 + INSET, CEIL, zs), Vector3.new(1, 0, 1))
	dust(model, P((r.x0 + r.x1) / 2, 12, 0), Vector3.new(r.x1 - r.x0 - 6, 20, r.z1 - r.z0 - 6), 9)
end

local function office(root: Instance, r: Spec)
	local model = group(root, "Room_Office")
	local zs, zn = r.z0 + INSET, r.z1 - INSET
	local xe = r.x1 - INSET
	local z0 = r.z0
	for _, x in { 12, 24 } do
		place(model, "Table", facingAt(P(x, 0, z0 + 14), -Vector3.zAxis, rand(-2, 2)), "Floor")
	end
	place(model, "PaperStack", facingAt(P(15, 3.03, z0 + 14), -Vector3.zAxis, 10), "Floor")
	local index = 0
	for _, dz in { 34, 56 } do
		for _, x in { 12, 30, 48 } do
			index += 1
			local deskSpot = P(x, 0, z0 + dz)
			place(model, "StudyDesk", facingAt(deskSpot, Vector3.zAxis, rand(-3, 3)), "Floor")
			local chair = place(model, "OfficeChair", facingAt(deskSpot + Vector3.new(rand(-1, 1), 0, 3.6), -Vector3.zAxis, rand(-40, 40)), "Floor")
			if index == 5 then
				tip(chair, deskSpot + Vector3.new(0, 1.2, 4), Vector3.xAxis, math.rad(90))
			end
			place(model, "PaperStack", facingAt(deskSpot + Vector3.new(rand(-2, 2), 3.03, rand(-0.6, 0.6)), Vector3.zAxis, rand(-30, 30)), "Floor")
		end
	end
	deskLamp(model, facingAt(P(9.4, 3.03, z0 + 34.4), -Vector3.zAxis, -20), "On")
	for k = 0, 11 do
		local spot = P(4 + k * 2.3, 0, zn - 0.56)
		local item = place(model, "FilingCabinet", facingAt(spot, -Vector3.zAxis), "WallBottom")
		if k == 5 then
			moveBy(item, CFrame.new(0, 0, -1.6) * CFrame.new(spot) * CFrame.Angles(0, math.rad(9), 0) * CFrame.new(-spot))
		end
	end
	place(model, "BookshelfA", facingAt(P(xe - 0.56, 0, z0 + 66), -Vector3.xAxis), "WallBottom")
	place(model, "BookshelfB", facingAt(P(xe - 0.56, 0, z0 + 74), -Vector3.xAxis), "WallBottom")
	corkBoard(model, P(xe, DADO + 1, z0 + 24), -Vector3.xAxis)
	place(model, "CoatRack", facingAt(P(xe - 2, 0, zs + 3.5), -Vector3.zAxis), "Floor")
	place(model, "Frame", facingAt(P(40, DADO + 1.5, zn), -Vector3.zAxis), "WallBottom")
	wallClock(model, P(xe, 22, z0 + 44), -Vector3.xAxis)
	scatter(model, { "Paper", "Paper", "Paper", "PaperStack", "DirtS" }, 14, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(xe, CEIL, zn), Vector3.new(-1, 0, -1))
	dust(model, P(30, 12, z0 + 45), Vector3.new(54, 20, 84), 6)
end

local function storage(root: Instance, r: Spec)
	local model = group(root, "Room_" .. r.Id)
	local xw = r.x0 + INSET
	for k = 0, 8 do
		local name = if k % 3 == 2 then "MetalShelf" elseif k % 2 == 0 then "BookshelfA" else "BookshelfB"
		place(model, name, facingAt(P(xw + 0.56, 0, r.z0 + 6 + k * 6), Vector3.xAxis), "WallBottom")
	end
	for _ = 1, 10 do
		local base = P(rand(r.x0 + 10, r.x1 - 6), 0, rand(r.z0 + 7, r.z1 - 12))
		for level = 0, rng:NextInteger(0, 3) do
			place(model, "WoodBox", CFrame.new(base + Vector3.new(rand(-0.2, 0.2), level * 2.2, rand(-0.2, 0.2))) * CFrame.Angles(0, rand(0, 6), 0), "Floor", { Scale = 2 })
		end
	end
	for _ = 1, 6 do
		local spot = P(rand(r.x0 + 8, r.x1 - 4), 0, rand(r.z0 + 4, r.z1 - 12))
		local chair = place(model, "WoodChair", facingAt(spot, Vector3.new(rand(-1, 1), 0, rand(-1, 1)), 0), "Floor")
		if chance(0.6) then
			tip(chair, spot + Vector3.new(0, 1, 0), Vector3.xAxis, math.rad(if chance(0.5) then 90 else -90))
		end
	end
	local leaning = P(r.x1 - 10, 0, r.z0 + 3)
	local item = place(model, "Table", facingAt(leaning, Vector3.zAxis), "Floor")
	tip(item, leaning + Vector3.new(0, 1.5, 0), Vector3.xAxis, math.rad(85))
	scatter(model, { "Paper", "DirtS", "DirtL", "PaperStack" }, 8, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(xw, CEIL, r.z0 + INSET), Vector3.new(1, 0, 1), "CobwebC")
	cobweb(model, P(r.x1 - INSET, CEIL, r.z0 + INSET), Vector3.new(-1, 0, 1))
	dust(model, P((r.x0 + r.x1) / 2, 12, (r.z0 + r.z1) / 2), Vector3.new(r.x1 - r.x0 - 4, 20, r.z1 - r.z0 - 4), 10)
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
	place(model, "Frame", facingAt(P(xw, DADO + 1.5, center.Z - ORIGIN.Z - 9), Vector3.xAxis), "WallBottom")
	place(model, "CoatRack", facingAt(P(r.x0 + 4.5, 0, r.z1 - 4), -Vector3.zAxis), "Floor")
	local side = P(r.x0 + 4, 0, r.z0 + 6)
	place(model, "SideTable", facingAt(side, Vector3.xAxis), "Floor")
	deskLamp(model, facingAt(side + Vector3.new(0, 2.26, 0), Vector3.xAxis, 30), "Flicker")
	scatter(model, { "Paper", "DirtS", "Book3" }, 6, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	cobweb(model, P(xw, CEIL, r.z1 - INSET), Vector3.new(1, 0, -1))
	dust(model, P((r.x0 + r.x1) / 2, 12, (r.z0 + r.z1) / 2), Vector3.new(r.x1 - r.x0 - 4, 20, r.z1 - r.z0 - 4), 6)
end

local function wallFree(r: Spec, side: string, u: number, margin: number): boolean
	local info = SIDES[side]
	local fixed = sideLine(r, side)
	local onWall = false
	for _, seg in segments(r, side) do
		if u > seg.from + margin and u < seg.to - margin and hasWall(r, seg) then
			onWall = true
		end
	end
	if not onWall then
		return false
	end
	for _, o in openingsOn(info.axis, fixed, -math.huge, math.huge) do
		local reach = (o.gap.u1 - o.gap.u0) / 2 + (if o.kind == "Breach" then 6 else (DOOR_FRAME_W - DOOR_GAP_W) / 2) + margin
		if math.abs(o.u - u) < reach then
			return false
		end
	end
	for _, w in windowsOn(info.axis, fixed, -math.huge, math.huge) do
		if math.abs(w.u - u) < windowSize.X / 2 + margin then
			return false
		end
	end
	return true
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
	local index = 0
	local a = start + BAY
	while a < stop - 3 do
		index += 1
		troffer(model, r, if alongX then a else c, if alongX then c else a, not alongX, if table.find(r.Shadows, index) then "OnShadow" else hallState())
		a += BAY
	end
	local pattern = { "Cork", "Empty", "Poster", "Bench", "Empty", "Clock", "Box", "Empty", "Poster", "Cork" }
	local longSides: { string } = if alongX then { "S", "N" } else { "W", "E" }
	for _, side in longSides do
		local info = SIDES[side]
		local fixed = sideLine(r, side)
		local face = fixed - info.sign * INSET
		local inward = -info.normal
		local spot = start + 8 + rand(0, 6)
		local lastClock = -math.huge
		while spot < stop - 8 do
			if wallFree(r, side, spot, 4) then
				local kind = pattern[rng:NextInteger(1, #pattern)]
				if kind == "Clock" then
					if spot - lastClock < 60 then
						kind = "Empty"
					else
						lastClock = spot
					end
				end
				local base = linePoint(info.axis, face, spot, 0)
				if kind == "Cork" then
					corkBoard(model, base + Vector3.new(0, DADO + 1, 0), inward)
				elseif kind == "Poster" then
					place(model, "Poster" .. rng:NextInteger(1, 3), facingAt(base + Vector3.new(0, DADO + 1.5, 0), inward), "WallBottom")
				elseif kind == "Bench" then
					local bench = place(model, "Bench", facingAt(base + inward * 0.56, inward), "WallBottom")
					if chance(0.3) then
						tip(bench, base + inward * 2 + Vector3.new(0, 1, 0), dir, math.rad(if chance(0.5) then 90 else -90))
					end
				elseif kind == "Clock" then
					wallClock(model, base + Vector3.new(0, 24, 0), inward)
				elseif kind == "Box" then
					place(model, "WoodBox", facingAt(base + inward * 1.6, inward, rand(-30, 30)), "Floor", { Scale = 2 })
				end
			end
			spot += 14 + rand(0, 8)
		end
	end
	local length = stop - start
	local placed = 0
	local tries = 0
	while placed < math.max(2, math.floor(length / 110)) and tries < 40 do
		tries += 1
		local side = longSides[rng:NextInteger(1, 2)]
		local u = rand(start + 10, stop - 10)
		if wallFree(r, side, u, 6) then
			local info = SIDES[side]
			local face = sideLine(r, side) - info.sign * (INSET + 0.02)
			clawMarks(model, linePoint(info.axis, face, u, rand(15, 26)), -info.normal, rand(10, 16))
			placed += 1
		end
	end
	placed = 0
	tries = 0
	while placed < math.max(2, math.floor(length / 130)) and tries < 40 do
		tries += 1
		local side = longSides[rng:NextInteger(1, 2)]
		local u = rand(start + 14, stop - 14)
		if wallFree(r, side, u, 10) then
			local info = SIDES[side]
			local face = sideLine(r, side) - info.sign * INSET
			scrawl(model, linePoint(info.axis, face, u, rand(15, 17)), -info.normal, nextWriting(), 4.5)
			placed += 1
		end
	end
	for _ = 1, math.max(2, math.floor(length / 100)) do
		scrapes(model, point(rand(start + 10, stop - 10), 0, rand(-width / 4, width / 4)), dir * (if chance(0.5) then 1 else -1) + (if alongX then Vector3.zAxis else Vector3.xAxis) * rand(-0.25, 0.25), rand(14, 26))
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
			place(model, "LeavesS", CFrame.new(linePoint(info.axis, fixed - info.sign * 5, c + rand(-4, 4), 0)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
		end
	end
	if r.Id == "FrontHall" then
		for _, z in { -190, 190 } do
			local hang = P(c, CEIL - 4.4, z)
			local facing = Vector3.new(0, 0, if z > 0 then -1 else 1)
			block(model, "SignRod", Vector3.new(0.14, 3.4, 0.14), CFrame.new(hang + Vector3.new(0, 2.6, 0)), COLORS.Pole, Enum.Material.Metal, SMALL)
			exitSign(model, hang - facing * 0.22, facing)
		end
	end
	scatter(model, { "Paper", "Paper", "Paper", "PaperStack", "BookOpen", "Book1", "Book3" }, math.floor(length / 10), r.x0 + 1.5, r.x1 - 1.5, r.z0 + 1.5, r.z1 - 1.5, 0)
	scatter(model, { "DirtS", "DirtS", "DirtL" }, math.floor(length / 30), r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	local pieces = math.max(1, math.floor(length / 80))
	for p = 0, pieces - 1 do
		local a0 = start + p * length / pieces
		local a1 = a0 + length / pieces
		local size = if alongX then Vector3.new(a1 - a0 - 4, 20, width - 4) else Vector3.new(width - 4, 20, a1 - a0 - 4)
		dust(model, point((a0 + a1) / 2, 12, 0), size, 9)
	end
end

local function lobby(root: Instance, r: Spec)
	local model = group(root, "Lobby")
	local zs, zn = r.z0 + INSET, r.z1 - INSET
	for _, x in { 8, 20 } do
		place(model, "Bench", facingAt(P(x, 0, zn - 0.56), -Vector3.zAxis), "WallBottom")
	end
	for _, x in { 10, 26, 42 } do
		place(model, "Bench", facingAt(P(x, 0, zs + 0.56), Vector3.zAxis), "WallBottom")
	end
	place(model, "Frame", facingAt(P(14, DADO + 1.5, zn), -Vector3.zAxis), "WallBottom")
	place(model, "Frame", facingAt(P(48, DADO + 1.5, zs), Vector3.zAxis), "WallBottom")
	heightChart(model, P(30, 0, zn), -Vector3.zAxis)
	local bannerAt = P(28, 24, zs + 0.06)
	local banner = block(model, "Banner", Vector3.new(26, 3.4, 0.05), CFrame.lookAt(bannerAt, bannerAt + Vector3.zAxis) * CFrame.Angles(0, 0, math.rad(-4)), COLORS.Paper, Enum.Material.Fabric, SMALL)
	local gui = surfaceGui(banner, Enum.NormalId.Front, 30, 1)
	pad(gui, 0.04, 0.12)
	label(gui, "WELCOME BACK STUDENTS", FONTS.Print, Color3.fromRGB(120, 34, 30))
	scrawl(model, P(26, 15, zs), Vector3.zAxis, "IT GREW", 5)
	wallClock(model, P(50, 24, zs), Vector3.zAxis)
	clawMarks(model, P(r.x0 + INSET + 0.02, 20, -20), Vector3.xAxis, 10)
	place(model, "PuddleS", CFrame.new(P(8, 0, -6)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	scatter(model, { "LeavesS", "Paper", "DirtS" }, 9, r.x0 + 3, r.x1 - 3, r.z0 + 3, r.z1 - 3, 0)
	scrapes(model, P(36, 0, 4), Vector3.new(1, 0, 0.2), 22)
	cobweb(model, P(r.x0 + INSET, CEIL, zn), Vector3.new(1, 0, -1))
	cobweb(model, P(r.x0 + INSET, CEIL, zs), Vector3.new(1, 0, 1), "CobwebC")
	dust(model, P(30, 12, 0), Vector3.new(54, 20, 50), 8)
end

local function rooms(root: Instance)
	for _, r in RECTS do
		local model = group(root, "Lights_" .. r.Id)
		if r.Lights then
			local alongX = (r.x1 - r.x0) >= (r.z1 - r.z0)
			for i, pair in fixtureSpots(r, #r.Lights) do
				local state = r.Lights[i]
				local single = state == "Emergency" or state == "Fallen" or state == "Swung"
				for k, spot in pair do
					troffer(model, r, spot[1], spot[2], not alongX, if k == 2 and single then "Dead" else state)
				end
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

local STREET_Z = 380
local SIDEWALK_X = -92
local FAR_SIDEWALK_X = -127
local ROAD_X = -109.4
local WALK_WIDTH = 16

local function grounds(root: Instance)
	local model = group(root, "Grounds")
	local walkTop = GROUND + 0.25
	local walkStart = -FACE - 9 - 3.9
	local walkEnd = SIDEWALK_X + 4
	local walkSlab = (walkStart - walkEnd) / 6
	for k = 0, 5 do
		block(model, "Walk", Vector3.new(walkSlab - 0.12, 1.75, WALK_WIDTH), CFrame.new(P(walkStart - (k + 0.5) * walkSlab, walkTop - 0.875, 0)), COLORS.Walk, "Walk")
	end
	local slabLength = 8
	local slabs = math.floor(STREET_Z * 2 / slabLength)
	for _, x in { SIDEWALK_X, FAR_SIDEWALK_X } do
		for k = 0, slabs - 1 do
			local z = -STREET_Z + (k + 0.5) * slabLength
			block(model, "Sidewalk", Vector3.new(8, 1.75, slabLength - 0.12), CFrame.new(P(x, walkTop - 0.875, z)), COLORS.Walk, "Walk")
		end
	end
	for _, x in { ROAD_X + 13, ROAD_X - 13 } do
		block(model, "Curb", Vector3.new(0.8, 2, STREET_Z * 2), CFrame.new(P(x, GROUND + 0.45 - 1, 0)), COLORS.Curb, "Concrete")
	end
	block(model, "Road", Vector3.new(25.2, 1.5, STREET_Z * 2), CFrame.new(P(ROAD_X, GROUND + 0.05 - 0.75, 0)), COLORS.Road, "Asphalt")
	for _, spot in { { -108, 30, "PuddleL" }, { -114, -57, "PuddleM" }, { -104, 210, "PuddleL" }, { -116, -255, "PuddleM" }, { -110, 345, "PuddleS" }, { -106, -150, "PuddleS" } } do
		place(model, spot[3], CFrame.new(P(spot[1], GROUND + 0.06, spot[2])) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	place(model, "PuddleS", CFrame.new(P(-40, walkTop, 2)) * CFrame.Angles(0, 1.2, 0), "Floor")
	for _, spot in { { -50, -2 }, { -91, 18 }, { -93, -26 }, { -24, 3 }, { -91, 120 }, { -93, -150 }, { -91, 262 }, { -126, -80 }, { -128, 190 } } do
		place(model, if chance(0.5) then "LeavesL" else "LeavesS", CFrame.new(P(spot[1], walkTop, spot[2])) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for k = 0, 13 do
		streetLight(model, P(SIDEWALK_X - 2.6, walkTop, -364 + k * 56), Vector3.new(-1, 0, 0), if k == 2 or k == 7 or k == 11 then "Dead" else "On")
	end
	for k = 0, 11 do
		streetLight(model, P(FAR_SIDEWALK_X + 2.8, walkTop, -308 + k * 56), Vector3.new(1, 0, 0), if k == 3 or k == 8 then "Dead" else "On")
	end
	local trees: { { any } } = {}
	for k = 0, 15 do
		table.insert(trees, { -146 + rand(-6, 6), -370 + k * 49, if k % 2 == 0 then "TreeTall" else "Tree", rand(0.95, 1.2) })
	end
	for _, z in { -90, 90, -192, 192, -294, 294, -360, 360 } do
		table.insert(trees, { -48 + rand(-6, 6), z + rand(-6, 6), if chance(0.5) then "TreeTall" else "Tree", rand(1, 1.25) })
	end
	for _, side in { -1, 1 } do
		table.insert(trees, { 24 + rand(-4, 4), side * (262 + rand(-6, 6)), "TreeTall", rand(1.05, 1.25) })
		for _, x in { 30, 100, 170, 240, 310 } do
			table.insert(trees, { x + rand(-8, 8), side * (345 + rand(-6, 6)), if chance(0.5) then "TreeTall" else "Tree", rand(1, 1.25) })
		end
	end
	for k = 0, 10 do
		table.insert(trees, { 374 + rand(-6, 6), -300 + k * 60, if k % 2 == 0 then "Tree" else "TreeTall", rand(1, 1.25) })
	end
	table.insert(trees, { 252, 9, "TreeTall", 1.2 })
	table.insert(trees, { 204, -87, "Tree", 1.05 })
	table.insert(trees, { 294, 93, "Tree", 1.1 })
	for _, spec in trees do
		place(model, spec[3], CFrame.new(P(spec[1], GROUND - 0.2, spec[2])) * CFrame.Angles(0, rand(0, math.pi * 2), 0), "Floor", { Scale = spec[4] })
	end
	for _, side in { 1, -1 } do
		for k = 0, 21 do
			local z = side * (20 + k * 8.2)
			if math.abs(z) < 204 then
				place(model, "HedgeLong", facingAt(P(-FACE - 1.6, GROUND, z), Vector3.zAxis), "Floor", { Scale = 0.5 })
			end
		end
	end
	local ivy: { { any } } = {
		{ "IvyA", "Z", -FACE, 44, -1 },
		{ "IvyB", "Z", -FACE, -64, -1 },
		{ "IvyC", "Z", -FACE, 144, -1 },
		{ "IvyA", "Z", -FACE, -177, -1 },
		{ "IvyB", "X", 307 + FACE, 105, 1 },
		{ "IvyA", "X", -307 - FACE, 195, -1 },
		{ "IvyC", "Z", 330 + FACE, 180, 1 },
		{ "IvyB", "Z", 160 + FACE, -90, 1 },
		{ "IvyA", "X", 147 - FACE, 225, -1 },
		{ "IvyC", "X", -147 + FACE, 290, 1 },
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
		place(model, spec[1], facingAt(position, facing), "WallBottom", { Scale = 1.4 })
	end
	for _, spot in { { -12, 215 }, { -12, -215 }, { 345, 318 }, { 345, -318 }, { 166, 135 }, { 166, -135 }, { 240, 135 }, { 240, -135 } } do
		place(model, "Shrub", CFrame.new(P(spot[1], GROUND, spot[2])) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for _, spec in { { 225, -27, Vector3.xAxis }, { 279, 36, -Vector3.xAxis } } do
		place(model, "Bench", facingAt(P(spec[1], GROUND, spec[2]), spec[3]), "Floor")
	end
	for _ = 1, 20 do
		place(model, if chance(0.5) then "LeavesL" else "LeavesS", CFrame.new(P(rand(165, 325), GROUND + 0.02, rand(-140, 140))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	place(model, "PuddleL", CFrame.new(P(198, GROUND + 0.06, 60)) * CFrame.Angles(0, 0.4, 0), "Floor")
	for _ = 1, 60 do
		local z = rand(-205, 205)
		if math.abs(z) > 18 then
			place(model, if chance(0.5) then "Weed1" else "Weed2", CFrame.new(P(-FACE - rand(0.3, 3.4), GROUND, z)) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
		end
	end
	for _ = 1, 24 do
		place(model, if chance(0.5) then "Weed1" else "Weed2", CFrame.new(P(160 + FACE + rand(0.3, 3), GROUND, rand(-140, 140))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for _ = 1, 18 do
		place(model, if chance(0.5) then "Grass1" else "Grass2", CFrame.new(P(rand(walkEnd + 2, walkStart - 2), GROUND, (if chance(0.5) then 1 else -1) * rand(WALK_WIDTH / 2 + 0.6, WALK_WIDTH / 2 + 2.5))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	for _ = 1, 16 do
		place(model, "Clover", CFrame.new(P(rand(-84, -16), GROUND + 0.02, (if chance(0.5) then 1 else -1) * rand(16, 190))) * CFrame.Angles(0, rand(0, 6), 0), "Floor")
	end
	sign(model, P(-46, GROUND, 24), -Vector3.xAxis)
	for _, z in { -180, -90, 0, 90, 180 } do
		local from = P(-60, 40, z * 1.1)
		local rig = block(model, "FacadeFill", Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(from, P(-FACE, 14, z)), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
		addLight("SpotLight", rig, LIGHTS.Fill, false, Enum.NormalId.Front)
	end
	for _, side in { -1, 1 } do
		local from = P(-10, 40, side * 285)
		local rig = block(model, "FacadeFill", Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(from, P(60 - FACE, 14, side * 262)), Color3.new(), Enum.Material.SmoothPlastic, GHOST)
		addLight("SpotLight", rig, LIGHTS.Fill, false, Enum.NormalId.Front)
	end
	local pole = P(-30, GROUND, -22)
	local poleHeight = 40
	block(model, "FlagBase", Vector3.new(3, 1, 3), CFrame.new(pole + Vector3.new(0, 0.5, 0)), COLORS.Trim, "Concrete")
	block(model, "FlagPole", Vector3.new(poleHeight, 0.5, 0.5), CFrame.new(pole + Vector3.new(0, poleHeight / 2 + 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), COLORS.Pole, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	block(model, "FlagBall", Vector3.new(1, 1, 1), CFrame.new(pole + Vector3.new(0, poleHeight + 1.2, 0)), Color3.fromRGB(176, 150, 86), Enum.Material.Metal, nil, Enum.PartType.Ball)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SchoolSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.lookAt(P(FAR_SIDEWALK_X, walkTop + 0.1, 0), P(0, walkTop + 0.1, 0))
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
	return P(-168, GROUND - 8, -STREET_Z), P(404, GROUND, STREET_Z)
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
	local format = backup:GetAttribute("Format")
	if type(format) == "number" and format >= 4 then
		local style = backup:GetAttribute("Style")
		if type(style) == "string" then
			pcall(function()
				(Lighting :: any).LightingStyle = (Enum :: any).LightingStyle[style]
			end)
		end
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
	backup:SetAttribute("Style", (Lighting :: any).LightingStyle.Name)
	pcall(function()
		(Lighting :: any).LightingStyle = (Enum :: any).LightingStyle.Realistic
	end)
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
		local override = EFFECTS[copy.ClassName]
		if override then
			for key, value in override do
				(copy :: any)[key] = value
			end
		end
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
		for _ = 1, 40 do
			local spot = Vector3.new(rand(low.X + 10, high.X - 10), high.Y - 1, rand(low.Z + 10, high.Z - 10))
			terrain:FillBlock(ROT * CFrame.new(spot) * CFrame.Angles(0, rand(0, math.pi), 0), Vector3.new(rand(10, 24), 2, rand(10, 24)), Enum.Material.LeafyGrass)
		end
		terrain:FillBlock(ROT * CFrame.new(P(ROAD_X, GROUND - 2, 0)), Vector3.new(27, 8, high.Z - low.Z), Enum.Material.Air)
		for _, r in RECTS do
			terrain:FillBlock(ROT * CFrame.new(P((r.x0 + r.x1) / 2, GROUND - 2, (r.z0 + r.z1) / 2)), Vector3.new(r.x1 - r.x0 + FACE * 2, 8, r.z1 - r.z0 + FACE * 2), Enum.Material.Air)
		end
		local walkStart = -FACE - 9 - 3.9
		local walkEnd = SIDEWALK_X + 4
		for _, spec in { { SIDEWALK_X, 0, 8.6, high.Z - low.Z }, { FAR_SIDEWALK_X, 0, 8.6, high.Z - low.Z }, { (walkStart + walkEnd) / 2, 0, walkStart - walkEnd + 0.4, WALK_WIDTH + 0.4 }, { -FACE - 9, 0, 24, 34 } } do
			terrain:FillBlock(ROT * CFrame.new(P(spec[1], GROUND - 2, spec[2])), Vector3.new(spec[3], 8, spec[4]), Enum.Material.Air)
		end
		terrainNote = "lawn filled"
	end
	backup.Parent = ServerStorage
	return terrainNote
end

return function(mode: "plan" | "apply" | "layout" | "revert"): string
	assert(game.PlaceId == PLACE_ID, "This recipe targets Jxsonxn's Place (" .. PLACE_ID .. ")")
	local found = ServerStorage:FindFirstChild(KIT_NAME)
	if mode == "plan" then
		local lines = { "Horror school v" .. BUILD_VERSION .. " plan" }
		table.insert(lines, "Kit: " .. tostring(found ~= nil))
		table.insert(lines, "Mesh kit: " .. Remesh.summary())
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
		table.insert(lines, "Lighting style: " .. (Lighting :: any).LightingStyle.Name)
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
	assert(mode == "apply" or mode == "layout", "Unknown mode " .. tostring(mode))
	assert(found and found:IsA("Folder"), "Missing ServerStorage." .. KIT_NAME)
	kit = found
	rng = Random.new(SEED)
	counts = { Parts = 0, Meshes = 0, Lights = 0, Shadows = 0 }
	local _, size = bounds(template(WINDOW_KIND))
	windowSize = size * WINDOW_SCALE
	ensureMaterials()
	local existing = Workspace:FindFirstChild(MODEL_NAME)
	if existing then
		existing:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = MODEL_NAME
	root:SetAttribute("BuildVersion", BUILD_VERSION)
	root:SetAttribute("CeilingHeight", CEIL)
	root:SetAttribute("EntityHeight", ENTITY_HEIGHT)
	root:SetAttribute("EntityWidth", ENTITY_WIDTH)
	root:SetAttribute("DoorWidth", DOOR_GAP_W)
	root:SetAttribute("DoorHeight", DOOR_GAP_H)
	planOpenings()
	planWindows()
	planCeilings()
	structure(root)
	finishWalls(root)
	doorFrames(root)
	entrance(root)
	tower(root)
	ceilingDamage(root)
	rooms(root)
	moonShafts(root)
	grounds(root)
	root:PivotTo(ROT * root:GetPivot())
	root.Parent = Workspace
	local meshNote = if mode == "layout"
		then "layout only, no meshes"
		else Remesh.run(root, {
			ROT = ROT,
			RECTS = RECTS,
			SIDES = SIDES,
			INSET = INSET,
			CEIL = CEIL,
			P = P,
			sideLine = sideLine,
			linePoint = linePoint,
			wallFree = wallFree,
			windows = windows,
		})
	local terrainNote = applyLighting()
	return string.format("Built %s v%d: %d rooms, %d lights (%d with shadows), %d windows, %d breaches, %s, %s", MODEL_NAME, BUILD_VERSION, #RECTS, counts.Lights, counts.Shadows, #windows, #BREACHES, meshNote, terrainNote)
end
