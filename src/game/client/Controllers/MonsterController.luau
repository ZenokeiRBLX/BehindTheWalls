local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules")
local Config = require(Modules:WaitForChild("Config"))
local MonsterPath = require(Modules:WaitForChild("MonsterPath"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))
local ClientModules = script.Parent.Parent.Parent:WaitForChild("Modules")
local MonsterSkin = require(ClientModules:WaitForChild("MonsterSkin"))
local MonsterJumpscare = require(ClientModules:WaitForChild("MonsterJumpscare"))

local MonsterController = {}

local SETTINGS = Config.Monsters
local GLITCH = SETTINGS.Glitch
local MUSIC = SETTINGS.Music
local ANIMATION_BIND = "MonsterAnimation"
local JUMPSCARE = SETTINGS.Jumpscare
local EFFECT_FOLDER = "MonsterWarpEffects"
local GRADE_NAME = "MonsterGlitchGrade"
local HIDDEN = "Hidden"
local EMERGING = "Emerging"
local ENTERING = "Entering"
local NOTICING = "Noticing"
local CHASING = "Chasing"
local SEARCHING = "Searching"
local ROAMING = "Roaming"
local RETREATING = "Retreating"
local ATTACKING = "Attacking"
local CAUGHT = "Caught"
local CLIMBING = "Climbing"
local DROPPING = "Dropping"
local VANISHED = "Vanished"
local LURKING = "Lurking"
local TV_KIND = "Tv"
local EMERGE_MODE = "Emerge"
local ENTER_MODE = "Enter"
local LURK_MODE = "Lurk"
local GRAB_MODE = "Grab"
local CATCH_WAIT = 0.3
local BREACH_STEP = 0.04
local SOUND_LIFETIME = 10
local TELEPORT_DISTANCE = 6
local ANIMATE_RANGE = 260
local TAP_RANGE = 90
local TAP_SPACING = 0.05
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local CALL_SLOT_PRIME = 7919
local CALL_HASH_MODULUS = 1000003
local EPSILON = 0.001
local UP_MESH = Vector3.zAxis
local FORWARD_MESH = Vector3.yAxis
local SPINE_CHAIN = { "Spine2", "Spine1", "Pelvis" }
local SHOULDER_FOLLOW = 0.3

local ARM_LAYOUT = {
	{ prefix = "UpR", side = 1, upper = true, group = 1 },
	{ prefix = "UpL", side = -1, upper = true, group = 2 },
	{ prefix = "BottomR", side = 1, upper = false, group = 2 },
	{ prefix = "BottomL", side = -1, upper = false, group = 1 },
}

type Pose = {
	look: number,
	rear: number,
	flare: number,
	reach: number,
	curl: number,
	jaw: number,
	scan: number,
	tilt: number,
	spider: number,
	low: number,
}

local POSES: { [string]: Pose } = {
	Hidden = { look = 0, rear = 0, flare = 0, reach = 0, curl = 0.3, jaw = 0.05, scan = 0.3, tilt = 1, spider = 0, low = 0 },
	Emerging = { look = 1, rear = 0.35, flare = 0.25, reach = 0, curl = 0.2, jaw = 0.85, scan = 0, tilt = 0.6, spider = 0, low = 0 },
	Roaming = { look = 0.65, rear = 0, flare = 0, reach = 0, curl = 0.3, jaw = 0.15, scan = 0.8, tilt = 1, spider = 0.15, low = 0 },
	Searching = { look = 0.5, rear = 0.1, flare = 0.05, reach = 0, curl = 0.4, jaw = 0.3, scan = 1, tilt = 1, spider = 0.25, low = 0.15 },
	Noticing = { look = 1, rear = 1, flare = 0.85, reach = 0, curl = 0.05, jaw = 1, scan = 0, tilt = 0.4, spider = 0, low = 0 },
	Chasing = { look = 1, rear = 0.15, flare = 0, reach = 0, curl = 0.6, jaw = 0.65, scan = 0, tilt = 0.3, spider = 0, low = 0.25 },
	Attacking = { look = 1, rear = 0.6, flare = 0, reach = 1, curl = 0.9, jaw = 1, scan = 0, tilt = 0.2, spider = 0, low = 0 },
	Caught = { look = 1, rear = 0.8, flare = 0, reach = 1, curl = 1, jaw = 1, scan = 0, tilt = 0.5, spider = 0, low = 0 },
	Retreating = { look = 0.3, rear = 0, flare = 0, reach = 0, curl = 0.3, jaw = 0.2, scan = 0.3, tilt = 1, spider = 0, low = 0 },
	Entering = { look = 0.5, rear = 0.2, flare = 0.2, reach = 0, curl = 0.1, jaw = 0.7, scan = 0, tilt = 0.6, spider = 0, low = 0 },
	Climbing = { look = 0.7, rear = 0.1, flare = 0, reach = 0, curl = 0.35, jaw = 0.25, scan = 0.6, tilt = 1, spider = 0.45, low = 0.2 },
	Dropping = { look = 1, rear = 0.3, flare = 0.4, reach = 0, curl = 0.2, jaw = 0.8, scan = 0, tilt = 0.4, spider = 0, low = 0 },
	Lurking = { look = 1, rear = 0, flare = 0, reach = 0, curl = 1, jaw = 0.35, scan = 0, tilt = 0.5, spider = 0, low = 0 },
	Flanking = { look = 0.45, rear = 0, flare = 0, reach = 0, curl = 0.55, jaw = 0.1, scan = 0.35, tilt = 0.5, spider = 1, low = 0.7 },
	Ambushing = { look = 1, rear = 0, flare = 0, reach = 0, curl = 0.85, jaw = 0.05, scan = 0, tilt = 1.5, spider = 0.8, low = 1 },
}

type BoneInfo = {
	bone: Bone,
	name: string,
	parent: string?,
	rest: CFrame,
	bind: CFrame,
}

type Arm = {
	side: number,
	upper: boolean,
	group: number,
	arm1: BoneInfo,
	arm2: BoneInfo,
	arm3: BoneInfo,
	hand: BoneInfo,
	upperLength: number,
	foreLength: number,
	plant: Vector3?,
	stepping: boolean,
	stepFrom: Vector3,
	stepTo: Vector3,
	stepStart: number,
	stepDuration: number,
	clench: number,
}

type CallPlan = {
	at: number,
	chance: number,
	pick: number,
	speed: number,
	pool: string?,
}

type Call = {
	sound: Sound,
	equalizer: EqualizerSoundEffect,
	reverb: ReverbSoundEffect,
	priority: number,
	blocked: boolean,
	occlusion: number,
	nextProbe: number,
}

type WarpEvent = {
	time: number,
	fire: () -> (),
}

type Warp = {
	mode: string,
	emerging: boolean,
	glass: Vector3,
	normal: Vector3,
	right: Vector3,
	halfWidth: number,
	halfHeight: number,
	tv: Model?,
	tvPivot: CFrame?,
	part: BasePart,
	sparks: ParticleEmitter,
	bits: ParticleEmitter,
	smoke: ParticleEmitter,
	glow: PointLight,
	started: number,
	events: { WarpEvent }?,
	breach: number,
	shakeUntil: number,
}

type View = {
	model: Model,
	mesh: MeshPart,
	root: BasePart,
	settings: any,
	bones: { [string]: BoneInfo },
	order: { BoneInfo },
	frames: { [string]: CFrame },
	anchorName: string,
	anchor: Vector3,
	spine: { BoneInfo },
	spineLengths: { number },
	rope: { Vector3 },
	arms: { Arm },
	armByBone: { [string]: Arm },
	limbs: { [string]: Arm },
	faceLocal: Vector3,
	lights: { Light },
	seed: number,
	state: string,
	stateTime: number,
	pose: Pose,
	velocity: Vector3,
	speed: number,
	moving: number,
	phase: number,
	lastAnchor: Vector3?,
	headYaw: number,
	headPitch: number,
	twitch: CFrame,
	twitchUntil: number,
	nextTwitch: number,
	gaitRoll: number,
	gaitHeave: number,
	impact: number,
	impactLevel: number,
	idleTilt: number,
	idleTiltGoal: number,
	idleTiltUntil: number,
	nextIdleTilt: number,
	stealth: number,
	lastTap: number,
	path: MonsterPath.Path?,
	pathPending: boolean,
	warp: Warp?,
	breath: Sound?,
	crawl: Sound?,
	nextVoiceAt: number,
	call: Call?,
	callSeed: number,
	callSlot: number,
	callPlan: CallPlan?,
	noticePlan: CallPlan?,
	lastCall: { [string]: number },
	hidden: boolean,
	trickHideAt: number?,
	trickBlocked: boolean,
	revealHoldUntil: number?,
	skin: MonsterSkin.Skin?,
	act: MonsterJumpscare.Act?,
	headLead: number,
	crownLocal: Vector3,
	connections: { RBXScriptConnection },
}

type Glitch = {
	gui: ScreenGui,
	static: ImageLabel,
	vignette: Frame,
	grade: ColorCorrectionEffect?,
	glitchSound: Sound?,
	heartbeat: Sound?,
	intensity: number,
	nextFrameAt: number,
}

