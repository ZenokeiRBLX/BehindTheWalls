local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local Modules = script.Parent.Parent:WaitForChild("Modules")
local BoneClip = require(Modules:WaitForChild("BoneClip"))
local MonsterSkin = require(Modules:WaitForChild("MonsterSkin"))

local LobbyMonstersController = {}

local SETTINGS = Config.Lobby.Monsters
local GLOW_NAME = "LobbyMonsterGlow"

type Range = { number }

type Joint = {
	name: string,
	bone: Bone?,
	motor: Motor6D?,
	degrees: number,
	seed: number,
	bind: CFrame?,
	pose: CFrame,
}

type LookLink = {
	joint: Joint,
	weight: number,
}

type PoseEntry = {
	name: string,
	weight: number,
	blend: number,
	hold: Range,
	rotations: { [Joint]: CFrame },
}

type ClipEntry = {
	clip: BoneClip.Clip,
	weight: number,
	speed: Range,
	loops: Range,
}

type ClipState = {
	entry: ClipEntry,
	time: number,
	speed: number,
	loopsLeft: number,
}

type Envelope = {
	startAt: number,
	attack: number,
	hold: number,
	release: number,
}

type Twitch = {
	joint: Joint,
	rotation: CFrame,
	envelope: Envelope,
}

type Follower = {
	part: BasePart,
	bone: Bone,
	offset: CFrame,
}

type MoonAct = {
	startAt: number,
	rise: number,
	stay: number,
	sink: number,
	duration: number,
	heading: number,
	center: Vector3,
	weavePhase: number,
	orbit: boolean,
	orbitRadius: number,
	orbitTurns: number,
	flickerOn: boolean,
	flickerUntil: number,
	flickerTarget: number,
	flickerLevel: number,
}

type Settings = {
	clips: { any }?,
	rootBone: string?,
	rootMotionScale: number,
	hover: any,
	watch: any,
	glitch: any,
	lurch: any,
	writhe: any,
	twitch: any,
	spasm: any,
	stutter: any,
	peek: any,
	glow: any,
	joints: { any },
	skin: any,
	poses: any,
	look: any,
	moon: any,
}

