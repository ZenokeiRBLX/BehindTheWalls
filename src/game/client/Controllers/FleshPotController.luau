local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local FleshPotController = {}

local SETTINGS = Config.FleshPot
local MASS = SETTINGS.Mass
local ERUPTION = SETTINGS.Eruption
local BLISTERS = SETTINGS.Blisters
local EYE = SETTINGS.Eye
local GUT = SETTINGS.Gut
local BITS = SETTINGS.Bits
local FX = SETTINGS.Fx
local AUDIO = SETTINGS.Audio
local TAU = 2 * math.pi
local SOUND_LIFETIME = 10
local LOCAL_FOLDER = "FleshPotLocal"

type BoneState = {
	bone: Bone,
	rest: Vector3,
	radial: Vector3,
	ring: string,
	scale: number,
	phase: number,
	speed: number,
	seed: number,
	sigma: number,
	offset: Vector3,
}

type Weight = { bone: BoneState, weight: number }

type Follower = {
	parts: { BasePart },
	rests: { CFrame },
	anchor: Vector3,
	weights: { Weight },
	axis: Vector3,
	phase: number,
	speed: number,
}

type GutState = {
	startAngle: number,
	endAngle: number,
	depth: number,
	radius: number,
	segments: number,
	joints: { [number]: BasePart },
	links: { [number]: BasePart },
	seed: number,
}

type Blister = {
	part: Part,
	site: CFrame,
	weights: { Weight },
	startAt: number,
	growSeconds: number,
	size: number,
	active: boolean,
}

type EyeState = {
	ball: BasePart,
	upper: BasePart?,
	lower: BasePart?,
	correction: CFrame,
	upperRest: CFrame,
	lowerRest: CFrame,
	base: CFrame,
	weights: { Weight },
	siteIndex: number?,
	look: Vector3?,
	saccade: CFrame,
	nextSaccadeAt: number,
	blinkStart: number,
	nextBlinkAt: number,
	doubleBlink: boolean,
	stage: string,
	stageStart: number,
	nextSinkAt: number,
	underSeconds: number,
}

type Loop = { sound: Sound, base: number, fade: number }

type PotState = {
	model: Model,
	resolved: boolean,
	nextResolveAt: number,
	active: boolean,
	intensity: number,
	mass: BasePart?,
	rim: CFrame,
	offset: Vector3,
	rimRadius: number,
	lipRadius: number,
	edgeY: number,
	bones: { BoneState },
	byName: { [string]: BoneState },
	sites: { CFrame },
	eyeSites: { CFrame },
	followers: { Follower },
	eye: EyeState?,
	guts: { GutState },
	blisters: { Blister },
	folder: Folder?,
	spatter: Attachment?,
	spatterRest: CFrame,
	spatterEmitter: ParticleEmitter?,
	puffEmitter: ParticleEmitter?,
	boilAudio: Attachment?,
	burnerAudio: Attachment?,
	steam: ParticleEmitter?,
	flames: ParticleEmitter?,
	glow: Light?,
	glowBrightness: number,
	heat: Light?,
	heatBrightness: number,
	drips: { ParticleEmitter },
	rates: { [ParticleEmitter]: number },
	loops: { [string]: Loop },
	restParts: { BasePart },
	restCFrames: { CFrame },
	restSizes: { [BasePart]: Vector3 },
	moveParts: { BasePart },
	moveCFrames: { CFrame },
	eruptionBone: BoneState?,
	eruptionStart: number,
	eruptionBurst: boolean,
	nextEruptionAt: number,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local pots: { [Instance]: PotState } = {}
local rng = Random.new()
local accumulated = 0
local warnedSounds: { [string]: boolean } = {}

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function pick(list: { string }): string?
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

local function approach(value: number, target: number, step: number): number
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function findSound(name: string): Sound?
	local sound = SoundService:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		return sound
	end
	if not warnedSounds[name] then
		warnedSounds[name] = true
		warn("FleshPotController: SoundService." .. name .. " not found")
	end
	return nil
end

local function playOnce(name: string, parent: Instance)
	local template = findSound(name)
	if not template then
		return
	end
	local sound = template:Clone()
	sound.Looped = false
	sound.PlaybackSpeed = template.PlaybackSpeed * between(AUDIO.SpeedRange)
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, SOUND_LIFETIME)
end