type Music = {
	chase: Sound?,
	chaseLayer: Sound?,
	tension: Sound?,
	chaseLevel: number,
	chaseLayerLevel: number,
	tensionLevel: number,
	chaseHoldUntil: number,
	lastStinger: number,
	duck: number,
	duckUntil: number,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local views: { [Model]: View } = {}
local glitch: Glitch? = nil
local music: Music = {
	chase = nil,
	chaseLayer = nil,
	tension = nil,
	chaseLevel = 0,
	chaseLayerLevel = 0,
	tensionLevel = 0,
	chaseHoldUntil = 0,
	lastStinger = -math.huge,
	duck = 1,
	duckUntil = 0,
}
local jumpscareView: View? = nil
local catchPendingUntil: number? = nil
local rng = Random.new()
local warnedSounds: { [string]: boolean } = {}
local occlusionParams = RaycastParams.new()
occlusionParams.FilterType = Enum.RaycastFilterType.Exclude
occlusionParams.RespectCanCollide = true
occlusionParams.IgnoreWater = true

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function smoothstep(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function between(values: { number }): number
	return rng:NextNumber(values[1], values[2])
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function approach(current: number, goal: number, step: number): number
	if current < goal then
		return math.min(current + step, goal)
	end
	return math.max(current - step, goal)
end

local function minRotation(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	local sine = axis.Magnitude
	local cosine = from:Dot(to)
	if sine < 1e-5 then
		if cosine > 0 then
			return CFrame.identity
		end
		local perpendicular = if math.abs(from.X) < 0.9 then Vector3.new(1, 0, 0):Cross(from).Unit else Vector3.new(0, 1, 0):Cross(from).Unit
		return CFrame.fromAxisAngle(perpendicular, math.pi)
	end
	return CFrame.fromAxisAngle(axis / sine, math.atan2(sine, cosine))
end

local function rotateAbout(point: Vector3, rotation: CFrame): CFrame
	return CFrame.new(point) * rotation * CFrame.new(-point)
end

local function conjugate(info: BoneInfo, rotation: CFrame): CFrame
	local bind = info.bind.Rotation
	return bind:Inverse() * rotation * bind
end

local function solveTwoBone(shoulder: Vector3, target: Vector3, upper: number, fore: number, pole: Vector3): (Vector3, Vector3)
	local toTarget = target - shoulder
	local distance = math.clamp(toTarget.Magnitude, math.abs(upper - fore) + 0.001, upper + fore - 0.001)
	local direction = if toTarget.Magnitude > EPSILON then toTarget.Unit else -UP_MESH
	local along = (upper * upper - fore * fore + distance * distance) / (2 * distance)
	local height = math.sqrt(math.max(upper * upper - along * along, 0))
	local bend = pole - direction * pole:Dot(direction)
	bend = if bend.Magnitude > EPSILON then bend.Unit else UP_MESH
	return shoulder + direction * along + bend * height, shoulder + direction * distance
end

local function findSound(name: string): Sound?
	local sound = SoundService:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		return sound
	end
	if not warnedSounds[name] then
		warnedSounds[name] = true
		warn("MonsterController: SoundService." .. name .. " not found")
	end
	return nil
end

local function playSound(template: Sound, parent: Instance, volumeScale: number?, speedRange: { number }?): Sound
	local sound = template:Clone()
	sound.Looped = false
	sound.Volume = template.Volume * (volumeScale or 1)
	if speedRange then
		sound.PlaybackSpeed = template.PlaybackSpeed * between(speedRange)
	end
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, SOUND_LIFETIME)
	return sound
end

local function playAt(name: string, parent: Instance, volumeScale: number?, speedRange: { number }?): Sound?
	local template = findSound(name)
	if template then
		return playSound(template, parent, volumeScale, speedRange)
	end
	return nil
end

local function pointAttachment(position: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = Workspace.Terrain
	Debris:AddItem(attachment, SOUND_LIFETIME)
	return attachment
end

local function playAtPoint(name: string, position: Vector3, volumeScale: number?, speedRange: { number }?): Sound?
	return playAt(name, pointAttachment(position), volumeScale, speedRange)
end

local function duckMusic(sound: Sound?, position: Vector3)
	local camera = Workspace.CurrentCamera
	local duck = MUSIC.Duck
	if not sound or not camera or (camera.CFrame.Position - position).Magnitude > duck.Range then
		return
	end
	local seconds = if sound.TimeLength > 0 then sound.TimeLength / math.max(sound.PlaybackSpeed, 0.05) else duck.MinSeconds
	music.duckUntil = math.max(music.duckUntil, os.clock() + math.clamp(seconds, duck.MinSeconds, duck.MaxSeconds))
end

local function folderSounds(name: string): { Sound }
	local sounds: { Sound } = {}
	local folder = SoundService:FindFirstChild(name)
	if not folder then
		if not warnedSounds[name] then
			warnedSounds[name] = true
			warn("MonsterController: SoundService." .. name .. " not found")
		end
		return sounds
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Sound") then
			table.insert(sounds, child)
		end
	end
	table.sort(sounds, function(a, b)
		return a.Name < b.Name
	end)
	return sounds
end

local function playFromFolder(name: string, position: Vector3, volumeScale: number, speedRange: { number })
	local sounds = folderSounds(name)
	if #sounds > 0 then
		playSound(sounds[rng:NextInteger(1, #sounds)], pointAttachment(position), volumeScale, speedRange)
	end
end

local function effectFolder(): Instance
	local folder = Workspace:FindFirstChild(EFFECT_FOLDER)
	if folder then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = EFFECT_FOLDER
	created.Parent = Workspace
	return created
end

local function localCharacterRoot(): BasePart?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function headOf(player: Player?): Vector3?
	local character = if player then player.Character else nil
	local head = if character then character:FindFirstChild("Head") else nil
	return if head and head:IsA("BasePart") then head.Position else nil
end

local function targetPlayer(view: View): Player?
	local id = view.model:GetAttribute(SETTINGS.TargetAttribute)
	return if type(id) == "number" and id > 0 then Players:GetPlayerByUserId(id) else nil
end

local function watchPoint(view: View): Vector3?
	local target = headOf(targetPlayer(view))
	if target then
		return target
	end
	local range = view.settings.Animation.LookRange
	local origin = view.mesh.Position
	local forward = view.mesh.CFrame:VectorToWorldSpace(FORWARD_MESH)
	local best: Vector3? = nil
	local bestDistance = range
	for _, player in Players:GetPlayers() do
		local head = headOf(player)
		if head then
			local offset = head - origin
			local distance = offset.Magnitude
			if distance < bestDistance and distance > EPSILON and offset.Unit:Dot(forward) > -0.2 then
				best = head
				bestDistance = distance
			end
		end
	end
	return best
end

local function caughtAtTv(view: View): boolean
	return view.state == CAUGHT and view.model:GetAttribute(JUMPSCARE.KindAttribute) == TV_KIND
end

local function warping(view: View): boolean
	return view.state == EMERGING or view.state == ENTERING or view.state == LURKING or caughtAtTv(view)
end

local function callSeed(key: string): number
	local seed = 0
	for index = 1, #key do
		seed = (seed * 31 + string.byte(key, index)) % CALL_HASH_MODULUS
	end
	return seed
end

local function callBlocked(view: View, eye: Vector3): boolean
	occlusionParams.FilterDescendantsInstances = { view.model, Players.LocalPlayer.Character :: Instance }
	return Workspace:Raycast(eye, view.mesh.Position - eye, occlusionParams) ~= nil
end

local function tuneCall(view: View, call: Call, dt: number, now: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local calls = view.settings.Calls
	local eye = camera.CFrame.Position
	if now >= call.nextProbe then
		call.nextProbe = now + calls.OcclusionSeconds
		call.blocked = callBlocked(view, eye)
	end
	local blocked = if call.blocked then 1 else 0
	call.occlusion += (blocked - call.occlusion) * (if dt > 0 then 1 - math.exp(-calls.OcclusionSmoothing * dt) else 1)
	local range = calls.Distance
	local far = math.clamp(((view.mesh.Position - eye).Magnitude - range.Near) / math.max(range.Far - range.Near, EPSILON), 0, 1)
	local inside = if view.hidden then 1 else 0
	local muffle = calls.Muffle
	local occluded = calls.Occluded
	local hidden = calls.Hidden
	local equalizer = call.equalizer
	equalizer.HighGain = muffle.High * far + occluded.High * call.occlusion + hidden.High * inside
	equalizer.MidGain = muffle.Mid * far + occluded.Mid * call.occlusion + hidden.Mid * inside
	equalizer.LowGain = muffle.Low * far + occluded.Low * call.occlusion + hidden.Low * inside
	local reverb = calls.Reverb
	call.reverb.WetLevel = lerp(reverb.NearWet, reverb.FarWet, far)
	call.reverb.DryLevel = lerp(reverb.NearDry, reverb.FarDry, far)
end

local function fadeCall(call: Call, seconds: number)
	local sound = call.sound
	TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
	Debris:AddItem(sound, seconds + 0.1)
end

local function playCall(view: View, poolName: string, plan: CallPlan)
	local calls = view.settings.Calls
	local pool = calls.Pools[poolName]
	local sounds = folderSounds(pool.Folder)
	if #sounds == 0 then
		return
	end
	local index = math.min(math.floor(plan.pick * #sounds) + 1, #sounds)
	if index == view.lastCall[poolName] then
		index = index % #sounds + 1
	end
	view.lastCall[poolName] = index
	local template = sounds[index]
	local sound = template:Clone()
	sound.Looped = false
	sound.PlaybackSpeed = template.PlaybackSpeed * lerp(pool.SpeedRange[1], pool.SpeedRange[2], plan.speed)
	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.Priority = 1
	equalizer.Parent = sound
	local settings = calls.Reverb
	local reverb = Instance.new("ReverbSoundEffect")
	reverb.Priority = 0
	reverb.DecayTime = settings.DecaySeconds
	reverb.Density = settings.Density
	reverb.Diffusion = settings.Diffusion
	reverb.Parent = sound
	local call: Call = {
		sound = sound,
		equalizer = equalizer,
		reverb = reverb,
		priority = pool.Priority,
		blocked = false,
		occlusion = 0,
		nextProbe = 0,
	}
	tuneCall(view, call, 0, os.clock())
	sound.Parent = view.mesh
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, calls.MaxSeconds)
	if pool.Duck then
		duckMusic(sound, view.mesh.Position)
	end
	view.call = call
end

local function fireCall(view: View, plan: CallPlan, clock: number)
	local calls = view.settings.Calls
	if clock - plan.at > calls.LateSeconds or warping(view) then
		return
	end
	local poolName = plan.pool
	if not poolName then
		local entry = calls.States[view.state]
		if not entry or plan.chance >= entry.Chance then
			return
		end
		poolName = entry.Pool
	end
	local current = view.call
	if current and current.sound.Parent then
		if calls.Pools[poolName].Priority <= current.priority then
			return
		end
		fadeCall(current, calls.FadeSeconds)
	end
	playCall(view, poolName :: string, plan)
end

local function planNoticeCall(view: View)
	local calls = view.settings.Calls
	if not calls then
		return
	end
	local roll = Random.new(math.floor(view.stateTime * 1000))
	view.noticePlan = {
		at = view.stateTime + calls.NoticeDelay,
		chance = 0,
		pick = roll:NextNumber(),
		speed = roll:NextNumber(),
		pool = calls.NoticePool,
	}
end

local function updateCalls(view: View, dt: number, now: number)
	local calls = view.settings.Calls
	if not calls then
		return
	end
	local current = view.call
	if current then
		if current.sound.Parent then
			tuneCall(view, current, dt, now)
		else
			view.call = nil
		end
	end
	local clock = serverNow()
	local slot = math.floor(clock / calls.SlotSeconds)
	if slot ~= view.callSlot then
		view.callSlot = slot
		local roll = Random.new(slot * CALL_SLOT_PRIME + view.callSeed)
		view.callPlan = {
			at = slot * calls.SlotSeconds + roll:NextNumber(0, calls.SlotSeconds * calls.Spread),
			chance = roll:NextNumber(),
			pick = roll:NextNumber(),
			speed = roll:NextNumber(),
			pool = nil,
		}
	end
	local notice = view.noticePlan
	if notice and clock >= notice.at then
		view.noticePlan = nil
		fireCall(view, notice, clock)
	end
	local plan = view.callPlan
	if plan and clock >= plan.at then
		view.callPlan = nil
		fireCall(view, plan, clock)
	end
end

local function stopCall(view: View)
	local call = view.call
	if call then
		view.call = nil
		call.sound:Destroy()
	end
end

local function resetBody(view: View)
	local meshCFrame = view.mesh.CFrame
	for index, info in view.spine do
		view.rope[index] = meshCFrame * info.bind.Position
	end
	for _, arm in view.arms do
		arm.plant = nil
		arm.stepping = false
	end
	view.velocity = Vector3.zero
	view.lastAnchor = nil
end

local function updateMotion(view: View, dt: number)
	local animation = view.settings.Animation
	local anchorWorld = view.mesh.CFrame * view.anchor
	local last = view.lastAnchor
	if view.act then
		view.velocity = Vector3.zero
	elseif last then
		local delta = anchorWorld - last
		if delta.Magnitude > TELEPORT_DISTANCE then
			resetBody(view)
		else
			local sample = delta / math.max(dt, 1 / 240)
			view.velocity = view.velocity:Lerp(sample, 1 - math.exp(-8 * dt))
		end
	end
	view.lastAnchor = anchorWorld
	view.speed = view.velocity.Magnitude
	local alpha = 1 - math.exp(-animation.Smoothing * dt)
	view.moving += (math.clamp(view.speed / view.settings.Speeds.Chase, 0, 1) - view.moving) * alpha
	view.phase += dt * animation.Undulation.Speed * (1 + view.speed * 0.25)
end

local function updateRope(view: View, meshCFrame: CFrame, dt: number)
	local animation = view.settings.Animation
	local maxBend = math.rad(animation.MaxBendDegrees)
	local settle = 1 - math.exp(-animation.Settle * dt)
	local up = meshCFrame:VectorToWorldSpace(UP_MESH)
	local origin = meshCFrame.Position
	local previous = meshCFrame * view.anchor
	local previousDirection = meshCFrame:VectorToWorldSpace(-FORWARD_MESH)
	for index, info in view.spine do
		local current = view.rope[index] or previous + previousDirection * view.spineLengths[index]
		current += up * (info.bind.Position.Z - (current - origin):Dot(up)) * settle
		local offset = current - previous
		local direction = if offset.Magnitude > EPSILON then offset.Unit else previousDirection
		local angle = math.acos(math.clamp(direction:Dot(previousDirection), -1, 1))
		if angle > maxBend then
			local axis = previousDirection:Cross(direction)
			if axis.Magnitude < EPSILON then
				axis = meshCFrame:VectorToWorldSpace(UP_MESH)
			end
			direction = CFrame.fromAxisAngle(axis.Unit, maxBend):VectorToWorldSpace(previousDirection)
		end
		local position = previous + direction * view.spineLengths[index]
		view.rope[index] = position
		previous = position
		previousDirection = direction
	end
end

local function updatePose(view: View, dt: number)
	local animation = view.settings.Animation
	local target = POSES[view.state] or POSES.Roaming
	local alpha = 1 - math.exp(-animation.Smoothing * dt)
	local jawAlpha = 1 - math.exp(-animation.JawSmoothing * dt)
	local pose = view.pose
	pose.look += (target.look - pose.look) * alpha
	pose.rear += (target.rear - pose.rear) * alpha
	pose.flare += (target.flare - pose.flare) * alpha
	pose.reach += (target.reach - pose.reach) * alpha
	pose.curl += (target.curl - pose.curl) * alpha
	pose.scan += (target.scan - pose.scan) * alpha
	pose.tilt += (target.tilt - pose.tilt) * alpha
	pose.spider += (target.spider - pose.spider) * alpha
	pose.low += (target.low - pose.low) * alpha
	pose.jaw += (target.jaw - pose.jaw) * jawAlpha
end

local function stepProgress(arm: Arm, now: number): number
	if not arm.stepping then
		return 0
	end
	return math.clamp((now - arm.stepStart) / math.max(arm.stepDuration, EPSILON), 0, 1)
end

local function updateStealth(view: View, dt: number)
	local stealth = view.settings.Audio.Stealth
	if not stealth then
		return
	end
	local goal = if table.find(stealth.States, view.state) then 1 else 0
	view.stealth += (goal - view.stealth) * (1 - math.exp(-stealth.Smoothing * dt))
end

local function stealthScale(view: View, key: string): number
	local stealth = view.settings.Audio.Stealth
	if not stealth then
		return 1
	end
	return lerp(1, stealth[key], view.stealth)
end

local function groupBusy(view: View, arm: Arm, now: number): boolean
	for _, other in view.arms do
		if other ~= arm and other.group ~= arm.group and other.stepping then
			if (now - other.stepStart) / other.stepDuration < 0.6 then
				return true
			end
		end
	end
	return false
end

local function tap(view: View, position: Vector3, now: number)
	if view.hidden or now - view.lastTap < TAP_SPACING or view.speed < 0.8 then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - position).Magnitude > TAP_RANGE then
		return
	end
	view.lastTap = now
	local audio = view.settings.Audio
	local loudness = math.clamp(0.45 + view.speed / view.settings.Speeds.Chase * 0.7, 0.45, 1.15) * stealthScale(view, "Steps")
	playFromFolder(audio.CrawlFolder, position, audio.CrawlStepVolumeScale * loudness, audio.CrawlStepSpeedRange)
end

local function stepFoot(view: View, arm: Arm, home: Vector3, meshCFrame: CFrame, now: number): Vector3
	local arms = view.settings.Animation.Arms
	local homeWorld = meshCFrame * home
	local speed = view.speed
	local duration = lerp(arms.StepSeconds[2], arms.StepSeconds[1], math.clamp(speed / view.settings.Speeds.Chase, 0, 1))
	local stride = arms.StrideBase + arms.StridePerSpeed * speed
	local plant = arm.plant
	if not plant then
		plant = homeWorld
		arm.plant = homeWorld
	end
	if arm.stepping and now - arm.stepStart >= arm.stepDuration then
		arm.stepping = false
		arm.plant = arm.stepTo
		plant = arm.stepTo
		arm.clench = 1
		local gait = view.settings.Animation.Gait
		local weight = if arm.upper then 1 else gait.LowerWeight
		local force = math.clamp(speed / view.settings.Speeds.Roam, 0.3, 1.2) * (1 - view.pose.low * 0.5)
		view.impact = math.min(view.impact + gait.Impact * weight * force, gait.Impact * 1.6)
		tap(view, arm.stepTo, now)
	end
	if not arm.stepping then
		local drift = (plant - homeWorld).Magnitude
		if drift > stride * 0.5 and (drift > stride * 1.6 or not groupBusy(view, arm, now)) then
			arm.stepping = true
			arm.stepFrom = plant
			arm.stepTo = homeWorld + view.velocity * duration * arms.Lead * 2
			arm.stepStart = now
			arm.stepDuration = duration
		end
	end
	if not arm.stepping then
		return meshCFrame:PointToObjectSpace(plant)
	end
	local step = view.settings.Animation.Step
	local pose = view.pose
	local alpha = stepProgress(arm, now)
	local reach = 1 - (1 - alpha) ^ step.ReachPower
	local peak = step.Peak
	local arc = if alpha < peak
		then math.sin(alpha / peak * math.pi / 2)
		else math.cos((alpha - peak) / (1 - peak) * math.pi / 2)
	local height = arms.StepLift * (1 + pose.spider * step.SpiderLift) * (1 - pose.low * step.LowLift)
	local lift = meshCFrame:VectorToWorldSpace(UP_MESH) * arc * height
	local out = meshCFrame:VectorToWorldSpace(Vector3.xAxis) * arm.side * step.Out * (1 + pose.spider) * math.sin(alpha * math.pi)
	return meshCFrame:PointToObjectSpace(arm.stepFrom:Lerp(arm.stepTo, reach) + lift + out)
end

local function warpGrip(view: View, warp: Warp, arm: Arm, meshCFrame: CFrame, shoulder: Vector3): (number, Vector3)
	local grip = view.settings.Warp.Grip
	local depth = (meshCFrame * shoulder - warp.glass):Dot(warp.normal)
	local flow = warp.mode == EMERGE_MODE or warp.mode == ENTER_MODE
	local full = if flow then grip.FlowFull else grip.Full
	local reach = if flow then grip.FlowReach else grip.Reach
	local weight: number
	if depth < 0 then
		weight = 1 - smoothstep((-depth - full) / math.max(reach - full, EPSILON))
	else
		weight = 1 - smoothstep((depth - grip.Hold) / math.max(grip.Release - grip.Hold, EPSILON))
	end
	local sideways = arm.side * (if meshCFrame.XVector:Dot(warp.right) >= 0 then 1 else -1)
	local edge: Vector3
	if arm.upper then
		edge = warp.glass + warp.right * sideways * (warp.halfWidth + grip.Overhang) + Vector3.yAxis * warp.halfHeight * grip.UpperHeight
	else
		edge = warp.glass + warp.right * sideways * warp.halfWidth * grip.LowerInset - Vector3.yAxis * (warp.halfHeight + grip.Overhang)
	end
	return weight, edge + warp.normal * grip.Lift
end

local function solveArm(view: View, arm: Arm, base: CFrame, meshCFrame: CFrame, aim: Vector3?, now: number)
	local settings = view.settings
	local arms = settings.Animation.Arms
	local pose = view.pose
	local act = view.act
	local frames = view.frames
	local shoulder = base.Position
	local side = arm.side
	local forward = if arm.upper then arms.UpForward else arms.BottomForward
	local spider = if act then 0 else pose.spider
	local home = Vector3.new(shoulder.X + side * (arms.Reach + arms.SpiderReach * spider), shoulder.Y + forward, -settings.RootHeight + arms.ClawLift)
	local target = stepFoot(view, arm, home, meshCFrame, now)
	local warp = view.warp
	if warp then
		local weight, edge = warpGrip(view, warp, arm, meshCFrame, shoulder)
		if weight > 0.01 then
			target = target:Lerp(meshCFrame:PointToObjectSpace(edge), weight)
			if weight > 0.6 then
				arm.plant = edge
				arm.stepping = false
			end
		end
	end
	local spread = if act and act.flare then act.flare else pose.flare
	local flareWeight = if arm.upper then spread else spread * 0.35
	if flareWeight > 0.01 then
		local flare = Vector3.new(shoulder.X + side * arms.FlareOut, shoulder.Y + 0.6, shoulder.Z + arms.FlareUp)
		local tremble = Vector3.new(math.noise(now * 9, side * 3.1), math.noise(now * 9, side * 5.7), math.noise(now * 9, side * 7.3)) * 0.25
		target = target:Lerp(flare + tremble, flareWeight)
	end
	local hands = if act then act.hands else nil
	if act and hands and arm.upper and act.grip > 0.01 then
		target = target:Lerp(meshCFrame:PointToObjectSpace(hands[side]), act.grip)
	elseif arm.upper and pose.reach > 0.01 and aim then
		local toward = meshCFrame:PointToObjectSpace(aim) - shoulder
		if toward.Magnitude > EPSILON then
			local grab = shoulder + toward.Unit * math.min(toward.Magnitude, arms.LungeReach) + Vector3.new(side * 0.6, 0, 0)
			target = target:Lerp(grab, pose.reach)
		end
	end
	local pole = Vector3.new(side * (arms.Pole + spider * 0.5), 0, 1 + arms.SpiderPole * spider)
	local elbow, wrist = solveTwoBone(shoulder, target, arm.upperLength, arm.foreLength, pole)
	local currentUpper = (base * arm.arm2.rest).Position - shoulder
	local upperFrame = rotateAbout(shoulder, minRotation(currentUpper.Unit, (elbow - shoulder).Unit)) * base
	local elbowFrame = upperFrame * arm.arm2.rest
	local currentFore = (elbowFrame * arm.arm3.rest * arm.hand.rest).Position - elbowFrame.Position
	frames[arm.arm1.name] = upperFrame
	frames[arm.arm2.name] = rotateAbout(elbowFrame.Position, minRotation(currentFore.Unit, (wrist - elbow).Unit)) * elbowFrame
end

local function updateIdleTilt(view: View, dt: number, now: number)
	local creep = view.settings.Animation.Creep
	local idle = view.moving < creep.IdleBelow
		and not view.act
		and not view.hidden
		and not warping(view)
		and table.find(creep.States, view.state) ~= nil
	if view.idleTiltUntil > 0 then
		if now >= view.idleTiltUntil or not idle then
			if math.abs(view.idleTilt) > math.rad(creep.IdleTiltDegrees) * 0.4 and not view.hidden then
				local audio = view.settings.Audio
				playAt(audio.Twitch, view.mesh, audio.TwitchVolumeScale * 1.4, audio.TwitchSpeedRange)
			end
			view.idleTiltGoal = 0
			view.idleTiltUntil = 0
			view.nextIdleTilt = now + between(creep.IdleTiltInterval)
		end
	elseif not idle then
		view.nextIdleTilt = math.max(view.nextIdleTilt, now + 1)
	elseif now >= view.nextIdleTilt then
		local direction = if rng:NextNumber() < 0.5 then -1 else 1
		view.idleTiltGoal = math.rad(creep.IdleTiltDegrees) * direction * rng:NextNumber(0.7, 1)
		view.idleTiltUntil = now + between(creep.IdleTiltSeconds)
	end
	local rate = if view.idleTiltGoal == 0 then creep.TiltOutRate else creep.TiltInRate
	view.idleTilt += (view.idleTiltGoal - view.idleTilt) * (1 - math.exp(-rate * dt))
end

local function headRotations(view: View, meshCFrame: CFrame, chest: CFrame, aim: Vector3?, dt: number, now: number): (CFrame, CFrame)
	local animation = view.settings.Animation
	local pose = view.pose
	local act = view.act
	local look = if act then 1 else pose.look
	local scan = if act then 0 else pose.scan
	local pitchLimit = if act and act.pitchLimit then act.pitchLimit else animation.LookPitchLimit
	local t = now + view.seed
	local yawLimit = math.rad(animation.LookYawLimit)
	local pitchMin = math.rad(pitchLimit[1])
	local pitchMax = math.rad(pitchLimit[2])
	local baseYaw = 0
	local basePitch = math.rad(10)
	local yaw, pitch = baseYaw, basePitch
	if aim and look > 0.01 then
		local head = chest * view.bones.Head.bind.Position
		local offset = meshCFrame:PointToObjectSpace(aim) - head
		local targetYaw = math.clamp(math.atan2(-offset.X, offset.Y), -yawLimit, yawLimit)
		local targetPitch = math.clamp(math.atan2(offset.Z, Vector2.new(offset.X, offset.Y).Magnitude), pitchMin, pitchMax)
		yaw = lerp(baseYaw, targetYaw, look)
		pitch = lerp(basePitch, targetPitch, look)
	end
	yaw += (math.sin(t * 0.42) * 0.55 + math.noise(t * 0.3, 5.5) * 0.4) * scan
	pitch += (math.noise(t * 0.25, 6.6) * 0.2) * scan
	local headAlpha = 1 - math.exp(-animation.HeadSmoothing * (if act then 3 else 1) * dt)
	view.headYaw += (yaw - view.headYaw) * headAlpha
	view.headPitch += (math.clamp(pitch, pitchMin, pitchMax) - view.headPitch) * headAlpha
	if now >= view.nextTwitch then
		local creep = animation.Creep
		local snap = not act and view.stealth < 0.5 and rng:NextNumber() < creep.SnapChance
		local angles = if snap then creep.SnapAngles else animation.TwitchAngles
		view.twitch = CFrame.Angles(
			rng:NextNumber(-angles[2], angles[2]),
			rng:NextNumber(-angles[1], angles[1]),
			rng:NextNumber(-angles[3], angles[3])
		)
		view.twitchUntil = now + between(if snap then creep.SnapSeconds else animation.TwitchSeconds)
		view.nextTwitch = now + between(if view.state == CHASING then animation.ChaseTwitchInterval else animation.TwitchInterval)
		if not view.hidden and not warping(view) and (snap or rng:NextNumber() < animation.TwitchCrackChance) then
			local audio = view.settings.Audio
			playAt(audio.Twitch, view.mesh, audio.TwitchVolumeScale * (if snap then 1.6 else 1), audio.TwitchSpeedRange)
		end
	end
	local twitch = if now < view.twitchUntil then view.twitch else CFrame.identity
	if act and act.shake then
		twitch *= act.shake
	end
	local cosine = math.cos(view.headPitch)
	local direction = Vector3.new(-math.sin(view.headYaw) * cosine, math.cos(view.headYaw) * cosine, math.sin(view.headPitch))
	local tilt = math.rad(animation.HeadTilt) * (0.7 + math.sin(t * 0.31) * 0.3) * pose.tilt + view.idleTilt
	local total = CFrame.lookAt(Vector3.zero, direction, UP_MESH) * CFrame.Angles(0, 0, tilt) * twitch
	local relative = total * chest.Rotation:Inverse()
	local share = animation.NeckRaise / math.max(animation.NeckRaise + animation.HeadRaise, EPSILON)
	local neck = CFrame.new():Lerp(relative, share)
	return neck, relative * neck:Inverse()
end

local function collapse(view: View, meshCFrame: CFrame)
	local warp = view.warp
	if not warp then
		return
	end
	local act = view.act
	local glass = if act and act.funnel then act.funnel else warp.glass
	local normal = warp.normal
	local warpSettings = view.settings.Warp
	local depth = warpSettings.CollapseDepth
	local sink = warpSettings.SinkDepth
	local frames = view.frames
	for _, info in view.order do
		local current = frames[info.name]
		local world = meshCFrame * current.Position
		local offset = world - glass
		local behind = offset:Dot(normal)
		if behind < 0 then
			local lateral = offset - normal * behind
			local keep = smoothstep(1 + behind / depth)
			local sunk = sink * (1 - math.exp(behind / sink))
			local collapsed = glass + lateral * keep - normal * sunk
			frames[info.name] = CFrame.new(meshCFrame:PointToObjectSpace(collapsed)) * current.Rotation
		end
	end
end

local function updateGait(view: View, dt: number, now: number): CFrame
	local animation = view.settings.Animation
	local gait = animation.Gait
	local creep = animation.Creep
	local clench = math.exp(-animation.Step.ClenchDecay * dt)
	local roll, heave = 0, 0
	for _, arm in view.arms do
		arm.clench *= clench
		if arm.stepping then
			local weight = if arm.upper then 1 else gait.LowerWeight
			local lift = math.sin(math.pi * stepProgress(arm, now))
			roll -= arm.side * weight * lift
			heave = math.max(heave, lift * weight)
		end
	end
	local alpha = 1 - math.exp(-gait.Smoothing * dt)
	view.gaitRoll += (roll - view.gaitRoll) * alpha
	view.gaitHeave += (heave - view.gaitHeave) * alpha
	view.impact *= math.exp(-gait.ImpactDecay * dt)
	view.impactLevel += (view.impact - view.impactLevel) * (1 - math.exp(-30 * dt))
	if view.act then
		return CFrame.identity
	end
	local pose = view.pose
	local stride = math.clamp(view.speed / view.settings.Speeds.Roam, 0, 1)
	local idle = 1 - math.clamp(view.moving / math.max(creep.IdleBelow, EPSILON), 0, 1)
	local breath = math.sin((now + view.seed) * creep.BreathSpeed) * creep.BreathLift * idle
	local rise = view.gaitHeave * gait.Heave * stride - view.impactLevel - pose.low * gait.Low + breath
	local sway = view.gaitRoll * gait.Sway * stride
	local lean = math.rad(gait.RollDegrees) * view.gaitRoll * stride
	return CFrame.new(sway, 0, rise) * CFrame.Angles(-view.impactLevel * 0.6, lean, 0)
end

local function animate(view: View, dt: number, now: number)
	local settings = view.settings
	local animation = settings.Animation
	local pose = view.pose
	local meshCFrame = view.mesh.CFrame
	local frames = view.frames
	local bones = view.bones
	table.clear(frames)
	updateRope(view, meshCFrame, dt)
	updateIdleTilt(view, dt, now)
	local anchorInfo = bones[view.anchorName]
	local act = view.act
	local gait = animation.Gait
	local gaitFrame = updateGait(view, dt, now)
	local breathe = math.sin((now + view.seed) * 1.7) * 0.03
	local rear = if act and act.rear then act.rear else pose.rear
	local low = if act then 0 else pose.low
	local lift = math.rad(animation.ChestLift * (1 - low * gait.LowPitch) + animation.RearLift * rear) + breathe
	local chest = CFrame.new(gaitFrame.Position) * rotateAbout(view.anchor, CFrame.Angles(lift, 0, 0) * gaitFrame.Rotation)
	frames[anchorInfo.name] = chest * anchorInfo.bind
	local undulation = animation.Undulation
	local stride = math.clamp(view.speed / settings.Speeds.Roam, 0, 1)
	local amplitude = undulation.Amplitude * stride
	local hump = gait.Hump * stride * (1 - low * 0.6)
	local sink = low * gait.Low
	local positions = { chest * view.anchor }
	for index in view.spine do
		local position = meshCFrame:PointToObjectSpace(view.rope[index])
		local share = index / #view.spine
		local wave = math.sin(view.phase - index * undulation.Wavelength) * amplitude * share
		local crest = (0.5 + 0.5 * math.sin(view.phase * gait.HumpSpeed - index * gait.HumpWavelength)) * hump * (1 - share * 0.4)
		positions[index + 1] = position + Vector3.xAxis * wave + Vector3.zAxis * (crest - sink * (1 - share * 0.5))
	end
	for index = #view.spine, 1, -1 do
		local info = view.spine[index]
		local restToward = if index == 1 then view.anchor else view.spine[index - 1].bind.Position
		local restDirection = (restToward - info.bind.Position).Unit
		local offset = positions[index] - positions[index + 1]
		local direction = if offset.Magnitude > EPSILON then offset.Unit else restDirection
		frames[info.name] = CFrame.new(positions[index + 1]) * minRotation(restDirection, direction) * info.bind.Rotation
	end
	local aim: Vector3? = nil
	if act and act.aim then
		aim = act.aim
	elseif pose.look > 0.01 or pose.reach > 0.01 then
		aim = watchPoint(view)
	end
	local neckRotation, headRotation = headRotations(view, meshCFrame, chest, aim, dt, now)
	local t = now + view.seed
	local shudder = if view.state == NOTICING then math.exp(-(serverNow() - view.stateTime) * 2.2) else 0
	local jaw = math.clamp(pose.jaw + math.noise(t * 9, 7.7) * 0.08 * pose.jaw + shudder * 0.2, 0, 1.2)
	if act and act.jaw then
		jaw = act.jaw * (1 + math.noise(t * 14, 7.7) * 0.06)
	end
	local neckInfo = bones.Neck
	local headInfo = bones.Head
	local shoulderTurn = CFrame.new():Lerp(neckRotation, SHOULDER_FOLLOW)
	local step = animation.Step
	local creep = animation.Creep
	local idleHands = if act then 0 else 1 - math.clamp(view.moving / math.max(creep.IdleBelow, EPSILON), 0, 1)
	for _, info in view.order do
		local name = info.name
		if frames[name] then
			continue
		end
		local parentFrame = if info.parent then frames[info.parent] else CFrame.identity
		local follow = parentFrame * info.rest
		local arm = view.armByBone[name]
		local limb = view.limbs[name]
		if arm then
			local base = follow
			if info.parent == "Neck" and neckInfo then
				local neckBase = frames[anchorInfo.name] * neckInfo.rest
				base = rotateAbout(neckBase.Position, shoulderTurn) * neckBase * info.rest
			end
			solveArm(view, arm, base, meshCFrame, aim, now)
		elseif name == "Neck" then
			frames[name] = rotateAbout(follow.Position, neckRotation) * follow
		elseif name == "Head" then
			frames[name] = rotateAbout(follow.Position, headRotation) * follow
		elseif name == "Jaw" then
			local hinge = if frames.Head and headInfo then frames.Head * headInfo.bind:Inverse() * info.bind else follow
			frames[name] = hinge * conjugate(info, CFrame.Angles(-jaw * 0.55, 0, 0))
		elseif name == "RightEye" or name == "LeftEye" then
			local seed = if name == "RightEye" then 8.1 else 9.4
			frames[name] = follow * conjugate(info, CFrame.Angles(math.noise(t * 7, seed) * 0.12, math.noise(t * 7, seed + 0.8) * 0.12, 0))
		elseif limb and limb.hand == info then
			frames[name] = follow * conjugate(info, CFrame.Angles(0, limb.side * (pose.curl + limb.clench * 0.4) * 0.35, 0))
		elseif limb then
			local index = tonumber(string.match(name, "%d+$")) or 1
			local progress = stepProgress(limb, now)
			local splay = if limb.stepping then step.Splay * smoothstep(progress / 0.25) * (1 - smoothstep((progress - 0.7) / 0.3)) else 0
			local drum = 0
			if not limb.stepping and idleHands > 0.01 then
				local gate = math.clamp(math.noise(t * 0.3, limb.side * 2.3, if limb.upper then 0.5 else 4.5) * 2.5 + 0.2, 0, 1)
				drum = creep.DrumAmount * idleHands * gate * math.max(0, math.sin(t * creep.DrumSpeed - index * 0.9))
			end
			local grip = math.clamp(pose.curl + limb.clench * step.Clench - splay - drum, -0.6, 1.3)
			local curl = grip * (if index % 2 == 1 then 0.5 else 0.8) + math.noise(t * 3, index * 1.3) * 0.15
			frames[name] = follow * conjugate(info, CFrame.Angles(0, limb.side * curl, 0))
		else
			frames[name] = follow
		end
	end
	if view.warp then
		collapse(view, meshCFrame)
	end
	for _, info in view.order do
		local parentFrame = if info.parent then frames[info.parent] else CFrame.identity
		info.bone.Transform = (parentFrame * info.rest):Inverse() * frames[info.name]
	end
end

local function vanish(view: View)
	local audio = view.settings.Audio
	playAtPoint(audio.Warp, view.mesh.Position, 0.6)
	playAtPoint(audio.Spark, view.mesh.Position, 0.7)
end

local function findTv(position: Vector3, radius: number): Model?
	local best: Model? = nil
	local bestDistance = radius
	for _, model in CollectionService:GetTagged(SETTINGS.TvTag) do
		if model:IsA("Model") then
			local glass = model:FindFirstChild(SETTINGS.TvGlassName)
			if glass and glass:IsA("BasePart") then
				local distance = (glass.Position - position).Magnitude
				if distance < bestDistance then
					best = model
					bestDistance = distance
				end
			end
		end
	end
	return best
end

local function emitter(parent: Instance, properties: { [string]: any }): ParticleEmitter
	local particles = Instance.new("ParticleEmitter")
	particles.Rate = 0
	particles.EmissionDirection = Enum.NormalId.Top
	particles.LightInfluence = 0
	for key, value in properties do
		(particles :: any)[key] = value
	end
	particles.Parent = parent
	return particles
end

local function shakeFalloff(position: Vector3, shake: any): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	local span = math.max(shake.Range - shake.FullRange, EPSILON)
	return (1 - math.clamp((distance - shake.FullRange) / span, 0, 1)) ^ shake.Falloff
end

local function shakeNear(position: Vector3, scale: number, warpSettings: any)
	local shake = warpSettings.Shake
	local falloff = shakeFalloff(position, shake)
	if falloff > 0 then
		FirstPersonCameraController.shake(shake.Degrees * scale * falloff, shake.Seconds * (0.5 + 0.5 * scale))
	end
end

local function rumble(warp: Warp, elapsed: number, warpSettings: any)
	local shake = warpSettings.Shake
	local toBreach = elapsed - warp.breach
	local build = if toBreach < 0
		then lerp(shake.RumbleStart, 1, smoothstep(elapsed / math.max(warp.breach, EPSILON)))
		else 1 - math.clamp(toBreach / shake.RumbleTail, 0, 1)
	local degrees = shake.Rumble * build * (if warp.emerging then 1 else shake.EnterScale) * shakeFalloff(warp.glass, shake)
	if degrees > 0.01 then
		FirstPersonCameraController.shake(degrees, shake.RumbleSeconds)
	end
end

local function burst(warp: Warp, scale: number, warpSettings: any)
	warp.sparks:Emit(math.floor(warpSettings.SparkCount * scale))
	warp.bits:Emit(math.floor(warpSettings.StaticCount * scale))
	warp.smoke:Emit(math.floor(warpSettings.SmokeCount * scale))
end

local function endWarp(view: View)
	local warp = view.warp
	if not warp then
		return
	end
	view.warp = nil
	local tv = warp.tv
	if tv then
		if warp.tvPivot then
			tv:PivotTo(warp.tvPivot)
		end
		tv:SetAttribute(Config.SignalMaze.Screens.SurgeAttribute, nil)
	end
	warp.bits.Rate = 0
	warp.glow.Enabled = false
	Debris:AddItem(warp.part, 3)
end

local function pathTimes(view: View, warp: Warp): (number, number?, number)
	local path = view.path
	if not path then
		return 1.5, nil, 3
	end
	local glass = warp.glass
	local normal = warp.normal
	local keys = path.keys
	local offset = path.start - warp.started
	local duration = MonsterPath.duration(keys)
	local breach: number? = nil
	local wasAhead: boolean? = nil
	local lead = view.headLead + view.settings.Warp.BreachLead
	local t = 0
	while t <= duration do
		local cframe = MonsterPath.evaluate(keys, t)
		local ahead = (cframe.Position + cframe.LookVector * lead - glass):Dot(normal) > 0
		if wasAhead ~= nil and ahead ~= wasAhead then
			breach = t
			break
		end
		wasAhead = ahead
		t += BREACH_STEP
	end
	local land: number? = nil
	if warp.emerging then
		for index, key in keys do
			if index > 3 and key.time > (breach or 0) and key.cframe.UpVector.Y > 0.95 and key.cframe.Position.Y < glass.Y - 0.8 then
				land = key.time
				break
			end
		end
	end
	return (breach or 1.5) + offset, if land then land + offset else nil, duration + offset
end

local function buildEvents(view: View, warp: Warp)
	local audio = view.settings.Audio
	local warpSettings = view.settings.Warp
	local glass = warp.glass
	local events: { WarpEvent } = {}
	local function add(time: number, fire: () -> ())
		table.insert(events, { time = time, fire = fire })
	end
	if warp.mode == LURK_MODE then
		local lurk = warpSettings.Lurk
		warp.breach = math.huge
		warp.shakeUntil = math.huge
		add(0, function()
			playAtPoint(audio.Spark, glass, lurk.SparkVolume)
			playAtPoint(audio.Hiss, glass, lurk.HissVolume, { 0.7, 0.9 })
			burst(warp, lurk.Burst, warpSettings)
			warp.bits.Rate = lurk.StaticRate
		end)
		warp.events = events
		return
	end
	if warp.mode == GRAB_MODE then
		warp.breach = 0
		warp.shakeUntil = warpSettings.Grab.ShakeSeconds
		add(0, function()
			playAtPoint(audio.Spark, glass, 1, { 0.8, 1 })
			playAtPoint(audio.WarpWhoosh, glass, 1)
			burst(warp, 1, warpSettings)
			warp.bits.Rate = 30
			shakeNear(glass, 1, warpSettings)
		end)
		add(warpSettings.Grab.ShakeSeconds, function()
			warp.bits.Rate = 8
		end)
		warp.events = events
		return
	end
	local breach, land, finish = pathTimes(view, warp)
	warp.breach = breach
	if warp.emerging then
		add(0, function()
			playAtPoint(audio.Spark, glass, 0.8)
			playAtPoint(audio.Warp, glass, 0.7)
			burst(warp, 0.3, warpSettings)
			warp.bits.Rate = 12
			shakeNear(glass, 0.35, warpSettings)
		end)
		add(breach - 0.15, function()
			duckMusic(playAtPoint(audio.Screech, glass, 1, audio.ScreechSpeedRange), glass)
			playAtPoint(audio.WarpWhoosh, glass, 1)
			playAtPoint(audio.Spark, glass, 1, { 0.8, 1 })
			burst(warp, 1, warpSettings)
			warp.bits.Rate = 30
			shakeNear(glass, 1, warpSettings)
		end)
		add(breach + 0.35, function()
			playAtPoint(audio.Squelch, glass, 1, { 0.8, 1 })
		end)
		add(breach + 1.1, function()
			playAtPoint(audio.Squelch, glass, 0.7, { 0.65, 0.8 })
			burst(warp, 0.35, warpSettings)
			warp.bits.Rate = 14
		end)
		add(breach + 2.2, function()
			warp.bits.Rate = 0
		end)
		if land then
			add(land, function()
				playAtPoint(audio.Land, view.mesh.Position, 1, { 0.85, 1 })
				shakeNear(view.mesh.Position, 0.45, warpSettings)
			end)
		end
	else
		add(0, function()
			playAt(audio.Hiss, view.mesh, 1, { 0.8, 1 })
		end)
		add(breach - 0.2, function()
			playAtPoint(audio.Spark, glass, 1)
			playAtPoint(audio.Warp, glass, 0.9)
			playAtPoint(audio.WarpWhoosh, glass, 1)
			duckMusic(playAtPoint(audio.Screech, glass, 0.7, { 0.55, 0.65 }), glass)
			burst(warp, 0.9, warpSettings)
			warp.bits.Rate = 25
			shakeNear(glass, 0.7, warpSettings)
		end)
		add(breach + 0.5, function()
			playAtPoint(audio.Squelch, glass, 0.8, { 0.7, 0.85 })
		end)
		add(math.max(finish - 0.3, breach + 0.6), function()
			playAtPoint(audio.Squelch, glass, 0.6, { 0.6, 0.75 })
			playAtPoint(audio.Spark, glass, 0.6, { 1, 1.2 })
			burst(warp, 0.3, warpSettings)
		end)
		add(math.max(finish, breach + 0.8), function()
			warp.bits.Rate = 0
		end)
	end
	table.sort(events, function(a, b)
		return a.time < b.time
	end)
	warp.events = events
	warp.shakeUntil = breach + 1.6
end

local function startWarp(view: View)
	endWarp(view)
	local glass = view.model:GetAttribute(SETTINGS.TvGlassAttribute)
	local normal = view.model:GetAttribute(SETTINGS.TvNormalAttribute)
	if typeof(glass) ~= "Vector3" or typeof(normal) ~= "Vector3" then
		return
	end
	local warpSettings = view.settings.Warp
	local tv = findTv(glass, warpSettings.SurgeDistance)
	local glassPart = if tv then tv:FindFirstChild(SETTINGS.TvGlassName) else nil
	local size = if glassPart and glassPart:IsA("BasePart") then glassPart.Size else Vector3.new(3, 2.4, 0.1)
	local right = normal:Cross(Vector3.yAxis)
	right = if right.Magnitude > EPSILON then right.Unit else Vector3.xAxis
	local part = Instance.new("Part")
	part.Name = "MonsterWarp"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(math.max(size.X, 1) * 0.8, 0.1, math.max(size.Y, 1) * 0.8)
	part.CFrame = CFrame.fromMatrix(glass + normal * 0.2, right, normal)
	local sparks = emitter(part, {
		Texture = SPARK_TEXTURE,
		Color = ColorSequence.new(Color3.fromRGB(255, 236, 214), warpSettings.SparkColor),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.25, 0.6),
		Speed = NumberRange.new(10, 24),
		SpreadAngle = Vector2.new(55, 55),
		Drag = 3,
		Acceleration = Vector3.new(0, -35, 0),
	})
	local bits = emitter(part, {
		Texture = GLITCH.StaticImage,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.Random,
		FlipbookFramerate = NumberRange.new(20, 30),
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 80, 80)),
		LightEmission = 0.7,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0.05) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.3, 0.8),
		Speed = NumberRange.new(3, 11),
		SpreadAngle = Vector2.new(70, 70),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		Drag = 2,
	})
	local smoke = emitter(part, {
		Texture = SMOKE_TEXTURE,
		Color = ColorSequence.new(warpSettings.SmokeColor),
		LightEmission = 0,
		LightInfluence = 0.6,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.2, 2.2),
		Speed = NumberRange.new(1.5, 4.5),
		SpreadAngle = Vector2.new(40, 40),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
		Drag = 1,
		Acceleration = Vector3.new(0, 1.5, 0),
	})
	local screenLight = if glassPart then glassPart:FindFirstChildWhichIsA("SurfaceLight") else nil
	local glow = Instance.new("PointLight")
	glow.Color = if screenLight then screenLight.Color else warpSettings.Color
	glow.Range = warpSettings.GlowRange
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = part
	part.Parent = effectFolder()
	local mode = ENTER_MODE
	if view.state == EMERGING then
		mode = EMERGE_MODE
	elseif view.state == LURKING then
		mode = LURK_MODE
	elseif view.state == CAUGHT then
		mode = GRAB_MODE
	end
	local warp: Warp = {
		mode = mode,
		emerging = mode == EMERGE_MODE,
		glass = glass,
		normal = normal,
		right = right,
		halfWidth = size.X / 2,
		halfHeight = size.Y / 2,
		tv = tv,
		tvPivot = if tv then tv:GetPivot() else nil,
		part = part,
		sparks = sparks,
		bits = bits,
		smoke = smoke,
		glow = glow,
		started = view.stateTime,
		events = nil,
		breach = 1.5,
		shakeUntil = 2.4,
	}
	view.warp = warp
	if view.path or mode == LURK_MODE or mode == GRAB_MODE then
		buildEvents(view, warp)
	end
end

local function updateWarp(view: View, now: number)
	local warp = view.warp
	if not warp then
		if warping(view) and not view.hidden then
			startWarp(view)
		end
		return
	end
	if not warping(view) then
		endWarp(view)
		return
	end
	local elapsed = serverNow() - warp.started
	if not warp.events and (view.path or elapsed > 0.5) then
		buildEvents(view, warp)
	end
	local events = warp.events
	if events then
		while events[1] and elapsed >= events[1].time do
			local event = table.remove(events, 1) :: WarpEvent
			event.fire()
		end
	end
	local warpSettings = view.settings.Warp
	local toBreach = elapsed - warp.breach
	local surge = math.clamp(1 - math.abs(toBreach) / 1.6, 0.15, 1)
	if warp.mode == LURK_MODE then
		local lurk = warpSettings.Lurk
		local swell = smoothstep(elapsed / lurk.SwellSeconds)
		surge = lerp(lurk.Surge[1], lurk.Surge[2], swell) * (0.7 + 0.3 * math.noise(now * lurk.PulseSpeed, view.seed))
	elseif warp.mode == GRAB_MODE then
		surge = 1
	end
	local flicker = 1 - warpSettings.GlowFlickerDepth * math.clamp(0.5 + math.noise(now * warpSettings.GlowFlickerSpeed, view.seed), 0, 1)
	warp.glow.Brightness = warpSettings.GlowBrightness * surge * flicker
	if warp.mode == EMERGE_MODE or warp.mode == ENTER_MODE then
		rumble(warp, elapsed, warpSettings)
	end
	local tv = warp.tv
	if tv then
		tv:SetAttribute(Config.SignalMaze.Screens.SurgeAttribute, surge)
		local pivot = warp.tvPivot
		if pivot then
			if elapsed < warp.shakeUntil then
				local amount = surge * warpSettings.TvShakeStuds
				local angle = math.rad(warpSettings.TvShakeDegrees) * surge
				tv:PivotTo(pivot * CFrame.new(rng:NextNumber(-amount, amount), rng:NextNumber(-amount, amount), 0) * CFrame.Angles(
					rng:NextNumber(-angle, angle) * 0.3,
					rng:NextNumber(-angle, angle) * 0.3,
					rng:NextNumber(-angle, angle)
				))
			else
				tv:PivotTo(pivot)
				warp.tvPivot = nil
			end
		end
	end
end

local function setLoop(view: View, field: string, name: string, on: boolean): Sound?
	local slots = view :: any
	local current = slots[field] :: Sound?
	if on and not current then
		local template = findSound(name)
		if template then
			local sound = template:Clone()
			sound.Looped = true
			sound.Volume = if field == "crawl" then 0 else template.Volume
			sound.TimePosition = rng:NextNumber(0, math.max(sound.TimeLength - 1, 0))
			sound.Parent = view.mesh
			sound:Play()
			slots[field] = sound
			return sound
		end
	elseif not on and current then
		slots[field] = nil
		current:Destroy()
	end
	return slots[field]
end

local function updateCrawl(view: View, dt: number)
	local audio = view.settings.Audio
	updateStealth(view, dt)
	local breath = view.breath
	local breathTemplate = SoundService:FindFirstChild(audio.Breath)
	if breath and breathTemplate and breathTemplate:IsA("Sound") then
		breath.Volume = breathTemplate.Volume * stealthScale(view, "Breath")
	end
	local sound = setLoop(view, "crawl", audio.CrawlLoop, not view.hidden)
	if not sound then
		return
	end
	local template = SoundService:FindFirstChild(audio.CrawlLoop)
	local baseVolume = if template and template:IsA("Sound") then template.Volume else 1
	local amount = math.clamp(view.speed / view.settings.Speeds.Chase, 0, 1)
	local goal = if view.speed > 0.6 then baseVolume * amount ^ 0.6 * stealthScale(view, "Crawl") else 0
	sound.Volume += (goal - sound.Volume) * (1 - math.exp(-6 * dt))
	sound.PlaybackSpeed = lerp(audio.CrawlLoopSpeedRange[1], audio.CrawlLoopSpeedRange[2], amount)
end

local function trickHidden(view: View): boolean
	return view.state == VANISHED or view.trickHideAt ~= nil or view.revealHoldUntil ~= nil
end

local function inView(view: View, trick: any): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local margin = math.rad(trick.Client.MarginDegrees)
	local viewport = camera.ViewportSize
	local vertical = math.rad(camera.FieldOfView) / 2
	local horizontal = math.atan(math.tan(vertical) * viewport.X / math.max(viewport.Y, 1))
	vertical = math.min(vertical + margin, math.rad(89))
	horizontal = math.min(horizontal + margin, math.rad(89))
	local point = camera.CFrame:PointToObjectSpace(view.root.Position)
	local radius = trick.BodyRadius
	if point.Z > radius then
		return false
	end
	local sideways = math.abs(point.X) * math.cos(horizontal) + point.Z * math.sin(horizontal)
	local upward = math.abs(point.Y) * math.cos(vertical) + point.Z * math.sin(vertical)
	return sideways < radius and upward < radius
end

local function occluded(view: View, trick: any): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local eye = camera.CFrame.Position
	local center = view.root.Position
	local side = (center - eye):Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.001 then side.Unit * trick.BodyRadius * trick.EdgeScale else Vector3.zero
	occlusionParams.FilterDescendantsInstances = { view.model, Players.LocalPlayer.Character :: Instance }
	for _, point in { center, center + side, center - side } do
		if not Workspace:Raycast(eye, point - eye, occlusionParams) then
			return false
		end
	end
	return true
end

local function silence(view: View)
	stopCall(view)
	for _, child in view.mesh:GetChildren() do
		if child:IsA("Sound") and child ~= view.breath and child ~= view.crawl and child.IsPlaying then
			child:Destroy()
		end
	end
end

local function updateVisibility(view: View)
	local tricked = trickHidden(view)
	local hidden = view.state == HIDDEN or tricked
	if tricked and not view.hidden then
		silence(view)
	end
	view.hidden = hidden
	view.mesh.LocalTransparencyModifier = if hidden then 1 else 0
	local skin = view.skin
	if skin then
		MonsterSkin.setHidden(skin, hidden)
	end
	for _, light in view.lights do
		light.Enabled = not hidden
	end
	setLoop(view, "breath", view.settings.Audio.Breath, not hidden)
	if hidden then
		setLoop(view, "crawl", view.settings.Audio.CrawlLoop, false)
	end
end

local function updateTrick(view: View, now: number)
	local trick = view.settings.Trick
	if not trick then
		return
	end
	local changed = false
	local hideAt = view.trickHideAt
	if hideAt then
		if now - hideAt >= trick.Client.PredictSeconds then
			view.trickHideAt = nil
			view.trickBlocked = true
			changed = true
		end
	elseif
		not view.trickBlocked
		and view.state == CHASING
		and view.model:GetAttribute(SETTINGS.TrickAttribute) == Players.LocalPlayer.UserId
		and inView(view, trick)
	then
		view.trickHideAt = now
		changed = true
	end
	local hold = view.revealHoldUntil
	if hold and (now >= hold or not inView(view, trick)) then
		view.revealHoldUntil = nil
		changed = true
	end
	if changed then
		updateVisibility(view)
	end
end

local function updateVoices(view: View, now: number)
	if view.hidden or warping(view) or now < view.nextVoiceAt then
		return
	end
	local audio = view.settings.Audio
	if view.state == CHASING then
		playAt(audio.Growl, view.mesh, 1, { 0.9, 1.1 })
		view.nextVoiceAt = now + between(audio.ChaseGrowl)
	elseif view.state == SEARCHING then
		playAt(audio.Murmur, view.mesh, 1, { 0.85, 1.05 })
		view.nextVoiceAt = now + between(audio.SearchMurmur)
	elseif view.state == CLIMBING then
		playAt(if rng:NextNumber() < 0.6 then audio.Hiss else audio.Possessed, view.mesh, 0.9, { 0.8, 1 })
		view.nextVoiceAt = now + between(audio.ClimbHiss)
	elseif view.state == ROAMING or view.state == RETREATING then
		playAt(if rng:NextNumber() < 0.5 then audio.Murmur else audio.Possessed, view.mesh, 0.8, { 0.85, 1.05 })
		view.nextVoiceAt = now + between(audio.RoamMurmur)
	end
end

local function stinger(view: View)
	local root = localCharacterRoot()
	local now = os.clock()
	if not root or now - music.lastStinger < MUSIC.StingerCooldown then
		return
	end
	local targetsMe = view.model:GetAttribute(SETTINGS.TargetAttribute) == Players.LocalPlayer.UserId
	if targetsMe or (view.mesh.Position - root.Position).Magnitude <= MUSIC.StingerRange then
		music.lastStinger = now
		playAt(MUSIC.StingerName, SoundService)
	end
end

local function refreshPath(view: View)
	local path, complete = MonsterPath.read(view.model)
	view.pathPending = not complete
	if complete then
		view.path = path
	end
end

local function onStateChanged(view: View)
	local previous = view.state
	local wasHidden = view.hidden
	local state = view.model:GetAttribute(SETTINGS.StateAttribute)
	local stateTime = view.model:GetAttribute(SETTINGS.StateTimeAttribute)
	view.state = if type(state) == "string" then state else HIDDEN
	view.stateTime = if type(stateTime) == "number" then stateTime else serverNow()
	local audio = view.settings.Audio
	if view.state == NOTICING then
		duckMusic(playAt(audio.Notice, view.mesh, 1, { 0.95, 1.05 }), view.mesh.Position)
		view.nextVoiceAt = os.clock() + 2.5
		stinger(view)
		planNoticeCall(view)
	elseif view.state == CHASING and previous ~= NOTICING and previous ~= DROPPING then
		stinger(view)
	elseif view.state == DROPPING then
		duckMusic(playAt(audio.Screech, view.mesh, 0.8, audio.ScreechSpeedRange), view.mesh.Position)
	end
	if view.state == HIDDEN and not wasHidden and previous ~= ENTERING then
		vanish(view)
	end
	view.trickHideAt = nil
	view.trickBlocked = false
	view.revealHoldUntil = nil
	local trick = view.settings.Trick
	if trick and previous == VANISHED and view.state ~= VANISHED and view.state ~= HIDDEN and inView(view, trick) and not occluded(view, trick) then
		view.revealHoldUntil = os.clock() + trick.Client.RevealGuardSeconds
	end
	if warping(view) then
		refreshPath(view)
		startWarp(view)
	elseif view.warp then
		endWarp(view)
	end
	updateVisibility(view)
end

local function boneInfo(mesh: MeshPart): ({ [string]: BoneInfo }, { BoneInfo })
	for _, descendant in mesh:GetDescendants() do
		if descendant:IsA("Bone") then
			descendant.Transform = CFrame.identity
		end
	end
	local bones: { [string]: BoneInfo } = {}
	local order: { BoneInfo } = {}
	local function visit(parent: Instance)
		for _, child in parent:GetChildren() do
			if child:IsA("Bone") then
				local info: BoneInfo = {
					bone = child,
					name = child.Name,
					parent = if parent:IsA("Bone") then parent.Name else nil,
					rest = child.CFrame,
					bind = mesh.CFrame:ToObjectSpace(child.WorldCFrame),
				}
				bones[child.Name] = info
				table.insert(order, info)
				visit(child)
			end
		end
	end
	visit(mesh)
	return bones, order
end

local function addMonster(model: Instance)
	if not model:IsA("Model") or views[model] then
		return
	end
	local key = model:GetAttribute(SETTINGS.TypeAttribute)
	local settings = if type(key) == "string" then (SETTINGS.Types :: any)[key] else nil
	local mesh = model:FindFirstChildWhichIsA("MeshPart") or model:WaitForChild("The Boiled One", 10)
	local root = model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 10)
	if not settings or not mesh or not mesh:IsA("MeshPart") or not root or not root:IsA("BasePart") or views[model] then
		return
	end
	local bones, order = boneInfo(mesh)
	local anchorInfo = bones[settings.AnchorBone]
	local head = bones.Head
	if not anchorInfo or not head then
		warn("MonsterController: " .. model.Name .. " is missing its spine or head bones")
		return
	end
	local spine: { BoneInfo } = {}
	local spineLengths: { number } = {}
	local previous = anchorInfo.bind.Position
	for _, name in SPINE_CHAIN do
		local info = bones[name]
		if info then
			table.insert(spine, info)
			table.insert(spineLengths, (info.bind.Position - previous).Magnitude)
			previous = info.bind.Position
		end
	end
	local arms: { Arm } = {}
	local armByBone: { [string]: Arm } = {}
	local limbs: { [string]: Arm } = {}
	for _, layout in ARM_LAYOUT do
		local arm1 = bones[layout.prefix .. "Arm1"]
		local arm2 = bones[layout.prefix .. "Arm2"]
		local arm3 = bones[layout.prefix .. "Arm3"]
		local hand = bones[layout.prefix .. "Hand"]
		if arm1 and arm2 and arm3 and hand then
			local arm: Arm = {
				side = layout.side,
				upper = layout.upper,
				group = layout.group,
				arm1 = arm1,
				arm2 = arm2,
				arm3 = arm3,
				hand = hand,
				upperLength = (arm2.bind.Position - arm1.bind.Position).Magnitude,
				foreLength = (hand.bind.Position - arm2.bind.Position).Magnitude,
				plant = nil,
				stepping = false,
				stepFrom = Vector3.zero,
				stepTo = Vector3.zero,
				stepStart = 0,
				stepDuration = 0.2,
				clench = 0,
			}
			table.insert(arms, arm)
			armByBone[arm1.name] = arm
			limbs[hand.name] = arm
			for index = 1, 6 do
				local finger = bones[layout.prefix .. "Finger" .. index]
				if finger then
					limbs[finger.name] = arm
				end
			end
		end
	end
	local lights: { Light } = {}
	for _, descendant in mesh:GetDescendants() do
		if descendant:IsA("Light") then
			table.insert(lights, descendant)
		end
	end
	local view: View = {
		model = model,
		mesh = mesh,
		root = root,
		settings = settings,
		bones = bones,
		order = order,
		frames = {},
		anchorName = anchorInfo.name,
		anchor = anchorInfo.bind.Position,
		spine = spine,
		spineLengths = spineLengths,
		rope = {},
		arms = arms,
		armByBone = armByBone,
		limbs = limbs,
		faceLocal = head.bind.Rotation:VectorToObjectSpace(-Vector3.zAxis),
		crownLocal = head.bind.Rotation:VectorToObjectSpace(Vector3.yAxis),
		headLead = head.bind.Position.Y - anchorInfo.bind.Position.Y,
		act = nil,
		lights = lights,
		seed = rng:NextNumber(0, 100),
		state = HIDDEN,
		stateTime = serverNow(),
		pose = table.clone(POSES.Hidden),
		velocity = Vector3.zero,
		speed = 0,
		moving = 0,
		phase = 0,
		lastAnchor = nil,
		headYaw = 0,
		headPitch = math.rad(10),
		twitch = CFrame.identity,
		twitchUntil = 0,
		nextTwitch = os.clock() + 1,
		gaitRoll = 0,
		gaitHeave = 0,
		impact = 0,
		impactLevel = 0,
		idleTilt = 0,
		idleTiltGoal = 0,
		idleTiltUntil = 0,
		nextIdleTilt = os.clock() + between(settings.Animation.Creep.IdleTiltInterval),
		stealth = 0,
		lastTap = 0,
		path = nil,
		pathPending = false,
		warp = nil,
		breath = nil,
		crawl = nil,
		nextVoiceAt = os.clock() + 3,
		call = nil,
		callSeed = callSeed(key :: string),
		callSlot = -1,
		callPlan = nil,
		noticePlan = nil,
		lastCall = {},
		hidden = true,
		trickHideAt = nil,
		trickBlocked = false,
		revealHoldUntil = nil,
		skin = MonsterSkin.attach(mesh, settings.Skin),
		connections = {},
	}
	views[model] = view
	resetBody(view)
	table.insert(view.connections, model:GetAttributeChangedSignal(SETTINGS.StateAttribute):Connect(function()
		onStateChanged(view)
	end))
	table.insert(view.connections, model:GetAttributeChangedSignal(SETTINGS.Path.IdAttribute):Connect(function()
		refreshPath(view)
	end))
	table.insert(view.connections, model:GetAttributeChangedSignal(SETTINGS.TrickAttribute):Connect(function()
		view.trickBlocked = false
	end))
	refreshPath(view)
	onStateChanged(view)
