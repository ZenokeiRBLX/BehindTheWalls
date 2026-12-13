local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local PREVIOUS_ATTRIBUTE = "LobbyHorrorPrevious"
local TRIMMED_ATTRIBUTE = "LobbyTrimmed"
local FOLLOW_ATTRIBUTE = "FollowBone"
local BASE_SCALE_ATTRIBUTE = "LobbyBaseScale"
local FOLDER_NAME = "LobbyMonsters"
local SPOT_SUFFIX = "Spot"
local SPAWN_POSITION = Vector3.new(-2, 0, 40)

local LIGHTING: { [string]: any } = {
	ClockTime = 23.75,
	GeographicLatitude = -49,
	Ambient = Color3.fromRGB(150, 118, 135),
	ColorShift_Top = Color3.fromRGB(255, 60, 70),
}

local SKY: { [string]: any } = {
	SkyboxBk = "rbxassetid://2118763079",
	SkyboxFt = "rbxassetid://2118765204",
	SkyboxUp = "rbxassetid://2118766003",
	SkyboxDn = "rbxassetid://2118766919",
	SkyboxLf = "rbxassetid://2118764070",
	SkyboxRt = "rbxassetid://2118761853",
	SkyboxOrientation = Vector3.zero,
	MoonTextureId = "rbxassetid://5386005817",
	MoonAngularSize = 22,
	StarCount = 5000,
	CelestialBodiesShown = true,
}

local ATMOSPHERE: { [string]: any } = {
	Color = Color3.fromRGB(200, 135, 150),
	Decay = Color3.fromRGB(170, 55, 75),
}

local COLOR_CORRECTION: { [string]: any } = {
	Saturation = -0.3,
	TintColor = Color3.fromRGB(255, 222, 222),
}

type MonsterSpec = {
	scale: number,
	spot: Vector3,
	facesAway: boolean,
	pitch: number,
}

local MONSTERS: { [string]: MonsterSpec } = {
	FatherFester = { scale = 1.7, spot = Vector3.new(2, 40, -212), facesAway = true, pitch = -40 },
	BoiledOne = { scale = 1.6, spot = Vector3.new(-58, 33, -203), facesAway = false, pitch = 0 },
	Locust = { scale = 1, spot = Vector3.new(52, 30, -188), facesAway = false, pitch = 0 },
}

local SPOTS: { [string]: Vector3 } = {
	FatherFester = MONSTERS.FatherFester.spot,
	BoiledOne = MONSTERS.BoiledOne.spot,
	Locust = MONSTERS.Locust.spot,
}

local CLIP_STEPS: { [string]: number } = {
	["SM_FatherFester|0_Idle"] = 3,
	["SM_FatherFester|1_Alert"] = 3,
	["SM_FatherFester|3_Moving"] = 2,
}

local REMOVED_CLIPS = { "SM_FatherFester|2_Move_Start", "SM_FatherFester|4_Move_End" }
local REMOVED_POSE_PATTERN = "_[012]_[lr]$"

type MoonSpec = {
	scale: number,
	distance: number,
	offset: Vector3,
	turn: number,
	clips: { string },
}

local MOON_MONSTERS: { [string]: MoonSpec } = {
	MoonWatcher = { scale = 2.25, distance = 215, offset = Vector3.new(0, -18, 0), turn = 0, clips = {} },
	MoonCrawler = {
		scale = 0.9,
		distance = 215,
		offset = Vector3.new(0, 0, 0),
		turn = 90,
		clips = { "SM_FatherFester|3_Moving" },
	},
}

type SteamKind = {
	size: { number },
	lifetime: { number },
	speed: { number },
	rate: number,
	transparency: { number },
	spread: number,
	wind: Vector3,
	drag: number,
}

local STEAM_FOLDER = "Steam"
local STEAM_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local STEAM_COLOR = Color3.fromRGB(205, 190, 200)

