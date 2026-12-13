local AssetService = game:GetService("AssetService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SEED = 2261212
local BUILD_ATTRIBUTE = "QuestBuild"
local BUILD_VERSION = 1
local MAPS_FOLDER = "Maps"
local MAP_NAME = "SignalMaze"
local ITEMS_PATH = { "Assets", "Items" }
local HAMMER_NAME = "StaticHammer"
local HAMMER_MESH = "rbxassetid://4709100212"
local BODY_COLOR = Color3.fromRGB(24, 26, 32)
local HAMMER_NATIVE = Vector3.new(5.265782356262207, 50, 20.663057327270508)
local HAMMER_LENGTH = 2
local STATIC_ATLAS = "rbxassetid://79102717337929"
local EXIT_NAME = "ExitHole"
local EXIT_TAG = "ExitHole"
local EXIT_OFFSET = Vector3.new(0, 0, -120)
local WATER_TOP = 1.3
local FLESH_MATERIAL = Enum.Material.Salt
local FLESH_VARIANT = "Flesh_WetFolds_V9"
local PREVIEW_FOLDER = "LumenPreview"
local PREVIEW_NAME = "QuestPreview"
local PREVIEW_ORIGIN = Vector3.new(-6000, 2400, 6000)

local SOUNDS = {
	{ name = "Hammer_Swing", id = 9120972321, volume = 0.5, rolloff = 60 },
	{ name = "Hammer_Hit", id = 9113524447, volume = 0.6, rolloff = 70 },
	{ name = "Tv_Crack", id = 9114592102, volume = 0.6, rolloff = 90 },
	{ name = "Tv_Shatter", id = 9114592716, volume = 0.75, rolloff = 120 },
	{ name = "Tv_Spark", id = 9116275998, volume = 0.45, rolloff = 60 },
	{ name = "Stove_Off", id = 9118727872, volume = 0.6, rolloff = 50 },
	{ name = "ExitHole_Open", id = 9114220912, volume = 0.8, rolloff = 400 },
	{ name = "Quest_TvSignal", id = 9125774615, volume = 0.35, rolloff = 70, looped = true },
}

type Report = { string }

local function log(report: Report, text: string)
	table.insert(report, text)
end

local function itemsFolder(create: boolean): Instance?
	local current: Instance = ReplicatedStorage
	for _, name in ITEMS_PATH do
		local child = current:FindFirstChild(name)
		if not child then
			if not create then
				return nil
			end
			child = Instance.new("Folder")
			child.Name = name
			child.Parent = current
		end
		current = child
	end
	return current
end

local function signalMaze(): Model?
	local maps = ServerStorage:FindFirstChild(MAPS_FOLDER)
	local map = if maps then maps:FindFirstChild(MAP_NAME) else nil
	return if map and map:IsA("Model") then map else nil
end

local function isOurs(instance: Instance?): boolean
	return instance ~= nil and instance:GetAttribute(BUILD_ATTRIBUTE) ~= nil
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function createMesh(): MeshPart
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(HAMMER_MESH), options)
	end)
	if not ok then
		ok, result = pcall(function()
			return (AssetService :: any):CreateMeshPartAsync(HAMMER_MESH, options)
		end)
	end
	if not ok then
		error("build-quests: could not load the hammer mesh: " .. tostring(result))
	end
	return result
end

local function buildHammer(): Model
	local scale = HAMMER_LENGTH / HAMMER_NATIVE.Y
	local size = HAMMER_NATIVE * scale
	local model = Instance.new("Model")
	model.Name = HAMMER_NAME
	model:SetAttribute(BUILD_ATTRIBUTE, BUILD_VERSION)

	local body = createMesh()
	body.Name = "Body"
	body.TextureID = ""
	body.Color = BODY_COLOR
	body.Material = Enum.Material.Metal
	body.Size = size
	body.CFrame = CFrame.new()
	body.CastShadow = false
	quiet(body)
	body.Parent = model

	for _, face in Enum.NormalId:GetEnumItems() do
		local texture = Instance.new("Texture")
		texture.Name = "Static"
		texture.Face = face
		texture.Texture = STATIC_ATLAS
		texture.StudsPerTileU = 0.5
		texture.StudsPerTileV = 0.5
		texture.Color3 = Color3.fromRGB(230, 238, 255)
		texture.Transparency = 0.62
		texture.Parent = body
	end

	local grip = Instance.new("Attachment")
	grip.Name = "Grip"
	grip.Position = Vector3.new(0, -0.6, 0)
	grip.Parent = body

	local head = Instance.new("Attachment")
	head.Name = "Head"
	head.Position = Vector3.new(0, 0.85, -size.Z / 2 + 0.02)
	head.Parent = body

	local crackle = Instance.new("ParticleEmitter")
	crackle.Name = "Crackle"
	crackle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	crackle.Color = ColorSequence.new(Color3.fromRGB(200, 220, 255))
	crackle.LightEmission = 1
	crackle.LightInfluence = 0
	crackle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.09), NumberSequenceKeypoint.new(1, 0) })
	crackle.Transparency = NumberSequence.new(0.1)
	crackle.Lifetime = NumberRange.new(0.08, 0.2)
	crackle.Rate = 9
	crackle.Speed = NumberRange.new(1, 3)
	crackle.SpreadAngle = Vector2.new(180, 180)
	crackle.Parent = head

	for _, ghost in { { name = "GhostRed", color = Color3.fromRGB(255, 40, 60) }, { name = "GhostBlue", color = Color3.fromRGB(60, 150, 255) } } do
		local shell = body:Clone()
		shell.Name = ghost.name
		for _, child in shell:GetChildren() do
			child:Destroy()
		end
		shell.Material = Enum.Material.ForceField
		shell.TextureID = STATIC_ATLAS
		shell.Color = ghost.color
		shell.Size = size * 1.025
		shell.CFrame = CFrame.new()
		shell.Parent = model
	end

	model.PrimaryPart = body
	return model
