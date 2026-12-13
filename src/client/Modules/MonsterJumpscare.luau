local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local PlayerSettings = require(script.Parent:WaitForChild("PlayerSettings"))

local MonsterJumpscare = {}

local SETTINGS = Config.Monsters.Jumpscare
local GLITCH = Config.Monsters.Glitch
local SHAKE_SETTING = "CameraShake"
local TV_KIND = "Tv"
local GROUND_KIND = "Ground"
local EPSILON = 0.001
local SNAP_FRAMES = 3
local SOUND_LIFETIME = 12
local UP = Vector3.yAxis
local STAGE_ANGLES = { 0, 30, -30, 60, -60, 95, -95, 135, -135, 180 }

export type Act = {
	root: CFrame?,
	rear: number?,
	jaw: number?,
	flare: number?,
	aim: Vector3?,
	hands: { [number]: Vector3 }?,
	grip: number,
	shake: CFrame?,
	pitchLimit: { number }?,
	funnel: Vector3?,
}

export type Subject = {
	mesh: MeshPart,
	root: BasePart,
	head: Bone,
	eyes: { Bone },
	faceLocal: Vector3,
	crownLocal: Vector3,
	audio: { [string]: any },
	glass: Vector3?,
	normal: Vector3?,
	frame: Vector2?,
}

type Key = { any }

type Fx = {
	gui: ScreenGui,
	black: Frame,
	static: ImageLabel,
	edges: { Frame },
	grade: ColorCorrectionEffect,
	blur: BlurEffect,
	lightPart: Part,
	light: SpotLight,
	nextFrameAt: number,
	dipUntil: number,
}

type Scene = {
	subject: Subject,
	kind: string,
	plan: any,
	started: number,
	eye: CFrame,
	anchor: Vector3,
	toward: Vector3,
	rootFrame: CFrame,
	out: number,
	lastOut: number,
	focus: Vector3?,
	view: CFrame,
	fieldOfView: number,
	frames: number,
	soundIndex: number,
	seed: number,
	act: Act,
	body: { BasePart },
	aimOffset: Vector3,
}

local scene: Scene? = nil
local fx: Fx? = nil
local fadeToken = 0
local rng = Random.new()

local EDGES = {
	{ anchor = Vector2.new(0, 0), size = "x", rotation = 0 },
	{ anchor = Vector2.new(1, 0), size = "x", rotation = 180 },
	{ anchor = Vector2.new(0, 0), size = "y", rotation = 90 },
	{ anchor = Vector2.new(0, 1), size = "y", rotation = 270 },
}

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function flat(vector: Vector3): Vector3?
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > EPSILON then value.Unit else nil
end

local function ease(name: string?, alpha: number): number
	if name == "Cut" then
		return if alpha >= 1 then 1 else 0
	elseif name == "In" then
		return alpha * alpha * alpha
	elseif name == "Out" then
		local inverse = 1 - alpha
		return 1 - inverse * inverse * inverse
	elseif name == "InOut" then
		return alpha * alpha * (3 - 2 * alpha)
	elseif name == "Back" then
		local inverse = alpha - 1
		return 1 + 2.4 * inverse * inverse * inverse + 1.4 * inverse * inverse
	end
	return alpha
end

local function channel(plan: any, name: string, t: number, fallback: number): number
	local keys: { Key }? = plan.Channels[name]
	if not keys or #keys == 0 then
		return fallback
	end
	local first = keys[1]
	if t <= first[1] then
		return first[2]
	end
	for index = 2, #keys do
		local key = keys[index]
		if t < key[1] then
			local previous = keys[index - 1]
			local span = key[1] - previous[1]
			local alpha = if span > 0 then (t - previous[1]) / span else 1
			return lerp(previous[2], key[2], ease(key[3], alpha))
		end
	end
	return keys[#keys][2]
end

local function shakeScale(): number
	return if PlayerSettings.isOn(SHAKE_SETTING) then 1 else SETTINGS.ShakeOffScale
end

local function wobble(t: number, speed: number, seed: number, degrees: number): CFrame
	local amount = math.rad(degrees)
	return CFrame.Angles(
		math.noise(t * speed, seed + 1.3) * amount,
		math.noise(t * speed, seed + 2.6) * amount,
		math.noise(t * speed, seed + 3.9) * amount * 0.6
	)
end

local function playSound(name: string?, volumeScale: number, speedRange: { number }?)
	local template = if name then SoundService:FindFirstChild(name) else nil
	if not template or not template:IsA("Sound") then
		return
	end
	local sound = template:Clone()
	sound.Looped = false
	sound.Volume = template.Volume * volumeScale
	sound.RollOffMode = Enum.RollOffMode.Linear
	if speedRange then
		sound.PlaybackSpeed = template.PlaybackSpeed * rng:NextNumber(speedRange[1], speedRange[2])
	end
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, SOUND_LIFETIME)
end

