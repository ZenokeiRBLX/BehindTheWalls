local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local FleshSurface = require(script.Parent.Parent.Parent:WaitForChild("Modules"):WaitForChild("FleshSurface"))

local VerminController = {}

local SETTINGS = Config.Vermin
local RATS = SETTINGS.Rats
local CLIMB = RATS.Climb
local FLIES = SETTINGS.Flies
local FLESH_TAG = Config.SignalMaze.FleshTag
local MONSTERS = Config.Monsters
local POT = Config.FleshPot
local SCREEN_TAG = Config.SignalMaze.ScreenTag
local GLASS_NAME = Config.SignalMaze.Screens.GlassName
local TAU = 2 * math.pi
local UP = Vector3.yAxis
local LOCAL_FOLDER = "VerminLocal"
local ASSET_ROOT = "Assets"
local SOUND_LIFETIME = 10
local MAX_STEP = 0.1
local TAIL_BONES = 6

local SURFACING = "Surfacing"
local ROAMING = "Roaming"
local PAUSED = "Paused"
local FLEEING = "Fleeing"
local DIVING = "Diving"
local CLIMBING = "Climbing"

local APPROACH = "Approach"
local MOUNT = "Mount"
local ASCEND = "Ascend"
local PERCH = "Perch"
local DESCEND = "Descend"
local DISMOUNT = "Dismount"
local FALL = "Fall"

type Habitat = {
	model: Instance,
	resolved: boolean,
	nextResolveAt: number,
	nextWaterAt: number,
	nextWallsAt: number,
	floorY: number,
	waterY: number,
	low: Vector2,
	high: Vector2,
	rayParams: RaycastParams,
	overlapParams: OverlapParams,
	walls: { FleshSurface.Wall },
}

type Threat = { position: Vector3, radius: number }

type Obstacle = { low: Vector2, high: Vector2 }

type Climb = {
	wall: FleshSurface.Wall,
	side: number,
	phase: string,
	phaseStart: number,
	phaseUntil: number,
	at: Vector2,
	heading: Vector2,
	desired: Vector2,
	start: number,
	top: number,
	ceiling: number,
	target: Vector3,
	outward: Vector3,
	up: Vector3,
	from: CFrame,
	fromTilt: CFrame,
	to: CFrame,
	velocity: Vector3,
	fall: Vector3,
	exit: Vector3,
	spin: number,
	bounce: number,
	bounceUntil: number,
	obstacles: { Obstacle },
	speed: number,
	fleeSpeed: number,
	fleeing: boolean,
	startled: boolean,
	seed: number,
}

type Rat = {
	part: MeshPart,
	fx: Part,
	ripple: ParticleEmitter,
	splash: ParticleEmitter,
	bones: { [string]: Bone },
	tail: { Bone },
	scale: number,
	offset: Vector3,
	position: Vector3,
	heading: Vector3,
	desired: Vector3,
	speed: number,
	targetSpeed: number,
	roamSpeed: number,
	fleeSpeed: number,
	turnRate: number,
	turnBias: number,
	state: string,
	stateStart: number,
	stateUntil: number,
	nextPauseAt: number,
	nextThinkAt: number,
	nextSqueakAt: number,
	lifeUntil: number,
	phase: number,
	seed: number,
	sink: number,
	blocked: number,
	leader: Rat?,
	slot: Vector2,
	alive: boolean,
	climb: Climb?,
	base: CFrame,
	tilt: CFrame,
	nextClimbAt: number,
	climbOnFlee: boolean,
}

type Fly = {
	body: Part,
	wings: Part,
	seed: number,
	rate: number,
	clock: number,
	reach: number,
	position: Vector3,
	facing: Vector3,
	flap: number,
	landed: boolean,
	toggleAt: number,
	spot: Vector2,
	crawl: Vector2,
	crawlAt: number,
}

type Swarm = {
	source: Instance,
	anchor: Part,
	center: Vector3,
	extent: Vector3,
	glass: BasePart?,
	normal: Vector3,
	axisU: Vector3,
	axisV: Vector3,
	halfU: number,
	halfV: number,
	depth: number,
	flies: { Fly },
	loop: Sound?,
}

type Pass = {
	body: Part,
	wings: Part,
	from: Vector3,
	control: Vector3,
	to: Vector3,
	start: number,
	seconds: number,
	seed: number,
	flap: number,
	last: Vector3,
}

type Candidate = { source: Instance, distance: number, glass: BasePart? }

local isStarted = false
local connections: { RBXScriptConnection } = {}
local habitats: { [Instance]: Habitat } = {}
local rats: { Rat } = {}
local swarms: { [Instance]: Swarm } = {}
local passes: { Pass } = {}
local threats: { Threat } = {}
local screenPicks: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local rng = Random.new()
local folder: Folder? = nil
local ratTemplate: MeshPart? = nil
local nextTemplateAt = 0
local nextSpawnAt = 0
local nextSwarmAt = 0
local nextPassAt = 0
local activeModel: Instance? = nil
local warned: { [string]: boolean } = {}
local climbingCount = 0

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.FilterDescendantsInstances = { Workspace.Terrain }
waterParams.IgnoreWater = false

local function warnOnce(message: string)
	if not warned[message] then
		warned[message] = true
		warn("VerminController: " .. message)
	end
end

local function range(pair: { number }): number
	return rng:NextNumber(pair[1], pair[2])
end

local function toVector(values: { number }): Vector3
	return Vector3.new(values[1], values[2], values[3])
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatUnit(vector: Vector3, fallback: Vector3): Vector3
	local level = flat(vector)
	if level.Magnitude < 1e-4 then
		return fallback
	end
	return level.Unit
end

local function rotateY(vector: Vector3, angle: number): Vector3
	local cos, sin = math.cos(angle), math.sin(angle)
	return Vector3.new(vector.X * cos + vector.Z * sin, vector.Y, -vector.X * sin + vector.Z * cos)
end

local function signedAngle(from: Vector3, to: Vector3): number
	return math.atan2(from:Cross(to).Y, from:Dot(to))
end

local function planarAngle(from: Vector2, to: Vector2): number
	return math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to))
end

local function rotatePlanar(vector: Vector2, angle: number): Vector2
	local cos, sin = math.cos(angle), math.sin(angle)
	return Vector2.new(vector.X * cos - vector.Y * sin, vector.X * sin + vector.Y * cos)
end

local function ease(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function passive(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

local function getFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = LOCAL_FOLDER
	created.Parent = Workspace
	folder = created
	return created
end

local function findSound(name: string): Sound?
	local sound = SoundService:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		return sound
	end
	warnOnce("SoundService." .. name .. " not found")
	return nil
end

local function playOnce(name: string, parent: Instance, speedRange: { number }, volumeScale: number)
	local template = findSound(name)
	if not template then
		return
	end
	local sound = template:Clone()
	sound.Looped = false
	sound.PlaybackSpeed = template.PlaybackSpeed * range(speedRange)
	sound.Volume = template.Volume * volumeScale
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, SOUND_LIFETIME)
end

local function startLoop(name: string, parent: Instance, speedRange: { number }, volumeScale: number, fade: number): Sound?
	local template = findSound(name)
	if not template then
		return nil
	end
	local sound = template:Clone()
	sound.Looped = true
	sound.PlaybackSpeed = template.PlaybackSpeed * range(speedRange)
	sound.Volume = 0
	sound.Parent = parent
	if template.TimeLength > 0 then
		sound.TimePosition = rng:NextNumber(0, template.TimeLength)
	end
	sound:Play()
	TweenService:Create(sound, TweenInfo.new(fade), { Volume = template.Volume * volumeScale }):Play()
	return sound
end

local function addHabitat(instance: Instance)
	if habitats[instance] then
		return
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { instance }
	rayParams.RespectCanCollide = true
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = { instance }
	overlapParams.RespectCanCollide = true
	habitats[instance] = {
		model = instance,
		resolved = false,
		nextResolveAt = 0,
		nextWaterAt = 0,
		nextWallsAt = 0,
		floorY = 0,
		waterY = 0,
		low = Vector2.zero,
		high = Vector2.zero,
		rayParams = rayParams,
		overlapParams = overlapParams,
		walls = {},
	}
end

local function removeHabitat(instance: Instance)
	habitats[instance] = nil
end

local function resolveHabitat(habitat: Habitat, now: number)
	if now < habitat.nextResolveAt then
		return
	end
	habitat.nextResolveAt = now + SETTINGS.ResolveSeconds
	local holder = habitat.model:FindFirstChild(SETTINGS.FloorName)
	local floor = if holder and holder:IsA("BasePart") then holder elseif holder then holder:FindFirstChildWhichIsA("BasePart", true) else nil
	if not floor then
		habitat.resolved = false
		return
	end
	local position = floor.Position
	local half = floor.Size / 2
	habitat.floorY = position.Y + half.Y
	habitat.low = Vector2.new(position.X - half.X, position.Z - half.Z)
	habitat.high = Vector2.new(position.X + half.X, position.Z + half.Z)
	if not habitat.resolved then
		habitat.waterY = habitat.floorY
		habitat.nextWaterAt = 0
	end
	habitat.resolved = true
end

local function measureWater(habitat: Habitat, eye: Vector3, now: number)
	if now < habitat.nextWaterAt then
		return
	end
	habitat.nextWaterAt = now + SETTINGS.WaterSeconds
	local origin = Vector3.new(eye.X, habitat.floorY + SETTINGS.WaterProbe, eye.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -SETTINGS.WaterProbe, 0), waterParams)
	if hit and hit.Material == Enum.Material.Water then
		habitat.waterY = math.max(hit.Position.Y, habitat.floorY)
	else
		habitat.waterY = habitat.floorY
	end