end

local function fleshPart(name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = FLESH_MATERIAL
	part.MaterialVariant = FLESH_VARIANT
	quiet(part)
	part.Massless = false
	return part
end

local function vary(rng: Random, color: Color3, amount: number): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, math.clamp(s + rng:NextNumber(-amount, amount), 0, 1), math.clamp(v + rng:NextNumber(-amount, amount), 0, 1))
end

local function buildExit(center: Vector3): Model
	local rng = Random.new(SEED)
	local model = Instance.new("Model")
	model.Name = EXIT_NAME
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(BUILD_ATTRIBUTE, BUILD_VERSION)
	model:SetAttribute("Open", false)

	local surface = center + Vector3.yAxis * (WATER_TOP + 0.06)

	local anchor = Instance.new("Part")
	anchor.Name = "Center"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(surface)
	quiet(anchor)
	anchor.Parent = model
	model.PrimaryPart = anchor

	local collision = Instance.new("Part")
	collision.Name = "Collision"
	collision.Shape = Enum.PartType.Cylinder
	collision.Size = Vector3.new(1.8, 9.2, 9.2)
	collision.CFrame = CFrame.new(center + Vector3.yAxis * 0.9) * CFrame.Angles(0, 0, math.rad(90))
	collision.Transparency = 1
	collision.Anchored = true
	collision.CanCollide = true
	collision.CanQuery = true
	collision.CanTouch = false
	collision.CastShadow = false
	collision.Parent = model

	local void = Instance.new("Part")
	void.Name = "Void"
	void.Shape = Enum.PartType.Cylinder
	void.Size = Vector3.new(0.12, 9.4, 9.4)
	void.CFrame = CFrame.new(surface) * CFrame.Angles(0, 0, math.rad(90))
	void.Color = Color3.new(0, 0, 0)
	void.Material = Enum.Material.Neon
	void.Transparency = 1
	void.CastShadow = false
	quiet(void)
	void.Parent = model

	local rim = Instance.new("Model")
	rim.Name = "Rim"
	rim.Parent = model
	local rimColor = Color3.fromRGB(92, 44, 48)
	local outer = 18
	for index = 1, outer do
		local angle = (index + rng:NextNumber(-0.3, 0.3)) / outer * math.pi * 2
		local radius = 5.1 + rng:NextNumber(-0.3, 0.3)
		local diameter = rng:NextNumber(2, 3)
		local position = center + Vector3.new(math.cos(angle) * radius, 0.85 + rng:NextNumber(-0.25, 0.25), math.sin(angle) * radius)
		local lump = fleshPart("Lump", Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(position), vary(rng, rimColor, 0.05))
		lump.Parent = rim
	end
	local inner = 14
	for index = 1, inner do
		local angle = (index + 0.5 + rng:NextNumber(-0.3, 0.3)) / inner * math.pi * 2
		local radius = 4.5 + rng:NextNumber(-0.2, 0.2)
		local diameter = rng:NextNumber(1.2, 1.8)
		local position = center + Vector3.new(math.cos(angle) * radius, 1.25 + rng:NextNumber(-0.15, 0.15), math.sin(angle) * radius)
		local lump = fleshPart("Fold", Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(position), vary(rng, rimColor, 0.06))
		lump.Parent = rim
	end

	local petals = Instance.new("Model")
	petals.Name = "Petals"
	petals.Parent = model
	local petalColor = Color3.fromRGB(118, 38, 44)
	local count = 10
	local innerRadius = 0.35
	local outerRadius = 4.5
	local length = outerRadius - innerRadius
	local width = 2 * math.pi * outerRadius / count * 1.15
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local mid = center + radial * (innerRadius + length / 2) + Vector3.yAxis * (WATER_TOP + 0.45 + (index % 2) * 0.07)
		local tilt = math.rad(12 + rng:NextNumber(-2, 2))
		local cframe = CFrame.lookAt(mid, mid + radial) * CFrame.Angles(-tilt, 0, 0)
		local petal = fleshPart("Petal", Enum.PartType.Block, Vector3.new(width, 0.4, length), cframe, vary(rng, petalColor, 0.05))
		petal.Parent = petals
	end

	local glow = Instance.new("Part")
	glow.Name = "Glow"
	glow.Size = Vector3.new(0.5, 0.5, 0.5)
	glow.Transparency = 1
	glow.CFrame = CFrame.new(center + Vector3.yAxis * 0.6)
	quiet(glow)
	glow.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 46, 32)
	light.Brightness = 0
	light.Range = 20
	light.Shadows = false
	light.Parent = glow
	glow.Parent = model

	local mist = Instance.new("Part")
	mist.Name = "Mist"
	mist.Size = Vector3.new(6, 0.2, 6)
	mist.Transparency = 1
	mist.CFrame = CFrame.new(surface + Vector3.yAxis * 0.2)
	quiet(mist)
	mist.CastShadow = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(70, 12, 14))
	emitter.LightInfluence = 0.6
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(2.5, 4)
	emitter.Speed = NumberRange.new(1.2, 2.6)
	emitter.Acceleration = Vector3.new(0, 0.4, 0)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Rate = 0
	emitter.Parent = mist
	mist.Parent = model

	CollectionService:AddTag(model, EXIT_TAG)
	return model