local STEAM_KINDS: { [string]: SteamKind } = {
	Plume = {
		size = { 5, 14, 26 },
		lifetime = { 11, 15 },
		speed = { 3.5, 5 },
		rate = 1.3,
		transparency = { 0.83, 0.88, 1 },
		spread = 8,
		wind = Vector3.new(0.9, 0.15, 0.3),
		drag = 0.15,
	},
	Vent = {
		size = { 2, 6, 11 },
		lifetime = { 6, 9 },
		speed = { 2.5, 4 },
		rate = 2.8,
		transparency = { 0.84, 0.89, 1 },
		spread = 14,
		wind = Vector3.new(0.6, 0.2, 0.25),
		drag = 0.35,
	},
}

local STEAM_SPOTS: { { name: string, kind: string, position: Vector3 } } = {
	{ name = "PlumeYardLeft", kind = "Plume", position = Vector3.new(-78, -5, -124) },
	{ name = "PlumeYardCentre", kind = "Plume", position = Vector3.new(28, -4, -162) },
	{ name = "PlumeYardRight", kind = "Plume", position = Vector3.new(76, -5, -100) },
	{ name = "PlumeTreesLeft", kind = "Plume", position = Vector3.new(-92, -5, -30) },
	{ name = "PlumeTreesRight", kind = "Plume", position = Vector3.new(84, -5, 12) },
	{ name = "VentOutsideLeftNear", kind = "Vent", position = Vector3.new(-48, -6, 24) },
	{ name = "VentOutsideLeftFar", kind = "Vent", position = Vector3.new(-49, -6, -46) },
	{ name = "VentOutsideRightNear", kind = "Vent", position = Vector3.new(46, -6, -8) },
	{ name = "VentOutsideRightFar", kind = "Vent", position = Vector3.new(47, -6, 58) },
	{ name = "VentOutsideFrontLeft", kind = "Vent", position = Vector3.new(-47, -6, -98) },
	{ name = "VentOutsideFrontRight", kind = "Vent", position = Vector3.new(44, -6, -102) },
}

local SILHOUETTE_REMOVED = {
	"SurfaceAppearance",
	"Decal",
	"Texture",
	"Light",
	"ParticleEmitter",
	"Sound",
	"LuaSourceContainer",
	"Constraint",
	"AnimationController",
	"Humanoid",
	"ValueBase",
}

local function encode(value: any): any
	if typeof(value) == "Color3" then
		return { kind = "Color3", value = { value.R, value.G, value.B } }
	elseif typeof(value) == "Vector3" then
		return { kind = "Vector3", value = { value.X, value.Y, value.Z } }
	end
	return value
end

local function decode(value: any): any
	if type(value) == "table" and value.kind == "Color3" then
		return Color3.new(value.value[1], value.value[2], value.value[3])
	elseif type(value) == "table" and value.kind == "Vector3" then
		return Vector3.new(value.value[1], value.value[2], value.value[3])
	end
	return value
end

local function ensure(className: string, name: string): Instance
	local existing = Lighting:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

local function targets(): { { instance: Instance, values: { [string]: any }, key: string } }
	return {
		{ instance = Lighting, values = LIGHTING, key = "Lighting" },
		{ instance = ensure("Sky", "Sky"), values = SKY, key = "Sky" },
		{ instance = ensure("Atmosphere", "Atmosphere"), values = ATMOSPHERE, key = "Atmosphere" },
		{ instance = ensure("ColorCorrectionEffect", "ColorCorrection"), values = COLOR_CORRECTION, key = "ColorCorrection" },
	}
end

local function snapshot(): { [string]: { [string]: any } }
	local saved = {}
	for _, target in targets() do
		local values = {}
		for property in target.values do
			values[property] = encode((target.instance :: any)[property])
		end
		saved[target.key] = values
	end
	return saved
end

local function applyLighting()
	local saved = Lighting:GetAttribute(PREVIOUS_ATTRIBUTE)
	if type(saved) == "string" then
		local previous = HttpService:JSONDecode(saved)
		for key, values in snapshot() do
			local existing = previous[key] or {}
			for property, value in values do
				if existing[property] == nil then
					existing[property] = value
				end
			end
			previous[key] = existing
		end
		Lighting:SetAttribute(PREVIOUS_ATTRIBUTE, HttpService:JSONEncode(previous))
	else
		Lighting:SetAttribute(PREVIOUS_ATTRIBUTE, HttpService:JSONEncode(snapshot()))
	end
	for _, target in targets() do
		for property, value in target.values do
			(target.instance :: any)[property] = value
		end
	end
