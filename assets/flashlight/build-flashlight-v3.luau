local AssetService = game:GetService("AssetService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local VERSION = 2
local FOLDER_PATH = { "Assets", "Items", "Flashlight" }
local BACKUP_NAME = "Flashlight_V1Backup"
local MESH_ID = "rbxassetid://11330926980"
local COLOR_MAP = "rbxassetid://11330932710"
local NORMAL_MAP = "rbxassetid://11330932665"
local METALNESS_MAP = "rbxassetid://11330932531"
local ROUGHNESS_MAP = "rbxassetid://11330932636"
local CLICK_SOUND_ID = "rbxassetid://9120091950"
local CLICK_NAME = "ON"
local ITEM_NAME = "Flashlight"
local HANDLE_NAME = "Handle"
local BODY_NAME = "Body"
local LENS_NAME = "Lens"
local GLOW_NAME = "LensGlow"
local GLOW_ATTRIBUTE = "FlashlightLens"
local MOTOR_NAME = "Motor6d"
local BASE_SIZE = Vector3.new(0.3226, 0.3226, 1.6613)
local SCALE = 0.85
local LENS_INSET = 0.035
local GLOW_DIAMETER = 0.72
local GLOW_THICKNESS = 0.012
local GLOW_COLOR = Color3.fromRGB(255, 244, 222)

local function findFolder(): Instance
	local current: Instance = ReplicatedStorage
	for _, name in FOLDER_PATH do
		local child = current:FindFirstChild(name)
		if not child then
			error(("flashlight v2: %s has no %s"):format(current:GetFullName(), name))
		end
		current = child
	end
	return current
end

local function ensureFolder(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function buildBody(name: string): MeshPart
	local body = AssetService:CreateMeshPartAsync(Content.fromUri(MESH_ID), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	body.Name = name
	body.Size = BASE_SIZE * SCALE
	body.Material = Enum.Material.SmoothPlastic
	body.Color = Color3.fromRGB(163, 162, 165)
	body.Anchored = false
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Massless = true
	body.CFrame = CFrame.identity

	local appearance = Instance.new("SurfaceAppearance")
	appearance.ColorMap = COLOR_MAP
	appearance.NormalMap = NORMAL_MAP
	appearance.MetalnessMap = METALNESS_MAP
	appearance.RoughnessMap = ROUGHNESS_MAP
	appearance.Parent = body

	local lens = Instance.new("Attachment")
	lens.Name = LENS_NAME
	lens.CFrame = CFrame.new(0, 0, -body.Size.Z / 2)
	lens.Parent = body
	return body
end

local function buildGlow(body: MeshPart): Part
	local diameter = body.Size.X * GLOW_DIAMETER
	local glow = Instance.new("Part")
	glow.Name = GLOW_NAME
	glow.Shape = Enum.PartType.Cylinder
	glow.Size = Vector3.new(GLOW_THICKNESS, diameter, diameter)
	glow.Material = Enum.Material.Neon
	glow.Color = GLOW_COLOR
	glow.Transparency = 1
	glow.Anchored = false
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.Massless = true
	glow.CastShadow = false
	glow.CFrame = body.CFrame * CFrame.new(0, 0, -body.Size.Z / 2 + LENS_INSET * SCALE) * CFrame.Angles(0, math.rad(90), 0)
	glow:SetAttribute(GLOW_ATTRIBUTE, true)

	local weld = Instance.new("Weld")
	weld.Name = "GlowWeld"
	weld.Part0 = body
	weld.Part1 = glow
	weld.C0 = body.CFrame:ToObjectSpace(glow.CFrame)
	weld.Parent = glow
	return glow
end

local function buildModel(bodyName: string): (Model, MeshPart)
	local model = Instance.new("Model")
	model.Name = ITEM_NAME
	local body = buildBody(bodyName)
	body.Parent = model
	buildGlow(body).Parent = model
	model.PrimaryPart = body
	model:SetAttribute("BuildVersion", VERSION)
	return model, body
end

return function()
	local folder = findFolder()
	local server = ensureFolder(folder, "Server")
	local client = ensureFolder(folder, "Client")
	ChangeHistoryService:SetWaypoint("Before flashlight v2")

	local backup = ServerStorage:FindFirstChild(BACKUP_NAME)
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = BACKUP_NAME
		server:Clone().Parent = backup
		client:Clone().Parent = backup
		backup.Parent = ServerStorage
	end

	local c0, c1 = CFrame.identity, CFrame.identity
	local authored = backup:FindFirstChildWhichIsA("Motor6D", true) or server:FindFirstChildWhichIsA("Motor6D", true)
	if authored then
		c0, c1 = authored.C0, authored.C1
	end
	local click = folder:FindFirstChild(CLICK_NAME)
	if not click then
		local source = backup:FindFirstChild(CLICK_NAME, true)
		if source and source:IsA("Sound") then
			click = source:Clone()
		else
			local sound = Instance.new("Sound")
			sound.SoundId = CLICK_SOUND_ID
			click = sound
		end
		click.Name = CLICK_NAME
		click.Parent = folder
	end

	server:ClearAllChildren()
	client:ClearAllChildren()

	local handleModel, handle = buildModel(HANDLE_NAME)
	local motor = Instance.new("Motor6D")
	motor.Name = MOTOR_NAME
	motor.C0 = c0
	motor.C1 = c1
	motor.Part1 = handle
	motor.Parent = handle
	handleModel.Parent = server

	local viewModel, body = buildModel(BODY_NAME)
	viewModel.Parent = client

	folder:SetAttribute("BuildVersion", VERSION)
	ChangeHistoryService:SetWaypoint("After flashlight v2")
	return {
		version = VERSION,
		handleSize = handle.Size,
		bodySize = body.Size,
		motorC0 = c0,
		motorC1 = c1,
		click = click:GetFullName(),
		backup = backup:GetFullName(),
	}
end
