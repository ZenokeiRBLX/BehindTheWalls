local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))

local QuestController = {}

local TVS = Config.Quests.Tvs
local EXIT = Config.Quests.Exit
local SCREENS = Config.SignalMaze.Screens
local CAMERA_BIND = "QuestExitCamera"
local EPSILON = 1e-4
local MAX_STEP = 0.1
local DEFAULT_EYE_OFFSET = 1.5
local NOISE_PITCH = 3.1
local NOISE_YAW = 7.7
local NOISE_ROLL = 12.3
local LOCKED_STATES = {
	Enum.HumanoidStateType.Running,
	Enum.HumanoidStateType.Landed,
	Enum.HumanoidStateType.Jumping,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.GettingUp,
}

type QuestTv = {
	model: Model,
	label: TextLabel?,
	tint: Frame?,
	basePosition: UDim2,
	baseTint: number,
	dropUntil: number,
	seed: number,
}

type Petal = {
	part: BasePart,
	closed: CFrame,
	index: number,
}

type Hole = {
	model: Model,
	center: BasePart?,
	petals: { [BasePart]: Petal },
	petalCount: number,
	void: BasePart?,
	voidBase: number,
	lights: { [Light]: number },
	emitters: { [ParticleEmitter]: number },
	rumbled: boolean,
	connections: { RBXScriptConnection },
}

type Exit = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	center: Vector3,
	startTime: number,
	startPitch: number,
	startFov: number,
	yaw: number,
	eyeOffset: number,
	parts: { BasePart },
	screen: ScreenGui?,
	backdrop: Frame?,
	shown: boolean,
	connection: RBXScriptConnection?,
	shaft: Folder?,
	void: BasePart?,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local questTvs: { [Model]: QuestTv } = {}
local holes: { [Model]: Hole } = {}
local exit: Exit? = nil
local characterConnection: RBXScriptConnection? = nil
local controls: any = nil
local rng = Random.new()
local warned: { [string]: boolean } = {}

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function easeOut(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) ^ 3
end

local function findSound(name: string?): Sound?
	if not name then
		return nil
	end
	local template = SoundService:FindFirstChild(name)
	if template and template:IsA("Sound") then
		return template
	end
	if not warned[name] then
		warned[name] = true
		warn(("QuestController found no Sound named %s in SoundService"):format(name))
	end
	return nil
end

local function playSound(name: string?, parent: Instance?, volumeScale: number?)
	local template = findSound(name)
	if not template then
		return
	end
	local sound = template:Clone()
	sound.Volume = template.Volume * (volumeScale or 1)
	sound.Parent = parent or SoundService
	sound:Play()
	Debris:AddItem(sound, math.max(sound.TimeLength, 4) + 2)
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function findGui(tv: Model): SurfaceGui?
	local glass = tv:FindFirstChild(SCREENS.GlassName)
	local gui = if glass then glass:FindFirstChild(SCREENS.GuiName) else nil
	return if gui and gui:IsA("SurfaceGui") then gui else nil
end

local function bindTv(state: QuestTv)
	local gui = findGui(state.model)
	if not gui then
		return
	end
	if not state.label then
		local label = gui:FindFirstChild(TVS.TextName)
		if label and label:IsA("TextLabel") then
			state.label = label
			state.basePosition = label.Position
		end
	end
	if not state.tint then
		local tint = gui:FindFirstChild(TVS.TintName)
		if tint and tint:IsA("Frame") then
			state.tint = tint
			state.baseTint = tint.BackgroundTransparency
		end
	end
end

local function addQuestTv(instance: Instance)
	if questTvs[instance :: Model] or not instance:IsA("Model") then
		return
	end
	local state: QuestTv = {
		model = instance,
		label = nil,
		tint = nil,
		basePosition = UDim2.fromScale(0.5, 0.5),
		baseTint = TVS.TintTransparency,
		dropUntil = 0,
		seed = rng:NextNumber(0, 100),
	}
	questTvs[instance] = state
	bindTv(state)
end

local function removeQuestTv(instance: Instance)
	local state = questTvs[instance :: Model]
	if not state then
		return
	end
	questTvs[instance :: Model] = nil
	if state.label and state.label.Parent then
		state.label.Position = state.basePosition
		state.label.TextTransparency = 0
	end
	if state.tint and state.tint.Parent then
		state.tint.BackgroundTransparency = state.baseTint
	end