local function buildFx(): Fx?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local camera = Workspace.CurrentCamera
	if not playerGui or not camera then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = SETTINGS.GuiName
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = SETTINGS.DisplayOrder
	local edges: { Frame } = {}
	for _, edge in EDGES do
		local depth = SETTINGS.Vignette.Depth
		local frame = Instance.new("Frame")
		frame.Name = "Vignette"
		frame.AnchorPoint = edge.anchor
		frame.Position = UDim2.fromScale(edge.anchor.X, edge.anchor.Y)
		frame.Size = if edge.size == "x" then UDim2.fromScale(depth, 1) else UDim2.fromScale(1, depth)
		frame.BackgroundColor3 = SETTINGS.Vignette.Color
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ZIndex = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge.rotation
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = frame
		frame.Parent = gui
		table.insert(edges, frame)
	end
	local static = Instance.new("ImageLabel")
	static.Name = "Static"
	static.Image = GLITCH.StaticImage
	static.ImageRectSize = Vector2.new(GLITCH.StaticFrame, GLITCH.StaticFrame)
	static.ImageColor3 = SETTINGS.Static.Color
	static.ScaleType = Enum.ScaleType.Stretch
	static.BackgroundTransparency = 1
	static.Size = UDim2.fromScale(1, 1)
	static.ImageTransparency = 1
	static.ZIndex = 2
	static.Parent = gui
	local black = Instance.new("Frame")
	black.Name = "Black"
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.ZIndex = 3
	black.Parent = gui
	gui.Parent = playerGui
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = SETTINGS.GradeName
	grade.Parent = camera
	local blur = Instance.new("BlurEffect")
	blur.Name = SETTINGS.BlurName
	blur.Size = 0
	blur.Parent = camera
	local lightPart = Instance.new("Part")
	lightPart.Name = SETTINGS.LightName
	lightPart.Anchored = true
	lightPart.CanCollide = false
	lightPart.CanQuery = false
	lightPart.CanTouch = false
	lightPart.CastShadow = false
	lightPart.Transparency = 1
	lightPart.Size = Vector3.new(0.2, 0.2, 0.2)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Color = SETTINGS.Light.Color
	light.Range = SETTINGS.Light.Range
	light.Angle = SETTINGS.Light.Angle
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lightPart
	lightPart.Parent = camera
	return {
		gui = gui,
		black = black,
		static = static,
		edges = edges,
		grade = grade,
		blur = blur,
		lightPart = lightPart,
		light = light,
		nextFrameAt = 0,
		dipUntil = 0,
	}
end

local function destroyFx()
	local current = fx
	if not current then
		return
	end
	fx = nil
	current.gui:Destroy()
	current.grade:Destroy()
	current.blur:Destroy()
	current.lightPart:Destroy()
end