end

local function removeMonster(model: Instance)
	local view = views[model :: Model]
	if not view then
		return
	end
	views[model :: Model] = nil
	for _, connection in view.connections do
		connection:Disconnect()
	end
	endWarp(view)
	stopCall(view)
	setLoop(view, "breath", "", false)
	setLoop(view, "crawl", "", false)
	local skin = view.skin
	if skin then
		MonsterSkin.detach(skin)
	end
	if jumpscareView == view then
		jumpscareView = nil
		MonsterJumpscare.stop(false)
		FirstPersonCameraController.setHudHidden(false)
	end
end

local function applyPath(view: View)
	if view.pathPending then
		refreshPath(view)
	end
	local path = view.path
	if not path then
		return
	end
	view.root.CFrame = MonsterPath.evaluate(path.keys, serverNow() - path.start)
end

local function buildGlitch(): Glitch?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = GLITCH.GuiName
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = GLITCH.DisplayOrder
	gui.Enabled = false
	local vignette = Instance.new("Frame")
	vignette.Name = "Shade"
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundColor3 = Color3.new(0, 0, 0)
	vignette.BackgroundTransparency = 1
	vignette.BorderSizePixel = 0
	vignette.ZIndex = 1
	vignette.Parent = gui
	local static = Instance.new("ImageLabel")
	static.Name = "Static"
	static.Image = GLITCH.StaticImage
	static.ImageRectSize = Vector2.new(GLITCH.StaticFrame, GLITCH.StaticFrame)
	static.ScaleType = Enum.ScaleType.Stretch
	static.BackgroundTransparency = 1
	static.Size = UDim2.fromScale(1, 1)
	static.ZIndex = 2
	static.ImageTransparency = 1
	static.Parent = gui
	gui.Parent = playerGui
	return {
		gui = gui,
		static = static,
		vignette = vignette,
		grade = nil,
		glitchSound = nil,
		heartbeat = nil,
		intensity = 0,
		nextFrameAt = 0,
	}
