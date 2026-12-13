local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))
local FleshSurface = require(script.Parent.Parent.Parent:WaitForChild("Modules"):WaitForChild("FleshSurface"))

local SaferoomController = {}

type BoneState = {
	bone: Bone,
	rest: Vector3,
	kind: string,
	side: number,
	phase: number,
	seed: number,
}

type LightState = {
	light: Light,
	base: number,
}

type Couch = {
	model: Model,
	part: BasePart,
	bones: { BoneState },
	audio: Instance,
	level: number,
	twitchBone: BoneState?,
	twitchStart: number,
	twitchDirection: Vector3,
	nextTwitchAt: number,
	nextSquelchAt: number,
	loop: Sound?,
}

type Lamp = {
	model: Model,
	bones: { BoneState },
	bulb: BasePart?,
	bulbColor: Color3,
	lights: { LightState },
	appearance: SurfaceAppearance?,
	emissive: number,
	level: number,
	dipUntil: number,
	dipLevel: number,
	seed: number,
}

type LidBone = {
	bone: Bone,
	upper: boolean,
	fraction: number,
}

type Eye = {
	model: Model,
	ball: BasePart,
	socket: BasePart?,
	upper: BasePart?,
	lower: BasePart?,
	lids: BasePart?,
	lashes: BasePart?,
	lidBones: { LidBone },
	glint: Light?,
	glintBase: number,
	wall: any?,
	side: number,
	at: Vector2,
	up: Vector3,
	radius: number,
	embed: number,
	correction: CFrame,
	drift: CFrame,
	rest: CFrame,
	socketRest: CFrame,
	upperRest: CFrame,
	lowerRest: CFrame,
	lidsRest: CFrame,
	lashesRest: CFrame,
	upperClose: number,
	lowerClose: number,
	aperture: number,
	widen: number,
	lastUpper: number,
	lastLower: number,
	seed: number,
	look: Vector3,
	saccade: Vector2,
	saccadeTarget: Vector2,
	nextSaccadeAt: number,
	blinkStart: number,
	blinkDepth: number,
	nextBlinkAt: number,
	doubleBlink: boolean,
	waveDone: boolean,
}

type Broken = {
	model: Model,
	static: ImageLabel?,
	staticBase: number,
	sparks: ParticleEmitter?,
	sparkLight: PointLight?,
	dying: PointLight?,
	dyingBase: number,
	hole: Instance,
	nextSparkAt: number,
	sparkAt: number,
	nextStaticAt: number,
	staticUntil: number,
	nextFrameAt: number,
	seed: number,
}

type Room = {
	model: Model,
	center: Vector3,
	couch: Couch?,
	lamp: Lamp?,
	broken: Broken?,
	eyes: { Eye },
	active: boolean,
	waveStart: number?,
	waveOrigin: Vector3,
	nextWaveAt: number,
	nextBoneAt: number,
	lastBoneAt: number,
}

type Screen = {
	model: Model,
	glass: BasePart?,
	gui: SurfaceGui?,
	static: ImageLabel?,
	roll: GuiObject?,
	light: SurfaceLight?,
	bezel: Light?,
	audio: Instance?,
	guiBase: number,
	lightBase: number,
	bezelBase: number,
	staticBase: number,
	nextFrameAt: number,
	rollStart: number,
	rollSeconds: number,
	dropUntil: number,
	surgeAt: number,
	loop: Sound?,
	seed: number,
}

type Transit = {
	character: Model,
	root: BasePart,
	gui: ScreenGui,
	backdrop: Frame,
	static: ImageLabel,
	roll: Frame,
	blur: BlurEffect?,
	started: number,
	nextFrameAt: number,
	anchored: boolean,
	released: boolean,
	done: boolean,
}

local SETTINGS = Config.Saferoom
local SCREEN = SETTINGS.Screen
local COUCH = SETTINGS.Couch
local LAMP = SETTINGS.Lamp
local EYES = SETTINGS.Eyes
local LIDS = EYES.Lids
local BROKEN = SETTINGS.Broken
local AUDIO = SETTINGS.Audio
local TRANSIT = SETTINGS.Transit
local OVERLAY = SETTINGS.Overlay
local TAU = math.pi * 2
local EPSILON = 1e-4
local SOUND_LIFETIME = 12
local BLUR_NAME = "SaferoomBlur"
local FURNISHINGS_NAME = "Furnishings"
local FLOOR_PROBE = 12
local BONE_KINDS = { "Seat", "Back", "Top", "Arm", "Base", "Shade", "Collar" }

local isStarted = false
local connections: { RBXScriptConnection } = {}
local characterConnections: { [Model]: RBXScriptConnection } = {}
local rooms: { [Model]: Room } = {}
local screens: { [Model]: Screen } = {}
local transit: Transit? = nil
local rng = Random.new()
local warnedSounds: { [string]: boolean } = {}
local emissiveWritable = true

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function heartbeat(u: number): number
	local first = (u - 0.08) / 0.045
	local second = (u - 0.26) / 0.06
	return math.exp(-first * first) + 0.65 * math.exp(-second * second)
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function findSound(name: string): Sound?
	local sound = SoundService:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		return sound
	end
	if not warnedSounds[name] then
		warnedSounds[name] = true
		warn("SaferoomController: SoundService." .. name .. " not found")
	end
	return nil
end

local function playOnce(name: string, parent: Instance, volumeScale: number, speedRange: { number }?)
	local template = findSound(name)
	if not template then
		return
	end
	local sound = template:Clone()
	sound.Looped = false
	sound.Volume = template.Volume * volumeScale
	if speedRange then
		sound.PlaybackSpeed = template.PlaybackSpeed * between(speedRange)
	end
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, SOUND_LIFETIME)
end

local function startLoop(name: string, parent: Instance, volumeScale: number, speed: number): Sound?
	local template = findSound(name)
	if not template then
		return nil
	end
	local sound = template:Clone()
	sound.Looped = true
	sound.PlaybackSpeed = template.PlaybackSpeed * speed * rng:NextNumber(0.94, 1.06)
	sound.Volume = 0
	sound.Parent = parent
	if template.TimeLength > 0 then
		sound.TimePosition = rng:NextNumber(0, template.TimeLength)
	end
	sound:Play()
	TweenService:Create(sound, TweenInfo.new(AUDIO.FadeSeconds), { Volume = template.Volume * volumeScale }):Play()
	return sound