type Monster = {
	model: Model,
	settings: Settings,
	rng: Random,
	phase: number,
	anchor: CFrame,
	home: CFrame,
	veil: number,
	act: MoonAct?,
	pivotOffset: CFrame,
	reference: Vector3?,
	parts: { BasePart },
	partModifiers: { [BasePart]: number },
	joints: { Joint },
	twitchJoints: { Joint },
	followers: { Follower },
	clips: { ClipEntry },
	current: ClipState?,
	previous: ClipState?,
	fade: number,
	stutterUntil: number,
	stutterSkip: number,
	nextStutterAt: number,
	writheTime: number,
	spasm: Envelope?,
	nextSpasmAt: number,
	twitches: { Twitch },
	nextTwitchAt: number,
	glitchBurstsLeft: number,
	glitchActiveUntil: number,
	nextGlitchAt: number,
	glitchOffset: Vector3,
	glitchRotation: CFrame,
	vanished: boolean,
	lurch: Envelope?,
	nextLurchAt: number,
	peek: Envelope?,
	nextPeekAt: number,
	poses: { PoseEntry },
	posesByName: { [string]: PoseEntry },
	pose: PoseEntry?,
	poseBlend: number,
	nextPoseAt: number,
	lookChain: { LookLink },
	lookMesh: BasePart?,
	lookHead: Joint?,
	lookDirection: Vector3?,
	yaw: number,
	accumulator: number,
	light: PointLight?,
	lightAttachment: Attachment?,
	skin: MonsterSkin.Skin?,
	skinState: string,
	skinDistance: number,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local monsters: { [Model]: Monster } = {}
local folderRef: Instance? = nil
local moonRng = Random.new()
local moonActor: Monster? = nil
local moonLast: Monster? = nil
local moonNextAt = 0

local function between(rng: Random, range: Range): number
	return rng:NextNumber(range[1], range[2])
end

local function betweenInteger(rng: Random, range: Range): number
	return rng:NextInteger(math.floor(range[1]), math.floor(range[2]))
end

local function merged(base: { [string]: any }, override: { [string]: any }?): { [string]: any }
	if not override then
		return base
	end
	local result = table.clone(base)
	for key, value in override do
		result[key] = value
	end
	return result
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function envelopeWeight(envelope: Envelope, now: number): number
	local elapsed = now - envelope.startAt
	if elapsed < 0 then
		return 0
	end
	if elapsed < envelope.attack then
		return elapsed / envelope.attack
	end
	elapsed -= envelope.attack
	if elapsed < envelope.hold then
		return 1
	end
	elapsed -= envelope.hold
	if elapsed < envelope.release then
		local alpha = 1 - elapsed / envelope.release
		return alpha * alpha
	end
	return 0
end

local function envelopeDone(envelope: Envelope, now: number): boolean
	return now - envelope.startAt >= envelope.attack + envelope.hold + envelope.release
end

local function resolveSettings(model: Model): Settings
	local key = model:GetAttribute(SETTINGS.TypeAttribute)
	local entry = SETTINGS.Types[if type(key) == "string" then key else model.Name] or {}
	return {
		clips = entry.Clips,
		rootBone = entry.RootBone,
		rootMotionScale = entry.RootMotionScale or 1,
		hover = merged(SETTINGS.Hover, entry.Hover),
		watch = merged(SETTINGS.Watch, entry.Watch),
		glitch = merged(SETTINGS.Glitch, entry.Glitch),
		lurch = merged(SETTINGS.Lurch, entry.Lurch),
		writhe = merged(SETTINGS.Writhe, entry.Writhe),
		twitch = merged(SETTINGS.Twitch, entry.Twitch),
		spasm = merged(SETTINGS.Spasm, entry.Spasm),
		stutter = merged(SETTINGS.Stutter, entry.Stutter),
		peek = merged(SETTINGS.Peek, entry.Peek),
		glow = merged(SETTINGS.Glow, entry.Glow),
		joints = entry.Joints or {},
		skin = entry.Skin,
		poses = entry.Poses,
		look = entry.Look,
		moon = entry.Moon,
	}
end

local function minRotation(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	local sine = axis.Magnitude
	local cosine = from:Dot(to)
	if sine < 1e-5 then
		if cosine > 0 then
			return CFrame.identity
		end
		local reference = if math.abs(from.X) < 0.9 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
		return CFrame.fromAxisAngle(reference:Cross(from).Unit, math.pi)
	end
	return CFrame.fromAxisAngle(axis / sine, math.atan2(sine, cosine))
end

local function bindFrame(bone: Bone): CFrame?
	local mesh = bone:FindFirstAncestorWhichIsA("BasePart")
	if not mesh then
		return nil
	end
	return mesh.CFrame:ToObjectSpace(bone.WorldCFrame)
end

local function jointDegrees(name: string, settings: Settings): number
	for _, rule in settings.joints do
		if string.find(name, rule.Pattern) then
			return rule.Degrees
		end
	end
	return settings.writhe.Degrees
end

local function matchesAny(name: string, patterns: { string }): boolean
	for _, pattern in patterns do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

local function collectJoints(monster: Monster)
	local settings = monster.settings
	local rng = monster.rng
	for _, descendant in monster.model:GetDescendants() do
		local joint: Joint? = nil
		if descendant:IsA("Bone") then
			joint = {
				name = descendant.Name,
				bone = descendant,
				motor = nil,
				degrees = jointDegrees(descendant.Name, settings),
				seed = rng:NextNumber(0, 1000),
				bind = bindFrame(descendant),
				pose = CFrame.identity,
			}
		elseif descendant:IsA("Motor6D") and descendant.Part1 then
			local name = (descendant.Part1 :: BasePart).Name
			joint = {
				name = name,
				bone = nil,
				motor = descendant,
				degrees = jointDegrees(name, settings),
				seed = rng:NextNumber(0, 1000),
				bind = nil,
				pose = CFrame.identity,
			}
		end
		if joint then
			table.insert(monster.joints, joint)
			if matchesAny(joint.name, settings.twitch.Patterns) then
				table.insert(monster.twitchJoints, joint)
			end
		end
	end
end

local function collectClips(monster: Monster)
	local model = monster.model
	local settings = monster.settings
	local scale = model:GetScale()
	local function add(sequence: Instance?, weight: number, speed: Range, loops: Range)
		if sequence and sequence:IsA("KeyframeSequence") then
			table.insert(monster.clips, {
				clip = BoneClip.build(sequence, settings.rootBone, settings.rootMotionScale, scale),
				weight = weight,
				speed = speed,
				loops = loops,
			})
		end
	end
	if settings.clips then
		for _, spec in settings.clips do
			local sequence = model:FindFirstChild(spec.Name, true)
			if not sequence then
				warn(`LobbyMonstersController: {model.Name} has no animation named {spec.Name}`)
			end
			add(sequence, spec.Weight or 1, spec.Speed or { 1, 1 }, spec.Loops or { 1, 1 })
		end
		return
	end
	for _, descendant in model:GetDescendants() do
		add(descendant, 1, { 0.8, 1.1 }, { 1, 3 })
	end
end

local function collectFollowers(monster: Monster)
	local bones: { [string]: Bone } = {}
	for _, joint in monster.joints do
		if joint.bone then
			bones[joint.name] = joint.bone
		end
	end
	for _, descendant in monster.model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local boneName = descendant:GetAttribute(SETTINGS.FollowAttribute)
			local bone = if type(boneName) == "string" then bones[boneName] else nil
			if bone then
				table.insert(monster.followers, {
					part = descendant,
					bone = bone,
					offset = bone.TransformedWorldCFrame:ToObjectSpace(descendant.CFrame),
				})
			end
		end
	end
end

local function collectPoses(monster: Monster)
	local spec = monster.settings.poses
	if not spec then
		return
	end
	local byName: { [string]: Joint } = {}
	for _, joint in monster.joints do
		if joint.bone then
			byName[joint.name] = joint
		end
	end
	local tips = spec.Tips or {}
	for _, poseSpec in spec.List do
		local rotations: { [Joint]: CFrame } = {}
		for _, joint in monster.joints do
			local bind = joint.bind
			if not bind then
				continue
			end
			local rotation = CFrame.identity
			local changed = false
			local aim = poseSpec.Aim and poseSpec.Aim[joint.name]
			local tip = byName[tips[joint.name] or ""]
			if aim and tip and tip.bind then
				local rest = (tip.bind :: CFrame).Position - bind.Position
				if rest.Magnitude > 1e-3 and aim.Magnitude > 1e-3 then
					rotation = minRotation(rest.Unit, aim.Unit)
					changed = true
				end
			end
			for _, turn in poseSpec.Turn or {} do
				if string.find(joint.name, turn.Pattern) then
					local degrees = turn.Degrees
					rotation = CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z)) * rotation
					changed = true
				end
			end
			if changed then
				local frame = bind.Rotation
				rotations[joint] = frame:Inverse() * rotation * frame
			end
		end
		local entry: PoseEntry = {
			name = poseSpec.Name,
			weight = poseSpec.Weight or 1,
			blend = poseSpec.Blend or spec.Blend or 2,
			hold = poseSpec.Hold or spec.Hold or { 3, 5 },
			rotations = rotations,
		}
		table.insert(monster.poses, entry)
		monster.posesByName[entry.name] = entry
	end