end

local function contains(habitat: Habitat, point: Vector3, margin: number): boolean
	return point.X >= habitat.low.X + margin
		and point.X <= habitat.high.X - margin
		and point.Z >= habitat.low.Y + margin
		and point.Z <= habitat.high.Y - margin
end

local function findHabitat(eye: Vector3, now: number): Habitat?
	for model, habitat in habitats do
		if model:IsDescendantOf(Workspace) then
			resolveHabitat(habitat, now)
			if
				habitat.resolved
				and contains(habitat, eye, 0)
				and eye.Y >= habitat.floorY - SETTINGS.Depth
				and eye.Y <= habitat.floorY + SETTINGS.Height
			then
				return habitat
			end
		end
	end
	return nil
end

local function findRatTemplate(now: number): MeshPart?
	local current = ratTemplate
	if current and current.Parent then
		return current
	end
	if now < nextTemplateAt then
		return nil
	end
	nextTemplateAt = now + SETTINGS.ResolveSeconds * 5
	local assets = ReplicatedStorage:FindFirstChild(ASSET_ROOT)
	local holder = assets and assets:FindFirstChild(SETTINGS.AssetFolder)
	local found = (holder and holder:FindFirstChild(RATS.ModelName)) or ReplicatedStorage:FindFirstChild(RATS.ModelName, true)
	if found and found:IsA("MeshPart") then
		ratTemplate = found
		return found
	end
	warnOnce(RATS.ModelName .. " not found under ReplicatedStorage; no rats will spawn")
	return nil
end

local function buildRipple(scale: number): ParticleEmitter
	local settings = RATS.Ripple
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Ripple"
	emitter.Texture = settings.Texture
	emitter.Color = ColorSequence.new(settings.Color)
	emitter.Lifetime = NumberRange.new(settings.Lifetime[1], settings.Lifetime[2])
	emitter.Size = NumberSequence.new(settings.Size[1] * scale, settings.Size[2] * scale)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, settings.Transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Speed = NumberRange.new(0.02)
	emitter.SpreadAngle = Vector2.zero
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.LightEmission = 0
	emitter.LightInfluence = 1
	emitter.Rate = 0
	return emitter
end

local function buildSplash(scale: number): ParticleEmitter
	local settings = RATS.Splash
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Splash"
	emitter.Texture = settings.Texture
	emitter.Color = ColorSequence.new(settings.Color)
	emitter.Lifetime = NumberRange.new(settings.Lifetime[1], settings.Lifetime[2])
	emitter.Speed = NumberRange.new(settings.Speed[1], settings.Speed[2])
	emitter.Size = NumberSequence.new(settings.Size[1] * scale, settings.Size[2] * scale)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.SpreadAngle = Vector2.new(settings.SpreadDegrees, settings.SpreadDegrees)
	emitter.Acceleration = Vector3.new(0, -settings.Gravity, 0)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.LightEmission = 0
	emitter.LightInfluence = 1
	emitter.Enabled = false
	emitter.Rate = 0
	return emitter
end

local function setState(rat: Rat, state: string, now: number, seconds: number)
	rat.state = state
	rat.stateStart = now
	rat.stateUntil = now + seconds
end

local function setPhase(climb: Climb, phase: string, now: number, seconds: number)
	climb.phase = phase
	climb.phaseStart = now
	climb.phaseUntil = now + seconds
end

local function waterline(rat: Rat, habitat: Habitat): (number, boolean)
	local draft = RATS.Draft * rat.scale
	local swimming = habitat.waterY - habitat.floorY > draft
	return if swimming then habitat.waterY - draft else habitat.floorY, swimming
end

local function advanceGait(rat: Rat, dt: number)
	rat.phase += dt * TAU * (RATS.Pose.IdleRate + rat.speed / (RATS.Pose.Stride * rat.scale))
end