end

local function stopLoop(sound: Sound?, instant: boolean?)
	if not sound then
		return
	end
	if instant or not sound.Parent then
		sound:Destroy()
		return
	end
	local tween = TweenService:Create(sound, TweenInfo.new(AUDIO.FadeSeconds), { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

local function kindOf(name: string): string
	if string.find(name, "Shade_Top", 1, true) then
		return "ShadeTop"
	end
	for _, kind in BONE_KINDS do
		if string.find(name, kind, 1, true) then
			return kind
		end
	end
	return "Other"
end

local function collectBones(part: BasePart, list: { BoneState })
	for _, child in part:GetChildren() do
		if child:IsA("Bone") then
			local rest = child.Position
			table.insert(list, {
				bone = child,
				rest = rest,
				kind = kindOf(child.Name),
				side = if rest.X > 0.5 then 1 elseif rest.X < -0.5 then -1 else 0,
				phase = rest.X / COUCH.WaveLength * TAU,
				seed = rng:NextNumber(0, 1000),
			})
		end
	end
end

local function resetBones(list: { BoneState })
	for _, state in list do
		state.bone.Transform = CFrame.identity
	end
end

local function findFlagged(root: Instance, attribute: string): Model?
	for _, child in root:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(attribute) ~= nil then
			return child
		end
	end
	return nil
end

local function bindCouch(furnishings: Instance): Couch?
	local model = findFlagged(furnishings, "Breathing")
	local part = if model then model:FindFirstChild("Flesh") else nil
	if not model or not part or not part:IsA("BasePart") then
		return nil
	end
	local couch: Couch = {
		model = model,
		part = part,
		bones = {},
		audio = part:FindFirstChild("CouchAudio") or part,
		level = 1,
		twitchBone = nil,
		twitchStart = 0,
		twitchDirection = Vector3.yAxis,
		nextTwitchAt = os.clock() + between(COUCH.TwitchInterval),
		nextSquelchAt = os.clock() + between(AUDIO.SquelchInterval),
		loop = nil,
	}
	collectBones(part, couch.bones)
	return couch
end

local function bindLamp(furnishings: Instance): Lamp?
	local model = findFlagged(furnishings, "Lit")
	if not model then
		return nil
	end
	local lamp: Lamp = {
		model = model,
		bones = {},
		bulb = nil,
		bulbColor = Color3.new(1, 0.7, 0.47),
		lights = {},
		appearance = nil,
		emissive = 0,
		level = 1,
		dipUntil = 0,
		dipLevel = 1,
		seed = rng:NextNumber(0, 1000),
	}
	for _, name in { "Flesh", "Shade" } do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			collectBones(part, lamp.bones)
		end
	end
	local shade = model:FindFirstChild("Shade")
	local appearance = if shade then shade:FindFirstChildOfClass("SurfaceAppearance") else nil
	local emissive = if appearance then appearance:GetAttribute("BaseEmissive") else nil
	if appearance and type(emissive) == "number" and emissiveWritable then
		local ok = pcall(function()
			appearance.EmissiveStrength = emissive
		end)
		if ok then
			lamp.appearance = appearance
			lamp.emissive = emissive
		else
			emissiveWritable = false
		end
	end
	local bulb = model:FindFirstChild("Bulb")
	if bulb and bulb:IsA("BasePart") then
		lamp.bulb = bulb
		local color = bulb:GetAttribute("BaseColor")
		lamp.bulbColor = if typeof(color) == "Color3" then color else bulb.Color
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Light") then
			local base = descendant:GetAttribute("BaseBrightness")
			table.insert(lamp.lights, {
				light = descendant,
				base = if type(base) == "number" then base else descendant.Brightness,
			})
		end
	end
	return lamp
end

local function bindBroken(furnishings: Instance): Broken?
	local model = findFlagged(furnishings, "Broken")
	local glass = if model then model:FindFirstChild(SCREEN.GlassName) else nil
	if not model or not glass then
		return nil
	end
	local gui = glass:FindFirstChild(SCREEN.GuiName)
	local static = if gui then gui:FindFirstChild(SCREEN.StaticName) else nil
	local hole = glass:FindFirstChild("Hole") or glass
	local sparks = hole:FindFirstChild("Sparks")
	local sparkLight = hole:FindFirstChild("SparkLight")
	local dying = hole:FindFirstChild("DyingLight")
	local staticLabel = if static and static:IsA("ImageLabel") then static else nil
	local staticBase = if staticLabel then staticLabel:GetAttribute("BaseTransparency") else nil
	local dyingBase = if dying then dying:GetAttribute("BaseBrightness") else nil
	local now = os.clock()
	return {
		model = model,
		static = staticLabel,
		staticBase = if type(staticBase) == "number" then staticBase elseif staticLabel then staticLabel.ImageTransparency else 0.7,
		sparks = if sparks and sparks:IsA("ParticleEmitter") then sparks else nil,
		sparkLight = if sparkLight and sparkLight:IsA("PointLight") then sparkLight else nil,
		dying = if dying and dying:IsA("PointLight") then dying else nil,
		dyingBase = if type(dyingBase) == "number" then dyingBase else 0.3,
		hole = hole,
		nextSparkAt = now + between(BROKEN.SparkInterval),
		sparkAt = -math.huge,
		nextStaticAt = now + between(BROKEN.StaticInterval),
		staticUntil = 0,
		nextFrameAt = 0,
		seed = rng:NextNumber(0, 1000),
	}
end

local function surfaceBase(eye: Eye, stamp: number): CFrame?
	local wall = eye.wall
	if not wall or not wall.part.Parent then
		return nil
	end
	local position, normal = FleshSurface.evaluate(wall, eye.side, eye.at, Vector2.new(1, 0), stamp)
	if normal.Magnitude < 0.5 or position ~= position then
		return nil
	end
	local inset = position - normal * eye.radius * eye.embed
	local up = eye.up - normal * eye.up:Dot(normal)
	if up.Magnitude < 1e-3 then
		up = eye.rest.UpVector
	end
	return CFrame.lookAt(inset, inset + normal, up.Unit)
end

local function bindEye(model: Model, stamp: number): Eye?
	local ball = model:FindFirstChild("Ball")
	if not ball or not ball:IsA("BasePart") then
		return nil
	end
	local correction = model:GetAttribute("Correction")
	local correctionFrame = if typeof(correction) == "CFrame" then correction else CFrame.identity
	local rest = ball.CFrame * correctionFrame:Inverse()
	local socket = model:FindFirstChild("Socket")
	local upper = model:FindFirstChild("UpperLid")
	local lower = model:FindFirstChild("LowerLid")
	local lidsPart = model:FindFirstChild("Lids")
	local lashesPart = model:FindFirstChild("Lashes")
	local lids = if lidsPart and lidsPart:IsA("BasePart") then lidsPart else nil
	local lashes = if lashesPart and lashesPart:IsA("BasePart") then lashesPart else nil
	local steps = model:GetAttribute("LidSteps")
	local stepCount = if type(steps) == "number" and steps > 0 then steps else 3
	local lidBones: { LidBone } = {}
	local rigged: { BasePart } = {}
	if lids then
		table.insert(rigged, lids)
	end
	if lashes then
		table.insert(rigged, lashes)
	end
	for _, part in rigged do
		for _, child in part:GetChildren() do
			if child:IsA("Bone") then
				local half, step = string.match(child.Name, "^Lid([UL])(%d+)$")
				local index = tonumber(step)
				if half and index then
					table.insert(lidBones, { bone = child, upper = half == "U", fraction = index / stepCount })
				end
			end
		end
	end
	local upperDegrees = model:GetAttribute("UpperLidDegrees")
	local lowerDegrees = model:GetAttribute("LowerLidDegrees")
	local glintAnchor = ball:FindFirstChild("Glint")
	local glint = if glintAnchor then glintAnchor:FindFirstChildOfClass("PointLight") else nil
	local glintBase = if glint then glint:GetAttribute("BaseBrightness") else nil
	local link = model:FindFirstChild("Wall")
	local wallPart = if link and link:IsA("ObjectValue") then link.Value else nil
	local radius = model:GetAttribute("Radius")
	local side = model:GetAttribute("Side")
	local at = model:GetAttribute("At")
	local up = model:GetAttribute("Up")
	local embed = model:GetAttribute("Embed")
	local now = os.clock()
	local eye: Eye = {
		model = model,
		ball = ball,
		socket = if socket and socket:IsA("BasePart") then socket else nil,
		upper = if upper and upper:IsA("BasePart") then upper else nil,
		lower = if lower and lower:IsA("BasePart") then lower else nil,
		lids = lids,
		lashes = lashes,
		lidBones = lidBones,
		glint = glint,
		glintBase = if type(glintBase) == "number" then glintBase elseif glint then glint.Brightness else 0,
		wall = nil,
		side = if type(side) == "number" then side else 1,
		at = if typeof(at) == "Vector2" then at else Vector2.zero,
		up = if typeof(up) == "Vector3" then up else Vector3.yAxis,
		radius = if type(radius) == "number" then radius else ball.Size.X / 2,
		embed = if type(embed) == "number" then embed else 0.28,
		correction = correctionFrame,
		drift = CFrame.identity,
		rest = rest,
		socketRest = if socket and socket:IsA("BasePart") then rest:ToObjectSpace(socket.CFrame) else CFrame.identity,
		upperRest = if upper and upper:IsA("BasePart") then rest:ToObjectSpace(upper.CFrame) else CFrame.identity,
		lowerRest = if lower and lower:IsA("BasePart") then rest:ToObjectSpace(lower.CFrame) else CFrame.identity,
		lidsRest = if lids then rest:ToObjectSpace(lids.CFrame) else CFrame.identity,
		lashesRest = if lashes then rest:ToObjectSpace(lashes.CFrame) else CFrame.identity,
		upperClose = math.rad(if type(upperDegrees) == "number" then upperDegrees else EYES.UpperLidDegrees),
		lowerClose = math.rad(if type(lowerDegrees) == "number" then lowerDegrees else EYES.LowerLidDegrees),
		aperture = between(LIDS.Aperture),
		widen = 0,
		lastUpper = math.huge,
		lastLower = math.huge,
		seed = rng:NextNumber(0, 1000),
		look = rest.LookVector,
		saccade = Vector2.zero,
		saccadeTarget = Vector2.zero,
		nextSaccadeAt = now + between(EYES.SaccadeInterval),
		blinkStart = -math.huge,
		blinkDepth = 1,
		nextBlinkAt = now + between(EYES.BlinkInterval),
		doubleBlink = false,
		waveDone = true,
	}
	local wall = if wallPart then FleshSurface.get(wallPart) else nil
	if wall and typeof(at) == "Vector2" and type(side) == "number" then
		eye.wall = wall
		local surface = surfaceBase(eye, stamp)
		if surface then
			eye.drift = surface:ToObjectSpace(rest)
		else
			eye.wall = nil
		end
	end
	return eye
end

local function bindRoom(model: Model)
	if rooms[model] then
		return
	end
	local furnishings = model:FindFirstChild(FURNISHINGS_NAME)
	if not furnishings then
		return
	end
	local stamp = os.clock()
	local room: Room = {
		model = model,
		center = model:GetBoundingBox().Position,
		couch = bindCouch(furnishings),
		lamp = bindLamp(furnishings),
		broken = bindBroken(furnishings),
		eyes = {},
		active = false,
		waveStart = nil,
		waveOrigin = Vector3.zero,
		nextWaveAt = os.clock() + between(EYES.WaveInterval),
		nextBoneAt = 0,
		lastBoneAt = os.clock(),
	}
	local eyes = furnishings:FindFirstChild("Eyes")
	if eyes then
		for _, child in eyes:GetChildren() do
			if child:IsA("Model") then
				local eye = bindEye(child, stamp)
				if eye then
					table.insert(room.eyes, eye)
				end
			end
		end
	end
	rooms[model] = room
end

local function restEyes(room: Room)
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	for _, eye in room.eyes do
		table.insert(parts, eye.ball)
		table.insert(frames, eye.rest * eye.correction)
		for _, pair in
			{
				{ eye.socket, eye.socketRest },
				{ eye.upper, eye.upperRest },
				{ eye.lower, eye.lowerRest },
				{ eye.lids, eye.lidsRest },
				{ eye.lashes, eye.lashesRest },
			}
		do
			local part = pair[1] :: BasePart?
			if part then
				table.insert(parts, part)
				table.insert(frames, eye.rest * (pair[2] :: CFrame))
			end
		end
		for _, entry in eye.lidBones do
			entry.bone.Transform = CFrame.identity
		end
		eye.lastUpper = math.huge
		eye.lastLower = math.huge
		if eye.glint then
			eye.glint.Brightness = eye.glintBase
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function deactivateRoom(room: Room)
	if not room.active then
		return
	end
	room.active = false
	if room.couch then
		resetBones(room.couch.bones)
		stopLoop(room.couch.loop)
		room.couch.loop = nil
	end
	if room.lamp then
		resetBones(room.lamp.bones)
	end
	restEyes(room)
end

local function unbindRoom(model: Model)
	local room = rooms[model]
	if not room then
		return
	end
	rooms[model] = nil
	if room.couch then
		stopLoop(room.couch.loop, true)
		room.couch.loop = nil
	end
end

local function updateCouch(couch: Couch, now: number, dt: number, camera: Vector3)
	local target = if couch.model:GetAttribute("Breathing") == false then 0 else 1
	couch.level += (target - couch.level) * (1 - math.exp(-3 * dt))
	local level = couch.level
	local breath = 0.5 - 0.5 * math.cos(TAU * now / COUCH.BreathSeconds)
	local pulse = heartbeat((now / COUCH.PulseSeconds) % 1)
	local squirmTime = now / COUCH.SquirmSeconds
	local amplitude = COUCH.BreathAmplitude
	if now >= couch.nextTwitchAt and #couch.bones > 0 then
		couch.nextTwitchAt = now + between(COUCH.TwitchInterval)
		local pick = couch.bones[rng:NextInteger(1, #couch.bones)]
		if pick.kind ~= "Base" and level > 0.5 then
			couch.twitchBone = pick
			couch.twitchStart = now
			couch.twitchDirection = Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0.3, 1), rng:NextNumber(-0.9, 0.2)).Unit
			if rng:NextNumber() < AUDIO.SquelchChance and (couch.part.Position - camera).Magnitude <= AUDIO.CouchRadius then
				playOnce(AUDIO.SquelchNames[rng:NextInteger(1, #AUDIO.SquelchNames)], couch.audio, AUDIO.CouchVolumeScale, AUDIO.SquelchSpeedRange)
			end
		end
	end
	for _, state in couch.bones do
		local wave = math.sin(TAU * now / COUCH.WaveSeconds - state.phase)
		local offset = Vector3.new(
			math.noise(state.seed, squirmTime, 0.5),
			math.noise(squirmTime, state.seed, 1.5),
			math.noise(2.5, state.seed, squirmTime)
		) * COUCH.SquirmAmplitude
		local rotation = CFrame.identity
		local kind = state.kind
		if kind == "Seat" then
			offset += Vector3.new(0, amplitude * breath + COUCH.WaveAmplitude * wave + COUCH.PulseAmplitude * pulse, -0.3 * amplitude * breath)
		elseif kind == "Back" then
			offset += Vector3.new(0, 0.3 * amplitude * breath, -(0.8 * amplitude * breath + 0.7 * COUCH.WaveAmplitude * wave + COUCH.PulseAmplitude * pulse))
		elseif kind == "Top" then
			offset += Vector3.new(0, 0.5 * amplitude * breath + 0.5 * COUCH.WaveAmplitude * wave, -0.4 * amplitude * breath)
		elseif kind == "Arm" then
			local curl = 0.5 + 0.5 * math.sin(TAU * now / COUCH.ArmSeconds + state.seed)
			offset += Vector3.new(state.side * 0.6 * amplitude * breath, 0.4 * amplitude * breath + COUCH.PulseAmplitude * pulse, 0)
			rotation = CFrame.Angles(0, 0, state.side * COUCH.ArmCurl * curl * level)
		else
			offset += Vector3.new(0, 0.2 * amplitude * breath + 0.5 * COUCH.PulseAmplitude * pulse, 0)
		end
		if couch.twitchBone == state then
			local u = (now - couch.twitchStart) / COUCH.TwitchSeconds
			if u >= 1 then
				couch.twitchBone = nil
			else
				offset += couch.twitchDirection * (COUCH.TwitchAmplitude * math.min(u * 10, 1) * (1 - u) * (1 - u))
			end
		end
		state.bone.Transform = CFrame.new(offset * level) * rotation
	end
	local near = (couch.part.Position - camera).Magnitude <= AUDIO.CouchRadius and level > 0.2
	if near and not couch.loop then
		couch.loop = startLoop(AUDIO.CouchName, couch.audio, AUDIO.CouchVolumeScale, AUDIO.CouchSpeed)
	elseif not near and couch.loop then
		stopLoop(couch.loop)
		couch.loop = nil
	end
	if near and now >= couch.nextSquelchAt then
		couch.nextSquelchAt = now + between(AUDIO.SquelchInterval)
		playOnce(AUDIO.SquelchNames[rng:NextInteger(1, #AUDIO.SquelchNames)], couch.audio, AUDIO.CouchVolumeScale, AUDIO.SquelchSpeedRange)
	end
end

local function updateLampBones(lamp: Lamp, now: number)
	local breath = 0.5 - 0.5 * math.cos(TAU * now / LAMP.BreathSeconds)
	local pulse = heartbeat((now / LAMP.PulseSeconds) % 1)
	local level = lamp.level
	for _, state in lamp.bones do
		local rest = state.rest
		local offset = Vector3.zero
		if state.kind == "Shade" then
			local radial = Vector3.new(rest.X, 0, rest.Z)
			radial = if radial.Magnitude > EPSILON then radial.Unit else Vector3.xAxis
			local angle = math.atan2(rest.Z, rest.X)
			local swell = 0.5 - 0.5 * math.cos(TAU * now / LAMP.BreathSeconds - angle * 0.5)
			offset = radial * LAMP.ShadeAmplitude * swell + Vector3.yAxis * (math.noise(state.seed, now * 0.4, 0) * 0.03)
		elseif state.kind == "ShadeTop" then
			offset = Vector3.yAxis * LAMP.TopAmplitude * breath
		elseif state.kind == "Base" then
			offset = Vector3.yAxis * LAMP.BaseAmplitude * pulse
		elseif state.kind == "Collar" then
			offset = Vector3.new(math.noise(state.seed, now * 0.3, 0), 0, math.noise(0, state.seed, now * 0.3)) * 0.05
		end
		state.bone.Transform = CFrame.new(offset * (0.4 + 0.6 * level))
	end
end

local function updateLampLight(lamp: Lamp, now: number, dt: number)
	local target = if lamp.model:GetAttribute("Lit") == false then 0 else 1
	lamp.level += (target - lamp.level) * (1 - math.exp(-6 * dt))
	if now >= lamp.dipUntil and rng:NextNumber() < LAMP.DipChancePerSecond * dt then
		lamp.dipUntil = now + between(LAMP.DipSeconds)
		lamp.dipLevel = math.clamp(LAMP.DipLevel * rng:NextNumber(0.5, 1.6), 0, 1)
	end
	local pulse = heartbeat((now / LAMP.PulseSeconds) % 1)
	local flicker = 1 + LAMP.Flicker * 2 * math.noise(now * LAMP.FlickerSpeed, lamp.seed, 0)
	local dip = if now < lamp.dipUntil then lamp.dipLevel else 1
	local factor = math.max(lamp.level * flicker * dip * (0.92 + 0.12 * pulse), 0)
	for _, entry in lamp.lights do
		entry.light.Brightness = entry.base * factor
	end
	if lamp.bulb then
		lamp.bulb.Color = Color3.fromRGB(26, 10, 6):Lerp(lamp.bulbColor, math.clamp(factor, 0, 1))
	end
	local appearance = lamp.appearance
	if appearance then
		appearance.EmissiveStrength = lamp.emissive * factor * (1 + LAMP.EmissivePulse * (pulse - 0.3))
	end
end

local function updateBroken(broken: Broken, now: number, camera: Vector3)
	if now >= broken.nextSparkAt then
		broken.nextSparkAt = now + between(BROKEN.SparkInterval)
		broken.sparkAt = now
		broken.staticUntil = now + rng:NextNumber(0.08, 0.2)
		if broken.sparks then
			broken.sparks:Emit(rng:NextInteger(BROKEN.SparkCount[1], BROKEN.SparkCount[2]))
		end
		local position = if broken.hole:IsA("Attachment") then broken.hole.WorldPosition elseif broken.hole:IsA("BasePart") then broken.hole.Position else camera
		if (position - camera).Magnitude <= AUDIO.StaticRadius then
			playOnce(AUDIO.SparkName, broken.hole, AUDIO.SparkVolumeScale, { 0.85, 1.25 })
		end
	end
	if now >= broken.nextStaticAt then
		broken.nextStaticAt = now + between(BROKEN.StaticInterval)
		broken.staticUntil = math.max(broken.staticUntil, now + between(BROKEN.StaticSeconds))
	end
	local spark = math.max(1 - (now - broken.sparkAt) / BROKEN.SparkLightSeconds, 0)
	if broken.sparkLight then
		broken.sparkLight.Brightness = BROKEN.SparkLight * spark
	end
	if broken.dying then
		local flicker = 1 + BROKEN.DyingFlicker * 2 * math.noise(now * 7, broken.seed, 0)
		local flare = if now < broken.staticUntil then 2 else 1
		broken.dying.Brightness = math.max(broken.dyingBase * flicker * flare, 0)
	end
	local static = broken.static
	if static then
		static.ImageTransparency = if now < broken.staticUntil then BROKEN.StaticTransparency else broken.staticBase
		if now >= broken.nextFrameAt then
			broken.nextFrameAt = now + 1 / SCREEN.Fps
			local index = rng:NextInteger(0, SCREEN.Grid * SCREEN.Grid - 1)
			static.ImageRectOffset = Vector2.new(index % SCREEN.Grid, index // SCREEN.Grid) * SCREEN.Frame
		end
	end
end

local function blinkCurve(u: number): number
	if u < 0 or u >= 1 then
		return 0
	end
	local close = EYES.BlinkClose
	local hold = EYES.BlinkHold
	if u < close then
		local s = u / close
		return s * s * (3 - 2 * s)
	end
	if u < close + hold then
		return 1
	end
	return (1 - (u - close - hold) / (1 - close - hold)) ^ EYES.BlinkOpenPower
end

local function startBlink(eye: Eye, now: number, full: boolean)
	eye.blinkStart = now
	eye.blinkDepth = if not full and rng:NextNumber() < EYES.PartialBlinkChance then between(EYES.PartialBlinkDepth) else 1
end

local function updateLids(eye: Eye, base: CFrame, look: Vector3, closed: number, now: number, dt: number, distance: number)
	local gaze = base:VectorToObjectSpace(look)
	local pitch = math.asin(math.clamp(gaze.Y, -1, 1))
	local widenTarget = math.clamp(1 - distance / LIDS.WidenDistance, 0, 1)
	eye.widen += (widenTarget - eye.widen) * (1 - math.exp(-LIDS.WidenSmoothing * dt))
	local open = 1 - closed
	local raise = math.rad(LIDS.UpperRaiseDegrees)
	local widen = math.rad(LIDS.WidenDegrees) * eye.widen
	local tremor = math.rad(LIDS.TremorDegrees) * math.noise(now * LIDS.TremorSpeed, eye.seed, 0.5)
	local upperGaze = math.clamp(-pitch * LIDS.UpperFollow, -raise, math.rad(LIDS.UpperDropDegrees))
	local upper = eye.upperClose * (eye.aperture + (1 - eye.aperture) * closed) + (upperGaze + tremor - widen) * open
	upper = math.clamp(upper, -raise - math.rad(LIDS.WidenDegrees), eye.upperClose)
	local lowerDrop = math.rad(LIDS.LowerDropDegrees)
	local lowerGaze = math.clamp(pitch * LIDS.LowerFollow, -lowerDrop, math.rad(LIDS.LowerRaiseDegrees))
	local lower = math.clamp(eye.lowerClose * closed ^ LIDS.LowerLag + lowerGaze * open, -lowerDrop, eye.lowerClose)
	if math.abs(upper - eye.lastUpper) < LIDS.Epsilon and math.abs(lower - eye.lastLower) < LIDS.Epsilon then
		return
	end
	eye.lastUpper = upper
	eye.lastLower = lower
	for _, entry in eye.lidBones do
		entry.bone.Transform = CFrame.Angles(if entry.upper then -upper * entry.fraction else lower * entry.fraction, 0, 0)
	end
end

local function eyeFrames(eye: Eye, room: Room, now: number, dt: number, stamp: number, camera: Vector3, parts: { BasePart }, frames: { CFrame })
	local base = eye.rest
	if eye.wall then
		local surface = surfaceBase(eye, stamp)
		if surface then
			base = surface * eye.drift
		end
	end
	local center = base.Position
	local normal = base.LookVector
	local desired = normal
	local toCamera = camera - center
	if toCamera.Magnitude > EPSILON then
		desired = toCamera.Unit
		local cone = math.rad(EYES.ConeDegrees)
		local dot = desired:Dot(normal)
		if dot < math.cos(cone) then
			local across = desired - normal * dot
			desired = if across.Magnitude > EPSILON then normal * math.cos(cone) + across.Unit * math.sin(cone) else normal
		end
	end
	local look = eye.look:Lerp(desired, 1 - math.exp(-EYES.Smoothing * dt))
	eye.look = if look.Magnitude > EPSILON then look.Unit else normal
	if now >= eye.nextSaccadeAt then
		eye.nextSaccadeAt = now + between(EYES.SaccadeInterval)
		eye.saccadeTarget = Vector2.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * EYES.SaccadeDegrees
	end
	eye.saccade = eye.saccade:Lerp(eye.saccadeTarget, 1 - math.exp(-35 * dt))
	local wave = room.waveStart
	if wave and not eye.waveDone and now >= wave + (center - room.waveOrigin).Magnitude / EYES.WaveSpeed then
		eye.waveDone = true
		startBlink(eye, now, true)
		eye.nextBlinkAt = now + between(EYES.BlinkInterval)
	end
	if now >= eye.nextBlinkAt then
		startBlink(eye, now, eye.doubleBlink)
		if not eye.doubleBlink and rng:NextNumber() < EYES.DoubleBlinkChance then
			eye.doubleBlink = true
			eye.nextBlinkAt = now + EYES.BlinkSeconds * 1.6
		else
			eye.doubleBlink = false
			eye.nextBlinkAt = now + between(EYES.BlinkInterval)
		end
	end
	local closed = blinkCurve((now - eye.blinkStart) / EYES.BlinkSeconds) * eye.blinkDepth
	local lookFrame = CFrame.lookAt(center, center + eye.look, base.UpVector) * CFrame.Angles(math.rad(eye.saccade.Y), math.rad(eye.saccade.X), 0)
	table.insert(parts, eye.ball)
	table.insert(frames, lookFrame * eye.correction)
	if eye.socket then
		table.insert(parts, eye.socket)
		table.insert(frames, base * eye.socketRest)
	end
	if eye.lids then
		table.insert(parts, eye.lids)
		table.insert(frames, base * eye.lidsRest)
		if eye.lashes then
			table.insert(parts, eye.lashes)
			table.insert(frames, base * eye.lashesRest)
		end
		updateLids(eye, base, lookFrame.LookVector, closed, now, dt, toCamera.Magnitude)
	else
		if eye.upper then
			table.insert(parts, eye.upper)
			table.insert(frames, base * CFrame.Angles(-math.rad(EYES.UpperLidDegrees) * closed, 0, 0) * eye.upperRest)
		end
		if eye.lower then
			table.insert(parts, eye.lower)
			table.insert(frames, base * CFrame.Angles(math.rad(EYES.LowerLidDegrees) * closed, 0, 0) * eye.lowerRest)
		end
	end
	if eye.glint then
		eye.glint.Brightness = eye.glintBase * (1 - closed)
	end
end

local function updateRoom(room: Room, now: number, dt: number, camera: Vector3)
	if (room.center - camera).Magnitude > SETTINGS.Radius then
		deactivateRoom(room)
		return
	end
	room.active = true
	if now >= room.nextBoneAt then
		local boneDt = math.min(now - room.lastBoneAt, 0.25)
		room.lastBoneAt = now
		room.nextBoneAt = now + 1 / SETTINGS.UpdateRate
		if room.couch then
			updateCouch(room.couch, now, boneDt, camera)
		end
		if room.lamp then
			updateLampBones(room.lamp, now)
		end
	end
	if room.lamp then
		updateLampLight(room.lamp, now, dt)
	end
	if room.broken then
		updateBroken(room.broken, now, camera)
	end
	if now >= room.nextWaveAt then
		room.nextWaveAt = now + between(EYES.WaveInterval)
		room.waveStart = now
		room.waveOrigin = camera
		for _, eye in room.eyes do
			eye.waveDone = false
		end
	end
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	local stamp = now
	for _, eye in room.eyes do
		if eye.ball.Parent then
			eyeFrames(eye, room, now, dt, stamp, camera, parts, frames)
		end
	end
	if room.waveStart and now > room.waveStart + 3 then
		room.waveStart = nil
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function resolveScreen(screen: Screen)
	if screen.glass and screen.glass.Parent then
		return
	end
	local glass = screen.model:FindFirstChild(SCREEN.GlassName)
	if not glass or not glass:IsA("BasePart") then
		screen.glass = nil
		return
	end
	local gui = glass:FindFirstChild(SCREEN.GuiName)
	if not gui or not gui:IsA("SurfaceGui") then
		return
	end
	screen.glass = glass
	screen.gui = gui
	local static = gui:FindFirstChild(SCREEN.StaticName)
	screen.static = if static and static:IsA("ImageLabel") then static else nil
	local roll = gui:FindFirstChild(SCREEN.RollName)
	screen.roll = if roll and roll:IsA("GuiObject") then roll else nil
	local light = glass:FindFirstChildOfClass("SurfaceLight")
	screen.light = light
	local bezelAnchor = glass:FindFirstChild("BezelLight")
	local bezel = if bezelAnchor then bezelAnchor:FindFirstChildOfClass("PointLight") else nil
	screen.bezel = bezel
	screen.audio = glass:FindFirstChild("ScreenAudio") or glass
	local guiBase = gui:GetAttribute("BaseBrightness")
	screen.guiBase = if type(guiBase) == "number" then guiBase else gui.Brightness
	local lightBase = if light then light:GetAttribute("BaseBrightness") else nil
	screen.lightBase = if type(lightBase) == "number" then lightBase elseif light then light.Brightness else 0
	local bezelBase = if bezel then bezel:GetAttribute("BaseBrightness") else nil
	screen.bezelBase = if type(bezelBase) == "number" then bezelBase elseif bezel then bezel.Brightness else 0
	screen.staticBase = if screen.static then screen.static.ImageTransparency else 0.35
end

local function bindScreen(model: Instance)
	if not model:IsA("Model") or screens[model] then
		return
	end
	local screen: Screen = {
		model = model,
		glass = nil,
		gui = nil,
		static = nil,
		roll = nil,
		light = nil,
		bezel = nil,
		audio = nil,
		guiBase = 0,
		lightBase = 0,
		bezelBase = 0,
		staticBase = 0.35,
		nextFrameAt = 0,
		rollStart = os.clock(),
		rollSeconds = between(SCREEN.RollSeconds),
		dropUntil = 0,
		surgeAt = -math.huge,
		loop = nil,
		seed = rng:NextNumber(0, 1000),
	}
	screens[model] = screen
	resolveScreen(screen)
end

local function unbindScreen(model: Instance)
	local screen = screens[model :: Model]
	if not screen then
		return
	end
	screens[model :: Model] = nil
	stopLoop(screen.loop, true)
end

local function updateScreen(screen: Screen, now: number, dt: number, camera: Vector3)
	resolveScreen(screen)
	local glass = screen.glass
	local gui = screen.gui
	if not glass or not gui then
		return
	end
	local distance = (glass.Position - camera).Magnitude
	local hearing = distance <= AUDIO.StaticRadius
	if hearing and not screen.loop and screen.audio then
		screen.loop = startLoop(AUDIO.StaticName, screen.audio, AUDIO.StaticVolumeScale, 1)
	elseif not hearing and screen.loop then
		stopLoop(screen.loop)
		screen.loop = nil
	end
	if distance > SCREEN.Radius then
		return
	end
	local static = screen.static
	if static and now >= screen.nextFrameAt then
		screen.nextFrameAt = now + 1 / SCREEN.Fps
		local index = rng:NextInteger(0, SCREEN.Grid * SCREEN.Grid - 1)
		static.ImageRectOffset = Vector2.new(index % SCREEN.Grid, index // SCREEN.Grid) * SCREEN.Frame
	end
	local roll = screen.roll
	if roll then
		local u = (now - screen.rollStart) / screen.rollSeconds
		if u >= 1 then
			screen.rollStart = now
			screen.rollSeconds = between(SCREEN.RollSeconds)
			u = 0
		end
		local height = roll.Size.Y.Scale
		roll.Position = UDim2.fromScale(roll.Position.X.Scale, -height + (1 + height) * u)
	end
	if now >= screen.dropUntil and rng:NextNumber() < SCREEN.DropChancePerSecond * dt then
		screen.dropUntil = now + between(SCREEN.DropSeconds)
	end
	local surge = math.max(1 - (now - screen.surgeAt) / SCREEN.SurgeSeconds, 0)
	local flicker = 1 + SCREEN.Flicker * 2 * math.noise(now * SCREEN.FlickerSpeed, screen.seed, 0)
	local drop = if now < screen.dropUntil then SCREEN.DropLevel else 1
	local factor = math.max(flicker * drop * (1 + (SCREEN.SurgeBrightness - 1) * surge), 0)
	gui.Brightness = screen.guiBase * factor
	if screen.light then
		screen.light.Brightness = screen.lightBase * factor
	end
	if screen.bezel then
		screen.bezel.Brightness = screen.bezelBase * factor
	end
	if static then
		static.ImageTransparency = screen.staticBase * (1 - 0.7 * surge)
	end
end

local function restoreScreen(screen: Screen)
	if screen.gui then
		screen.gui.Brightness = screen.guiBase
	end
	if screen.light then
		screen.light.Brightness = screen.lightBase
	end
	if screen.bezel then
		screen.bezel.Brightness = screen.bezelBase
	end
	if screen.static then
		screen.static.ImageTransparency = screen.staticBase
	end
	stopLoop(screen.loop, true)
	screen.loop = nil
end

local function surgeNear(position: Vector3)
	local best: Screen? = nil
	local bestDistance = SCREEN.SurgeRadius
	for _, screen in screens do
		resolveScreen(screen)
		local glass = screen.glass
		if glass then
			local distance = (glass.Position - position).Magnitude
			if distance < bestDistance then
				best = screen
				bestDistance = distance
			end
		end
	end
	if not best then
		return
	end
	best.surgeAt = os.clock()
	local camera = cameraPosition()
	local parent = best.audio or best.glass
	if parent and camera and ((best.glass :: BasePart).Position - camera).Magnitude <= AUDIO.StaticRadius * 1.5 then
		playOnce(AUDIO.BurstName, parent, AUDIO.BurstVolumeScale, { 0.9, 1.1 })
		playOnce(AUDIO.WhooshName, parent, AUDIO.WhooshVolumeScale, { 1.1, 1.3 })
	end
end

local function floorBelow(position: Vector3, character: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return Workspace:Raycast(position, -Vector3.yAxis * FLOOR_PROBE, params) ~= nil
end

local function finishTransit(current: Transit)
	if current.done then
		return
	end
	current.done = true
	if transit == current then
		transit = nil
	end
	if current.anchored and current.root.Parent then
		current.root.Anchored = false
	end
	current.gui:Destroy()
	if current.blur then
		current.blur:Destroy()
	end
end

local function fadeOut(current: Transit)
	if current.done then
		return
	end
	local info = TweenInfo.new(TRANSIT.OutSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(current.backdrop, info, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(current.static, info, { ImageTransparency = 1 }):Play()
	TweenService:Create(current.roll, info, { BackgroundTransparency = 1 }):Play()
	local camera = Workspace.CurrentCamera
	if camera and OVERLAY.Blur > 0 then
		local blur = Instance.new("BlurEffect")
		blur.Name = BLUR_NAME
		blur.Size = OVERLAY.Blur
		blur.Parent = camera
		current.blur = blur
		TweenService:Create(blur, info, { Size = 0 }):Play()
	end
	task.delay(TRANSIT.OutSeconds, finishTransit, current)
end

local function release(current: Transit, arrive: boolean)
	if current.released or current.done then
		return
	end
	current.released = true
	local character = current.character
	local root = current.root
	local target = character:GetAttribute(SETTINGS.ArrivalAttribute)
	if arrive and typeof(target) == "CFrame" and root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(target)
		FirstPersonCameraController.snap()
		local deadline = os.clock() + TRANSIT.StreamWait
		while not current.done and os.clock() < deadline and not floorBelow(target.Position, character) do
			task.wait(0.05)
			if root.Parent then
				character:PivotTo(target)
			end
		end
	end
	if current.done then
		return
	end
	if current.anchored and root.Parent then
		root.Anchored = false
		current.anchored = false
	end
	task.wait(TRANSIT.HoldSeconds)
	fadeOut(current)
end

local function stepOverlay(current: Transit, now: number)
	if current.done or now < current.nextFrameAt then
		return
	end
	current.nextFrameAt = now + 1 / OVERLAY.StaticFps
	local index = rng:NextInteger(0, SCREEN.Grid * SCREEN.Grid - 1)
	current.static.ImageRectOffset = Vector2.new(index % SCREEN.Grid, index // SCREEN.Grid) * SCREEN.Frame
	local u = ((now - current.started) / OVERLAY.RollSeconds) % 1
	current.roll.Position = UDim2.fromScale(0, -0.15 + 1.3 * u)
end

local function beginTransit(character: Model)
	local player = Players.LocalPlayer
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = if humanoid then humanoid.RootPart else nil
	if not root or transit then
		return
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = OVERLAY.GuiName
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = OVERLAY.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = OVERLAY.Background
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui
	local static = Instance.new("ImageLabel")
	static.Name = "Static"
	static.Size = UDim2.fromScale(1, 1)
	static.BackgroundTransparency = 1
	static.Image = OVERLAY.StaticImage
	static.ImageRectSize = Vector2.new(SCREEN.Frame, SCREEN.Frame)
	static.ImageColor3 = OVERLAY.StaticColor
	static.ImageTransparency = 1
	static.ScaleType = Enum.ScaleType.Stretch
	static.ZIndex = 2
	static.Parent = gui
	local roll = Instance.new("Frame")
	roll.Name = "Roll"
	roll.Size = UDim2.fromScale(1, 0.12)
	roll.BackgroundColor3 = OVERLAY.RollColor
	roll.BackgroundTransparency = 1
	roll.BorderSizePixel = 0
	roll.ZIndex = 3
	roll.Parent = gui
	gui.Parent = playerGui
	local current: Transit = {
		character = character,
		root = root,
		gui = gui,
		backdrop = backdrop,
		static = static,
		roll = roll,
		blur = nil,
		started = os.clock(),
		nextFrameAt = 0,
		anchored = false,
		released = false,
		done = false,
	}
	transit = current
	if not root.Anchored then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		current.anchored = true
	end
	local info = TweenInfo.new(TRANSIT.InSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(backdrop, TweenInfo.new(TRANSIT.InSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(static, info, { ImageTransparency = OVERLAY.StaticTransparency }):Play()
	TweenService:Create(roll, info, { BackgroundTransparency = OVERLAY.RollTransparency }):Play()
	FirstPersonCameraController.shake(OVERLAY.ShakeDegrees, TRANSIT.InSeconds)
	playOnce(AUDIO.BurstName, SoundService, AUDIO.BurstVolumeScale * 0.6, { 0.95, 1.05 })
	playOnce(AUDIO.WhooshName, SoundService, AUDIO.WhooshVolumeScale, { 1.1, 1.25 })
	task.delay(TRANSIT.ConfirmSeconds, function()
		if transit == current and not current.released then
			task.spawn(release, current, false)
		end
	end)
end

local function onTransitChanged(character: Model)
	local value = character:GetAttribute(SETTINGS.TransitAttribute)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = if humanoid then humanoid.RootPart else nil
	local isLocal = character == Players.LocalPlayer.Character
	if value ~= nil then
		if root then
			surgeNear(root.Position)
		end
		if isLocal then
			beginTransit(character)
		end
		return
	end
	local target = character:GetAttribute(SETTINGS.ArrivalAttribute)
	if typeof(target) == "CFrame" then
		task.delay(0.1, surgeNear, target.Position)
	end
	local current = transit
	if isLocal and current and current.character == character then
		task.spawn(release, current, true)
	end
end

local function watchCharacter(character: Model)
	if characterConnections[character] then
		return
	end
	characterConnections[character] = character:GetAttributeChangedSignal(SETTINGS.TransitAttribute):Connect(function()
		onTransitChanged(character)
	end)
end

local function unwatchCharacter(character: Model)
	local connection = characterConnections[character]
	if connection then
		connection:Disconnect()
		characterConnections[character] = nil
	end
	local current = transit
	if current and current.character == character then
		finishTransit(current)
	end
end

local function watchPlayer(player: Player)
	if player.Character then
		watchCharacter(player.Character)
	end
	table.insert(connections, player.CharacterAdded:Connect(watchCharacter))
	table.insert(connections, player.CharacterRemoving:Connect(unwatchCharacter))
end

local function step(dt: number)
	local camera = cameraPosition()
	if not camera then
		return
	end
	local now = os.clock()
	for _, room in rooms do
		if room.model.Parent then
			updateRoom(room, now, dt, camera)
		end
	end
	for _, screen in screens do
		if screen.model.Parent then
			updateScreen(screen, now, dt, camera)
		end
	end
	local current = transit
	if current then
		stepOverlay(current, now)
	end
end

local function watchTag(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(added))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(removed))
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(added, instance)
	end
end

local function onRoomAdded(instance: Instance)
	if instance:IsA("Model") and instance:IsDescendantOf(Workspace) then
		bindRoom(instance)
	end
end

local function onRoomRemoved(instance: Instance)
	if instance:IsA("Model") then
		unbindRoom(instance)
	end
end

local function onScreenAdded(instance: Instance)
	if instance:IsDescendantOf(Workspace) then
		bindScreen(instance)
	end
end

function SaferoomController.isInside(): boolean
	return Players.LocalPlayer:GetAttribute(SETTINGS.Attribute) == true
end

function SaferoomController.start()
	if isStarted then
		return
	end
	isStarted = true
	watchTag(SETTINGS.Tag, onRoomAdded, onRoomRemoved)
	watchTag(SETTINGS.ScreenTag, onScreenAdded, unbindScreen)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(connections, RunService.Heartbeat:Connect(step))
end

function SaferoomController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for character in characterConnections do
		characterConnections[character]:Disconnect()
	end
	table.clear(characterConnections)
	for model, room in rooms do
		deactivateRoom(room)
		unbindRoom(model)
	end
	table.clear(rooms)
	for _, screen in screens do
		restoreScreen(screen)
	end
	table.clear(screens)
	local current = transit
	if current then
		finishTransit(current)
	end
end

return SaferoomController