end

local function loopSound(name: string): Sound?
	local template = findSound(name)
	if not template then
		return nil
	end
	local sound = template:Clone()
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	return sound
end

local function templateVolume(name: string): number
	local template = SoundService:FindFirstChild(name)
	return if template and template:IsA("Sound") then template.Volume else 0
end

local function ensureGrade(current: Glitch): ColorCorrectionEffect?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local grade = current.grade
	if grade and grade.Parent == camera then
		return grade
	end
	if grade then
		grade:Destroy()
	end
	local created = Instance.new("ColorCorrectionEffect")
	created.Name = GRADE_NAME
	created.Parent = camera
	current.grade = created
	return created
end

local function targetIntensity(): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	if jumpscareView then
		return 1
	end
	local eye = camera.CFrame.Position
	local best = 0
	for _, view in views do
		if view.hidden then
			continue
		end
		local position = view.mesh.Position
		local distance = (position - eye).Magnitude
		local amount = smoothstep((GLITCH.Range - distance) / math.max(GLITCH.Range - GLITCH.FullRange, EPSILON))
		if amount > 0 and (position - eye).Unit:Dot(camera.CFrame.LookVector) > 0.5 then
			amount = math.min(1, amount * (1 + GLITCH.VisibleBonus))
		end
		local warp = view.warp
		if warp then
			local near = 1 - (warp.glass - eye).Magnitude / GLITCH.WarpRange
			amount = math.max(amount, near * GLITCH.WarpStrength)
		end
		best = math.max(best, amount)
	end
	return math.clamp(best, 0, 1)