end

local function revertLighting(): boolean
	local saved = Lighting:GetAttribute(PREVIOUS_ATTRIBUTE)
	if type(saved) ~= "string" then
		return false
	end
	local previous = HttpService:JSONDecode(saved)
	for _, target in targets() do
		local values = previous[target.key]
		if values then
			for property, value in values do
				(target.instance :: any)[property] = decode(value)
			end
		end
	end
	Lighting:SetAttribute(PREVIOUS_ATTRIBUTE, nil)
	return true
end

local function trimClips(model: Model): number
	if model:GetAttribute(TRIMMED_ATTRIBUTE) then
		return 0
	end
	local removed = 0
	for _, name in REMOVED_CLIPS do
		local clip = model:FindFirstChild(name, true)
		if clip then
			removed += #clip:GetDescendants() + 1
			clip:Destroy()
		end
	end
	for name, stepSize in CLIP_STEPS do
		local sequence = model:FindFirstChild(name, true)
		if not sequence then
			continue
		end
		local keyframes = {}
		for _, keyframe in sequence:GetChildren() do
			if keyframe:IsA("Keyframe") then
				table.insert(keyframes, keyframe)
			end
		end
		table.sort(keyframes, function(a: Keyframe, b: Keyframe): boolean
			return a.Time < b.Time
		end)
		for index, keyframe in keyframes do
			local keep = index == 1 or index == #keyframes or (index - 1) % stepSize == 0
			if not keep then
				removed += #keyframe:GetDescendants() + 1
				keyframe:Destroy()
			end
		end
		for _, pose in sequence:GetDescendants() do
			if pose:IsA("Pose") and pose.Parent and string.find(pose.Name, REMOVED_POSE_PATTERN) then
				removed += #pose:GetDescendants() + 1
				pose:Destroy()
			end
		end
	end
	model:SetAttribute(TRIMMED_ATTRIBUTE, true)
	return removed
end

local function prepareParts(model: Model): number
	local followers = 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("RigidConstraint") then
			local bone = if descendant.Attachment0 and descendant.Attachment0:IsA("Bone")
				then descendant.Attachment0
				elseif descendant.Attachment1 and descendant.Attachment1:IsA("Bone") then descendant.Attachment1
				else nil
			local part = descendant.Parent
			if bone and part and part:IsA("BasePart") then
				part:SetAttribute(FOLLOW_ATTRIBUTE, bone.Name)
				descendant:Destroy()
				followers += 1
			end
		elseif descendant:IsA("Bone") then
			descendant.Transform = CFrame.identity
		end
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
		end
	end
	return followers
end

local function place(model: Model, spec: MonsterSpec)
	local base = model:GetAttribute(BASE_SCALE_ATTRIBUTE)
	if type(base) ~= "number" then
		base = model:GetScale()
		model:SetAttribute(BASE_SCALE_ATTRIBUTE, base)
	end
	local target = (base :: number) * spec.scale
	if math.abs(model:GetScale() - target) > 1e-4 then
		model:ScaleTo(target)
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("MeshPart", true)
	if not primary then
		return
	end
	local flatSpawn = Vector3.new(SPAWN_POSITION.X, spec.spot.Y, SPAWN_POSITION.Z)
	local lookTarget = if spec.facesAway then spec.spot + (spec.spot - flatSpawn) else flatSpawn
	local rotation = CFrame.lookAt(spec.spot, lookTarget).Rotation * CFrame.Angles(math.rad(spec.pitch), 0, 0)
	local offset = primary.CFrame:ToObjectSpace(model:GetPivot())
	model:PivotTo(CFrame.new(spec.spot) * rotation * offset)
	local box = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + (spec.spot - box.Position))
end

local function ensureFolder(): Folder
	local folder = Workspace:FindFirstChild(FOLDER_NAME)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = Workspace
	return created
end