local function updateLoop(state: PotState, name: string, parent: Instance?, wanted: boolean, level: number, dt: number)
	local loop = state.loops[name]
	if wanted and not loop and parent then
		local template = findSound(name)
		if template then
			local sound = template:Clone()
			sound.Looped = true
			sound.Volume = 0
			sound.PlaybackSpeed = template.PlaybackSpeed * between(AUDIO.SpeedRange)
			sound.Parent = parent
			if template.PlaybackRegionsEnabled then
				sound.TimePosition = rng:NextNumber(template.PlaybackRegion.Min, math.max(template.PlaybackRegion.Min, template.PlaybackRegion.Max))
			elseif template.TimeLength > 0 then
				sound.TimePosition = rng:NextNumber(0, template.TimeLength)
			end
			sound:Play()
			loop = { sound = sound, base = template.Volume, fade = 0 }
			state.loops[name] = loop
		end
	end
	if not loop then
		return
	end
	local step = dt / AUDIO.FadeSeconds
	loop.fade = math.clamp(loop.fade + (if wanted then step else -step), 0, 1)
	loop.sound.Volume = loop.base * loop.fade * level
	if not wanted and loop.fade <= 0 then
		loop.sound:Destroy()
		state.loops[name] = nil
	end
end

local function updateAudio(state: PotState, inRange: boolean, dt: number)
	local boiling = inRange and state.intensity > 0.01
	updateLoop(state, AUDIO.BoilName, state.boilAudio, boiling, state.intensity, dt)
	updateLoop(state, AUDIO.BloopsName, state.boilAudio, boiling, state.intensity, dt)
	updateLoop(state, AUDIO.BurnerName, state.burnerAudio, boiling, state.intensity, dt)
	updateLoop(state, AUDIO.SquirmName, state.boilAudio, inRange, AUDIO.SquirmVolumeScale, dt)
end