end

local function stepQuestTvs(now: number, dt: number, eye: Vector3?)
	local flicker = TVS.Flicker
	for model, state in questTvs do
		if not state.label or not state.label.Parent or not state.tint then
			bindTv(state)
		end
		local glass = model:FindFirstChild(SCREENS.GlassName)
		if not eye or not glass or not glass:IsA("BasePart") or (glass.Position - eye).Magnitude > TVS.Radius then
			continue
		end
		if now >= state.dropUntil and rng:NextNumber() < flicker.DropChancePerSecond * dt then
			state.dropUntil = now + rng:NextNumber(flicker.DropSeconds[1], flicker.DropSeconds[2])
		end
		local dropped = now < state.dropUntil
		local label = state.label
		if label then
			local jitter = flicker.JitterScale
			local x = (math.noise(now * 9, state.seed) + (if dropped then rng:NextNumber(-1, 1) else 0)) * jitter
			local y = math.noise(now * 7, state.seed + 5) * jitter * 0.5
			label.Position = state.basePosition + UDim2.fromScale(x, y)
			label.TextTransparency = if dropped then rng:NextNumber(0.5, 1) else 0
		end
		local tint = state.tint
		if tint then
			local pulse = 0.5 + 0.5 * math.sin((now / flicker.PulseSeconds + state.seed) * math.pi * 2)
			tint.BackgroundTransparency = math.clamp(state.baseTint - flicker.TintPulse * pulse + (if dropped then 0.3 else 0), 0, 1)
		end
	end
end

local function holeCenter(hole: Hole): Vector3
	local center = hole.center
	return if center and center.Parent then center.Position else hole.model:GetPivot().Position
end

local function trackHolePart(hole: Hole, instance: Instance)
	local petals = hole.model:FindFirstChild(EXIT.PetalsName)
	if instance:IsA("BasePart") and petals and instance:IsDescendantOf(petals) then
		if not hole.petals[instance] then
			hole.petalCount += 1
			hole.petals[instance] = { part = instance, closed = instance.CFrame, index = hole.petalCount }
		end
	elseif instance:IsA("BasePart") and instance.Name == EXIT.VoidName then
		hole.void = instance
		hole.voidBase = instance.Transparency
	elseif instance:IsA("BasePart") and instance.Name == EXIT.CenterName then
		hole.center = instance
	elseif instance:IsA("Light") then
		local glow = hole.model:FindFirstChild(EXIT.GlowName, true)
		if glow and instance:IsDescendantOf(glow) then
			hole.lights[instance] = instance.Brightness
		end
	elseif instance:IsA("ParticleEmitter") then
		local mist = hole.model:FindFirstChild(EXIT.MistName, true)
		if mist and instance:IsDescendantOf(mist) then
			hole.emitters[instance] = instance.Rate
		end
	end
end

local function untrackHolePart(hole: Hole, instance: Instance)
	if instance:IsA("BasePart") then
		hole.petals[instance] = nil
		if hole.void == instance then
			hole.void = nil
		end
		if hole.center == instance then
			hole.center = nil
		end
	elseif instance:IsA("Light") then
		hole.lights[instance] = nil
	elseif instance:IsA("ParticleEmitter") then
		hole.emitters[instance] = nil
	end
end

local function addHole(instance: Instance)
	if holes[instance :: Model] or not instance:IsA("Model") then
		return
	end
	local hole: Hole = {
		model = instance,
		center = nil,
		petals = {},
		petalCount = 0,
		void = nil,
		voidBase = 1,
		lights = {},
		emitters = {},
		rumbled = false,
		connections = {},
	}
	holes[instance] = hole
	for _, descendant in instance:GetDescendants() do
		trackHolePart(hole, descendant)
	end
	table.insert(hole.connections, instance.DescendantAdded:Connect(function(descendant)
		trackHolePart(hole, descendant)
	end))
	table.insert(hole.connections, instance.DescendantRemoving:Connect(function(descendant)
		untrackHolePart(hole, descendant)
	end))
	local openedAt = instance:GetAttribute(EXIT.OpenedAtAttribute)
	if type(openedAt) == "number" and Workspace:GetServerTimeNow() - openedAt > EXIT.Open.Seconds then
		hole.rumbled = true
	end
end

local function removeHole(instance: Instance)
	local hole = holes[instance :: Model]
	if not hole then
		return
	end
	holes[instance :: Model] = nil
	for _, connection in hole.connections do
		connection:Disconnect()
	end