local function prepareSilhouette(model: Model, spec: MoonSpec): number
	local removed = 0
	local kept: { [string]: boolean } = {}
	for _, name in spec.clips do
		kept[name] = true
	end
	for _, descendant in model:GetDescendants() do
		if not descendant.Parent then
			continue
		end
		local drop = false
		if descendant:IsA("KeyframeSequence") then
			drop = not kept[descendant.Name]
		elseif descendant:IsA("Pose") or descendant:IsA("Keyframe") or descendant:IsA("Bone") then
			drop = false
		elseif descendant:IsA("ObjectValue") and descendant:FindFirstChildWhichIsA("KeyframeSequence", true) then
			drop = false
		elseif descendant:IsA("BasePart") then
			drop = descendant:FindFirstChildWhichIsA("Bone", true) == nil
		elseif descendant:IsA("Attachment") then
			drop = descendant:FindFirstChildWhichIsA("Bone", true) == nil
		elseif descendant:IsA("Folder") then
			drop = descendant:FindFirstChildWhichIsA("BasePart", true) == nil
		else
			for _, className in SILHOUETTE_REMOVED do
				if descendant:IsA(className) then
					drop = true
					break
				end
			end
		end
		if drop then
			removed += #descendant:GetDescendants() + 1
			descendant:Destroy()
		end
	end
	local largest: BasePart? = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			if descendant:IsA("MeshPart") then
				descendant.TextureID = ""
			end
			descendant.Color = Color3.new(0, 0, 0)
			descendant.Material = Enum.Material.SmoothPlastic
			descendant.Reflectance = 0
			descendant.Transparency = 1
			descendant.CastShadow = false
			descendant.Massless = true
			if not largest or descendant.Size.Magnitude > largest.Size.Magnitude then
				largest = descendant
			end
		end
	end
	if largest then
		local base = model:GetAttribute(BASE_SCALE_ATTRIBUTE)
		if type(base) ~= "number" then
			base = model:GetScale()
			model:SetAttribute(BASE_SCALE_ATTRIBUTE, base)
		end
		local target = (base :: number) * spec.scale
		if math.abs(model:GetScale() - target) > 1e-4 then
			model:ScaleTo(target)
		end
		model.PrimaryPart = largest
		largest.PivotOffset = CFrame.identity
		local direction = Lighting:GetMoonDirection()
		local center = SPAWN_POSITION + direction * spec.distance
		local back = Vector3.new(-direction.X, 0, -direction.Z)
		local facing = if back.Magnitude > 0.01 then back.Unit else Vector3.zAxis
		model:PivotTo(
			CFrame.lookAt(center, center + facing) * CFrame.new(spec.offset) * CFrame.Angles(0, math.rad(spec.turn), 0)
		)
	end
	return removed
end

local function prepareMoon(report: { [string]: any })
	local folder = ensureFolder()
	for name, spec in MOON_MONSTERS do
		local model = folder:FindFirstChild(name)
		if model and model:IsA("Model") then
			report[name .. "Removed"] = prepareSilhouette(model, spec)
			prepareParts(model)
		else
			report[name] = "missing"
		end
	end
end

local function steamSequence(values: { number }): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, values[1]),
		NumberSequenceKeypoint.new(0.35, values[2]),
		NumberSequenceKeypoint.new(1, values[3]),
	})
end