local function weightsAt(state: PotState, point: Vector3): { Weight }
	local scored: { Weight } = {}
	for _, entry in state.bones do
		local d = (point - entry.rest).Magnitude / entry.sigma
		table.insert(scored, { bone = entry, weight = math.exp(-d * d) })
	end
	table.sort(scored, function(a: Weight, b: Weight)
		return a.weight > b.weight
	end)
	local result: { Weight } = {}
	local total = 0
	for index = 1, math.min(4, #scored) do
		result[index] = scored[index]
		total += scored[index].weight
	end
	if total < 1e-6 then
		return {}
	end
	for _, entry in result do
		entry.weight /= total
	end
	return result
end

local function displacement(weights: { Weight }): Vector3
	local sum = Vector3.zero
	for _, entry in weights do
		sum += entry.bone.offset * entry.weight
	end
	return sum
end

local function eyeBase(site: CFrame): CFrame
	local up = site.UpVector
	local outward = Vector3.new(up.X, 0, up.Z)
	local facing = (up + (if outward.Magnitude > 1e-3 then outward.Unit * 0.9 else Vector3.zero)).Unit
	return CFrame.lookAt(site.Position, site.Position + facing) * CFrame.new(0, 0, 0.08)
end

local function track(state: PotState, part: BasePart)
	table.insert(state.restParts, part)
	table.insert(state.restCFrames, part.CFrame)
end

local function push(state: PotState, part: BasePart, cframe: CFrame)
	table.insert(state.moveParts, part)
	table.insert(state.moveCFrames, cframe)
end

local function numberAttribute(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

local function collectMass(state: PotState, mass: BasePart)
	local offset = state.offset
	for _, child in mass:GetChildren() do
		if child:IsA("Bone") then
			local ring = string.match(child.Name, "^Pot_(%a+)") or "Outer"
			local rest = child.Position
			local radial = Vector3.new(rest.X + offset.X, 0, rest.Z + offset.Z)
			local entry: BoneState = {
				bone = child,
				rest = rest,
				radial = if radial.Magnitude > 1e-3 then radial.Unit else Vector3.zero,
				ring = ring,
				scale = MASS.RingScale[ring] or 0.6,
				phase = rng:NextNumber(0, TAU),
				speed = TAU / between(MASS.BoilSeconds),
				seed = rng:NextNumber(0, TAU),
				sigma = numberAttribute(child, "Sigma", 0.5),
				offset = Vector3.zero,
			}
			table.insert(state.bones, entry)
			state.byName[child.Name] = entry
		elseif child:IsA("Attachment") then
			if child.Name == "Site" then
				table.insert(state.sites, child.CFrame)
			elseif child.Name == "EyeSite" then
				table.insert(state.eyeSites, child.CFrame)
			elseif string.sub(child.Name, 1, 8) == "DripTip_" then
				for _, emitter in child:GetChildren() do
					if emitter:IsA("ParticleEmitter") then
						table.insert(state.drips, emitter)
						state.rates[emitter] = emitter.Rate
					end
				end
			end
		end
	end
end

local function collectEye(state: PotState, contents: Instance, massRest: CFrame, now: number)
	local eyeModel = contents:FindFirstChild("Eye")
	local ball = eyeModel and eyeModel:FindFirstChild("Ball")
	if not (eyeModel and ball and ball:IsA("BasePart")) then
		return
	end
	local correctionValue = eyeModel:GetAttribute("Correction")
	local correction = if typeof(correctionValue) == "CFrame" then correctionValue else CFrame.identity
	local baseWorld = ball.CFrame * correction:Inverse()
	local lids = contents:FindFirstChild("Lids")
	local upper = lids and lids:FindFirstChild("UpperLid")
	local lower = lids and lids:FindFirstChild("LowerLid")
	local upperPart = if upper and upper:IsA("BasePart") then upper else nil
	local lowerPart = if lower and lower:IsA("BasePart") then lower else nil
	track(state, ball)
	if upperPart then
		track(state, upperPart)
	end
	if lowerPart then
		track(state, lowerPart)
	end
	local base = massRest:ToObjectSpace(baseWorld)
	state.eye = {
		ball = ball,
		upper = upperPart,
		lower = lowerPart,
		correction = correction,
		upperRest = if upperPart then baseWorld:ToObjectSpace(upperPart.CFrame) else CFrame.identity,
		lowerRest = if lowerPart then baseWorld:ToObjectSpace(lowerPart.CFrame) else CFrame.identity,
		base = base,
		weights = weightsAt(state, base.Position),
		siteIndex = nil,
		look = nil,
		saccade = CFrame.identity,
		nextSaccadeAt = now + between(EYE.SaccadeInterval),
		blinkStart = -math.huge,
		nextBlinkAt = now + between(EYE.BlinkInterval),
		doubleBlink = false,
		stage = "Up",
		stageStart = now,
		nextSinkAt = now + between(EYE.SinkInterval),
		underSeconds = 0,
	}
end

local function collectBits(state: PotState, contents: Instance, massRest: CFrame)
	local bits = contents:FindFirstChild("Bits")
	if not bits then
		return
	end
	for _, child in bits:GetChildren() do
		local parts: { BasePart } = {}
		local anchorPart: BasePart? = nil
		if child:IsA("Model") then
			for _, descendant in child:GetDescendants() do
				if descendant:IsA("BasePart") then
					table.insert(parts, descendant)
				end
			end
			local shred = child:FindFirstChild("Shred")
			anchorPart = if shred and shred:IsA("BasePart") then shred else child.PrimaryPart or parts[1]
		elseif child:IsA("BasePart") then
			parts = { child }
			anchorPart = child
		end
		if anchorPart and #parts > 0 then
			local anchor = massRest:PointToObjectSpace(anchorPart.Position)
			local rests: { CFrame } = {}
			for index, part in parts do
				rests[index] = massRest:ToObjectSpace(part.CFrame)
				track(state, part)
			end
			local axis = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
			table.insert(state.followers, {
				parts = parts,
				rests = rests,
				anchor = anchor,
				weights = weightsAt(state, anchor),
				axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis,
				phase = rng:NextNumber(0, TAU),
				speed = TAU / between(BITS.Seconds),
			})
		end
	end
end

local function collectGuts(state: PotState, contents: Instance)
	for _, child in contents:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Segments") ~= nil then
			local gut: GutState = {
				startAngle = numberAttribute(child, "StartAngle", 0),
				endAngle = numberAttribute(child, "EndAngle", 0),
				depth = numberAttribute(child, "Depth", 0),
				radius = numberAttribute(child, "Radius", 0.1),
				segments = math.max(1, math.floor(numberAttribute(child, "Segments", 1))),
				joints = {},
				links = {},
				seed = rng:NextNumber(0, TAU),
			}
			for _, part in child:GetChildren() do
				if part:IsA("BasePart") then
					local index = tonumber(string.match(part.Name, "_(%d+)$"))
					if index then
						if string.sub(part.Name, 1, 5) == "Joint" then
							gut.joints[index] = part
						elseif string.sub(part.Name, 1, 7) == "Segment" then
							gut.links[index] = part
						end
						track(state, part)
						state.restSizes[part] = part.Size
					end
				end
			end
			table.insert(state.guts, gut)
		end
	end
end

local function collectFx(state: PotState)
	local fx = state.model:FindFirstChild("Fx")
	local anchor = fx and fx:FindFirstChild("Anchor")
	if anchor then
		local boilAudio = anchor:FindFirstChild("BoilAudio")
		state.boilAudio = if boilAudio and boilAudio:IsA("Attachment") then boilAudio else nil
		local heatLight = anchor:FindFirstChild("HeatLight")
		local heat = heatLight and heatLight:FindFirstChildWhichIsA("Light")
		if heat then
			state.heat = heat
			state.heatBrightness = heat.Brightness
		end
		local spatter = anchor:FindFirstChild("Spatter")
		if spatter and spatter:IsA("Attachment") then
			state.spatter = spatter
			state.spatterRest = spatter.CFrame
			local spatterEmitter = spatter:FindFirstChild("Spatter")
			local puffEmitter = spatter:FindFirstChild("Puff")
			state.spatterEmitter = if spatterEmitter and spatterEmitter:IsA("ParticleEmitter") then spatterEmitter else nil
			state.puffEmitter = if puffEmitter and puffEmitter:IsA("ParticleEmitter") then puffEmitter else nil
		end
	end
	local steam = fx and fx:FindFirstChild("Steam")
	local steamEmitter = steam and steam:FindFirstChildWhichIsA("ParticleEmitter")
	if steamEmitter then
		state.steam = steamEmitter
		state.rates[steamEmitter] = steamEmitter.Rate
	end
	local flames = fx and fx:FindFirstChild("Flames")
	if flames then
		local flameEmitter = flames:FindFirstChildWhichIsA("ParticleEmitter")
		if flameEmitter then
			state.flames = flameEmitter
			state.rates[flameEmitter] = flameEmitter.Rate
		end
		local glow = flames:FindFirstChildWhichIsA("Light")
		if glow then
			state.glow = glow
			state.glowBrightness = glow.Brightness
		end
		local burnerAudio = flames:FindFirstChild("BurnerAudio")
		state.burnerAudio = if burnerAudio and burnerAudio:IsA("Attachment") then burnerAudio else nil
	end
end

local function createBlisters(state: PotState, contents: Instance, now: number)
	local folder = Instance.new("Folder")
	folder.Name = LOCAL_FOLDER
	folder.Parent = contents
	state.folder = folder
	for _ = 1, BLISTERS.Count do
		local part = Instance.new("Part")
		part.Name = "Blister"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = BLISTERS.Reflectance
		part.Transparency = 1
		part.Size = Vector3.one * 0.05
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = folder
		table.insert(state.blisters, {
			part = part,
			site = CFrame.identity,
			weights = {},
			startAt = now + between(BLISTERS.Delay),
			growSeconds = 1,
			size = 0.2,
			active = false,
		})
	end
end

local function resolve(state: PotState, now: number): boolean
	local contents = state.model:FindFirstChild("Contents")
	local mass = contents and contents:FindFirstChild("FleshMass")
	local offset = mass and mass:GetAttribute("RimOffset")
	if not (contents and mass and mass:IsA("BasePart") and typeof(offset) == "Vector3") then
		state.nextResolveAt = now + SETTINGS.ResolveSeconds
		return false
	end
	local massRest = mass.CFrame
	state.mass = mass
	state.offset = offset
	state.rim = massRest * CFrame.new(-offset)
	state.rimRadius = numberAttribute(mass, "RimRadius", 1.44)
	state.lipRadius = numberAttribute(mass, "LipRadius", state.rimRadius + 0.035)
	state.edgeY = numberAttribute(mass, "EdgeY", 0.05)
	track(state, mass)
	collectMass(state, mass)
	collectEye(state, contents, massRest, now)
	collectBits(state, contents, massRest)
	collectGuts(state, contents)
	collectFx(state)
	createBlisters(state, contents, now)
	state.nextEruptionAt = now + between(ERUPTION.Interval)
	state.resolved = true
	return true
end

local function burst(state: PotState, position: Vector3, spatterCount: number, puffCount: number, soundName: string?)
	local attachment = state.spatter
	if not attachment then
		return
	end
	attachment.WorldPosition = position
	if spatterCount > 0 and state.spatterEmitter then
		state.spatterEmitter:Emit(spatterCount)
	end
	if puffCount > 0 and state.puffEmitter then
		state.puffEmitter:Emit(puffCount)
	end
	if soundName then
		playOnce(soundName, attachment)
	end
end

local function eruptionHeight(state: PotState, now: number): number
	local bone = state.eruptionBone
	if not bone then
		if now >= state.nextEruptionAt then
			state.nextEruptionAt = now + between(ERUPTION.Interval)
			local name = if state.intensity >= ERUPTION.MinIntensity then pick(ERUPTION.Bones) else nil
			local chosen = name and state.byName[name]
			if chosen then
				state.eruptionBone = chosen
				state.eruptionStart = now
				state.eruptionBurst = false
			end
		end
		return 0
	end
	local t = now - state.eruptionStart
	if t < ERUPTION.RiseSeconds then
		local u = t / ERUPTION.RiseSeconds
		return ERUPTION.Height * u * u + 0.015 * u * math.sin(now * 45)
	end
	local u = (t - ERUPTION.RiseSeconds) / ERUPTION.FallSeconds
	if u >= 1 then
		state.eruptionBone = nil
		return 0
	end
	return ERUPTION.Height * (1 - u) - ERUPTION.Undershoot * math.sin(math.pi * u)
end

local function updateBones(state: PotState, now: number, motion: number): number
	local heave = MASS.HeaveAmplitude * math.sin(now / MASS.HeaveSeconds * TAU)
	local squirmTime = now / MASS.SquirmSeconds * TAU
	local lipTime = now / MASS.LipSeconds * TAU
	local erupt = eruptionHeight(state, now)
	local lateral = MASS.SquirmAmplitude * motion
	for _, entry in state.bones do
		local roll = 0.5 + 0.5 * math.sin(now * entry.speed + entry.phase)
		local offset = Vector3.new(
			lateral * math.sin(squirmTime + entry.seed),
			(heave + MASS.BoilAmplitude * roll * roll) * entry.scale * motion,
			lateral * math.cos(squirmTime * 0.8 + entry.seed)
		)
		if entry.ring == "Lip" then
			local sag = MASS.LipAmplitude * motion * (0.5 + 0.5 * math.sin(lipTime + entry.seed))
			offset += entry.radial * sag * 0.6 - Vector3.new(0, sag, 0)
		end
		if entry == state.eruptionBone then
			offset += Vector3.new(0, erupt, 0)
		end
		entry.offset = offset
		entry.bone.Transform = CFrame.new(offset)
	end
	return erupt
end

local function updateEruptionBurst(state: PotState, massNow: CFrame, now: number)
	local bone = state.eruptionBone
	if not bone or state.eruptionBurst or now - state.eruptionStart < ERUPTION.RiseSeconds then
		return
	end
	state.eruptionBurst = true
	local position = massNow:PointToWorldSpace(bone.rest + bone.offset) + massNow.UpVector * 0.15
	burst(state, position, ERUPTION.Spatter, ERUPTION.Puff, pick(AUDIO.SpurtNames))
end

local function updateFollowers(state: PotState, massNow: CFrame, now: number, motion: number)
	local tilt = math.rad(BITS.TiltDegrees) * motion
	for _, follower in state.followers do
		local disp = displacement(follower.weights)
		local wobble = math.sin(now * follower.speed + follower.phase)
		local bob = BITS.BobAmplitude * motion * math.sin(now * follower.speed * 0.7 + follower.phase * 1.3)
		local pivot = CFrame.new(follower.anchor + disp + Vector3.new(0, bob, 0))
			* CFrame.fromAxisAngle(follower.axis, tilt * wobble)
			* CFrame.new(-follower.anchor)
		local frame = massNow * pivot
		for index, part in follower.parts do
			push(state, part, frame * follower.rests[index])
		end
	end
end

local function chooseEyeSite(state: PotState, eye: EyeState, massNow: CFrame, eyePosition: Vector3)
	local best, bestScore = nil, -math.huge
	for index, site in state.eyeSites do
		local world = massNow * eyeBase(site)
		local toCamera = eyePosition - world.Position
		local score = if toCamera.Magnitude > 1e-3 then world.LookVector:Dot(toCamera.Unit) else 0
		score += rng:NextNumber(0, 0.35)
		if index == eye.siteIndex then
			score -= 0.3
		end
		if score > bestScore then
			best, bestScore = index, score
		end
	end
	if best then
		eye.siteIndex = best
		eye.base = eyeBase(state.eyeSites[best])
		eye.weights = weightsAt(state, eye.base.Position)
		eye.look = nil
	end
end

local function updateEye(state: PotState, massNow: CFrame, cameraPosition: Vector3, now: number, dt: number)
	local eye = state.eye
	if not eye then
		return
	end
	local sink = 0
	if eye.stage == "Up" then
		if now >= eye.nextSinkAt then
			eye.stage = "Sinking"
			eye.stageStart = now
			playOnce(AUDIO.EyeName, eye.ball)
		end
	end
	if eye.stage == "Sinking" then
		local u = (now - eye.stageStart) / EYE.SinkSeconds
		sink = math.min(u, 1) ^ 2
		if u >= 1 then
			eye.stage = "Under"
			eye.stageStart = now
			eye.underSeconds = between(EYE.UnderSeconds)
		end
	elseif eye.stage == "Under" then
		sink = 1
		if now - eye.stageStart >= eye.underSeconds then
			chooseEyeSite(state, eye, massNow, cameraPosition)
			eye.stage = "Rising"
			eye.stageStart = now
		end
	elseif eye.stage == "Rising" then
		local u = math.min((now - eye.stageStart) / EYE.RiseSeconds, 1)
		sink = (1 - u) ^ 2
		if u >= 1 then
			eye.stage = "Up"
			eye.nextSinkAt = now + between(EYE.SinkInterval)
		end
	end

	if now >= eye.nextBlinkAt then
		eye.blinkStart = now
		if not eye.doubleBlink and rng:NextNumber() < EYE.DoubleBlinkChance then
			eye.doubleBlink = true
			eye.nextBlinkAt = now + EYE.BlinkSeconds * 1.6
		else
			eye.doubleBlink = false
			eye.nextBlinkAt = now + between(EYE.BlinkInterval)
		end
	end
	local blinkProgress = (now - eye.blinkStart) / EYE.BlinkSeconds
	local blink = if blinkProgress >= 0 and blinkProgress <= 1 then math.sin(math.pi * blinkProgress) else 0
	local closed = math.max(blink, math.min(sink * 1.5, 1))

	local baseWorld = massNow * CFrame.new(displacement(eye.weights)) * eye.base * CFrame.new(0, 0, EYE.SinkDepth * sink)
	local position = baseWorld.Position
	local rest = baseWorld.LookVector
	local desired = rest
	local toCamera = cameraPosition - position
	if toCamera.Magnitude > 1e-3 then
		desired = toCamera.Unit
		local cone = math.rad(EYE.ConeDegrees)
		local angle = math.acos(math.clamp(rest:Dot(desired), -1, 1))
		if angle > cone then
			local axis = rest:Cross(desired)
			desired = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, cone):VectorToWorldSpace(rest) else rest
		end
	end
	if now >= eye.nextSaccadeAt then
		eye.nextSaccadeAt = now + between(EYE.SaccadeInterval)
		local spread = math.rad(EYE.SaccadeDegrees)
		eye.saccade = CFrame.Angles(rng:NextNumber(-spread, spread), rng:NextNumber(-spread, spread), 0)
	end
	desired = (CFrame.lookAt(Vector3.zero, desired) * eye.saccade).LookVector
	local current = eye.look or desired
	local blended = current:Lerp(desired, 1 - math.exp(-EYE.Smoothing * dt))
	eye.look = if blended.Magnitude > 1e-3 then blended.Unit else desired
	local look = eye.look :: Vector3
	push(state, eye.ball, CFrame.lookAt(position, position + look) * eye.correction)
	if eye.upper then
		push(state, eye.upper, baseWorld * CFrame.new(0, -EYE.BlinkTravel * closed, 0) * eye.upperRest)
	end
	if eye.lower then
		push(state, eye.lower, baseWorld * CFrame.new(0, EYE.BlinkTravel * 0.35 * closed, 0) * eye.lowerRest)
	end
end

local function gutPoint(state: PotState, gut: GutState, t: number, now: number, motion: number): Vector3
	local e = math.min(t, 1 - t)
	local over = smoothstep(0, 0.14, e)
	local hang = math.sin(math.pi / 2 * math.clamp((e - 0.1) / 0.4, 0, 1))
	local swing = now / GUT.SwaySeconds * TAU + gut.seed
	local theta = gut.startAngle + (gut.endAngle - gut.startAngle) * t + math.rad(GUT.SwayDegrees) * motion * hang * math.sin(swing + t * 2)
	local inner = state.lipRadius - 0.25
	local r = inner + (state.rimRadius + gut.radius + 0.04 - inner) * over
	local y = state.edgeY + 0.1 + gut.radius - gut.depth * hang + GUT.BobAmplitude * motion * hang * math.sin(swing * 1.3)
	return Vector3.new(r * math.cos(theta), y, r * math.sin(theta))
end

local function updateGuts(state: PotState, rimNow: CFrame, now: number, motion: number)
	for _, gut in state.guts do
		local points: { [number]: Vector3 } = {}
		local bulges: { [number]: number } = {}
		for index = 0, gut.segments do
			local t = index / gut.segments
			points[index] = rimNow:PointToWorldSpace(gutPoint(state, gut, t, now, motion))
			local wave = math.sin(TAU * (t * GUT.Waves - now / GUT.PeristalsisSeconds) + gut.seed)
			bulges[index] = 1 + GUT.Bulge * motion * math.max(wave, 0) ^ 3
			local joint = gut.joints[index]
			if joint then
				local d = gut.radius * 2 * bulges[index]
				joint.Size = Vector3.new(d, d, d)
				push(state, joint, CFrame.new(points[index]))
			end
		end
		for index = 1, gut.segments do
			local link = gut.links[index]
			if link then
				local a, b = points[index - 1], points[index]
				local d = gut.radius * (bulges[index - 1] + bulges[index])
				link.Size = Vector3.new(math.max((b - a).Magnitude, 0.01), d, d)
				push(state, link, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end
	end
end

local function updateBlisters(state: PotState, massNow: CFrame, now: number)
	if #state.sites == 0 then
		return
	end
	for _, blister in state.blisters do
		local part = blister.part
		if not blister.active and now >= blister.startAt then
			if state.intensity < BLISTERS.MinIntensity then
				blister.startAt = now + between(BLISTERS.Delay)
			else
				local site = state.sites[rng:NextInteger(1, #state.sites)]
				blister.site = site
				blister.weights = weightsAt(state, site.Position)
				blister.size = between(BLISTERS.Size)
				blister.growSeconds = between(BLISTERS.GrowSeconds)
				blister.startAt = now
				blister.active = true
				part.Color = BLISTERS.Colors[rng:NextInteger(1, #BLISTERS.Colors)]
				part.Transparency = BLISTERS.Transparency
			end
		end
		if blister.active then
			local u = (now - blister.startAt) / blister.growSeconds
			local frame = massNow * CFrame.new(displacement(blister.weights)) * blister.site
			if u >= 1 then
				blister.active = false
				part.Transparency = 1
				blister.startAt = now + between(BLISTERS.Delay)
				local sound = if rng:NextNumber() < BLISTERS.PopChance then pick(AUDIO.PopNames) else nil
				burst(state, frame.Position + frame.UpVector * blister.size * 0.2, BLISTERS.Spatter, 0, sound)
			else
				local grow = 1 - (1 - u) ^ 2
				local tremble = 1 + 0.07 * u ^ 4 * math.sin(now * 42 + blister.size * 50)
				local d = math.max(blister.size * grow * tremble, 0.02)
				part.Size = Vector3.new(d, d * BLISTERS.Flatten, d)
				push(state, part, frame * CFrame.new(0, d * 0.1, 0))
			end
		end
	end
end

local function updateFx(state: PotState, now: number)
	local intensity = state.intensity
	local flames = state.flames
	if flames then
		flames.Rate = (state.rates[flames] or 0) * intensity
		flames.Enabled = intensity > 0.02
	end
	local steam = state.steam
	if steam then
		steam.Rate = (state.rates[steam] or 0) * (FX.SteamIdle + (1 - FX.SteamIdle) * intensity)
	end
	for _, drip in state.drips do
		drip.Rate = (state.rates[drip] or 0) * (FX.DripIdle + (1 - FX.DripIdle) * intensity)
	end
	local glow = state.glow
	if glow then
		local flicker = 1 + FX.GlowFlicker * math.clamp(math.noise(now * FX.GlowFlickerSpeed, 0.37) * 2, -1, 1)
		glow.Brightness = state.glowBrightness * intensity * flicker
		glow.Enabled = intensity > 0.02
	end
	local heat = state.heat
	if heat then
		heat.Brightness = state.heatBrightness * (FX.HeatIdle + (1 - FX.HeatIdle) * intensity)
	end
end

local function restoreFx(state: PotState)
	for emitter, rate in state.rates do
		emitter.Rate = rate
	end
	if state.flames then
		state.flames.Enabled = true
	end
	if state.glow then
		state.glow.Brightness = state.glowBrightness
		state.glow.Enabled = true
	end
	if state.heat then
		state.heat.Brightness = state.heatBrightness
	end
	if state.spatter then
		state.spatter.CFrame = state.spatterRest
	end
end

local function relax(state: PotState)
	for _, entry in state.bones do
		entry.offset = Vector3.zero
		entry.bone.Transform = CFrame.identity
	end
	if #state.restParts > 0 then
		Workspace:BulkMoveTo(state.restParts, state.restCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for part, size in state.restSizes do
		part.Size = size
	end
	for _, blister in state.blisters do
		blister.active = false
		blister.part.Transparency = 1
	end
	state.eruptionBone = nil
	state.active = false
end

local function updatePot(state: PotState, cameraPosition: Vector3, now: number, dt: number)
	local target = if state.model:GetAttribute(SETTINGS.BoilingAttribute) == false then 0 else 1
	state.intensity = approach(state.intensity, target, dt / SETTINGS.EaseSeconds)
	if not state.resolved and (now < state.nextResolveAt or not resolve(state, now)) then
		return
	end
	updateFx(state, now)
	local mass = state.mass
	local distance = (state.rim.Position - cameraPosition).Magnitude
	if not mass or not mass:IsDescendantOf(Workspace) or distance > SETTINGS.Radius then
		if state.active then
			relax(state)
		end
		updateAudio(state, false, dt)
		return
	end
	state.active = true
	local motion = MASS.IdleScale + (1 - MASS.IdleScale) * state.intensity
	local swirl = math.rad(MASS.SwirlDegrees) * motion * math.sin(now / MASS.SwirlSeconds * TAU)
	local rimNow = state.rim * CFrame.Angles(0, swirl, 0)
	local massNow = rimNow * CFrame.new(state.offset)
	table.clear(state.moveParts)
	table.clear(state.moveCFrames)
	push(state, mass, massNow)
	updateBones(state, now, motion)
	updateEruptionBurst(state, massNow, now)
	updateFollowers(state, massNow, now, motion)
	updateEye(state, massNow, cameraPosition, now, dt)
	updateGuts(state, rimNow, now, motion)
	updateBlisters(state, massNow, now)
	Workspace:BulkMoveTo(state.moveParts, state.moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	updateAudio(state, distance <= AUDIO.Radius, dt)
end

local function addPot(instance: Instance)
	if pots[instance] or not instance:IsA("Model") then
		return
	end
	pots[instance] = {
		model = instance,
		resolved = false,
		nextResolveAt = 0,
		active = false,
		intensity = if instance:GetAttribute(SETTINGS.BoilingAttribute) == false then 0 else 1,
		mass = nil,
		rim = CFrame.identity,
		offset = Vector3.zero,
		rimRadius = 0,
		lipRadius = 0,
		edgeY = 0,
		bones = {},
		byName = {},
		sites = {},
		eyeSites = {},
		followers = {},
		eye = nil,
		guts = {},
		blisters = {},
		folder = nil,
		spatter = nil,
		spatterRest = CFrame.identity,
		spatterEmitter = nil,
		puffEmitter = nil,
		boilAudio = nil,
		burnerAudio = nil,
		steam = nil,
		flames = nil,
		glow = nil,
		glowBrightness = 0,
		heat = nil,
		heatBrightness = 0,
		drips = {},
		rates = {},
		loops = {},
		restParts = {},
		restCFrames = {},
		restSizes = {},
		moveParts = {},
		moveCFrames = {},
		eruptionBone = nil,
		eruptionStart = 0,
		eruptionBurst = false,
		nextEruptionAt = 0,
	}
end

local function cleanupPot(state: PotState)
	if state.resolved then
		relax(state)
		restoreFx(state)
	end
	for _, loop in state.loops do
		loop.sound:Destroy()
	end
	table.clear(state.loops)
	if state.folder then
		state.folder:Destroy()
		state.folder = nil
	end
end

local function removePot(instance: Instance)
	local state = pots[instance]
	if state then
		pots[instance] = nil
		cleanupPot(state)
	end
end

function FleshPotController.start()
	if isStarted then
		return
	end
	isStarted = true
	accumulated = 0
	table.insert(connections, CollectionService:GetInstanceAddedSignal(SETTINGS.Tag):Connect(addPot))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(SETTINGS.Tag):Connect(removePot))
	for _, instance in CollectionService:GetTagged(SETTINGS.Tag) do
		addPot(instance)
	end
	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		accumulated += dt
		if accumulated < 1 / SETTINGS.UpdateRate then
			return
		end
		local step = accumulated
		accumulated = 0
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local cameraPosition = camera.CFrame.Position
		local now = os.clock()
		for _, state in pots do
			updatePot(state, cameraPosition, now, step)
		end
	end))
end

function FleshPotController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, state in pots do
		cleanupPot(state)
	end
	table.clear(pots)
end

return FleshPotController