local function splash(rat: Rat, eye: Vector3, sound: boolean)
	rat.ripple:Emit(RATS.Ripple.Burst)
	rat.splash:Emit(RATS.Splash.Count)
	local audio = RATS.Audio
	if sound and #audio.SplashNames > 0 and (rat.position - eye).Magnitude <= audio.SplashRadius then
		playOnce(audio.SplashNames[rng:NextInteger(1, #audio.SplashNames)], rat.fx, audio.SplashSpeedRange, audio.SplashVolumeScale)
	end
end

local function squeak(rat: Rat, eye: Vector3)
	local audio = RATS.Audio
	if #audio.SqueakNames > 0 and (rat.position - eye).Magnitude <= audio.SqueakRadius then
		playOnce(audio.SqueakNames[rng:NextInteger(1, #audio.SqueakNames)], rat.fx, audio.SqueakSpeedRange, audio.SqueakVolumeScale)
	end
end

local function createRat(template: MeshPart, position: Vector3, heading: Vector3, now: number): Rat
	local scale = range(RATS.Scale)
	local part = template:Clone()
	part.Size = template.Size * scale
	local bones: { [string]: Bone } = {}
	for _, descendant in part:GetDescendants() do
		if descendant:IsA("Bone") then
			descendant.Position *= scale
			bones[descendant.Name] = descendant
		end
	end
	local tail: { Bone } = {}
	for index = 1, TAIL_BONES do
		local bone = bones["Tail" .. index]
		if bone then
			table.insert(tail, bone)
		end
	end
	passive(part)
	local center = template:GetAttribute(RATS.CenterAttribute)
	local fx = Instance.new("Part")
	fx.Name = "RatFx"
	fx.Size = Vector3.new(0.5 * scale, 0.05, 0.5 * scale)
	fx.Transparency = 1
	fx.CastShadow = false
	passive(fx)
	local ripple = buildRipple(scale)
	ripple.Parent = fx
	local splashEmitter = buildSplash(scale)
	splashEmitter.Parent = fx
	local parent = getFolder()
	part.Parent = parent
	fx.Parent = parent
	return {
		part = part,
		fx = fx,
		ripple = ripple,
		splash = splashEmitter,
		bones = bones,
		tail = tail,
		scale = scale,
		offset = (if typeof(center) == "Vector3" then center else Vector3.new(0, template.Size.Y / 2, 0)) * scale,
		position = position,
		heading = heading,
		desired = heading,
		speed = 0,
		targetSpeed = 0,
		roamSpeed = range(RATS.Speeds.Roam),
		fleeSpeed = range(RATS.Speeds.Flee),
		turnRate = 0,
		turnBias = if rng:NextNumber() < 0.5 then -1 else 1,
		state = SURFACING,
		stateStart = now,
		stateUntil = now + RATS.Dive.SurfaceSeconds,
		nextPauseAt = now + range(RATS.Pause.Interval),
		nextThinkAt = now + rng:NextNumber(0, RATS.ThinkSeconds),
		nextSqueakAt = now + range(RATS.Audio.SqueakInterval),
		lifeUntil = now + range(RATS.Lifetime),
		phase = rng:NextNumber(0, TAU),
		seed = rng:NextNumber(0, 1000),
		sink = RATS.Dive.Depth,
		blocked = 0,
		leader = nil,
		slot = Vector2.zero,
		alive = true,
		climb = nil,
		base = CFrame.lookAlong(position, heading),
		tilt = CFrame.identity,
		nextClimbAt = now + range(CLIMB.FirstCooldown),
		climbOnFlee = false,
	}
end

local function destroyRat(rat: Rat)
	rat.alive = false
	rat.part:Destroy()
	rat.ripple.Enabled = false
	Debris:AddItem(rat.fx, RATS.Ripple.Lifetime[2] + 0.2)
end

local function clearRats()
	for _, rat in rats do
		rat.alive = false
		rat.part:Destroy()
		rat.fx:Destroy()
	end
	table.clear(rats)
end

local function spawnPoint(habitat: Habitat, eye: Vector3): Vector3?
	local clearance = RATS.Clearance
	for _ = 1, RATS.SpawnAttempts do
		local angle = rng:NextNumber(0, TAU)
		local distance = range(RATS.SpawnRadius)
		local point = Vector3.new(eye.X + math.cos(angle) * distance, habitat.floorY, eye.Z + math.sin(angle) * distance)
		if contains(habitat, point, SETTINGS.Margin) then
			local probe = point + UP * clearance.Height
			if #Workspace:GetPartBoundsInRadius(probe, clearance.Radius, habitat.overlapParams) == 0 then
				return point
			end
		end
	end
	return nil
end

local function spawnRats(habitat: Habitat, eye: Vector3, now: number)
	if now < nextSpawnAt or #rats >= RATS.Count then
		return
	end
	nextSpawnAt = now + range(RATS.SpawnInterval)
	local template = findRatTemplate(now)
	if not template then
		return
	end
	local point = spawnPoint(habitat, eye)
	if not point then
		return
	end
	local heading = rotateY(Vector3.zAxis, rng:NextNumber(0, TAU))
	local leader = createRat(template, point, heading, now)
	table.insert(rats, leader)
	local pack = RATS.Pack
	if rng:NextNumber() >= pack.Chance then
		return
	end
	local right = Vector3.new(-heading.Z, 0, heading.X)
	for index = 1, rng:NextInteger(pack.Size[1], pack.Size[2]) do
		if #rats >= RATS.Count then
			break
		end
		local side = (if index % 2 == 0 then -1 else 1) * pack.Side * rng:NextNumber(0.7, 1.2)
		local back = pack.Back * math.ceil(index / 2) * rng:NextNumber(0.85, 1.2)
		local follower = createRat(template, point - heading * back + right * side, heading, now)
		follower.leader = leader
		follower.slot = Vector2.new(side, back)
		follower.stateUntil += index * 0.18
		table.insert(rats, follower)
	end
end

local function collectThreats()
	table.clear(threats)
	local flee = RATS.Flee
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(threats, { position = root.Position, radius = flee.PlayerRadius })
		end
	end
	for _, monster in CollectionService:GetTagged(MONSTERS.Tag) do
		if
			monster:IsA("Model")
			and monster:IsDescendantOf(Workspace)
			and monster:GetAttribute(MONSTERS.StateAttribute) ~= flee.MonsterHiddenState
		then
			table.insert(threats, { position = monster:GetPivot().Position, radius = flee.MonsterRadius })
		end
	end
end

local function probeOrigin(rat: Rat, habitat: Habitat): Vector3
	return Vector3.new(rat.position.X, math.max(habitat.waterY, habitat.floorY) + RATS.Probe.Height, rat.position.Z)
end

local function avoid(rat: Rat, habitat: Habitat, desired: Vector3): Vector3
	local probe = RATS.Probe
	local origin = probeOrigin(rat, habitat)
	local reach = probe.Base + rat.speed * probe.PerSpeed
	local hit = Workspace:Raycast(origin, desired * reach, habitat.rayParams)
	if hit then
		local normal = flat(hit.Normal)
		if normal.Magnitude > 1e-3 then
			normal = normal.Unit
			local slide = desired - normal * desired:Dot(normal)
			if slide.Magnitude < 0.2 then
				slide = Vector3.new(-normal.Z, 0, normal.X) * rat.turnBias
			end
			rat.blocked = if hit.Distance < RATS.Radius * 1.6 then rat.blocked + 1 else 0
			return (slide.Unit + normal * (0.25 + (1 - hit.Distance / reach))).Unit
		end
	end
	rat.blocked = 0
	local whiskerReach = reach * probe.WhiskerScale
	local angle = math.rad(probe.WhiskerDegrees)
	local turn = 0
	for side = -1, 1, 2 do
		local whisker = Workspace:Raycast(origin, rotateY(desired, side * angle) * whiskerReach, habitat.rayParams)
		if whisker then
			turn -= side * (1 - whisker.Distance / whiskerReach)
		end
	end
	if turn ~= 0 then
		return rotateY(desired, turn * math.rad(probe.AvoidDegrees))
	end
	return desired
end

local function startDive(rat: Rat, eye: Vector3, now: number)
	if rat.state == DIVING then
		return
	end
	setState(rat, DIVING, now, RATS.Dive.Seconds)
	splash(rat, eye, true)
end

local function refreshWalls(habitat: Habitat, now: number)
	if now < habitat.nextWallsAt then
		return
	end
	habitat.nextWallsAt = now + CLIMB.ScanSeconds
	table.clear(habitat.walls)
	for _, instance in CollectionService:GetTagged(FLESH_TAG) do
		if instance:IsDescendantOf(habitat.model) then
			local wall = FleshSurface.get(instance)
			if wall then
				table.insert(habitat.walls, wall)
			end
		end
	end
end

local function findWall(habitat: Habitat, point: Vector3, normal: Vector3): (FleshSurface.Wall?, number)
	local best: FleshSurface.Wall? = nil
	local bestSide = 1
	local bestDepth = math.huge
	for _, wall in habitat.walls do
		local part = wall.part
		if part.Parent then
			local offset = part.CFrame:PointToObjectSpace(point)
			local half = part.Size / 2
			local depth = math.abs(offset.Z) - half.Z
			if math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and depth <= CLIMB.WallReach and depth < bestDepth then
				local side = if offset.Z >= 0 then 1 else -1
				if FleshSurface.outward(wall, side):Dot(normal) >= CLIMB.NormalDot then
					best, bestSide, bestDepth = wall, side, depth
				end
			end
		end
	end
	return best, bestSide
end

local function gatherObstacles(wall: FleshSurface.Wall, side: number, now: number): { Obstacle }
	local obstacles: { Obstacle } = {}
	local settings = CLIMB.Tv
	local part = wall.part
	local frame = part.CFrame
	local half = part.Size / 2
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		if screen:IsA("PVInstance") and screen:IsDescendantOf(Workspace) then
			local pivot = frame:PointToObjectSpace(screen:GetPivot().Position)
			if
				pivot.Z * side > 0
				and math.abs(pivot.Z) <= half.Z + settings.Depth
				and math.abs(pivot.X) <= half.X + settings.Search
				and math.abs(pivot.Y) <= half.Y + settings.Search
			then
				local box: CFrame, size: Vector3
				if screen:IsA("Model") then
					box, size = screen:GetBoundingBox()
				elseif screen:IsA("BasePart") then
					box, size = screen.CFrame, screen.Size
				else
					box, size = screen:GetPivot(), Vector3.zero
				end
				local rotation = frame.Rotation:ToObjectSpace(box.Rotation)
				local extentX = (math.abs(rotation.XVector.X) * size.X + math.abs(rotation.YVector.X) * size.Y + math.abs(rotation.ZVector.X) * size.Z) / 2
				local extentY = (math.abs(rotation.XVector.Y) * size.X + math.abs(rotation.YVector.Y) * size.Y + math.abs(rotation.ZVector.Y) * size.Z) / 2
				local offset = frame:PointToObjectSpace(box.Position)
				local center = if math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y
					then FleshSurface.locate(wall, side, box.Position, now)
					else Vector2.new(offset.X, offset.Y)
				local reach = Vector2.new(extentX + settings.Margin, extentY + settings.Margin)
				table.insert(obstacles, { low = center - reach, high = center + reach })
			end
		end
	end
	return obstacles
end

local function obstacleAt(climb: Climb, at: Vector2): Obstacle?
	for _, obstacle in climb.obstacles do
		if at.X > obstacle.low.X and at.X < obstacle.high.X and at.Y > obstacle.low.Y and at.Y < obstacle.high.Y then
			return obstacle
		end
	end
	return nil
end

local function tryClimb(rat: Rat, habitat: Habitat, direction: Vector3, now: number, fleeing: boolean): boolean
	if not CLIMB.Enabled or climbingCount >= CLIMB.MaxClimbing then
		return false
	end
	refreshWalls(habitat, now)
	if #habitat.walls == 0 then
		return false
	end
	local reach = if fleeing then CLIMB.FleeReach else CLIMB.Reach
	local hit = Workspace:Raycast(probeOrigin(rat, habitat), direction * reach, habitat.rayParams)
	if not hit or math.abs(hit.Normal.Y) > 0.3 or hit.Normal:Dot(direction) > -CLIMB.FacingDot then
		return false
	end
	local normal = flatUnit(hit.Normal, -direction)
	local wall, side = findWall(habitat, hit.Position, normal)
	if not wall then
		return false
	end
	local feet = waterline(rat, habitat)
	local at = FleshSurface.locate(wall, side, Vector3.new(hit.Position.X, feet, hit.Position.Z), now)
	local extent = FleshSurface.extent(wall)
	if math.abs(at.X) > extent.X - CLIMB.EdgeMargin then
		return false
	end
	local start = at.Y + CLIMB.Mount.Rise * rat.scale
	local ceiling = extent.Y - CLIMB.TopMargin
	local obstacles = gatherObstacles(wall, side, now)
	for _, obstacle in obstacles do
		if at.X > obstacle.low.X and at.X < obstacle.high.X and obstacle.high.Y > at.Y then
			if obstacle.low.Y <= start then
				return false
			end
			ceiling = math.min(ceiling, obstacle.low.Y)
		end
	end
	local top = math.min(start + range(if fleeing then CLIMB.FleeHeight else CLIMB.Height), ceiling)
	if top - start < CLIMB.MinHeight then
		return false
	end
	local corner = FleshSurface.evaluate(wall, side, at, Vector2.yAxis, now)
	local outward = flatUnit(FleshSurface.outward(wall, side), normal)
	rat.climb = {
		wall = wall,
		side = side,
		phase = APPROACH,
		phaseStart = now,
		phaseUntil = now + CLIMB.Approach.Timeout,
		at = Vector2.new(at.X, start),
		heading = Vector2.yAxis,
		desired = Vector2.yAxis,
		start = start,
		top = top,
		ceiling = ceiling,
		target = Vector3.new(corner.X, feet, corner.Z) + outward * (CLIMB.Approach.Gap * rat.scale),
		outward = outward,
		up = outward,
		from = rat.base,
		fromTilt = rat.tilt,
		to = rat.base,
		velocity = Vector3.zero,
		fall = Vector3.zero,
		exit = Vector3.zero,
		spin = 1,
		bounce = 0,
		bounceUntil = 0,
		obstacles = obstacles,
		speed = range(CLIMB.Speed),
		fleeSpeed = range(CLIMB.FleeSpeed),
		fleeing = fleeing,
		startled = false,
		seed = rng:NextNumber(0, 1000),
	}
	setState(rat, CLIMBING, now, 0)
	rat.leader = nil
	climbingCount += 1
	return true
end

local function beginPerch(climb: Climb, now: number)
	local perch = CLIMB.Perch
	setPhase(climb, PERCH, now, range(if climb.fleeing then perch.FleeSeconds else perch.Seconds))
	local turn = math.rad(range(perch.TurnDegrees)) * (if rng:NextNumber() < 0.5 then -1 else 1)
	climb.desired = rotatePlanar(Vector2.yAxis, turn)
end

local function beginFall(rat: Rat, climb: Climb, now: number)
	local drop = CLIMB.Drop
	local outward = flatUnit(climb.up, climb.outward)
	setPhase(climb, FALL, now, 0)
	climb.from = rat.base
	climb.fromTilt = rat.tilt
	climb.fall = rat.base.Position
	climb.velocity = outward * drop.Push + UP * drop.Up
	climb.to = CFrame.lookAlong(Vector3.zero, rotateY(outward, rng:NextNumber(-0.6, 0.6)))
	climb.spin = if rng:NextNumber() < 0.5 then -1 else 1
end

local function reactClimb(rat: Rat, eye: Vector3, now: number, urgency: number)
	local climb = rat.climb
	if not climb then
		return
	end
	if now >= rat.nextSqueakAt then
		rat.nextSqueakAt = now + range(RATS.Audio.SqueakInterval)
		squeak(rat, eye)
	end
	if urgency >= 1 then
		return
	end
	local phase = climb.phase
	if phase == APPROACH or phase == MOUNT then
		climb.fleeing = true
		return
	elseif phase ~= ASCEND and phase ~= PERCH and phase ~= DESCEND then
		return
	end
	if urgency < CLIMB.Startle.Scale and not climb.startled then
		climb.startled = true
		if rng:NextNumber() < CLIMB.Startle.Chance then
			squeak(rat, eye)
			beginFall(rat, climb, now)
			return
		end
	end
	if not climb.fleeing then
		climb.fleeing = true
		if rng:NextNumber() < RATS.Flee.SqueakChance then
			squeak(rat, eye)
		end
	end
	local low = climb.at.Y - climb.start < CLIMB.SafeHeight
	if low then
		climb.top = math.min(math.max(climb.top, climb.at.Y + range(CLIMB.FleeRise)), climb.ceiling)
	end
	if low and phase ~= ASCEND and climb.top - climb.at.Y > 0.5 then
		setPhase(climb, ASCEND, now, 0)
	elseif phase == DESCEND then
		beginPerch(climb, now)
	elseif phase == PERCH then
		climb.phaseUntil = math.max(climb.phaseUntil, now + CLIMB.Perch.HoldSeconds)
	end
end

local function think(rat: Rat, habitat: Habitat, eye: Vector3, now: number)
	local position = rat.position
	local heading = rat.heading
	local state = rat.state
	if state == SURFACING or state == DIVING then
		return
	end
	local flee = RATS.Flee
	local threat: Threat? = nil
	local urgency = math.huge
	for _, candidate in threats do
		local ratio = flat(candidate.position - position).Magnitude / candidate.radius
		if ratio < urgency then
			urgency = ratio
			threat = candidate
		end
	end
	if state == CLIMBING then
		reactClimb(rat, eye, now, urgency)
		return
	end
	if state ~= FLEEING and urgency < 1 then
		setState(rat, FLEEING, now, flee.MinSeconds)
		state = FLEEING
		rat.leader = nil
		rat.climbOnFlee = rng:NextNumber() < CLIMB.FleeChance
		rat.ripple:Emit(RATS.Ripple.Burst)
		if rng:NextNumber() < flee.SqueakChance then
			squeak(rat, eye)
		end
	end
	local desired = heading
	if state == ROAMING then
		local leader = rat.leader
		local leaderClimb = leader and leader.alive and leader.climb
		if leaderClimb then
			rat.leader = nil
			leader = nil
			if tryClimb(rat, habitat, flatUnit(leaderClimb.target - position, heading), now, leaderClimb.fleeing) then
				return
			end
		end
		if leader and leader.alive and (leader.state == ROAMING or leader.state == PAUSED) then
			local right = Vector3.new(-leader.heading.Z, 0, leader.heading.X)
			local offset = flat(leader.position - leader.heading * rat.slot.Y + right * rat.slot.X - position)
			local distance = offset.Magnitude
			if distance > RATS.Pack.Slack then
				desired = offset.Unit
				rat.targetSpeed = math.min(leader.speed + (distance - RATS.Pack.Slack) * RATS.Pack.CatchUp, rat.fleeSpeed)
			else
				desired = leader.heading
				rat.targetSpeed = leader.speed
			end
		else
			rat.leader = nil
			local wander = math.noise(now * RATS.Wander.Rate, rat.seed) * 2
			desired = rotateY(heading, wander * math.rad(RATS.Wander.Degrees))
			rat.targetSpeed = rat.roamSpeed * (0.8 + 0.4 * math.clamp(0.5 + math.noise(now * 0.6, rat.seed + 31.7), 0, 1))
			if now >= rat.nextPauseAt then
				setState(rat, PAUSED, now, range(RATS.Pause.Seconds))
				rat.targetSpeed = 0
				rat.desired = rotateY(heading, rng:NextNumber(-1, 1) * math.rad(RATS.Pause.TurnDegrees))
				return
			end
			if now >= rat.nextClimbAt and rat.speed > CLIMB.MinSpeed then
				rat.nextClimbAt = now + CLIMB.CheckSeconds
				if rng:NextNumber() < CLIMB.Chance and tryClimb(rat, habitat, heading, now, false) then
					return
				end
			end
		end
		if now >= rat.nextSqueakAt then
			rat.nextSqueakAt = now + range(RATS.Audio.SqueakInterval)
			squeak(rat, eye)
		end
		if now >= rat.lifeUntil then
			startDive(rat, eye, now)
			return
		end
	elseif state == PAUSED then
		rat.targetSpeed = 0
		if now >= rat.stateUntil then
			setState(rat, ROAMING, now, 0)
			rat.nextPauseAt = now + range(RATS.Pause.Interval)
		end
		return
	elseif state == FLEEING then
		if threat then
			local away = flat(position - threat.position)
			if away.Magnitude > 1e-3 then
				desired = flatUnit(away.Unit + heading * flee.Momentum, heading)
			end
		end
		rat.targetSpeed = rat.fleeSpeed
		if rat.climbOnFlee and tryClimb(rat, habitat, heading, now, true) then
			return
		end
		local elapsed = now - rat.stateStart
		if elapsed > flee.MaxSeconds or rat.blocked >= flee.BlockedThinks then
			startDive(rat, eye, now)
			return
		elseif now >= rat.stateUntil and urgency > flee.RelaxScale then
			setState(rat, ROAMING, now, 0)
			rat.nextPauseAt = now + range(RATS.Pause.Interval)
		end
	end
	desired = avoid(rat, habitat, flatUnit(desired, heading))
	if not contains(habitat, position, SETTINGS.Margin) then
		local middle = (habitat.low + habitat.high) / 2
		desired = flatUnit(Vector3.new(middle.X - position.X, 0, middle.Y - position.Z), desired)
	end
	rat.desired = flatUnit(desired, heading)
end

local function trackTurn(rat: Rat, turn: number, dt: number)
	local rate = rat.turnRate + (turn / dt - rat.turnRate) * (1 - math.exp(-RATS.Pose.TurnSmoothing * dt))
	rat.turnRate = if rate == rate and math.abs(rate) < math.huge then rate else 0
end

local function moveRat(rat: Rat, habitat: Habitat, dt: number)
	local speeds = RATS.Speeds
	local state = rat.state
	local turnSpeed = if state == FLEEING then speeds.FleeTurn elseif state == PAUSED then speeds.PauseTurn else speeds.Turn
	local angle = signedAngle(rat.heading, rat.desired)
	local turn = math.clamp(angle, -turnSpeed * dt, turnSpeed * dt)
	rat.heading = flatUnit(rotateY(rat.heading, turn), rat.heading)
	trackTurn(rat, turn, dt)
	local acceleration = if state == FLEEING then speeds.FleeAcceleration else speeds.Acceleration
	local target = rat.targetSpeed * math.clamp(1 - math.abs(angle) / math.pi * speeds.TurnSlow, 0.25, 1)
	rat.speed += (target - rat.speed) * (1 - math.exp(-acceleration * dt))
	local distance = rat.speed * dt
	if distance < 1e-4 then
		return
	end
	local origin = probeOrigin(rat, habitat)
	local step = rat.heading * distance
	local hit = Workspace:Raycast(origin, rat.heading * (distance + RATS.Radius), habitat.rayParams)
	if hit then
		local normal = flat(hit.Normal)
		if normal.Magnitude > 1e-3 then
			normal = normal.Unit
			step -= normal * math.min(step:Dot(normal), 0)
			if step.Magnitude > 1e-4 and Workspace:Raycast(origin, step.Unit * (step.Magnitude + RATS.Radius), habitat.rayParams) then
				return
			end
		end
	end
	rat.position += step
end

local function setBone(rat: Rat, name: string, transform: CFrame)
	local bone = rat.bones[name]
	if bone then
		bone.Transform = transform
	end
end

local function poseRat(rat: Rat, bodyPitch: number, swimming: boolean, resting: boolean, now: number)
	local drive = math.clamp(rat.speed / RATS.Speeds.Flee[1], 0, 1)
	local motion = if resting then 0.1 else 0.25 + 0.75 * drive
	local gait = rat.phase
	local yaw = math.rad(RATS.Spine.YawDegrees) * motion
	local pitch = math.rad(RATS.Spine.PitchDegrees) * motion
	local rootYaw = yaw * 0.6 * math.sin(gait)
	local spineYaw = -yaw * math.sin(gait - 0.5)
	local chestYaw = -yaw * 0.8 * math.sin(gait - 1.2)
	local flex = pitch * math.sin(2 * gait + 0.5)
	setBone(rat, "Root", CFrame.Angles(0, rootYaw, 0))
	setBone(rat, "Spine", CFrame.Angles(flex, spineYaw, 0))
	setBone(rat, "Chest", CFrame.Angles(-flex * 0.6, chestYaw, 0))

	local head = RATS.Head
	local steady = -(rootYaw + spineYaw + chestYaw) * head.Stabilize
	local lift = if swimming then math.rad(head.SwimPitchDegrees) else 0
	local scan = 0
	if resting then
		lift += math.rad(head.SniffPitchDegrees) + math.rad(head.SniffNodDegrees) * math.sin(now * head.SniffRate + rat.seed)
		scan = math.rad(head.ScanDegrees) * math.noise(now * head.ScanRate, rat.seed + 9.1) * 2
	end
	local lean = math.clamp(rat.turnRate * 0.06, -0.3, 0.3)
	setBone(rat, "Neck", CFrame.Angles(lift * 0.45, steady * 0.5 + scan * 0.4 + lean, 0))
	setBone(rat, "Head", CFrame.Angles(lift * 0.55, steady * 0.5 + scan * 0.6 + lean, 0))

	local tail = RATS.Tail
	local count = #rat.tail
	local follow = math.clamp(-rat.turnRate * math.rad(tail.TurnFollow), -math.rad(tail.MaxDegrees), math.rad(tail.MaxDegrees))
	local swing = math.rad(tail.SwingDegrees) * (0.45 + 0.55 * motion)
	local wave = math.rad(tail.WaveDegrees)
	for index, bone in rat.tail do
		local along = index / count
		local sway = swing * (0.4 + 0.6 * along) * math.sin(gait * 0.5 - index * tail.Lag + rat.seed)
		local level = if index == 1 then -bodyPitch else 0
		bone.Transform = CFrame.Angles(
			level + wave * math.sin(gait - index * 0.9),
			sway + follow * (0.5 + along) / count,
			0
		)
	end

	local legs = RATS.Legs
	local stride = math.rad(legs.SwingDegrees) * motion
	local bend = math.rad(legs.BendDegrees) * motion
	local near = math.sin(gait)
	local far = math.sin(gait + math.pi)
	local nearLift = math.max(math.cos(gait), 0)
	local farLift = math.max(math.cos(gait + math.pi), 0)
	setBone(rat, "FL1", CFrame.Angles(stride * near, 0, 0))
	setBone(rat, "FL2", CFrame.Angles(-bend * nearLift, 0, 0))
	setBone(rat, "BR1", CFrame.Angles(stride * near, 0, 0))
	setBone(rat, "BR2", CFrame.Angles(bend * nearLift, 0, 0))
	setBone(rat, "FR1", CFrame.Angles(stride * far, 0, 0))
	setBone(rat, "FR2", CFrame.Angles(-bend * farLift, 0, 0))
	setBone(rat, "BL1", CFrame.Angles(stride * far, 0, 0))
	setBone(rat, "BL2", CFrame.Angles(bend * farLift, 0, 0))
end

local function placeRat(rat: Rat, habitat: Habitat, eye: Vector3, now: number, dt: number): boolean
	local dive = RATS.Dive
	local pose = RATS.Pose
	local state = rat.state
	local extraPitch = 0
	if state == SURFACING then
		local t = (now - rat.stateStart) / math.max(rat.stateUntil - rat.stateStart, 1e-3)
		if t < 0 then
			rat.sink = dive.Depth
		else
			rat.sink = dive.Depth * (1 - ease(t))
			extraPitch = math.rad(dive.PitchDegrees) * 0.6 * (1 - ease(t))
		end
		if t >= 1 then
			rat.sink = 0
			setState(rat, ROAMING, now, 0)
			rat.ripple:Emit(RATS.Ripple.Burst)
		end
	elseif state == DIVING then
		local t = (now - rat.stateStart) / dive.Seconds
		rat.sink = dive.Depth * math.clamp(t, 0, 1) ^ 2
		extraPitch = -math.rad(dive.PitchDegrees) * math.clamp(t * 1.6, 0, 1)
		if t >= 1 then
			return false
		end
	end
	local scale = rat.scale
	local feet, swimming = waterline(rat, habitat)
	advanceGait(rat, dt)
	local bob = if swimming then pose.BobSwim * math.sin(2 * rat.phase) else pose.BobRun * math.abs(math.sin(rat.phase))
	local drive = math.clamp(rat.speed / RATS.Speeds.Flee[1], 0, 1)
	local bodyPitch = (if swimming then math.rad(pose.SwimPitchDegrees) * (1 + drive) else 0) + extraPitch
	local bank = math.clamp(-rat.turnRate * math.rad(pose.BankPerTurn), -math.rad(pose.BankDegrees), math.rad(pose.BankDegrees))
	local position = Vector3.new(rat.position.X, feet + bob * scale - rat.sink * scale, rat.position.Z)
	local base = CFrame.lookAlong(position, rat.heading)
	local tilt = CFrame.Angles(bodyPitch, 0, bank)
	rat.base = base
	rat.tilt = tilt
	table.insert(moveParts, rat.part)
	table.insert(moveCFrames, base * CFrame.new(rat.offset) * tilt)
	local surface = math.max(habitat.waterY, habitat.floorY) + RATS.Ripple.Lift
	table.insert(moveParts, rat.fx)
	table.insert(moveCFrames, CFrame.new(rat.position.X, surface, rat.position.Z) + rat.heading * (0.4 * scale))
	local ripple = RATS.Ripple
	local afloat = swimming and rat.sink < 0.35
	rat.ripple.Rate = if afloat then math.min(ripple.IdleRate + rat.speed * ripple.RatePerSpeed, ripple.MaxRate) else 0
	poseRat(rat, bodyPitch, swimming, state == PAUSED, now)
	if (rat.position - eye).Magnitude > RATS.DespawnRadius then
		return false
	end
	return true
end

local function placeClimber(rat: Rat, habitat: Habitat, base: CFrame, tilt: CFrame, resting: boolean, eye: Vector3, now: number, dt: number): boolean
	advanceGait(rat, dt)
	rat.base = base
	rat.tilt = tilt
	table.insert(moveParts, rat.part)
	table.insert(moveCFrames, base * CFrame.new(rat.offset) * tilt)
	local position = base.Position
	rat.position = position
	table.insert(moveParts, rat.fx)
	table.insert(moveCFrames, CFrame.new(position.X, math.max(habitat.waterY, habitat.floorY) + RATS.Ripple.Lift, position.Z))
	rat.ripple.Rate = 0
	local pitch = tilt:ToEulerAnglesXYZ()
	poseRat(rat, pitch, false, resting, now)
	return (position - eye).Magnitude <= RATS.DespawnRadius
end

local function wallFrame(rat: Rat, climb: Climb, now: number, dt: number): CFrame
	local position, normal, forward = FleshSurface.evaluate(climb.wall, climb.side, climb.at, climb.heading, now)
	local up = climb.up:Lerp(normal, 1 - math.exp(-CLIMB.NormalSmoothing * dt))
	up = if up.Magnitude > 1e-3 then up.Unit else normal
	climb.up = up
	local ahead = forward - up * forward:Dot(up)
	if ahead.Magnitude < 1e-3 then
		ahead = UP - up * UP:Dot(up)
	end
	local bob = CLIMB.Bob * math.abs(math.sin(rat.phase)) * math.clamp(rat.speed, 0, 1)
	return CFrame.lookAlong(position + up * ((CLIMB.Lift + bob) * rat.scale), ahead.Unit, up)
end

local function moveOnWall(rat: Rat, climb: Climb, now: number, dt: number)
	local phase = climb.phase
	local extent = FleshSurface.extent(climb.wall)
	local wander = math.noise(now * CLIMB.WanderRate, climb.seed) * 2 * math.rad(CLIMB.WanderDegrees)
	local speed = if climb.fleeing then climb.fleeSpeed else climb.speed
	local desired = climb.desired
	local targetSpeed = 0
	if phase == ASCEND then
		desired = Vector2.new(math.sin(wander), math.cos(wander))
		targetSpeed = speed
	elseif phase == DESCEND then
		desired = Vector2.new(math.sin(wander * 0.6), -math.cos(wander * 0.6))
		targetSpeed = speed * CLIMB.DownScale
	end
	if targetSpeed > 0 then
		if now < climb.bounceUntil then
			desired = Vector2.new(desired.X + climb.bounce, desired.Y).Unit
		end
		local margin = CLIMB.EdgeMargin
		if (climb.at.X > extent.X - margin and desired.X > 0) or (climb.at.X < -extent.X + margin and desired.X < 0) then
			desired = Vector2.new(-desired.X, desired.Y)
		end
	end
	local angle = planarAngle(climb.heading, desired)
	local turnRate = if phase == PERCH then CLIMB.PerchTurn elseif climb.fleeing then CLIMB.FleeTurn else CLIMB.Turn
	local turn = math.clamp(angle, -turnRate * dt, turnRate * dt)
	climb.heading = rotatePlanar(climb.heading, turn).Unit
	trackTurn(rat, turn, dt)
	local slow = math.clamp(1 - math.abs(angle) / math.pi * RATS.Speeds.TurnSlow, 0.2, 1)
	rat.speed += (targetSpeed * slow - rat.speed) * (1 - math.exp(-CLIMB.Acceleration * dt))
	if phase == PERCH then
		return
	end
	local step = climb.at + climb.heading * (rat.speed * dt)
	step = Vector2.new(math.clamp(step.X, -extent.X + 0.5, extent.X - 0.5), math.min(step.Y, climb.ceiling))
	local obstacle = obstacleAt(climb, step)
	if obstacle then
		if phase == ASCEND and climb.heading.Y > 0.3 and obstacle.low.Y >= climb.at.Y - 0.25 then
			climb.top = climb.at.Y
			beginPerch(climb, now)
		else
			climb.bounce = if climb.at.X >= (obstacle.low.X + obstacle.high.X) / 2 then 1 else -1
			climb.bounceUntil = now + CLIMB.BounceSeconds
		end
		return
	end
	climb.at = step
	if phase == ASCEND and step.Y >= climb.top then
		beginPerch(climb, now)
	end
end

local function beginMount(rat: Rat, habitat: Habitat, climb: Climb, now: number)
	local mount = CLIMB.Mount
	setPhase(climb, MOUNT, now, if climb.fleeing then mount.FleeSeconds else mount.Seconds)
	climb.from = rat.base
	climb.fromTilt = rat.tilt
	climb.heading = Vector2.yAxis
	climb.up = climb.outward
	local _, swimming = waterline(rat, habitat)
	if swimming then
		rat.ripple:Emit(RATS.Ripple.Burst)
		rat.splash:Emit(mount.Drips)
	end
end

local function beginDismount(rat: Rat, habitat: Habitat, climb: Climb, now: number)
	local dismount = CLIMB.Dismount
	local outward = flatUnit(climb.up, climb.outward)
	local start = rat.base.Position
	local feet = waterline(rat, habitat)
	local ground = Vector3.new(start.X, feet, start.Z)
	local reach = dismount.Distance + CLIMB.WallReach + 4
	local probe = Vector3.new(start.X, math.max(habitat.waterY, habitat.floorY) + RATS.Probe.Height, start.Z) + outward * reach
	local hit = Workspace:Raycast(probe, -outward * reach, habitat.rayParams)
	local exit = ground + outward * dismount.Distance
	if hit then
		exit = Vector3.new(hit.Position.X, feet, hit.Position.Z) + outward * (RATS.Radius + dismount.Clearance)
	end
	setPhase(climb, DISMOUNT, now, if climb.fleeing then dismount.FleeSeconds else dismount.Seconds)
	climb.from = rat.base
	climb.fromTilt = rat.tilt
	climb.exit = exit
	climb.to = CFrame.lookAlong(exit, rotateY(outward, rng:NextNumber(-1, 1) * math.rad(dismount.ExitDegrees)))
end

local function finishClimb(rat: Rat, habitat: Habitat, eye: Vector3, now: number, position: Vector3, heading: Vector3)
	local climb = rat.climb
	local fleeing = climb ~= nil and climb.fleeing
	rat.climb = nil
	rat.position = Vector3.new(position.X, habitat.floorY, position.Z)
	rat.heading = heading
	rat.desired = heading
	rat.turnRate = 0
	rat.speed = if fleeing then rat.fleeSpeed * 0.6 else rat.roamSpeed * 0.7
	rat.targetSpeed = rat.speed
	rat.blocked = 0
	rat.nextClimbAt = now + range(CLIMB.Cooldown)
	rat.nextPauseAt = now + range(RATS.Pause.Interval)
	if fleeing then
		setState(rat, FLEEING, now, RATS.Flee.MinSeconds)
		rat.climbOnFlee = false
	else
		setState(rat, ROAMING, now, 0)
	end
	local _, swimming = waterline(rat, habitat)
	if swimming then
		splash(rat, eye, true)
	end
end

local function climbRat(rat: Rat, habitat: Habitat, eye: Vector3, now: number, dt: number): boolean
	local climb = rat.climb
	if not climb or not climb.wall.part:IsDescendantOf(Workspace) then
		return false
	end
	if climb.phase == APPROACH then
		local offset = flat(climb.target - rat.position)
		local distance = offset.Magnitude
		if distance > 1e-3 then
			rat.desired = offset.Unit
		end
		local speeds = RATS.Speeds
		local angle = signedAngle(rat.heading, rat.desired)
		local turn = math.clamp(angle, -speeds.FleeTurn * dt, speeds.FleeTurn * dt)
		rat.heading = flatUnit(rotateY(rat.heading, turn), rat.heading)
		trackTurn(rat, turn, dt)
		local target = if climb.fleeing then rat.fleeSpeed else rat.roamSpeed
		rat.speed += (target - rat.speed) * (1 - math.exp(-speeds.FleeAcceleration * dt))
		local step = math.min(rat.speed * dt * math.clamp(rat.heading:Dot(rat.desired), 0, 1), distance)
		rat.position += rat.heading * step
		local alive = placeRat(rat, habitat, eye, now, dt)
		if distance - step <= 0.05 or now >= climb.phaseUntil then
			beginMount(rat, habitat, climb, now)
		end
		return alive
	end
	if climb.phase == PERCH and now >= climb.phaseUntil then
		if rng:NextNumber() < CLIMB.Drop.Chance then
			beginFall(rat, climb, now)
		else
			setPhase(climb, DESCEND, now, 0)
		end
	end
	if climb.phase == DESCEND and climb.at.Y <= climb.start then
		beginDismount(rat, habitat, climb, now)
	end
	if climb.phase == FALL then
		local drop = CLIMB.Drop
		climb.velocity -= UP * drop.Gravity * dt
		climb.fall += climb.velocity * dt
		rat.speed = RATS.Speeds.Flee[1]
		local t = ease((now - climb.phaseStart) / drop.FlipSeconds)
		if climb.fall.Y <= waterline(rat, habitat) then
			finishClimb(rat, habitat, eye, now, climb.fall, climb.to.LookVector)
			return placeRat(rat, habitat, eye, now, dt)
		end
		local tumble = CFrame.Angles(math.rad(drop.TumbleDegrees) * math.sin(math.pi * t) * climb.spin, 0, 0)
		local base = (climb.from.Rotation:Lerp(climb.to, t) * tumble) + climb.fall
		return placeClimber(rat, habitat, base, climb.fromTilt:Lerp(CFrame.identity, t), false, eye, now, dt)
	end
	if climb.phase == DISMOUNT then
		local t = math.clamp((now - climb.phaseStart) / math.max(climb.phaseUntil - climb.phaseStart, 1e-3), 0, 1)
		if t >= 1 then
			finishClimb(rat, habitat, eye, now, climb.exit, climb.to.LookVector)
			return placeRat(rat, habitat, eye, now, dt)
		end
		local eased = ease(t)
		local base = climb.from:Lerp(climb.to, eased) + UP * (CLIMB.Dismount.Hop * rat.scale * math.sin(math.pi * t))
		return placeClimber(rat, habitat, base, climb.fromTilt:Lerp(CFrame.identity, eased), false, eye, now, dt)
	end
	if climb.phase ~= MOUNT then
		moveOnWall(rat, climb, now, dt)
	end
	local base = wallFrame(rat, climb, now, dt)
	local tilt = CFrame.identity
	if climb.phase == MOUNT then
		local t = (now - climb.phaseStart) / math.max(climb.phaseUntil - climb.phaseStart, 1e-3)
		local eased = ease(t)
		base = climb.from:Lerp(base, eased)
		tilt = climb.fromTilt:Lerp(CFrame.identity, eased)
		if t >= 1 then
			setPhase(climb, ASCEND, now, 0)
		end
	end
	return placeClimber(rat, habitat, base, tilt, climb.phase == PERCH, eye, now, dt)
end

local function updateRats(habitat: Habitat, eye: Vector3, now: number, dt: number)
	if not RATS.Enabled then
		return
	end
	spawnRats(habitat, eye, now)
	climbingCount = 0
	for _, rat in rats do
		if rat.state == CLIMBING then
			climbingCount += 1
		end
	end
	for index = #rats, 1, -1 do
		local rat = rats[index]
		if now >= rat.nextThinkAt then
			rat.nextThinkAt = now + RATS.ThinkSeconds
			think(rat, habitat, eye, now)
		end
		local alive: boolean
		if rat.state == CLIMBING then
			alive = climbRat(rat, habitat, eye, now, dt)
		else
			if rat.state == DIVING then
				rat.targetSpeed = rat.speed
			end
			moveRat(rat, habitat, dt)
			alive = placeRat(rat, habitat, eye, now, dt)
		end
		if not alive then
			destroyRat(rat)
			table.remove(rats, index)
		end
	end
end

local function createFly(position: Vector3): (Part, Part)
	local scale = range(FLIES.Scale)
	local body = Instance.new("Part")
	body.Name = "Fly"
	body.Size = toVector(FLIES.BodySize) * scale
	body.Color = FLIES.BodyColor
	body.Material = Enum.Material.SmoothPlastic
	body.Reflectance = FLIES.BodyReflectance
	body.CastShadow = false
	body.CFrame = CFrame.new(position)
	passive(body)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	local wings = Instance.new("Part")
	wings.Name = "FlyWings"
	wings.Size = toVector(FLIES.WingSize) * scale
	wings.Color = FLIES.WingColor
	wings.Material = Enum.Material.SmoothPlastic
	wings.Transparency = FLIES.WingTransparency
	wings.CastShadow = false
	wings.CFrame = CFrame.new(position)
	passive(wings)
	local parent = getFolder()
	body.Parent = parent
	wings.Parent = parent
	return body, wings
end

local function pushFly(body: Part, wings: Part, frame: CFrame, flap: number)
	local offset = FLIES.WingOffset
	local size = body.Size.Z / FLIES.BodySize[3]
	table.insert(moveParts, body)
	table.insert(moveCFrames, frame)
	table.insert(moveParts, wings)
	table.insert(moveCFrames, frame * CFrame.new(offset[1] * size, offset[2] * size, offset[3] * size) * CFrame.Angles(0, 0, flap))
end

local function screenFrame(glass: BasePart): (Vector3, Vector3, Vector3, number, number, number)
	local gui = glass:FindFirstChildWhichIsA("SurfaceGui")
	local normal = Vector3.FromNormalId(if gui then gui.Face else Enum.NormalId.Front)
	local size = glass.Size
	if math.abs(normal.X) > 0.5 then
		return normal, Vector3.zAxis, Vector3.yAxis, size.Z / 2, size.Y / 2, size.X / 2
	elseif math.abs(normal.Y) > 0.5 then
		return normal, Vector3.xAxis, Vector3.zAxis, size.X / 2, size.Z / 2, size.Y / 2
	end
	return normal, Vector3.xAxis, Vector3.yAxis, size.X / 2, size.Y / 2, size.Z / 2
end

local function createSwarm(candidate: Candidate, now: number): Swarm
	local glass = candidate.glass
	local center: Vector3
	local extent: Vector3
	local count: number
	local normal, axisU, axisV = Vector3.zAxis, Vector3.xAxis, Vector3.yAxis
	local halfU, halfV, depth = 0, 0, 0
	if glass then
		normal, axisU, axisV, halfU, halfV, depth = screenFrame(glass)
		center = glass.CFrame:PointToWorldSpace(normal * (depth + FLIES.Screens.Distance))
		extent = toVector(FLIES.Screens.Radius)
		count = rng:NextInteger(FLIES.Screens.Count[1], FLIES.Screens.Count[2])
	else
		local source = candidate.source
		local pivot = if source:IsA("PVInstance") then source:GetPivot().Position else Vector3.zero
		center = pivot + UP * FLIES.Pot.Height
		extent = toVector(FLIES.Pot.Radius)
		count = FLIES.Pot.Count
	end
	local anchor = Instance.new("Part")
	anchor.Name = "FlySwarm"
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.CastShadow = false
	anchor.CFrame = CFrame.new(center)
	passive(anchor)
	anchor.Parent = getFolder()
	local flies: { Fly } = {}
	for _ = 1, count do
		local start = center + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * extent
		local body, wings = createFly(start)
		table.insert(flies, {
			body = body,
			wings = wings,
			seed = rng:NextNumber(0, 1000),
			rate = range(FLIES.Flight.Rate),
			clock = rng:NextNumber(0, 100),
			reach = rng:NextNumber(0.6, 1),
			position = start,
			facing = Vector3.zAxis,
			flap = math.rad(FLIES.FlapDegrees),
			landed = false,
			toggleAt = now + range(FLIES.Landing.AirSeconds) * rng:NextNumber(0.2, 1),
			spot = Vector2.zero,
			crawl = Vector2.xAxis,
			crawlAt = 0,
		})
	end
	local audio = FLIES.Audio
	return {
		source = candidate.source,
		anchor = anchor,
		center = center,
		extent = extent,
		glass = glass,
		normal = normal,
		axisU = axisU,
		axisV = axisV,
		halfU = halfU,
		halfV = halfV,
		depth = depth,
		flies = flies,
		loop = startLoop(audio.LoopName, anchor, audio.LoopSpeedRange, audio.LoopVolumeScale * math.clamp(count / FLIES.Pot.Count, 0.4, 1), audio.FadeSeconds),
	}
end

local function destroySwarm(swarm: Swarm, instant: boolean)
	for _, fly in swarm.flies do
		fly.body:Destroy()
		fly.wings:Destroy()
	end
	table.clear(swarm.flies)
	local loop = swarm.loop
	if loop and loop.Parent and not instant then
		TweenService:Create(loop, TweenInfo.new(FLIES.Audio.FadeSeconds), { Volume = 0 }):Play()
		Debris:AddItem(swarm.anchor, FLIES.Audio.FadeSeconds + 0.1)
	else
		swarm.anchor:Destroy()
	end
end

local function clearFlies()
	for _, swarm in swarms do
		destroySwarm(swarm, true)
	end
	table.clear(swarms)
	for _, pass in passes do
		pass.body:Destroy()
		pass.wings:Destroy()
	end
	table.clear(passes)
end

local function pickScreen(model: Instance): boolean
	local picked = screenPicks[model]
	if picked == nil then
		local sum = 0
		for index = 1, #model.Name do
			sum = (sum * 31 + string.byte(model.Name, index)) % 104729
		end
		picked = sum % FLIES.Screens.Every == 0
		screenPicks[model] = picked
	end
	return picked
end

local function refreshSwarms(habitat: Habitat, eye: Vector3, now: number)
	if now < nextSwarmAt then
		return
	end
	nextSwarmAt = now + FLIES.RefreshSeconds
	local candidates: { Candidate } = {}
	for _, pot in CollectionService:GetTagged(POT.Tag) do
		if pot:IsA("PVInstance") and pot:IsDescendantOf(habitat.model) then
			local distance = (pot:GetPivot().Position - eye).Magnitude
			if distance <= FLIES.Radius then
				table.insert(candidates, { source = pot, distance = distance * 0.5, glass = nil })
			end
		end
	end
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		if pickScreen(screen) and screen:IsDescendantOf(habitat.model) then
			local glass = screen:FindFirstChild(GLASS_NAME)
			if glass and glass:IsA("BasePart") then
				local distance = (glass.Position - eye).Magnitude
				if distance <= FLIES.Radius then
					table.insert(candidates, { source = screen, distance = distance, glass = glass })
				end
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.distance < b.distance
	end)
	local wanted: { [Instance]: Candidate } = {}
	for index = 1, math.min(FLIES.MaxSwarms, #candidates) do
		wanted[candidates[index].source] = candidates[index]
	end
	for source, swarm in swarms do
		if not wanted[source] or (swarm.glass and not swarm.glass:IsDescendantOf(Workspace)) then
			swarms[source] = nil
			destroySwarm(swarm, false)
		end
	end
	for source, candidate in wanted do
		if not swarms[source] then
			swarms[source] = createSwarm(candidate, now)
		end
	end
end

local function updateFly(fly: Fly, swarm: Swarm, now: number, dt: number)
	local flight = FLIES.Flight
	local landing = FLIES.Landing
	local glass = swarm.glass
	if glass and now >= fly.toggleAt then
		fly.landed = not fly.landed
		fly.toggleAt = now + range(if fly.landed then landing.Seconds else landing.AirSeconds)
		if fly.landed then
			fly.spot = Vector2.new(rng:NextNumber(-landing.Reach, landing.Reach), rng:NextNumber(-landing.Reach, landing.Reach)) * 2
			fly.crawlAt = now + range(landing.CrawlInterval)
		end
	end
	local target: Vector3
	local follow = flight.Follow
	if fly.landed and glass then
		if now >= fly.crawlAt then
			fly.crawlAt = now + range(landing.CrawlInterval)
			local angle = rng:NextNumber(0, TAU)
			fly.crawl = Vector2.new(math.cos(angle), math.sin(angle))
			local limit = landing.Reach * 2
			local moved = fly.spot + fly.crawl * (range(landing.CrawlStep) / math.max(swarm.halfU, 0.1))
			fly.spot = Vector2.new(math.clamp(moved.X, -limit, limit), math.clamp(moved.Y, -limit, limit))
		end
		target = glass.CFrame:PointToWorldSpace(
			swarm.normal * (swarm.depth + landing.Lift) + swarm.axisU * (fly.spot.X * swarm.halfU) + swarm.axisV * (fly.spot.Y * swarm.halfV)
		)
		follow = landing.Follow
	else
		local burst = math.max(math.noise(now * 0.9, fly.seed + 50), 0) * 2
		fly.clock += dt * fly.rate * (1 + flight.Burst * burst)
		local t = fly.clock
		local drift = Vector3.new(math.noise(t, fly.seed), math.noise(t, fly.seed + 17.3), math.noise(t, fly.seed + 41.9)) * 2
		local jitter = Vector3.new(
			math.noise(t * 7, fly.seed + 3.1),
			math.noise(t * 7, fly.seed + 23.7),
			math.noise(t * 7, fly.seed + 61.3)
		) * flight.Jitter * 2
		target = swarm.center + drift * swarm.extent * fly.reach + jitter
		if glass then
			local world = glass.CFrame:VectorToWorldSpace(swarm.normal)
			local out = (target - glass.Position):Dot(world) - swarm.depth
			if out < FLIES.Screens.MinOut then
				target += world * (FLIES.Screens.MinOut - out)
			end
		end
	end
	local previous = fly.position
	fly.position = previous:Lerp(target, 1 - math.exp(-follow * dt))
	local delta = fly.position - previous
	if fly.landed and glass then
		local world = glass.CFrame:VectorToWorldSpace(swarm.normal)
		local along = glass.CFrame:VectorToWorldSpace(swarm.axisU * fly.crawl.X + swarm.axisV * fly.crawl.Y)
		local settled = (fly.position - target).Magnitude < 0.08
		if settled then
			pushFly(fly.body, fly.wings, CFrame.lookAlong(fly.position, along, world), 0)
			return
		end
	end
	if delta.Magnitude > 1e-4 then
		local facing = fly.facing:Lerp(delta.Unit, 1 - math.exp(-flight.TurnSmoothing * dt))
		if facing.Magnitude > 1e-3 then
			fly.facing = facing.Unit
		end
	end
	fly.flap = -fly.flap
	local up = if math.abs(fly.facing.Y) > 0.95 then Vector3.xAxis else UP
	pushFly(fly.body, fly.wings, CFrame.lookAlong(fly.position, fly.facing, up), fly.flap)
end

local function startPass(camera: Camera, now: number)
	local settings = FLIES.PassBy
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local frame = camera.CFrame
	local function point(values: { number }, flip: number): Vector3
		return frame:PointToWorldSpace(Vector3.new(values[1] * flip, values[2], values[3]))
	end
	local from = point(settings.Start, -side)
	local to = point(settings.Finish, side)
	local near = point(settings.Near, side)
	local body, wings = createFly(from)
	table.insert(passes, {
		body = body,
		wings = wings,
		from = from,
		control = near * 2 - (from + to) / 2,
		to = to,
		start = now,
		seconds = range(settings.Seconds),
		seed = rng:NextNumber(0, 1000),
		flap = math.rad(FLIES.FlapDegrees),
		last = from,
	})
	if #settings.Names > 0 then
		playOnce(settings.Names[rng:NextInteger(1, #settings.Names)], body, settings.SpeedRange, 1)
	end
end

local function updatePasses(camera: Camera, now: number)
	local settings = FLIES.PassBy
	if settings.Enabled and now >= nextPassAt then
		nextPassAt = now + range(settings.Interval)
		startPass(camera, now)
	end
	for index = #passes, 1, -1 do
		local pass = passes[index]
		local t = (now - pass.start) / pass.seconds
		if t >= 1 then
			pass.body.Transparency = 1
			pass.wings.Transparency = 1
			Debris:AddItem(pass.body, 2)
			pass.wings:Destroy()
			table.remove(passes, index)
		else
			local a = pass.from:Lerp(pass.control, t)
			local b = pass.control:Lerp(pass.to, t)
			local wobble = Vector3.new(
				math.noise(t * 6, pass.seed),
				math.noise(t * 6, pass.seed + 13.7),
				math.noise(t * 6, pass.seed + 29.3)
			) * settings.Wobble * 2
			local position = a:Lerp(b, t) + wobble
			local delta = position - pass.last
			pass.last = position
			pass.flap = -pass.flap
			local facing = if delta.Magnitude > 1e-4 then delta.Unit else Vector3.zAxis
			local up = if math.abs(facing.Y) > 0.95 then Vector3.xAxis else UP
			pushFly(pass.body, pass.wings, CFrame.lookAlong(position, facing, up), pass.flap)
		end
	end
end

local function updateFlies(habitat: Habitat, camera: Camera, eye: Vector3, now: number, dt: number)
	if not FLIES.Enabled then
		return
	end
	refreshSwarms(habitat, eye, now)
	for _, swarm in swarms do
		for _, fly in swarm.flies do
			updateFly(fly, swarm, now, dt)
		end
	end
	updatePasses(camera, now)
end

local function clearAll()
	clearRats()
	clearFlies()
	activeModel = nil
end

local function update(step: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	if step <= 0 then
		return
	end
	local dt = math.min(step, MAX_STEP)
	local eye = camera.CFrame.Position
	local habitat = findHabitat(eye, now)
	if not habitat then
		if activeModel then
			clearAll()
		end
		return
	end
	if activeModel ~= habitat.model then
		clearAll()
		activeModel = habitat.model
		nextSpawnAt = now + RATS.FirstDelay
		nextSwarmAt = 0
		nextPassAt = now + range(FLIES.PassBy.Interval)
	end
	measureWater(habitat, eye, now)
	table.clear(moveParts)
	table.clear(moveCFrames)
	collectThreats()
	updateRats(habitat, eye, now, dt)
	updateFlies(habitat, camera, eye, now, dt)
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function VerminController.start()
	if isStarted then
		return
	end
	isStarted = true
	local tag = SETTINGS.HabitatTag
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(addHabitat))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(removeHabitat))
	for _, instance in CollectionService:GetTagged(tag) do
		addHabitat(instance)
	end
	table.insert(connections, RunService.Heartbeat:Connect(update))
end

function VerminController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	clearAll()
	table.clear(habitats)
	local current = folder
	if current then
		current:Destroy()
		folder = nil
	end
end

return VerminController