end

local function openAlpha(hole: Hole, serverNow: number, stagger: number): number
	if hole.model:GetAttribute(EXIT.OpenAttribute) ~= true then
		return 0
	end
	local openedAt = hole.model:GetAttribute(EXIT.OpenedAtAttribute)
	if type(openedAt) ~= "number" then
		return 1
	end
	return smoothstep((serverNow - openedAt - stagger) / math.max(EXIT.Open.Seconds, EPSILON))
end

local function stepHole(hole: Hole, now: number, serverNow: number, eye: Vector3?)
	local center = holeCenter(hole)
	local open = hole.model:GetAttribute(EXIT.OpenAttribute) == true
	if open and not hole.rumbled then
		hole.rumbled = true
		if eye and (eye - center).Magnitude <= EXIT.Open.RumbleRange then
			local scale = 1 - (eye - center).Magnitude / EXIT.Open.RumbleRange
			FirstPersonCameraController.shake(EXIT.Open.RumbleDegrees * (0.35 + 0.65 * scale), EXIT.Open.Seconds)
		end
	end
	if not eye or (eye - center).Magnitude > EXIT.Radius then
		return
	end
	local settings = EXIT.Open
	local pulse = EXIT.Pulse
	local alpha = openAlpha(hole, serverNow, 0)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for part, petal in hole.petals do
		if not part.Parent then
			continue
		end
		local petalAlpha = openAlpha(hole, serverNow, petal.index * settings.Stagger)
		local beat = math.sin((now / pulse.Seconds + petal.index * pulse.Stagger) * math.pi * 2)
		local fold = settings.FoldDegrees * (petalAlpha + lerp(pulse.Closed, pulse.Opened, petalAlpha) * beat)
		local closed = petal.closed
		local radial = Vector3.new(closed.Position.X - center.X, 0, closed.Position.Z - center.Z)
		radial = if radial.Magnitude > EPSILON then radial.Unit else Vector3.xAxis
		local half = part.Size.Z / 2
		local hinged = closed * CFrame.new(0, 0, -half) * CFrame.Angles(math.rad(fold), 0, 0) * CFrame.new(0, 0, half)
		local shift = radial * settings.Spread * petalAlpha - Vector3.yAxis * settings.Lift * petalAlpha
		table.insert(parts, part)
		table.insert(cframes, hinged + shift)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local void = hole.void
	if void and void.Parent then
		void.Transparency = lerp(hole.voidBase, settings.VoidTransparency, alpha)
	end
	local flicker = 0.85 + 0.15 * math.noise(now * 3, 4.2)
	for light, base in hole.lights do
		light.Brightness = lerp(base, settings.GlowBrightness, alpha) * flicker
		light.Enabled = alpha > 0.01 or base > 0
	end
	for emitter, base in hole.emitters do
		emitter.Rate = lerp(base, settings.MistRate, alpha)
		emitter.Enabled = emitter.Rate > 0
	end
end

local function getControls(): any
	if controls ~= nil then
		return controls
	end
	local playerScripts = Players.LocalPlayer:FindFirstChildOfClass("PlayerScripts")
	local module = if playerScripts then playerScripts:FindFirstChild("PlayerModule") else nil
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(function()
		return (require(module :: any) :: any):GetControls()
	end)
	if ok then
		controls = result
	end
	return controls
end

local function setControls(enabled: boolean)
	local current = getControls()
	if not current then
		return
	end
	pcall(function()
		if enabled then
			current:Enable()
		else
			current:Disable()
		end
	end)
end

local function newLabel(name: string, text: string, size: UDim2, position: UDim2, font: Font, parent: Instance): TextLabel
	local screen = EXIT.Screen
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.FontFace = font
	label.Text = text
	label.TextColor3 = screen.TitleColor
	label.TextScaled = true
	label.TextTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = screen.StrokeColor
	stroke.Thickness = 2
	stroke.Transparency = 1
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function setLabel(label: TextLabel, transparency: number)
	label.TextTransparency = transparency
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = math.max(transparency, 0.2)
	end
end

local function buildScreen(state: Exit)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local settings = EXIT.Screen
	local screen = Instance.new("ScreenGui")
	screen.Name = settings.GuiName
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = settings.DisplayOrder
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Parent = screen
	screen.Parent = playerGui
	state.screen = screen
	state.backdrop = backdrop