end

local function openPetals(model: Model)
	local center = (model:FindFirstChild("Center") :: BasePart).Position
	local petals = model:FindFirstChild("Petals")
	if petals then
		for _, petal in petals:GetChildren() do
			if petal:IsA("BasePart") then
				local closed = petal.CFrame
				local radial = Vector3.new(closed.Position.X - center.X, 0, closed.Position.Z - center.Z).Unit
				local half = petal.Size.Z / 2
				local hinged = closed * CFrame.new(0, 0, -half) * CFrame.Angles(math.rad(68), 0, 0) * CFrame.new(0, 0, half)
				petal.CFrame = hinged + radial * 1 - Vector3.yAxis * 0.5
			end
		end
	end
	local void = model:FindFirstChild("Void")
	if void and void:IsA("BasePart") then
		void.Transparency = 0
	end
	local glow = model:FindFirstChild("Glow")
	local light = if glow then glow:FindFirstChildOfClass("PointLight") else nil
	if light then
		light.Brightness = 2.4
	end
	local mist = model:FindFirstChild("Mist")
	local emitter = if mist then mist:FindFirstChildOfClass("ParticleEmitter") else nil
	if emitter then
		emitter.Rate = 14
	end
end

local function ensureSounds(report: Report, write: boolean)
	for _, entry in SOUNDS do
		local existing = SoundService:FindFirstChild(entry.name)
		if existing and not isOurs(existing) then
			log(report, ("sound %s exists and is not ours, left alone"):format(entry.name))
			continue
		end
		if not write then
			log(report, ("sound %s would be %s (rbxassetid://%d)"):format(entry.name, if existing then "rebuilt" else "created", entry.id))
			continue
		end
		if existing then
			existing:Destroy()
		end
		local sound = Instance.new("Sound")
		sound.Name = entry.name
		sound.SoundId = "rbxassetid://" .. entry.id
		sound.Volume = entry.volume
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 6
		sound.RollOffMaxDistance = entry.rolloff
		sound.Looped = entry.looped == true
		sound:SetAttribute(BUILD_ATTRIBUTE, BUILD_VERSION)
		sound.Parent = SoundService
		log(report, ("sound %s created"):format(entry.name))
	end
end

local function plan(report: Report)
	local folder = itemsFolder(false)
	local hammer = if folder then folder:FindFirstChild(HAMMER_NAME) else nil
	log(report, "hammer: " .. (if hammer then (if isOurs(hammer) then "built, would be rebuilt" else "exists and is not ours") else "would be built"))
	local map = signalMaze()
	if not map then
		log(report, "map: ServerStorage.Maps.SignalMaze not found")
	else
		local origin = map:GetAttribute("Origin")
		local exit = map:FindFirstChild(EXIT_NAME)
		log(report, ("exit: %s at %s"):format(
			if exit then (if isOurs(exit) then "built, would be rebuilt" else "exists and is not ours") else "would be built",
			tostring(if typeof(origin) == "Vector3" then origin + EXIT_OFFSET else nil)
		))
	end
	ensureSounds(report, false)
end