end

local function updateGlitch(dt: number, now: number)
	local current = glitch
	if not current or not current.gui.Parent then
		current = buildGlitch()
		glitch = current
		if not current then
			return
		end
	end
	local goal = targetIntensity()
	local rate = if goal > current.intensity then GLITCH.Rise else GLITCH.Fall
	current.intensity += (goal - current.intensity) * (1 - math.exp(-rate * dt))
	local intensity = current.intensity
	local active = intensity > 0.01
	current.gui.Enabled = active
	local grade = ensureGrade(current)
	if grade then
		local settings = GLITCH.Grade
		grade.Enabled = active
		grade.Saturation = settings.Saturation * intensity
		grade.Contrast = settings.Contrast * intensity + rng:NextNumber(-1, 1) * settings.Flicker * intensity
		grade.Brightness = settings.Brightness * intensity + rng:NextNumber(-0.5, 0.5) * settings.Flicker * intensity
	end
	if not current.glitchSound then
		current.glitchSound = loopSound(GLITCH.GlitchSound)
	end
	if not current.heartbeat then
		current.heartbeat = loopSound(GLITCH.HeartbeatSound)
	end
	if current.glitchSound then
		current.glitchSound.Volume = templateVolume(GLITCH.GlitchSound) * intensity ^ 1.3
	end
	if current.heartbeat then
		current.heartbeat.Volume = templateVolume(GLITCH.HeartbeatSound) * intensity
		current.heartbeat.PlaybackSpeed = lerp(GLITCH.HeartbeatSpeed[1], GLITCH.HeartbeatSpeed[2], intensity)
	end
	if not active then
		return
	end
	current.vignette.BackgroundTransparency = 1 - intensity * GLITCH.VignetteOpacity
	current.static.ImageTransparency = 1 - intensity * GLITCH.StaticOpacity
	if now >= current.nextFrameAt then
		current.nextFrameAt = now + 1 / GLITCH.StaticFps
		local frame = rng:NextInteger(0, GLITCH.StaticGrid * GLITCH.StaticGrid - 1)
		current.static.ImageRectOffset = Vector2.new(frame % GLITCH.StaticGrid, frame // GLITCH.StaticGrid) * GLITCH.StaticFrame
	end
end

local function driveLoop(sound: Sound?, name: string, level: number): Sound?
	if level > 0 and not sound then
		sound = loopSound(name)
	end
	if not sound then
		return nil
	end
	if level <= 0 then
		sound:Destroy()
		return nil
	end
	sound.Volume = templateVolume(name) * level
	return sound
end

local function updateMusic(dt: number, now: number)
	local root = localCharacterRoot()
	local chaseWanted = false
	local tensionWanted = 0
	local huntDistance = math.huge
	local hush = 1
	if root then
		local userId = Players.LocalPlayer.UserId
		for _, view in views do
			local trick = view.settings.Trick
			if trick and trickHidden(view) and view.model:GetAttribute(SETTINGS.TargetAttribute) == userId then
				hush = math.min(hush, trick.Client.MusicLevel)
			end
			if view.hidden then
				continue
			end
			local distance = (view.mesh.Position - root.Position).Magnitude
			local state = view.state
			local hunting = state == CHASING or state == ATTACKING or state == NOTICING or state == DROPPING or state == CAUGHT
			local targetsMe = view.model:GetAttribute(SETTINGS.TargetAttribute) == userId
			if hunting and (targetsMe or distance <= MUSIC.ChaseRange * 0.5) then
				chaseWanted = true
				huntDistance = math.min(huntDistance, distance)
			elseif distance <= MUSIC.TensionRange then
				tensionWanted = math.max(tensionWanted, 1 - distance / MUSIC.TensionRange)
			end
		end
	end
	if chaseWanted then
		music.chaseHoldUntil = now + MUSIC.HoldSeconds
	end
	local chaseGoal = if now < music.chaseHoldUntil then 1 else 0
	local tensionGoal = if chaseGoal > 0 then 0 else tensionWanted
	music.chaseLevel = approach(music.chaseLevel, chaseGoal, dt / (if chaseGoal > music.chaseLevel then MUSIC.FadeInSeconds else MUSIC.FadeOutSeconds))
	music.tensionLevel = approach(music.tensionLevel, tensionGoal, dt / (if tensionGoal > music.tensionLevel then MUSIC.FadeInSeconds * 2 else MUSIC.FadeOutSeconds))
	local closeness = 1 - math.clamp(huntDistance / MUSIC.ChaseLayerRange, 0, 1)
	local layerGoal = music.chaseLevel * lerp(MUSIC.ChaseLayerMinimum, 1, closeness)
	music.chaseLayerLevel = approach(music.chaseLayerLevel, layerGoal, dt / MUSIC.ChaseLayerSmoothing)
	local duck = MUSIC.Duck
	local duckGoal = math.min(if now < music.duckUntil then duck.Level else 1, hush)
	music.duck = approach(music.duck, duckGoal, dt / (if duckGoal < music.duck then duck.AttackSeconds else duck.ReleaseSeconds))
	music.chase = driveLoop(music.chase, MUSIC.ChaseName, music.chaseLevel * music.duck)
	music.chaseLayer = driveLoop(music.chaseLayer, MUSIC.ChaseLayerName, music.chaseLayerLevel * music.duck)
	music.tension = driveLoop(music.tension, MUSIC.TensionName, music.tensionLevel * music.duck)
end

local function nearestView(): View?
	local root = localCharacterRoot()
	if not root then
		return nil
	end
	local best: View? = nil
	local bestDistance = math.huge
	for _, view in views do
		local distance = (view.mesh.Position - root.Position).Magnitude
		if distance < bestDistance then
			best = view
			bestDistance = distance
		end
	end
	return best
end

local function caughtView(): View?
	local userId = Players.LocalPlayer.UserId
	for _, view in views do
		if view.state == CAUGHT and view.model:GetAttribute(SETTINGS.TargetAttribute) == userId then
			return view
		end
	end
	return nil
end

local function stopJumpscare(hold: boolean)
	catchPendingUntil = nil
	local view = jumpscareView
	if not view then
		return
	end
	jumpscareView = nil
	view.act = nil
	resetBody(view)
	MonsterJumpscare.stop(hold)
	FirstPersonCameraController.setHudHidden(false)
end

local function startJumpscare(view: View)
	local head = view.bones.Head
	if jumpscareView or not head then
		return
	end
	local eyes: { Bone } = {}
	for _, name in JUMPSCARE.EyeBones do
		local info = view.bones[name]
		if info then
			table.insert(eyes, info.bone)
		end
	end
	local glass = view.model:GetAttribute(SETTINGS.TvGlassAttribute)
	local normal = view.model:GetAttribute(SETTINGS.TvNormalAttribute)
	local atTv = caughtAtTv(view) and typeof(glass) == "Vector3" and typeof(normal) == "Vector3"
	local frame: Vector2? = nil
	if atTv then
		local tv = findTv(glass, view.settings.Warp.SurgeDistance)
		local glassPart = if tv then tv:FindFirstChild(SETTINGS.TvGlassName) else nil
		if glassPart and glassPart:IsA("BasePart") then
			frame = Vector2.new(glassPart.Size.X, glassPart.Size.Y) / 2
		end
	end
	local started = MonsterJumpscare.start({
		mesh = view.mesh,
		root = view.root,
		head = head.bone,
		eyes = eyes,
		faceLocal = view.faceLocal,
		crownLocal = view.crownLocal,
		audio = view.settings.Audio,
		glass = if atTv then glass else nil,
		normal = if atTv then normal else nil,
		frame = frame,
	}, if atTv then TV_KIND else "Ground")
	if not started then
		return
	end
	jumpscareView = view
	resetBody(view)
	FirstPersonCameraController.setHudHidden(true)
end

local function updateCatch(now: number)
	local pending = catchPendingUntil
	if not pending or jumpscareView then
		return
	end
	local view = caughtView()
	if not view and now >= pending then
		view = nearestView()
		catchPendingUntil = nil
	end
	if view then
		catchPendingUntil = nil
		startJumpscare(view)
	end
end

local function onCaughtChanged()
	if Players.LocalPlayer:GetAttribute(SETTINGS.CaughtAttribute) == true then
		catchPendingUntil = os.clock() + CATCH_WAIT
	else
		stopJumpscare(true)
	end
end

local function onRender(dt: number)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	updateCatch(now)
	for _, view in views do
		if not view.mesh.Parent then
			continue
		end
		applyPath(view)
		if view == jumpscareView then
			local act = MonsterJumpscare.direct(dt)
			view.act = act
			if act and act.root then
				view.root.CFrame = act.root
			end
		end
		updateTrick(view, now)
		updateCalls(view, dt, now)
		if view.hidden then
			continue
		end
		updateMotion(view, dt)
		updatePose(view, dt)
		local distance = (view.mesh.Position - eye).Magnitude
		local near = distance <= ANIMATE_RANGE or view == jumpscareView
		if near then
			animate(view, dt, now)
		end
		updateWarp(view, now)
		local skin = view.skin
		if skin and near then
			MonsterSkin.update(skin, dt, now, view.state, 1 - view.mesh.LocalTransparencyModifier, distance)
		end
		updateCrawl(view, dt)
		updateVoices(view, now)
	end
	if jumpscareView then
		MonsterJumpscare.shoot(dt)
	end
	updateGlitch(dt, now)
	updateMusic(dt, now)
end

function MonsterController.isCaught(): boolean
	return jumpscareView ~= nil
end

function MonsterController.start()
	if isStarted then
		return
	end
	isStarted = true
	table.insert(connections, CollectionService:GetInstanceAddedSignal(SETTINGS.Tag):Connect(function(model)
		task.spawn(addMonster, model)
	end))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(SETTINGS.Tag):Connect(removeMonster))
	for _, model in CollectionService:GetTagged(SETTINGS.Tag) do
		task.spawn(addMonster, model)
	end
	local player = Players.LocalPlayer
	table.insert(connections, player:GetAttributeChangedSignal(SETTINGS.CaughtAttribute):Connect(onCaughtChanged))
	table.insert(connections, player.CharacterRemoving:Connect(function()
		stopJumpscare(false)
	end))
	RunService:BindToRenderStep(ANIMATION_BIND, Enum.RenderPriority.Camera.Value + 15, onRender)
end

function MonsterController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	pcall(function()
		RunService:UnbindFromRenderStep(ANIMATION_BIND)
	end)
	stopJumpscare(false)
	MonsterJumpscare.clear()
	for model in views do
		removeMonster(model)
	end
	local current = glitch
	if current then
		current.gui:Destroy()
		if current.grade then
			current.grade:Destroy()
		end
		if current.glitchSound then
			current.glitchSound:Destroy()
		end
		if current.heartbeat then
			current.heartbeat:Destroy()
		end
		glitch = nil
	end
	music.chase = driveLoop(music.chase, MUSIC.ChaseName, 0)
	music.chaseLayer = driveLoop(music.chaseLayer, MUSIC.ChaseLayerName, 0)
	music.tension = driveLoop(music.tension, MUSIC.TensionName, 0)
	music.chaseLevel = 0
	music.chaseLayerLevel = 0
	music.tensionLevel = 0
	music.duck = 1
	music.duckUntil = 0
end

return MonsterController