end

local function showEscape(state: Exit)
	if state.shown then
		return
	end
	state.shown = true
	if not state.screen then
		buildScreen(state)
	end
	local screen = state.screen
	local backdrop = state.backdrop
	if not screen or not backdrop then
		return
	end
	backdrop.BackgroundTransparency = 0
	local settings = EXIT.Screen
	local bold = Font.new(settings.Font, Enum.FontWeight.Bold)
	local regular = Font.new(settings.Font, Enum.FontWeight.Medium)
	local title = newLabel("Title", settings.Title, UDim2.fromScale(0.86, 0.17), UDim2.fromScale(0.5, 0.42), bold, backdrop)
	local scale = Instance.new("UIScale")
	scale.Scale = 1.2
	scale.Parent = title
	local subtitle = newLabel("Subtitle", settings.Subtitle, UDim2.fromScale(0.7, 0.05), UDim2.fromScale(0.5, 0.55), regular, backdrop)
	local returning = newLabel("Returning", settings.ReturnText, UDim2.fromScale(0.5, 0.035), UDim2.fromScale(0.5, 0.86), regular, backdrop)
	task.spawn(function()
		task.wait(settings.TitleDelay)
		if not screen.Parent then
			return
		end
		playSound(EXIT.Audio.EscapeName, nil, 1)
		local start = os.clock()
		task.spawn(function()
			for _, step in settings.TitleFlicker do
				if not title.Parent then
					return
				end
				setLabel(title, step[1])
				if step[2] > 0 then
					task.wait(step[2])
				end
			end
		end)
		while title.Parent and os.clock() - start < settings.TitleSeconds do
			scale.Scale = lerp(1.2, 1, easeOut((os.clock() - start) / settings.TitleSeconds))
			task.wait()
		end
		scale.Scale = 1
	end)
	task.delay(settings.SubtitleDelay, function()
		local start = os.clock()
		while subtitle.Parent and os.clock() - start < settings.FadeSeconds do
			setLabel(subtitle, 1 - (os.clock() - start) / settings.FadeSeconds)
			task.wait()
		end
		if subtitle.Parent then
			setLabel(subtitle, 0)
		end
	end)
	task.delay(settings.ReturnDelay, function()
		local dots = 0
		setLabel(returning, 0)
		while returning.Parent do
			dots = (dots + 1) % 4
			returning.Text = settings.ReturnText .. string.rep(".", dots)
			task.wait(settings.DotSeconds)
		end
	end)
end

local function bodyParts(character: Model): { BasePart }
	local list: { BasePart } = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(list, descendant)
		end
	end
	return list
end

local function exitCenter(character: Model): Vector3?
	local target = Workspace:GetAttribute(EXIT.TargetAttribute)
	if typeof(target) == "Vector3" then
		return target - Vector3.yAxis
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, hole in holes do
		local center = holeCenter(hole)
		local distance = if root and root:IsA("BasePart") then (center - root.Position).Magnitude else 0
		if distance < bestDistance then
			best = center
			bestDistance = distance
		end
	end
	return best
end