end

local function collectLook(monster: Monster)
	local spec = monster.settings.look
	if not spec then
		return
	end
	local byName: { [string]: Joint } = {}
	for _, joint in monster.joints do
		if joint.bone and joint.bind then
			byName[joint.name] = joint
		end
	end
	for _, link in spec.Chain do
		local joint = byName[link.Name]
		if joint then
			table.insert(monster.lookChain, { joint = joint, weight = link.Weight })
		end
	end
	local last = monster.lookChain[#monster.lookChain]
	if last and last.joint.bone then
		monster.lookHead = last.joint
		monster.lookMesh = (last.joint.bone :: Bone):FindFirstAncestorWhichIsA("BasePart")
	end
end

local function lookRotations(monster: Monster, dt: number, cameraPosition: Vector3): { [Joint]: CFrame }
	local rotations: { [Joint]: CFrame } = {}
	local spec = monster.settings.look
	local mesh = monster.lookMesh
	local head = monster.lookHead
	if not (spec and mesh and head and head.bind) then
		return rotations
	end
	local origin = mesh.CFrame * (head.bind :: CFrame).Position
	local wanted = mesh.CFrame:VectorToObjectSpace(cameraPosition - origin)
	if wanted.Magnitude > 1e-3 then
		local target = wanted.Unit
		local current = monster.lookDirection or target
		local blended = current:Lerp(target, 1 - math.exp(-spec.Smoothing * dt))
		monster.lookDirection = if blended.Magnitude > 1e-3 then blended.Unit else target
	end
	local direction = monster.lookDirection
	if not direction then
		return rotations
	end
	local forward = spec.Forward.Unit
	local axis = forward:Cross(direction)
	local sine = axis.Magnitude
	if sine < 1e-4 then
		return rotations
	end
	local angle = math.min(math.atan2(sine, forward:Dot(direction)), math.rad(spec.MaxDegrees))
	axis /= sine
	for _, link in monster.lookChain do
		local frame = (link.joint.bind :: CFrame).Rotation
		rotations[link.joint] = frame:Inverse() * CFrame.fromAxisAngle(axis, angle * link.weight) * frame
	end
	return rotations
end

local function pickWeighted<T>(rng: Random, list: { T }, weightOf: (T) -> number, avoid: T?): T?
	if #list == 0 then
		return nil
	end
	local total = 0
	for _, entry in list do
		if entry ~= avoid or #list == 1 then
			total += weightOf(entry)
		end
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in list do
		if entry ~= avoid or #list == 1 then
			roll -= weightOf(entry)
			if roll <= 0 then
				return entry
			end
		end
	end
	return list[#list]
end

local function clipWeight(entry: ClipEntry): number
	return entry.weight
end

local function poseWeight(entry: PoseEntry): number
	return entry.weight
end

local function pickClip(monster: Monster, avoid: ClipEntry?): ClipEntry?
	return pickWeighted(monster.rng, monster.clips, clipWeight, avoid)
end

local function startPose(monster: Monster, entry: PoseEntry, holdSeconds: number, now: number)
	monster.pose = entry
	monster.poseBlend = entry.blend
	monster.nextPoseAt = now + holdSeconds
end

local function startClip(monster: Monster, entry: ClipEntry)
	if monster.current then
		monster.previous = monster.current
		monster.fade = 0
	else
		monster.fade = 1
	end
	monster.current = {
		entry = entry,
		time = monster.rng:NextNumber(0, entry.clip.length * 0.25),
		speed = between(monster.rng, entry.speed),
		loopsLeft = betweenInteger(monster.rng, entry.loops),
	}
end

local function placeLight(monster: Monster, primary: BasePart)
	local glow = monster.settings.glow
	local towards = Vector3.zAxis
	if monster.reference then
		local direction = flat((monster.reference :: Vector3) - monster.anchor.Position)
		if direction.Magnitude > 0.01 then
			towards = direction.Unit
		end
	end
	local world = monster.anchor.Position + towards * glow.Forward + Vector3.yAxis * glow.Lift
	local attachment = Instance.new("Attachment")
	attachment.Name = GLOW_NAME
	attachment.Position = primary.CFrame:PointToObjectSpace(world)
	attachment.Parent = primary
	local light = Instance.new("PointLight")
	light.Color = glow.Color
	light.Brightness = glow.Brightness
	light.Range = glow.Range
	light.Shadows = false
	light.Parent = attachment
	monster.lightAttachment = attachment
	monster.light = light
end

local function primaryPart(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
	if mesh then
		return mesh
	end
	return model:FindFirstChildWhichIsA("BasePart", true)
end

local function setVanished(monster: Monster, vanished: boolean)
	if monster.vanished == vanished then
		return
	end
	monster.vanished = vanished
	if monster.settings.moon then
		return
	end
	for _, part in monster.parts do
		part.LocalTransparencyModifier = if vanished then 1 else monster.partModifiers[part] or 0
	end
	if monster.light then
		(monster.light :: PointLight).Enabled = not vanished
	end
end

local function setup(model: Model)
	if monsters[model] then
		return
	end
	local primary = primaryPart(model)
	if not primary then
		return
	end
	local settings = resolveSettings(model)
	local rng = Random.new()
	local boxCFrame, _ = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local anchorPosition = boxCFrame.Position
	local spot = folderRef and (folderRef :: Instance):FindFirstChild(model.Name .. SETTINGS.SpotSuffix)
	if spot and spot:IsA("BasePart") then
		anchorPosition = spot.Position
		pivot += anchorPosition - boxCFrame.Position
		model:PivotTo(pivot)
	end
	local anchor = CFrame.new(anchorPosition) * pivot.Rotation
	local reference = Workspace:FindFirstChild(SETTINGS.ReferenceName)
	local now = os.clock()
	local monster: Monster = {
		model = model,
		settings = settings,
		rng = rng,
		phase = rng:NextNumber(0, 2 * math.pi),
		anchor = anchor,
		home = anchor,
		veil = if settings.moon then 1 else 0,
		act = nil,
		pivotOffset = anchor:ToObjectSpace(pivot),
		reference = if reference and reference:IsA("BasePart") then reference.Position else nil,
		parts = {},
		partModifiers = {},
		joints = {},
		twitchJoints = {},
		followers = {},
		clips = {},
		current = nil,
		previous = nil,
		fade = 1,
		stutterUntil = 0,
		stutterSkip = 0,
		nextStutterAt = now + between(rng, settings.stutter.Interval),
		writheTime = rng:NextNumber(0, 100),
		spasm = nil,
		nextSpasmAt = now + between(rng, settings.spasm.Interval),
		twitches = {},
		nextTwitchAt = now + between(rng, settings.twitch.Interval),
		glitchBurstsLeft = 0,
		glitchActiveUntil = 0,
		nextGlitchAt = now + between(rng, settings.glitch.Interval),
		glitchOffset = Vector3.zero,
		glitchRotation = CFrame.identity,
		vanished = false,
		lurch = nil,
		nextLurchAt = now + between(rng, settings.lurch.Interval),
		peek = nil,
		nextPeekAt = now + between(rng, settings.peek.Interval),
		poses = {},
		posesByName = {},
		pose = nil,
		poseBlend = 2,
		nextPoseAt = now,
		lookChain = {},
		lookMesh = nil,
		lookHead = nil,
		lookDirection = nil,
		yaw = 0,
		accumulator = 0,
		light = nil,
		lightAttachment = nil,
		skin = nil,
		skinState = "Searching",
		skinDistance = 0,
	}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			table.insert(monster.parts, descendant)
			monster.partModifiers[descendant] = descendant.LocalTransparencyModifier
			if settings.moon then
				descendant.LocalTransparencyModifier = 1
			end
		end
	end
	collectJoints(monster)
	collectClips(monster)
	collectFollowers(monster)
	collectPoses(monster)
	collectLook(monster)
	local first = pickClip(monster, nil)
	if first then
		startClip(monster, first)
	end
	local skin = settings.skin
	if skin and primary:IsA("MeshPart") then
		local monsterType = Config.Monsters.Types[skin.Settings]
		if monsterType and monsterType.Skin then
			monster.skin = MonsterSkin.attach(primary, monsterType.Skin)
			monster.skinState = skin.State or "Searching"
			monster.skinDistance = skin.Distance or 0
		end
	end
	if settings.glow.Enabled ~= false then
		placeLight(monster, primary)
	end
	monsters[model] = monster
end

local function restore(monster: Monster)
	for _, joint in monster.joints do
		if joint.bone then
			(joint.bone :: Bone).Transform = CFrame.identity
		elseif joint.motor then
			(joint.motor :: Motor6D).Transform = CFrame.identity
		end
	end
	monster.vanished = false
	monster.veil = 0
	monster.act = nil
	for _, part in monster.parts do
		part.LocalTransparencyModifier = monster.partModifiers[part] or 0
	end
	if monster.light then
		(monster.light :: PointLight).Enabled = true
	end
	if monster.skin then
		MonsterSkin.detach(monster.skin :: MonsterSkin.Skin)
	end
	if monster.lightAttachment then
		(monster.lightAttachment :: Attachment):Destroy()
	end
	if monster.model.Parent then
		monster.model:PivotTo(monster.home * monster.pivotOffset)
	end
end

local function teardown(model: Model)
	local monster = monsters[model]
	if not monster then
		return
	end
	monsters[model] = nil
	restore(monster)
end

local function updateEvents(monster: Monster, now: number)
	local settings = monster.settings
	local rng = monster.rng

	local glitch = settings.glitch
	if glitch.Enabled then
		if now >= monster.glitchActiveUntil and (monster.glitchOffset ~= Vector3.zero or monster.vanished) then
			monster.glitchOffset = Vector3.zero
			monster.glitchRotation = CFrame.identity
			setVanished(monster, false)
		end
		if now >= monster.nextGlitchAt then
			if monster.glitchBurstsLeft <= 0 then
				monster.glitchBurstsLeft = betweenInteger(rng, glitch.Bursts)
			end
			monster.glitchBurstsLeft -= 1
			local hold = between(rng, glitch.Hold)
			monster.glitchActiveUntil = now + hold
			if rng:NextNumber() < glitch.VanishChance then
				setVanished(monster, true)
			else
				monster.glitchOffset = rng:NextUnitVector() * glitch.Offset * rng:NextNumber(0.4, 1)
				local degrees = glitch.Degrees
				monster.glitchRotation = CFrame.Angles(
					math.rad(rng:NextNumber(-degrees, degrees)),
					math.rad(rng:NextNumber(-degrees, degrees)),
					math.rad(rng:NextNumber(-degrees, degrees))
				)
			end
			if monster.glitchBurstsLeft > 0 then
				monster.nextGlitchAt = monster.glitchActiveUntil + between(rng, glitch.Gap)
			else
				monster.nextGlitchAt = now + between(rng, glitch.Interval)
			end
		end
	end

	local lurch = settings.lurch
	if lurch.Enabled then
		if monster.lurch and envelopeDone(monster.lurch :: Envelope, now) then
			monster.lurch = nil
		end
		if not monster.lurch and now >= monster.nextLurchAt then
			monster.lurch = {
				startAt = now,
				attack = lurch.InSeconds,
				hold = between(rng, lurch.Hold),
				release = lurch.OutSeconds,
			}
			monster.nextLurchAt = now + between(rng, lurch.Interval)
		end
	end

	local spasm = settings.spasm
	if spasm.Enabled then
		if monster.spasm and envelopeDone(monster.spasm :: Envelope, now) then
			monster.spasm = nil
		end
		if not monster.spasm and now >= monster.nextSpasmAt then
			monster.spasm = {
				startAt = now,
				attack = spasm.Attack,
				hold = between(rng, spasm.Hold),
				release = spasm.Release,
			}
			monster.nextSpasmAt = now + between(rng, spasm.Interval)
		end
	end

	local twitch = settings.twitch
	for index = #monster.twitches, 1, -1 do
		if envelopeDone(monster.twitches[index].envelope, now) then
			table.remove(monster.twitches, index)
		end
	end
	if now >= monster.nextTwitchAt and #monster.twitchJoints > 0 then
		local joint = monster.twitchJoints[rng:NextInteger(1, #monster.twitchJoints)]
		local degrees = twitch.Degrees
		table.insert(monster.twitches, {
			joint = joint,
			rotation = CFrame.Angles(
				math.rad(rng:NextNumber(-degrees, degrees)),
				math.rad(rng:NextNumber(-degrees, degrees)),
				math.rad(rng:NextNumber(-degrees, degrees) * 0.5)
			),
			envelope = {
				startAt = now,
				attack = twitch.Attack,
				hold = between(rng, twitch.Hold),
				release = twitch.Release,
			},
		})
		monster.nextTwitchAt = now + between(rng, twitch.Interval)
	end

	local stutter = settings.stutter
	if stutter.Enabled and monster.current and now >= monster.nextStutterAt and now >= monster.stutterUntil then
		monster.stutterUntil = now + between(rng, stutter.Hold)
		monster.stutterSkip = between(rng, stutter.Skip)
		monster.nextStutterAt = monster.stutterUntil + between(rng, stutter.Interval)
	end

	local peek = settings.peek
	if peek.Enabled then
		if monster.peek and envelopeDone(monster.peek :: Envelope, now) then
			monster.peek = nil
		end
		if not monster.peek and now >= monster.nextPeekAt then
			local envelope: Envelope = {
				startAt = now,
				attack = peek.DownSeconds,
				hold = between(rng, peek.Hidden),
				release = peek.UpSeconds,
			}
			local duration = envelope.attack + envelope.hold + envelope.release
			monster.peek = envelope
			monster.nextPeekAt = now + duration + between(rng, peek.Interval)
			local entry = if peek.Pose then monster.posesByName[peek.Pose] else nil
			if entry then
				startPose(monster, entry, duration + between(rng, entry.hold), now)
			end
		end
	end

	if #monster.poses > 0 and now >= monster.nextPoseAt then
		local entry = pickWeighted(rng, monster.poses, poseWeight, monster.pose)
		if entry then
			startPose(monster, entry, between(rng, entry.hold), now)
		end
	end
end

local function smoothEnvelope(envelope: Envelope, now: number): number
	local elapsed = now - envelope.startAt
	local alpha
	if elapsed < envelope.attack then
		alpha = elapsed / envelope.attack
	elseif elapsed < envelope.attack + envelope.hold then
		alpha = 1
	else
		alpha = 1 - math.clamp((elapsed - envelope.attack - envelope.hold) / envelope.release, 0, 1)
	end
	alpha = math.clamp(alpha, 0, 1)
	return alpha * alpha * (3 - 2 * alpha)
end

local function advanceClip(state: ClipState, dt: number): boolean
	local length = state.entry.clip.length
	state.time += dt * state.speed
	if state.time >= length then
		state.loopsLeft -= 1
		state.time %= length
		return state.loopsLeft <= 0
	end
	return false
end

local function updateClips(monster: Monster, dt: number, now: number)
	local current = monster.current
	if not current then
		return
	end
	local holding = now < monster.stutterUntil
	if not holding and monster.stutterSkip > 0 then
		current.time = (current.time + monster.stutterSkip) % current.entry.clip.length
		monster.stutterSkip = 0
	end
	local finished = if holding then false else advanceClip(current, dt)
	local previous = monster.previous
	if previous then
		advanceClip(previous, dt)
		monster.fade = math.min(monster.fade + dt / SETTINGS.Crossfade, 1)
		if monster.fade >= 1 then
			monster.previous = nil
		end
	end
	if finished then
		local nextEntry = pickClip(monster, current.entry)
		if nextEntry then
			startClip(monster, nextEntry)
		end
	end
end

local function clipPose(monster: Monster, name: string): CFrame
	local current = monster.current
	if not current then
		return CFrame.identity
	end
	local track = current.entry.clip.tracks[name]
	local pose = if track then BoneClip.sample(track, current.time) else CFrame.identity
	local previous = monster.previous
	if previous and monster.fade < 1 then
		local previousTrack = previous.entry.clip.tracks[name]
		local previousPose = if previousTrack then BoneClip.sample(previousTrack, previous.time) else CFrame.identity
		pose = previousPose:Lerp(pose, monster.fade)
	end
	return pose
end

local function noise(seed: number, time: number, axis: number): number
	return math.clamp(math.noise(seed, time, axis) * 2, -1, 1)
end

local function updateJoints(monster: Monster, dt: number, now: number, cameraPosition: Vector3)
	local settings = monster.settings
	local spasmLevel = if monster.spasm then envelopeWeight(monster.spasm :: Envelope, now) else 0
	local spasm = settings.spasm
	local amplitude = 1 + spasmLevel * (spasm.Scale - 1)
	monster.writheTime += dt * settings.writhe.Speed * (1 + spasmLevel * (spasm.SpeedScale - 1))
	local time = monster.writheTime

	local twitchByJoint: { [Joint]: CFrame } = {}
	for _, twitch in monster.twitches do
		local weight = envelopeWeight(twitch.envelope, now)
		local existing = twitchByJoint[twitch.joint] or CFrame.identity
		twitchByJoint[twitch.joint] = existing * CFrame.identity:Lerp(twitch.rotation, weight)
	end

	local pose = monster.pose
	local poseAlpha = 1 - math.exp(-monster.poseBlend * dt)
	local hasPoses = #monster.poses > 0
	local looks = lookRotations(monster, dt, cameraPosition)

	for _, joint in monster.joints do
		local degrees = joint.degrees * amplitude
		local transform = clipPose(monster, joint.name)
		if hasPoses then
			local target = if pose then pose.rotations[joint] or CFrame.identity else CFrame.identity
			joint.pose = joint.pose:Lerp(target, poseAlpha)
			transform = joint.pose * transform
		end
		if degrees > 0 then
			transform *= CFrame.Angles(
				math.rad(noise(joint.seed, time, 0.1) * degrees),
				math.rad(noise(joint.seed, time, 17.3) * degrees),
				math.rad(noise(joint.seed, time, 41.9) * degrees)
			)
		end
		local twitch = twitchByJoint[joint]
		if twitch then
			transform *= twitch
		end
		local look = looks[joint]
		if look then
			transform = look * transform
		end
		if joint.bone then
			(joint.bone :: Bone).Transform = transform
		elseif joint.motor then
			(joint.motor :: Motor6D).Transform = transform
		end
	end
end

local function updateBody(monster: Monster, dt: number, now: number, cameraPosition: Vector3)
	local settings = monster.settings
	local hover = settings.hover
	local phase = monster.phase
	local tau = 2 * math.pi
	local bob = math.sin(now * tau / hover.Seconds + phase) * hover.Height
	local driftX = math.sin(now * tau / hover.DriftSeconds + phase * 2) * hover.Drift
	local driftZ = math.cos(now * tau / (hover.DriftSeconds * 1.3) + phase) * hover.Drift
	local swayPitch = math.sin(now * tau / hover.SwaySeconds + phase) * hover.SwayDegrees
	local swayRoll = math.cos(now * tau / (hover.SwaySeconds * 0.8) + phase * 3) * hover.SwayDegrees

	local anchorPosition = monster.anchor.Position
	local toCamera = flat(cameraPosition - anchorPosition)
	local cameraDirection = if toCamera.Magnitude > 0.01 then toCamera.Unit else Vector3.zAxis

	local targetYaw = 0
	if monster.reference and not settings.moon then
		local toReference = flat((monster.reference :: Vector3) - anchorPosition)
		if toReference.Magnitude > 0.01 then
			local from = toReference.Unit
			local angle = math.atan2(from:Cross(cameraDirection).Y, from:Dot(cameraDirection))
			targetYaw = math.clamp(angle, -math.rad(settings.watch.MaxDegrees), math.rad(settings.watch.MaxDegrees))
		end
	end
	monster.yaw += (targetYaw - monster.yaw) * (1 - math.exp(-settings.watch.Smoothing * dt))

	local lurchWeight = if monster.lurch then envelopeWeight(monster.lurch :: Envelope, now) else 0
	local lurchAxis = Vector3.yAxis:Cross(cameraDirection)
	local lurchRotation = if lurchWeight > 0 and lurchAxis.Magnitude > 0.01
		then CFrame.fromAxisAngle(lurchAxis.Unit, math.rad(settings.lurch.Degrees * lurchWeight))
		else CFrame.identity

	local sink = if monster.peek then smoothEnvelope(monster.peek :: Envelope, now) * settings.peek.Depth else 0

	local position = anchorPosition
		+ Vector3.new(driftX, bob - sink, driftZ)
		+ cameraDirection * settings.lurch.Distance * lurchWeight
		+ monster.glitchOffset
	local rotation = CFrame.fromAxisAngle(Vector3.yAxis, monster.yaw)
		* lurchRotation
		* monster.anchor.Rotation
		* CFrame.Angles(math.rad(swayPitch), 0, math.rad(swayRoll))
		* monster.glitchRotation
	monster.model:PivotTo(CFrame.new(position) * rotation * monster.pivotOffset)

	for _, follower in monster.followers do
		follower.part.CFrame = follower.bone.TransformedWorldCFrame * follower.offset
	end

	local light = monster.light
	if light and not monster.vanished then
		local glow = settings.glow
		local flicker = math.clamp(math.noise(phase, now * glow.FlickerSpeed, 3.7) * 2, -1, 1)
		light.Brightness = glow.Brightness * (1 - glow.Flicker * (0.5 + 0.5 * flicker))
	end
end

local function moonWeight(monster: Monster): number
	return monster.settings.moon.Weight or 1
end

local function moonAnchor(monster: Monster): CFrame
	local moon = monster.settings.moon
	local eye = SETTINGS.Moon.Eye
	local center = eye + Lighting:GetMoonDirection() * moon.Distance
	return CFrame.lookAt(center, eye) * CFrame.new(moon.Offset or Vector3.zero)
end

local function startMoonAct(monster: Monster, now: number)
	local settings = monster.settings
	local moon = settings.moon
	local rng = monster.rng
	local rise, stay, sink = 0, 0, 0
	local heading = 0
	local center = Vector3.zero
	local orbit = false
	local orbitRadius = 0
	local orbitTurns = 0
	if moon.Act == "Cross" then
		heading = rng:NextNumber(0, 2 * math.pi)
		orbit = rng:NextNumber() < (moon.OrbitChance or 0)
		if orbit then
			stay = between(rng, moon.OrbitSeconds)
			orbitRadius = between(rng, moon.OrbitRadius)
			orbitTurns = between(rng, moon.OrbitTurns) * (if rng:NextNumber() < 0.5 then -1 else 1)
		else
			stay = between(rng, moon.Seconds)
			local wander = moon.Wander or 0
			center = Vector3.new(rng:NextNumber(-wander, wander), rng:NextNumber(-wander, wander), 0)
		end
	else
		rise = moon.RiseSeconds
		stay = between(rng, moon.Stay)
		sink = moon.SinkSeconds
	end
	monster.act = {
		startAt = now,
		rise = rise,
		stay = stay,
		sink = sink,
		duration = rise + stay + sink,
		heading = heading,
		center = center,
		weavePhase = rng:NextNumber(0, 2 * math.pi),
		orbit = orbit,
		orbitRadius = orbitRadius,
		orbitTurns = orbitTurns,
		flickerOn = false,
		flickerUntil = now,
		flickerTarget = 0,
		flickerLevel = 0,
	}
	monster.nextGlitchAt = now + between(rng, settings.glitch.Interval)
	monster.nextLurchAt = now + between(rng, settings.lurch.Interval)
	monster.nextPeekAt = now + between(rng, settings.peek.Interval)
	monster.nextSpasmAt = now + between(rng, settings.spasm.Interval)
	monster.nextTwitchAt = now + between(rng, settings.twitch.Interval)
	monster.nextPoseAt = now
end

local function endMoonAct(monster: Monster)
	monster.act = nil
	monster.glitchOffset = Vector3.zero
	monster.glitchRotation = CFrame.identity
	monster.vanished = false
	monster.veil = 1
end

local function moonFlicker(monster: Monster, act: MoonAct, dt: number, now: number): number
	local flicker = monster.settings.moon.Flicker or SETTINGS.Moon.Flicker
	local rng = monster.rng
	if now >= act.flickerUntil then
		act.flickerOn = not act.flickerOn
		if act.flickerOn then
			act.flickerUntil = now + between(rng, flicker.On)
			act.flickerTarget = between(rng, flicker.Strength)
		else
			local blink = rng:NextNumber() < flicker.BlinkChance
			act.flickerUntil = now + between(rng, if blink then flicker.Blink else flicker.Off)
			act.flickerTarget = 0
		end
	end
	local seconds = if act.flickerTarget > act.flickerLevel then flicker.FadeIn else flicker.FadeOut
	act.flickerLevel += (act.flickerTarget - act.flickerLevel) * (1 - math.exp(-dt / math.max(seconds, 1e-3)))
	return act.flickerLevel
end

local function moonPath(moon: any, act: MoonAct, alpha: number): Vector3
	local sway = math.sin(alpha * (moon.WeaveTurns or 0) * 2 * math.pi + act.weavePhase) * (moon.Weave or 0)
	if act.orbit then
		local blend = math.clamp(math.min(alpha, 1 - alpha) / (moon.OrbitBlend or 0.2), 0, 1)
		blend = blend * blend * (3 - 2 * blend)
		local radius = moon.Span + (act.orbitRadius - moon.Span) * blend + sway * 0.5
		local angle = act.heading + alpha * act.orbitTurns * 2 * math.pi
		return Vector3.new(math.cos(angle), math.sin(angle), 0) * radius
	end
	local forward = Vector3.new(math.cos(act.heading), math.sin(act.heading), 0)
	local across = Vector3.new(-forward.Y, forward.X, 0)
	return act.center + forward * ((alpha * 2 - 1) * moon.Span) + across * sway
end

local function moonPlacement(monster: Monster, act: MoonAct, now: number): (CFrame, number)
	local moon = monster.settings.moon
	local elapsed = now - act.startAt
	local edge = math.clamp(math.min(elapsed, act.duration - elapsed) / (moon.FadeSeconds or 1), 0, 1)
	if moon.Act == "Cross" then
		local alpha = math.clamp(elapsed / act.duration, 0, 1)
		local position = moonPath(moon, act, alpha)
		local travel = moonPath(moon, act, alpha + 0.002) - moonPath(moon, act, alpha - 0.002)
		local facing = if travel.Magnitude > 1e-4 then travel.Unit else Vector3.xAxis
		return CFrame.fromMatrix(position, Vector3.new(facing.Y, -facing.X, 0), -Vector3.zAxis, facing), edge
	end
	local level
	if elapsed < act.rise then
		level = elapsed / act.rise
	elseif elapsed < act.rise + act.stay then
		level = 1
	else
		level = 1 - math.clamp((elapsed - act.rise - act.stay) / act.sink, 0, 1)
	end
	level = level * level * (3 - 2 * level)
	return CFrame.new(0, -(1 - level) * moon.Sink, 0), edge
end

local function stepMoon(dt: number, now: number)
	local actor = moonActor
	if actor then
		local act = actor.act
		if monsters[actor.model] ~= actor or not actor.model.Parent or not act or now - act.startAt >= act.duration then
			if monsters[actor.model] == actor then
				endMoonAct(actor)
			end
			actor = nil
			moonActor = nil
			moonNextAt = now + between(moonRng, SETTINGS.Moon.Gap)
		end
	end
	if not actor and now >= moonNextAt then
		local candidates: { Monster } = {}
		for model, monster in monsters do
			if monster.settings.moon and model.Parent then
				table.insert(candidates, monster)
			end
		end
		local chosen = pickWeighted(moonRng, candidates, moonWeight, moonLast)
		if chosen then
			startMoonAct(chosen, now)
			actor = chosen
			moonActor = chosen
			moonLast = chosen
		else
			moonNextAt = now + 1
		end
	end
	if actor then
		local act = actor.act :: MoonAct
		local offset, edge = moonPlacement(actor, act, now)
		actor.anchor = moonAnchor(actor) * offset
		actor.veil = 1 - edge * moonFlicker(actor, act, dt, now) * (actor.settings.moon.Opacity or 1)
		updateBody(actor, dt, now, SETTINGS.Moon.Eye)
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraPosition = camera.CFrame.Position
	local now = os.clock()
	local interval = 1 / SETTINGS.UpdateRate
	stepMoon(dt, now)
	for model, monster in monsters do
		if not model.Parent then
			continue
		end
		local followsMoon = monster.settings.moon ~= nil
		local viewer = cameraPosition
		if followsMoon then
			if monster ~= moonActor then
				continue
			end
			viewer = SETTINGS.Moon.Eye
		else
			local distance = (cameraPosition - monster.anchor.Position).Magnitude
			if distance > SETTINGS.Radius then
				continue
			end
		end
		updateEvents(monster, now)
		if not followsMoon then
			updateBody(monster, dt, now, cameraPosition)
		end
		monster.accumulator += dt
		if monster.accumulator >= interval then
			local elapsed = math.min(monster.accumulator, 0.25)
			monster.accumulator = 0
			updateClips(monster, elapsed, now)
			updateJoints(monster, elapsed, now, viewer)
			if monster.skin then
				MonsterSkin.update(monster.skin :: MonsterSkin.Skin, elapsed, now, monster.skinState, 1, monster.skinDistance)
			end
		end
	end
end

local function watchFolder(folder: Instance)
	folderRef = folder
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			setup(child)
		end
	end
	table.insert(connections, folder.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			task.defer(function()
				if isStarted and child.Parent == folder then
					setup(child)
				end
			end)
		end
	end))
	table.insert(connections, folder.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Model") then
			teardown(child)
		end
	end))
	table.insert(connections, RunService.Heartbeat:Connect(step))
	moonNextAt = os.clock() + between(moonRng, SETTINGS.Moon.FirstDelay)
end

function LobbyMonstersController.getMoonVeil(model: Model): number?
	local monster = monsters[model]
	if not monster or not monster.settings.moon then
		return nil
	end
	if monster ~= moonActor or monster.vanished then
		return 1
	end
	return monster.veil
end

function LobbyMonstersController.start()
	if isStarted then
		return
	end
	isStarted = true
	task.spawn(function()
		local folder = Workspace:WaitForChild(SETTINGS.FolderName, SETTINGS.FolderWaitSeconds)
		if not folder then
			warn("LobbyMonstersController could not find the lobby monster folder")
			return
		end
		if isStarted then
			watchFolder(folder)
		end
	end)
end

function LobbyMonstersController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for model in monsters do
		teardown(model)
	end
	folderRef = nil
	moonActor = nil
	moonLast = nil
end

return LobbyMonstersController