local function apply(report: Report)
	local folder = itemsFolder(true) :: Instance
	local existing = folder:FindFirstChild(HAMMER_NAME)
	if existing and not isOurs(existing) then
		log(report, "hammer: an unrelated " .. HAMMER_NAME .. " exists, left alone")
	else
		if existing then
			existing:Destroy()
		end
		local hammer = buildHammer()
		hammer.Parent = folder
		log(report, "hammer: built at " .. hammer:GetFullName())
	end
	local map = signalMaze()
	local origin = if map then map:GetAttribute("Origin") else nil
	if not map or typeof(origin) ~= "Vector3" then
		log(report, "exit: map or its Origin attribute not found, skipped")
	else
		local exit = map:FindFirstChild(EXIT_NAME)
		if exit and not isOurs(exit) then
			log(report, "exit: an unrelated " .. EXIT_NAME .. " exists, left alone")
		else
			if exit then
				exit:Destroy()
			end
			local built = buildExit(origin + EXIT_OFFSET)
			built.Parent = map
			log(report, "exit: built at " .. built:GetFullName() .. " " .. tostring(built:GetPivot().Position))
		end
	end
	ensureSounds(report, true)
end

local function revert(report: Report)
	local folder = itemsFolder(false)
	local hammer = if folder then folder:FindFirstChild(HAMMER_NAME) else nil
	if isOurs(hammer) then
		(hammer :: Instance):Destroy()
		log(report, "hammer: removed")
	end
	local map = signalMaze()
	local exit = if map then map:FindFirstChild(EXIT_NAME) else nil
	if isOurs(exit) then
		(exit :: Instance):Destroy()
		log(report, "exit: removed")
	end
	for _, entry in SOUNDS do
		local sound = SoundService:FindFirstChild(entry.name)
		if isOurs(sound) then
			(sound :: Instance):Destroy()
			log(report, "sound " .. entry.name .. ": removed")
		end
	end
end

local function preview(report: Report)
	local folder = Workspace:FindFirstChild(PREVIEW_FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = PREVIEW_FOLDER
		folder.Parent = Workspace
	end
	local old = folder:FindFirstChild(PREVIEW_NAME)
	if old then
		old:Destroy()
	end
	local holder = Instance.new("Model")
	holder.Name = PREVIEW_NAME
	local floor = Instance.new("Part")
	floor.Name = "PreviewFloor"
	floor.Size = Vector3.new(60, 2, 40)
	floor.CFrame = CFrame.new(PREVIEW_ORIGIN - Vector3.yAxis)
	floor.Color = Color3.fromRGB(96, 60, 62)
	floor.Material = FLESH_MATERIAL
	floor.MaterialVariant = FLESH_VARIANT
	floor.Anchored = true
	floor.Parent = holder
	local closed = buildExit(PREVIEW_ORIGIN - Vector3.xAxis * 12)
	CollectionService:RemoveTag(closed, EXIT_TAG)
	closed.Name = "ExitClosed"
	closed.Parent = holder
	local opened = buildExit(PREVIEW_ORIGIN + Vector3.xAxis * 12)
	CollectionService:RemoveTag(opened, EXIT_TAG)
	opened.Name = "ExitOpen"
	openPetals(opened)
	opened.Parent = holder
	local hammer = buildHammer()
	hammer:PivotTo(CFrame.new(PREVIEW_ORIGIN + Vector3.new(0, 3.5, 8)) * CFrame.Angles(0, math.rad(90), 0))
	hammer.Parent = holder
	for _, offset in { Vector3.new(0, 14, 14), Vector3.new(-16, 10, -6), Vector3.new(16, 10, -6) } do
		local lamp = Instance.new("Part")
		lamp.Name = "PreviewLamp"
		lamp.Transparency = 1
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.Size = Vector3.one
		lamp.CFrame = CFrame.new(PREVIEW_ORIGIN + offset)
		local light = Instance.new("PointLight")
		light.Range = 40
		light.Brightness = 1.5
		light.Parent = lamp
		lamp.Parent = holder
	end
	holder.Parent = folder
	log(report, "preview: " .. holder:GetFullName() .. " at " .. tostring(PREVIEW_ORIGIN))
end

return function(mode: string?): string
	local report: Report = {}
	local action = mode or "plan"
	if action == "plan" then
		plan(report)
	elseif action == "preview" then
		preview(report)
	elseif action == "apply" or action == "revert" then
		local recording = ChangeHistoryService:TryBeginRecording("Quests " .. action)
		local ok, failure = pcall(if action == "apply" then apply else revert, report)
		if recording then
			ChangeHistoryService:FinishRecording(
				recording,
				if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
			)
		end
		if not ok then
			error(failure)
		end
	else
		error("build-quests: unknown mode " .. tostring(action))
	end
	return table.concat(report, "\n")
end