local function nearestVoid(center: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, hole in holes do
		local void = hole.void
		if void and void.Parent then
			local distance = (holeCenter(hole) - center).Magnitude
			if distance < bestDistance then
				best = void
				bestDistance = distance
			end
		end
	end
	return best
end

local function newShaftPart(name: string, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cframe
	return part
end

local function buildShaft(center: Vector3): Folder
	local settings = EXIT.Shaft
	local folder = Instance.new("Folder")
	folder.Name = settings.Name
	local segments = math.max(math.floor(settings.Segments), 6)
	local thickness = settings.WallThickness
	local width = 2 * (settings.Radius + thickness) * math.tan(math.pi / segments) + 0.05
	local top = center.Y - settings.TopDrop
	local axis = Vector3.new(center.X, top - settings.Depth / 2, center.Z)
	for index = 0, segments - 1 do
		local angle = index / segments * math.pi * 2
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local position = axis + direction * (settings.Radius + thickness / 2)
		local wall = newShaftPart("Wall", Vector3.new(width, settings.Depth, thickness), CFrame.lookAt(position, axis))
		wall.Material = settings.Material
		wall.Color = settings.Color
		wall.Parent = folder
	end
	local spacing = math.max(settings.LightSpacing, 4)
	for index = 1, math.floor(settings.Depth / spacing) do
		local angle = index * 2.39996
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local position = Vector3.new(center.X, top - index * spacing, center.Z) + direction * (settings.Radius - 0.6)
		local holder = newShaftPart("Glow", Vector3.one * 0.2, CFrame.new(position))
		holder.Transparency = 1
		local light = Instance.new("PointLight")
		light.Color = settings.LightColor
		light.Brightness = settings.LightBrightness
		light.Range = settings.LightRange
		light.Shadows = false
		light.Parent = holder
		holder.Parent = folder
	end
	folder.Parent = Workspace.CurrentCamera
	return folder
end

local function cameraAngles(state: Exit, t: number): (number, number)
	local settings = EXIT.Fall
	local tipPitch = math.rad(settings.TipPitchDegrees)
	local roll = math.rad(settings.RollDegrees)
	if t < settings.TipSeconds then
		local alpha = easeOut(t / math.max(settings.TipSeconds, EPSILON))
		return lerp(state.startPitch, tipPitch, alpha), roll * 0.35 * alpha
	end
	local progress = math.clamp((t - settings.TipSeconds) / math.max(settings.TurnSeconds, EPSILON), 0, 1)
	local alpha = smoothstep(progress)
	return lerp(tipPitch, math.rad(settings.LookUpPitchDegrees), alpha), roll * (0.35 * (1 - alpha) + math.sin(progress * math.pi))
end

local function stepExitCamera()
	local state = exit
	local camera = Workspace.CurrentCamera
	if not state or not camera then
		return
	end
	local settings = EXIT.Fall
	local t = os.clock() - state.startTime
	camera.CameraType = Enum.CameraType.Scriptable
	if UserInputService.MouseEnabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	UserInputService.MouseIconEnabled = false
	for _, part in state.parts do
		part.LocalTransparencyModifier = 1
	end
	local fade = (t - settings.FadeStart) / math.max(settings.FadeSeconds, EPSILON)
	local backdrop = state.backdrop
	if backdrop and not state.shown then
		backdrop.BackgroundTransparency = 1 - math.clamp(fade, 0, 1)
	end
	if fade >= 1 then
		showEscape(state)
		return
	end
	local pitch, roll = cameraAngles(state, t)
	local speed = math.max(-state.root.AssemblyLinearVelocity.Y, 0)
	local amplitude = math.rad(settings.ShakeDegrees) * math.clamp(speed / math.max(settings.MaxSpeed, EPSILON), 0, 1)
	local noiseTime = t * settings.ShakeSpeed
	local shake = CFrame.Angles(
		math.noise(noiseTime, NOISE_PITCH) * amplitude,
		math.noise(noiseTime, NOISE_YAW) * amplitude,
		math.noise(noiseTime, NOISE_ROLL) * amplitude
	)
	local eye = state.root.Position + Vector3.yAxis * state.eyeOffset
	local void = state.void
	if void and void.Parent then
		void.LocalTransparencyModifier = if eye.Y < state.center.Y + EXIT.Shaft.HideVoidBelow then 1 else 0
	end
	camera.CFrame = CFrame.new(eye) * CFrame.Angles(0, state.yaw, 0) * CFrame.Angles(pitch, 0, roll) * shake
	camera.Focus = CFrame.new(eye)
	camera.FieldOfView = lerp(state.startFov, settings.FieldOfView, smoothstep(t / math.max(settings.FovSeconds, EPSILON)))
end

local function stepExitBody()
	local state = exit
	if not state or not state.root.Parent or state.root.Anchored then
		return
	end
	local settings = EXIT.Fall
	local t = os.clock() - state.startTime
	local speed = math.min(settings.Acceleration * t, settings.MaxSpeed)
	if t < settings.TipSeconds then
		speed *= 0.4
	end
	local offset = state.center - state.root.Position
	state.root.AssemblyLinearVelocity = Vector3.new(offset.X * settings.CenterPull, -speed, offset.Z * settings.CenterPull)
	state.root.AssemblyAngularVelocity = Vector3.zero
end

local function beginExit(character: Model)
	if exit then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local center = exitCenter(character) or root.Position
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	local head = character:FindFirstChild("Head")
	local state: Exit = {
		character = character,
		humanoid = humanoid,
		root = root,
		center = center,
		startTime = os.clock(),
		startPitch = math.asin(math.clamp(look.Y, -1, 1)),
		startFov = if camera then camera.FieldOfView else Config.Camera.FieldOfView,
		yaw = math.atan2(-look.X, -look.Z),
		eyeOffset = if head and head:IsA("BasePart") then head.Position.Y - root.Position.Y + Config.Camera.EyeLift else DEFAULT_EYE_OFFSET,
		parts = bodyParts(character),
		screen = nil,
		backdrop = nil,
		shown = false,
		connection = nil,
		shaft = buildShaft(center),
		void = nearestVoid(center),
	}
	exit = state
	FirstPersonCameraController.setHudHidden(true)
	FirstPersonCameraController.disable()
	setControls(false)
	local group = Config.IntroHole.CollisionGroup
	local groupReady = PhysicsService:IsCollisionGroupRegistered(group)
	for _, part in state.parts do
		if groupReady then
			part.CollisionGroup = group
		end
	end
	state.connection = character.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") then
			table.insert(state.parts, descendant)
			if groupReady then
				descendant.CollisionGroup = group
			end
		end
	end)
	for _, humanoidState in LOCKED_STATES do
		humanoid:SetStateEnabled(humanoidState, false)
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	buildScreen(state)
	local screams = EXIT.Audio.ScreamNames
	if screams and #screams > 0 then
		playSound(screams[rng:NextInteger(1, #screams)], root, 1)
	end
	playSound(EXIT.Audio.FallName, nil, 1)
	RunService:BindToRenderStep(CAMERA_BIND, Enum.RenderPriority.Camera.Value + 2, stepExitCamera)
end

local function endExit()
	local state = exit
	if not state then
		return
	end
	exit = nil
	pcall(function()
		RunService:UnbindFromRenderStep(CAMERA_BIND)
	end)
	if state.connection then
		state.connection:Disconnect()
	end
	if state.screen then
		state.screen:Destroy()
	end
	if state.shaft then
		state.shaft:Destroy()
	end
	local void = state.void
	if void and void.Parent then
		void.LocalTransparencyModifier = 0
	end
	setControls(true)
	UserInputService.MouseIconEnabled = true
end

local function watchCharacter(character: Model)
	if characterConnection then
		characterConnection:Disconnect()
	end
	local function check()
		local value = character:GetAttribute(EXIT.ExitingAttribute)
		if value ~= nil and character == Players.LocalPlayer.Character then
			beginExit(character)
		end
	end
	characterConnection = character:GetAttributeChangedSignal(EXIT.ExitingAttribute):Connect(check)
	check()
end

local function onEscaped()
	if Players.LocalPlayer:GetAttribute(EXIT.EscapedAttribute) ~= true then
		return
	end
	local state = exit
	if state then
		showEscape(state)
	end
end

local function step(dt: number)
	dt = math.min(dt, MAX_STEP)
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	local eye = cameraPosition()
	stepQuestTvs(now, dt, eye)
	for _, hole in holes do
		stepHole(hole, now, serverNow, eye)
	end
end

function QuestController.isExiting(): boolean
	return exit ~= nil
end

function QuestController.start()
	if isStarted then
		return
	end
	isStarted = true
	table.insert(connections, CollectionService:GetInstanceAddedSignal(TVS.Tag):Connect(addQuestTv))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(TVS.Tag):Connect(removeQuestTv))
	for _, instance in CollectionService:GetTagged(TVS.Tag) do
		addQuestTv(instance)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(EXIT.Tag):Connect(addHole))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(EXIT.Tag):Connect(removeHole))
	for _, instance in CollectionService:GetTagged(EXIT.Tag) do
		addHole(instance)
	end
	table.insert(connections, RunService.Heartbeat:Connect(step))
	table.insert(connections, RunService.PreSimulation:Connect(stepExitBody))
	local player = Players.LocalPlayer
	table.insert(connections, player.CharacterAdded:Connect(function(character)
		endExit()
		watchCharacter(character)
	end))
	table.insert(connections, player:GetAttributeChangedSignal(EXIT.EscapedAttribute):Connect(onEscaped))
	if player.Character then
		watchCharacter(player.Character)
	end
end

function QuestController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if characterConnection then
		characterConnection:Disconnect()
		characterConnection = nil
	end
	for instance in questTvs do
		removeQuestTv(instance)
	end
	for instance in holes do
		removeHole(instance)
	end
	endExit()
end

return QuestController