local function prepareSteam(report: { [string]: any })
	local map = Workspace:FindFirstChild("Map")
	if not map then
		report.steam = "missing Map"
		return
	end
	local folder = map:FindFirstChild(STEAM_FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = STEAM_FOLDER
		folder.Parent = map
	end
	local wanted: { [string]: boolean } = {}
	for _, spot in STEAM_SPOTS do
		wanted[spot.name] = true
		local kind = STEAM_KINDS[spot.kind]
		local part = folder:FindFirstChild(spot.name)
		if not (part and part:IsA("BasePart")) then
			part = Instance.new("Part")
			part.Name = spot.name
			part.Parent = folder
		end
		local anchor = part :: BasePart
		anchor.Size = Vector3.new(if spot.kind == "Plume" then 10 else 3, 1, if spot.kind == "Plume" then 10 else 3)
		anchor.CFrame = CFrame.new(spot.position)
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.CastShadow = false
		anchor.Transparency = 1
		local emitter = anchor:FindFirstChild("Steam")
		if not (emitter and emitter:IsA("ParticleEmitter")) then
			emitter = Instance.new("ParticleEmitter")
			emitter.Name = "Steam"
			emitter.Parent = anchor
		end
		local steam = emitter :: ParticleEmitter
		steam.Texture = STEAM_TEXTURE
		steam.Color = ColorSequence.new(STEAM_COLOR)
		steam.LightEmission = 0
		steam.LightInfluence = 0.55
		steam.Size = steamSequence(kind.size)
		steam.Transparency = steamSequence(kind.transparency)
		steam.Lifetime = NumberRange.new(kind.lifetime[1], kind.lifetime[2])
		steam.Speed = NumberRange.new(kind.speed[1], kind.speed[2])
		steam.Rate = kind.rate
		steam.SpreadAngle = Vector2.new(kind.spread, kind.spread)
		steam.EmissionDirection = Enum.NormalId.Top
		steam.Shape = Enum.ParticleEmitterShape.Box
		steam.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		steam.Acceleration = kind.wind
		steam.Drag = kind.drag
		steam.Rotation = NumberRange.new(0, 360)
		steam.RotSpeed = NumberRange.new(-14, 14)
		steam.Orientation = Enum.ParticleOrientation.FacingCamera
		steam.ZOffset = 0
		steam.Enabled = true
	end
	for _, child in folder:GetChildren() do
		if not wanted[child.Name] then
			child:Destroy()
		end
	end
	report.steam = #folder:GetChildren()
end

local function removeSteam(): boolean
	local map = Workspace:FindFirstChild("Map")
	local folder = if map then map:FindFirstChild(STEAM_FOLDER) else nil
	if folder then
		folder:Destroy()
		return true
	end
	return false
end

local function ensureSpots(folder: Folder)
	for name, position in SPOTS do
		local spotName = name .. SPOT_SUFFIX
		local spot = folder:FindFirstChild(spotName)
		if not (spot and spot:IsA("BasePart")) then
			local part = Instance.new("Part")
			part.Name = spotName
			part.Parent = folder
			spot = part
		end
		local part = spot :: BasePart
		part.Size = Vector3.new(4, 4, 4)
		part.Position = position
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Transparency = 1
	end
end

local function describeMonsters(): { [string]: any }
	local folder = Workspace:FindFirstChild(FOLDER_NAME)
	if not folder then
		return { folder = false }
	end
	local report = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			local box, size = child:GetBoundingBox()
			local poses = 0
			for _, descendant in child:GetDescendants() do
				if descendant:IsA("Pose") then
					poses += 1
				end
			end
			report[child.Name] = {
				scale = child:GetScale(),
				center = tostring(box.Position),
				size = tostring(size),
				poses = poses,
				trimmed = child:GetAttribute(TRIMMED_ATTRIBUTE) == true,
			}
		elseif child:IsA("BasePart") then
			report[child.Name] = tostring(child.Position)
		end
	end
	return report
end

return function(mode: "plan" | "apply" | "moon" | "steam" | "revert"): string
	local report: { [string]: any } = {}
	if mode == "apply" then
		applyLighting()
		local folder = ensureFolder()
		ensureSpots(folder)
		for name, spec in MONSTERS do
			local model = folder:FindFirstChild(name)
			if model and model:IsA("Model") then
				report[name .. "Removed"] = trimClips(model)
				report[name .. "Followers"] = prepareParts(model)
				place(model, spec)
			else
				report[name] = "missing"
			end
		end
		prepareMoon(report)
		prepareSteam(report)
	elseif mode == "moon" then
		prepareMoon(report)
	elseif mode == "steam" then
		prepareSteam(report)
	elseif mode == "revert" then
		report.lightingReverted = revertLighting()
		report.steamRemoved = removeSteam()
	end
	report.lighting = snapshot()
	report.monsters = describeMonsters()
	report.savedPrevious = Lighting:GetAttribute(PREVIOUS_ATTRIBUTE) ~= nil
	return HttpService:JSONEncode(report)
end