local function applyFx(current: Fx, plan: any, t: number, now: number, dt: number, view: CFrame, focus: Vector3, staticFloor: number)
	local black = channel(plan, "Black", t, 0)
	local static = math.max(channel(plan, "Static", t, 0), staticFloor)
	local vignette = channel(plan, "Vignette", t, 0)
	current.black.BackgroundTransparency = 1 - black
	current.static.ImageTransparency = 1 - static
	if now >= current.nextFrameAt then
		current.nextFrameAt = now + 1 / SETTINGS.Static.Fps
		local frame = rng:NextInteger(0, GLITCH.StaticGrid * GLITCH.StaticGrid - 1)
		current.static.ImageRectOffset = Vector2.new(frame % GLITCH.StaticGrid, frame // GLITCH.StaticGrid) * GLITCH.StaticFrame
	end
	for _, edge in current.edges do
		edge.BackgroundTransparency = 1 - vignette
	end
	current.blur.Size = channel(plan, "Blur", t, 0)
	local grade = SETTINGS.Grade
	current.grade.Contrast = grade.Contrast
	current.grade.Saturation = grade.Saturation
	current.grade.Brightness = grade.Brightness
	current.grade.TintColor = grade.TintColor
	local settings = SETTINGS.Light
	if now >= current.dipUntil and rng:NextNumber() < settings.DipChancePerSecond * dt then
		current.dipUntil = now + rng:NextNumber(settings.DipSeconds[1], settings.DipSeconds[2])
	end
	local flicker = 1 - settings.FlickerDepth * math.clamp(0.5 + math.noise(now * settings.FlickerSpeed, 4.2), 0, 1)
	if now < current.dipUntil then
		flicker = settings.DipLevel
	end
	local offset = settings.Offset
	local origin = view * Vector3.new(offset[1], offset[2], offset[3])
	if (focus - origin).Magnitude > EPSILON then
		current.lightPart.CFrame = CFrame.lookAt(origin, focus)
	end
	current.light.Brightness = settings.Brightness * channel(plan, "Light", t, 1) * flicker
end

local function facePoint(subject: Subject): (Vector3, CFrame)
	local headFrame = subject.head.TransformedWorldCFrame
	local sum = Vector3.zero
	local count = 0
	for _, eye in subject.eyes do
		sum += eye.TransformedWorldCFrame.Position
		count += 1
	end
	local eyes = if count > 0 then sum / count else headFrame.Position
	local crown = headFrame:VectorToWorldSpace(subject.crownLocal)
	return eyes - crown * SETTINGS.FaceDrop, headFrame
end

local function handTargets(current: Scene, t: number): { [number]: Vector3 }
	local hands = SETTINGS.Hands
	local view = current.view
	local plan = current.plan
	local subject = current.subject
	local glass = subject.glass
	local normal = subject.normal
	local targets: { [number]: Vector3 } = {}
	for _, side in { 1, -1 } do
		local tremble = Vector3.new(
			math.noise(t * hands.TrembleSpeed, side * 3.1, current.seed),
			math.noise(t * hands.TrembleSpeed, side * 5.7, current.seed),
			math.noise(t * hands.TrembleSpeed, side * 7.3, current.seed)
		) * hands.Tremble
		local lens = view * (Vector3.new(-side * hands.Spread, -hands.Drop, -hands.Forward) + tremble)
		if current.kind == TV_KIND and glass and normal then
			local grip = plan.Grip
			local frame = subject.frame or Vector2.new(grip.DefaultFrame[1], grip.DefaultFrame[2])
			local right = normal:Cross(UP)
			local edge = glass + right * side * (frame.X + grip.Overhang) + UP * frame.Y * grip.Height + normal * grip.Lift
			targets[side] = (edge + view:VectorToWorldSpace(tremble)):Lerp(lens, channel(plan, "Reach", t, 0))
		else
			targets[side] = lens
		end
	end
	return targets
end

local function openDirection(origin: Vector3, preferred: Vector3, ignore: { Instance }, reach: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local best = preferred
	local bestClear = -1
	for _, degrees in STAGE_ANGLES do
		local direction = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(preferred)
		local hit = Workspace:Raycast(origin, direction * reach, params)
		local clear = if hit then hit.Distance else reach
		if clear >= reach then
			return direction
		end
		if clear > bestClear then
			best = direction
			bestClear = clear
		end
	end
	return best
end

function MonsterJumpscare.isActive(): boolean
	return scene ~= nil
end

function MonsterJumpscare.start(subject: Subject, kind: string): boolean
	local camera = Workspace.CurrentCamera
	if scene or not camera then
		return false
	end
	fadeToken += 1
	destroyFx()
	local built = buildFx()
	if not built then
		return false
	end
	fx = built
	local eye = camera.CFrame
	local anchor = eye.Position
	local glass = subject.glass
	local normal = subject.normal
	local useTv = kind == TV_KIND and glass ~= nil and normal ~= nil
	local plan = if useTv then SETTINGS.Tv else SETTINGS.Ground
	local rootFrame = subject.root.CFrame
	local toward = flat(rootFrame.Position - anchor) or flat(-rootFrame.LookVector) or -Vector3.zAxis
	local character = Players.LocalPlayer.Character
	local out = 0
	local lastOut = 0
	if useTv and glass and normal then
		local ahead = (anchor - glass):Dot(normal)
		out = math.clamp(ahead - plan.FaceGap, plan.OutRange[1], plan.OutRange[2])
		lastOut = out * channel(plan, "Emerge", 0, 1) - channel(plan, "Retreat", 0, 0)
		local position = glass + normal * (lastOut - plan.FaceLead) + UP * (plan.Rise - plan.FaceHeight)
		rootFrame = CFrame.lookAt(position, position + normal, UP)
	else
		local ignore: { Instance } = { subject.mesh }
		if character then
			table.insert(ignore, character)
		end
		if subject.root.Parent then
			table.insert(ignore, subject.root.Parent)
		end
		toward = openDirection(anchor, toward, ignore, plan.Clearance)
		local distance = math.max((Vector3.new(rootFrame.X, anchor.Y, rootFrame.Z) - anchor).Magnitude, plan.MinDistance)
		local position = Vector3.new(anchor.X, rootFrame.Y, anchor.Z) + toward * distance
		rootFrame = CFrame.lookAt(position, position - toward, UP)
	end
	local body: { BasePart } = {}
	if character then
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(body, descendant)
			end
		end
	end
	scene = {
		subject = subject,
		kind = if useTv then TV_KIND else GROUND_KIND,
		plan = plan,
		started = os.clock(),
		eye = eye,
		anchor = anchor,
		toward = toward,
		rootFrame = rootFrame,
		out = out,
		lastOut = lastOut,
		focus = nil,
		view = eye,
		fieldOfView = camera.FieldOfView,
		frames = 0,
		soundIndex = 1,
		seed = rng:NextNumber(0, 100),
		act = { grip = 0 },
		body = body,
		aimOffset = Vector3.zero,
	}
	return true
end

function MonsterJumpscare.direct(_: number): Act?
	local current = scene
	if not current then
		return nil
	end
	local plan = current.plan
	local t = os.clock() - current.started
	local act = current.act
	local glass = current.subject.glass
	local normal = current.subject.normal
	if current.kind == TV_KIND and glass and normal then
		local offset = current.rootFrame.Position - glass
		act.funnel = glass + offset - normal * offset:Dot(normal)
	end
	act.root = current.rootFrame
	act.rear = channel(plan, "Rear", t, 0)
	act.jaw = channel(plan, "Jaw", t, 1)
	act.flare = channel(plan, "Flare", t, 0)
	act.aim = current.view.Position + current.aimOffset
	act.grip = channel(plan, "Hands", t, 0)
	act.hands = handTargets(current, t)
	act.shake = wobble(t, SETTINGS.HeadShakeSpeed, current.seed, channel(plan, "HeadShake", t, 0))
	act.pitchLimit = SETTINGS.LookPitchLimit
	return act
end

function MonsterJumpscare.shoot(dt: number)
	local current = scene
	local camera = Workspace.CurrentCamera
	local effects = fx
	if not current or not camera or not effects then
		return
	end
	local plan = current.plan
	local subject = current.subject
	local now = os.clock()
	local t = now - current.started
	current.frames += 1
	for _, part in current.body do
		part.LocalTransparencyModifier = 1
	end
	local snap = current.frames <= SNAP_FRAMES
	local actual, headFrame = facePoint(subject)
	local toLens = current.view.Position - actual
	if toLens.Magnitude > EPSILON then
		local crown = headFrame:VectorToWorldSpace(subject.crownLocal)
		local wantedFacing = toLens.Unit + crown * math.tan(math.rad(SETTINGS.FaceTilt))
		local facing = headFrame:VectorToWorldSpace(subject.faceLocal)
		local gain = 1 - math.exp(-SETTINGS.AimCorrection * dt)
		local offset = current.aimOffset + (wantedFacing.Unit - facing) * (toLens.Magnitude + SETTINGS.AimLead) * gain
		if offset.Magnitude > SETTINGS.AimLimit then
			offset = offset.Unit * SETTINGS.AimLimit
		end
		current.aimOffset = offset
	end
	local focus = current.focus
	if not focus or snap then
		focus = actual
	else
		focus = focus:Lerp(actual, 1 - math.exp(-SETTINGS.FocusSmoothing * dt))
	end
	current.focus = focus
	local position = current.anchor
	local target = focus
	local staticFloor = 0
	local glass = subject.glass
	local normal = subject.normal
	local rootAlpha = if snap then 1 else 1 - math.exp(-SETTINGS.RootSmoothing * dt)
	if current.kind == TV_KIND and glass and normal then
		local out = current.out * channel(plan, "Emerge", t, 1) - channel(plan, "Retreat", t, 0)
		if out >= plan.MinOut then
			current.rootFrame += (glass + normal * out + UP * plan.Rise - actual) * rootAlpha
		else
			current.rootFrame += normal * (out - current.lastOut)
		end
		current.lastOut = out
		local away = current.anchor - focus
		local line = if away.Magnitude > EPSILON then away.Unit else normal
		line = line:Lerp(normal, channel(plan, "Square", t, 0))
		line = if line.Magnitude > EPSILON then line.Unit else normal
		local held = focus + line * channel(plan, "Distance", t, 3)
		position = current.anchor:Lerp(held, channel(plan, "Pull", t, 0))
		local dive = channel(plan, "Dive", t, 0)
		if dive > 0 then
			position = position:Lerp(glass + normal * plan.DiveDepth, dive)
			target = focus:Lerp(glass - normal * 6, math.clamp(dive * 1.6, 0, 1))
			staticFloor = 1 - math.clamp((position - glass):Dot(normal) / plan.StaticRange, 0, 1)
		end
	else
		local wanted = current.anchor + current.toward * channel(plan, "Distance", t, 3) + UP * channel(plan, "Rise", t, 0)
		current.rootFrame += (wanted - actual) * rootAlpha
	end
	local look = if (target - position).Magnitude > EPSILON then CFrame.lookAt(position, target) else current.view
	local rotation = current.eye.Rotation:Lerp(look.Rotation, channel(plan, "Turn", t, 1))
	local view = CFrame.new(position) * rotation
	current.view = view
	local shake = wobble(t, SETTINGS.ShakeSpeed, current.seed + 11, channel(plan, "Shake", t, 0) * shakeScale())
	local roll = CFrame.Angles(0, 0, math.rad(channel(plan, "Roll", t, 0)) * shakeScale())
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = view * roll * shake
	camera.Focus = CFrame.new(focus)
	local fieldOfView = channel(plan, "Fov", t, current.fieldOfView)
	camera.FieldOfView = lerp(current.fieldOfView, fieldOfView, math.clamp(t / 0.2, 0, 1))
	applyFx(effects, plan, t, now, dt, view, focus, staticFloor)
	local sounds = plan.Sounds
	while sounds[current.soundIndex] and t >= sounds[current.soundIndex].at do
		local entry = sounds[current.soundIndex]
		current.soundIndex += 1
		playSound(subject.audio[entry.key], entry.volume or 1, entry.speed)
	end
end

function MonsterJumpscare.stop(hold: boolean)
	local current = scene
	if not current then
		return
	end
	scene = nil
	local effects = fx
	if not effects then
		return
	end
	effects.grade:Destroy()
	effects.blur.Size = 0
	effects.light.Brightness = 0
	if not hold then
		destroyFx()
		return
	end
	effects.black.BackgroundTransparency = 0
	effects.static.ImageTransparency = 1
	fadeToken += 1
	local token = fadeToken
	task.delay(SETTINGS.AfterSeconds, function()
		if fadeToken ~= token or fx ~= effects then
			return
		end
		local tween = TweenService:Create(effects.black, TweenInfo.new(SETTINGS.FadeOutSeconds), { BackgroundTransparency = 1 })
		tween.Completed:Once(function()
			if fadeToken == token and fx == effects then
				destroyFx()
			end
		end)
		tween:Play()
	end)
end

function MonsterJumpscare.clear()
	scene = nil
	fadeToken += 1
	destroyFx()
end

return MonsterJumpscare
