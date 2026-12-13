local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local Noise = require(Shared:WaitForChild("Modules"):WaitForChild("Noise"))
local HammerHit = require(Shared:WaitForChild("Modules"):WaitForChild("HammerHit"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Client"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))

local HammerController = {}

local SETTINGS = Config.Hammer
local SWING = SETTINGS.Swing
local GLITCH = SETTINGS.Glitch
local AUDIO = SETTINGS.Audio
local TOGGLE_ACTION = "ToggleStaticHammer"
local SWING_ACTION = "SwingStaticHammer"
local RENDER_BIND = "StaticHammerView"
local RAGDOLL_ATTRIBUTE = "Ragdolled"
local STATE_EQUIPPING = "Equipping"
local STATE_HELD = "Held"
local IMPACT_SURFACE = 0
local IMPACT_CRACK = 1
local IMPACT_QUEST = 3
local MAX_STEP = 0.1
local SHAKE_RANGE = 40
local DEFAULT_GRIP = CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)
local POSE_ORDER = { "Hold", "Windup", "Strike" }
local SHOULDER_NAME = "RightShoulder"
local PREDICT_SECONDS = 0.6

type Visual = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	ghosts: { [BasePart]: number },
	textures: { Texture },
	grip: CFrame,
	center: Vector3,
	light: PointLight?,
	hum: Sound?,
	burstUntil: number,
	burstOffset: Vector3,
	burstHidden: boolean,
	nextStaticAt: number,
	seed: number,
	fade: number,
}

type JointInfo = {
	joint: Instance,
	base: CFrame,
	written: CFrame?,
}

type Rig = {
	player: Player,
	character: Model,
	isLocal: boolean,
	visual: Visual?,
	weight: number,
	swingStart: number?,
	lastServerSwing: number?,
	joints: { [string]: JointInfo },
	dirty: boolean,
	connections: { RBXScriptConnection },
}

type Pickup = {
	model: Model,
	visual: Visual,
	spawnStart: number?,
	from: Vector3?,
	source: Instance?,
	surgeDone: boolean,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local rigs: { [Model]: Rig } = {}
local pickups: { [Instance]: Pickup } = {}
local poses: { [string]: { [string]: CFrame } } = {}
local poseJoints: { string } = {}
local toggleBound = false
local swingBound = false
local renderBound = false
local lastToggle = 0
local lastSwing = 0
local predictedUntil = 0
local warned: { [string]: boolean } = {}
local rng = Random.new()

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn(message)
end

local function toVector(values: { number }): Vector3
	return Vector3.new(values[1] or 0, values[2] or 0, values[3] or 0)
end

local function toAngles(values: { number }): CFrame
	return CFrame.Angles(math.rad(values[1] or 0), math.rad(values[2] or 0), math.rad(values[3] or 0))
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function easeOut(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

local function easeIn(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t
end

local function buildPoses()
	table.clear(poses)
	table.clear(poseJoints)
	for _, name in POSE_ORDER do
		local pose: { [string]: CFrame } = {}
		for joint, angles in (SETTINGS.Pose :: any)[name] do
			pose[joint] = toAngles(angles)
		end
		poses[name] = pose
	end
	for joint in poses.Hold do
		table.insert(poseJoints, joint)
	end
end

local function findSound(name: string): Sound?
	local template = SoundService:FindFirstChild(name)
	if template and template:IsA("Sound") then
		return template
	end
	warnOnce("sound:" .. name, ("HammerController found no Sound named %s in SoundService"):format(name))
	return nil
end

local function playSound(name: string, parent: Instance, volumeScale: number?, speedScale: number?): Sound?
	local template = findSound(name)
	if not template then
		return nil
	end
	local sound = template:Clone()
	sound.Volume = template.Volume * (volumeScale or 1)
	sound.PlaybackSpeed = template.PlaybackSpeed * rng:NextNumber(AUDIO.SpeedRange[1], AUDIO.SpeedRange[2]) * (speedScale or 1)
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, AUDIO.Lifetime)
	return sound
end

local function pointAt(position: Vector3, lifetime: number): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = "HammerEffect"
	attachment.WorldPosition = position
	attachment.Parent = Workspace.Terrain
	Debris:AddItem(attachment, lifetime)
	return attachment
end

local function findAsset(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local items = if assets then assets:FindFirstChild("Items") else nil
	local found = if items then items:FindFirstChild(SETTINGS.ItemName) else nil
	return found or ReplicatedStorage:FindFirstChild(SETTINGS.ItemName, true)
end

local function fallbackModel(): Model
	local model = Instance.new("Model")
	model.Name = SETTINGS.ItemName
	local handle = Instance.new("Part")
	handle.Name = SETTINGS.BodyName
	handle.Size = Vector3.new(0.22, 1.9, 0.22)
	handle.Color = Color3.fromRGB(28, 28, 34)
	handle.Material = Enum.Material.SmoothPlastic
	handle.Parent = model
	local head = Instance.new("Part")
	head.Name = "HeadBlock"
	head.Size = Vector3.new(0.3, 0.34, 0.9)
	head.Color = Color3.fromRGB(40, 42, 52)
	head.Material = Enum.Material.Metal
	head.CFrame = handle.CFrame * CFrame.new(0, 0.85, -0.1)
	head.Parent = model
	local grip = Instance.new("Attachment")
	grip.Name = SETTINGS.GripName
	grip.Position = Vector3.new(0, -0.45, 0)
	grip.Parent = handle
	local face = Instance.new("Attachment")
	face.Name = SETTINGS.HeadName
	face.Position = Vector3.new(0, 0.85, -0.5)
	face.Parent = handle
	model.PrimaryPart = handle
	return model
end

local function newVisual(): Visual
	local source = findAsset()
	local model: Model
	if source and source:IsA("Model") then
		model = source:Clone()
	else
		warnOnce("asset", "HammerController: ReplicatedStorage.Assets.Items." .. SETTINGS.ItemName .. " not found, using a plain hammer")
		model = fallbackModel()
	end
	model.Name = SETTINGS.ItemName .. "View"
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") or descendant:IsA("Sound") or descendant:IsA("Light") then
			descendant:Destroy()
		end
	end
	local pivot = model:GetPivot()
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local ghosts: { [BasePart]: number } = {}
	local textures: { Texture } = {}
	local ghostNames: { [string]: number } = {}
	for index, name in SETTINGS.GhostNames do
		ghostNames[name] = if index % 2 == 1 then 1 else -1
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.CastShadow = false
			descendant.Massless = true
			table.insert(parts, descendant)
			table.insert(offsets, pivot:ToObjectSpace(descendant.CFrame))
			local side = ghostNames[descendant.Name]
			if side then
				ghosts[descendant] = side
			end
		elseif descendant:IsA("Texture") and descendant.Name == SETTINGS.StaticName then
			table.insert(textures, descendant)
		end
	end
	local boxCFrame = model:GetBoundingBox()
	local center = pivot:PointToObjectSpace(boxCFrame.Position)
	local gripAttachment = model:FindFirstChild(SETTINGS.GripName, true)
	local grip = if gripAttachment and gripAttachment:IsA("Attachment") then pivot:ToObjectSpace(gripAttachment.WorldCFrame) else CFrame.identity
	local headAttachment = model:FindFirstChild(SETTINGS.HeadName, true)
	local lightParent: Instance = if headAttachment and headAttachment:IsA("Attachment") then headAttachment else (model.PrimaryPart or parts[1] or model)
	local light = Instance.new("PointLight")
	light.Name = "StaticGlow"
	light.Color = SETTINGS.Light.Color
	light.Brightness = SETTINGS.Light.Brightness
	light.Range = SETTINGS.Light.Range
	light.Shadows = false
	light.Parent = lightParent
	model.Parent = Workspace.CurrentCamera or Workspace
	return {
		model = model,
		parts = parts,
		offsets = offsets,
		ghosts = ghosts,
		textures = textures,
		grip = grip,
		center = center,
		light = light,
		hum = nil,
		burstUntil = 0,
		burstOffset = Vector3.zero,
		burstHidden = false,
		nextStaticAt = 0,
		seed = rng:NextNumber(0, 100),
		fade = 0,
	}
end

local function destroyVisual(visual: Visual?)
	if visual then
		visual.model:Destroy()
	end
end

local function placeVisual(visual: Visual, pivot: CFrame, transparency: number, now: number, dt: number)
	if now >= visual.burstUntil then
		visual.burstHidden = false
		if rng:NextNumber() < GLITCH.BurstChancePerSecond * dt then
			visual.burstUntil = now + rng:NextNumber(GLITCH.BurstSeconds[1], GLITCH.BurstSeconds[2])
			visual.burstOffset = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 0.4), 0) * GLITCH.BurstOffset
			visual.burstHidden = rng:NextNumber() < GLITCH.HideChance
		end
	end
	local bursting = now < visual.burstUntil
	local root = if bursting then pivot * CFrame.new(visual.burstOffset) else pivot
	local spread = if bursting then GLITCH.BurstGhostOffset else GLITCH.GhostOffset
	local camera = Workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else pivot.RightVector
	local cframes: { CFrame } = table.create(#visual.parts)
	for index, part in visual.parts do
		local cframe = root * visual.offsets[index]
		local side = visual.ghosts[part]
		if side then
			local jitter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * GLITCH.GhostJitter
			cframe = cframe + right * (spread * side) + jitter
			part.LocalTransparencyModifier = math.max(transparency, rng:NextNumber(GLITCH.GhostTransparency[1], GLITCH.GhostTransparency[2]))
		else
			part.LocalTransparencyModifier = if bursting and visual.burstHidden then 1 else transparency
		end
		cframes[index] = cframe
	end
	Workspace:BulkMoveTo(visual.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	if now >= visual.nextStaticAt then
		visual.nextStaticAt = now + 1 / GLITCH.StaticFps
		for _, texture in visual.textures do
			texture.OffsetStudsU = rng:NextNumber(0, texture.StudsPerTileU)
			texture.OffsetStudsV = rng:NextNumber(0, texture.StudsPerTileV)
		end
	end
	local light = visual.light
	if light then
		local flicker = 1 - SETTINGS.Light.Flicker * (0.5 + 0.5 * math.noise(now * SETTINGS.Light.FlickerSpeed, visual.seed))
		light.Brightness = SETTINGS.Light.Brightness * flicker * (1 - transparency) * (if bursting then 0.4 else 1)
		light.Enabled = transparency < 0.98
	end
end

local function isHeldState(state: any): boolean
	return state == STATE_EQUIPPING or state == STATE_HELD
end

local function localCharacter(): Model?
	return Players.LocalPlayer.Character
end

function HammerController.owns(): boolean
	return Players.LocalPlayer:GetAttribute(SETTINGS.OwnerAttribute) == true
end

function HammerController.isHeld(): boolean
	local character = localCharacter()
	return character ~= nil and isHeldState(character:GetAttribute(SETTINGS.StateAttribute))
end

local function canAct(): Model?
	if not FirstPersonCameraController.isEnabled() then
		return nil
	end
	local character = localCharacter()
	if not character or not character.Parent then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute(RAGDOLL_ATTRIBUTE) then
		return nil
	end
	return character
end

function HammerController.toggle(): boolean
	local now = os.clock()
	if now - lastToggle < SETTINGS.ToggleCooldown or not HammerController.owns() then
		return false
	end
	local character = canAct()
	if not character then
		return false
	end
	lastToggle = now
	Blink.HammerToggle.Fire(not isHeldState(character:GetAttribute(SETTINGS.StateAttribute)))
	return true
end

local function levelModel(): Instance?
	local folder = Workspace:FindFirstChild(Config.Maps.WorkspaceName)
	local levelName = Workspace:GetAttribute(Config.Maps.LevelAttribute)
	local settings = if type(levelName) == "string" then (Config.Maps.Levels :: any)[levelName] else nil
	return if folder and settings then folder:FindFirstChild(settings.ModelName) else nil
end

local function shake(degrees: number)
	FirstPersonCameraController.shake(degrees, SWING.Shake.Seconds)
end

local function burst(position: Vector3, normal: Vector3, color: Color3, count: number, size: number, speed: number, texture: string?)
	local attachment = pointAt(position + normal * 0.1, 2)
	attachment.WorldCFrame = CFrame.lookAt(attachment.WorldPosition, attachment.WorldPosition + normal)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture or "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.3, 0.8)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Acceleration = Vector3.new(0, -Workspace.Gravity * 0.2, 0)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(count)
end

local function flash(position: Vector3, color: Color3, brightness: number, seconds: number)
	local attachment = pointAt(position, seconds + 0.1)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = 14
	light.Parent = attachment
	task.spawn(function()
		local start = os.clock()
		while light.Parent and os.clock() - start < seconds do
			light.Brightness = brightness * (1 - (os.clock() - start) / seconds) * rng:NextNumber(0.6, 1)
			task.wait()
		end
	end)
end

local function playImpact(position: Vector3, normal: Vector3, kind: number, own: boolean)
	local anchor = pointAt(position, AUDIO.Lifetime)
	local volume = if own then 1 else AUDIO.RemoteVolumeScale
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - position).Magnitude else math.huge
	local nearby = math.clamp(1 - distance / SHAKE_RANGE, 0, 1)
	if kind == IMPACT_SURFACE then
		playSound(AUDIO.HitName, anchor, volume)
		burst(position, normal, Color3.fromRGB(60, 20, 22), 8, 0.18, 6, "rbxasset://textures/particles/smoke_main.dds")
		if own then
			shake(SWING.Shake.Hit)
		end
		return
	end
	local shakeScale = if own then 1 else nearby * 0.5
	playSound(AUDIO.SparkName, anchor, volume)
	burst(position, normal, SETTINGS.Tv.SparkColor, 18, 0.14, 14)
	flash(position, Color3.fromRGB(200, 220, 255), 4, 0.18)
	if kind == IMPACT_CRACK then
		playSound(AUDIO.CrackName, anchor, volume)
		if shakeScale > 0 then
			shake(SWING.Shake.Crack * shakeScale)
		end
		return
	end
	playSound(AUDIO.ShatterName, anchor, volume)
	playSound(AUDIO.StaticName, anchor, volume)
	burst(position, normal, SETTINGS.Tv.ShardColor, 26, 0.22, 12, "rbxasset://textures/particles/sparkles_main.dds")
	flash(position, Color3.fromRGB(255, 255, 255), 7, 0.3)
	if shakeScale > 0 then
		shake(SWING.Shake.Break * shakeScale)
	end
	if kind == IMPACT_QUEST then
		playSound(AUDIO.QuestBreakName, anchor, 1)
		playSound(AUDIO.StingName, anchor, 0.8)
	end
end

local function predictHit(look: Vector3)
	local character = localCharacter()
	local head = if character then character:FindFirstChild("Head") else nil
	if not character or not head or not head:IsA("BasePart") or not HammerController.isHeld() then
		return
	end
	local model = levelModel()
	local hit = if model then HammerHit.cast(model, head.Position, look) else nil
	if not hit then
		return
	end
	Noise.pushLocal(SWING.Noise)
	predictedUntil = os.clock() + PREDICT_SECONDS
	playImpact(hit.position, hit.normal, IMPACT_SURFACE, true)
end

local function swing(): boolean
	local now = os.clock()
	if now - lastSwing < SWING.Cooldown then
		return false
	end
	local character = canAct()
	if not character or character:GetAttribute(SETTINGS.StateAttribute) ~= STATE_HELD then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	lastSwing = now
	local rig = rigs[character]
	if rig then
		rig.swingStart = now
	end
	local look = camera.CFrame.LookVector
	Blink.HammerSwing.Fire(look)
	Noise.pushLocal(SWING.SwingNoise)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		task.delay(SWING.WindupSeconds * 0.7, function()
			playSound(AUDIO.SwingName, root, 1)
		end)
	end
	shake(SWING.Shake.Swing)
	task.delay(SWING.WindupSeconds + SWING.StrikeSeconds * SWING.HitFraction, function()
		local current = Workspace.CurrentCamera
		predictHit(if current then current.CFrame.LookVector else look)
	end)
	return true
end

local function onSwingAction(_actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	return if swing() then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local function onToggleAction(_actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	return if HammerController.toggle() then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local function setSwingBound(bound: boolean)
	if swingBound == bound then
		return
	end
	swingBound = bound
	if bound then
		ContextActionService:BindAction(SWING_ACTION, onSwingAction, true, table.unpack(SETTINGS.SwingKeys))
		ContextActionService:SetTitle(SWING_ACTION, SETTINGS.SwingTouchButtonTitle)
	else
		ContextActionService:UnbindAction(SWING_ACTION)
	end
end

local function setToggleBound(bound: boolean)
	if toggleBound == bound then
		return
	end
	toggleBound = bound
	if bound then
		ContextActionService:BindAction(TOGGLE_ACTION, onToggleAction, true, table.unpack(SETTINGS.ToggleKeys))
		ContextActionService:SetTitle(TOGGLE_ACTION, SETTINGS.TouchButtonTitle)
	else
		ContextActionService:UnbindAction(TOGGLE_ACTION)
	end
end

local function refreshBindings()
	setToggleBound(isStarted and HammerController.owns())
	local character = localCharacter()
	setSwingBound(isStarted and character ~= nil and isHeldState(character:GetAttribute(SETTINGS.StateAttribute)))
end

local function isJoint(instance: Instance): boolean
	return instance:IsA("AnimationConstraint") or instance:IsA("Motor6D")
end

local function collectJoints(rig: Rig)
	local wanted: { [string]: boolean } = {}
	for _, name in poseJoints do
		wanted[name] = true
	end
	local joints: { [string]: JointInfo } = {}
	for _, descendant in rig.character:GetDescendants() do
		if wanted[descendant.Name] and isJoint(descendant) and not joints[descendant.Name] then
			local existing = rig.joints[descendant.Name]
			joints[descendant.Name] = if existing and existing.joint == descendant
				then existing
				else { joint = descendant, base = CFrame.identity, written = nil }
		end
	end
	rig.joints = joints
	rig.dirty = false
end

local function restoreJoints(rig: Rig)
	for _, info in rig.joints do
		local joint = info.joint :: any
		if info.written and info.joint.Parent and joint.Transform == info.written then
			joint.Transform = info.base
		end
		info.written = nil
	end
end

local function lerpPose(from: { [string]: CFrame }, to: { [string]: CFrame }, alpha: number): { [string]: CFrame }
	local result: { [string]: CFrame } = {}
	for name, cframe in from do
		result[name] = cframe:Lerp(to[name] or cframe, alpha)
	end
	return result
end

local function currentPose(rig: Rig, now: number): { [string]: CFrame }
	local start = rig.swingStart
	if not start then
		return poses.Hold
	end
	local t = now - start
	local windup = SWING.WindupSeconds
	local strike = windup + SWING.StrikeSeconds
	local hold = strike + SWING.HoldSeconds
	local recover = hold + SWING.RecoverSeconds
	if t < 0 then
		return poses.Hold
	elseif t < windup then
		return lerpPose(poses.Hold, poses.Windup, easeOut(t / windup))
	elseif t < strike then
		return lerpPose(poses.Windup, poses.Strike, easeIn((t - windup) / SWING.StrikeSeconds))
	elseif t < hold then
		return poses.Strike
	elseif t < recover then
		return lerpPose(poses.Strike, poses.Hold, smooth((t - hold) / SWING.RecoverSeconds))
	end
	rig.swingStart = nil
	return poses.Hold
end

local function cameraPitch(): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	local settings = SETTINGS.Local
	local pitch = math.deg(math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)))
	return math.clamp(pitch, settings.PitchMinDegrees, settings.PitchMaxDegrees)
end

local function poseRig(rig: Rig, now: number)
	if rig.dirty then
		collectJoints(rig)
	end
	local weight = smooth(rig.weight)
	local pose = currentPose(rig, now)
	local firstPerson = rig.isLocal and FirstPersonCameraController.isEnabled()
	local settings = SETTINGS.Local
	local pitch = if firstPerson then cameraPitch() * settings.PitchFollow else 0
	local sway = if firstPerson then math.sin(now * settings.SwaySpeed) * settings.SwayDegrees else 0
	local offset = if firstPerson then CFrame.new(toVector(settings.ArmOffset)) else CFrame.identity
	for name, info in rig.joints do
		local target = pose[name]
		if not target then
			continue
		end
		local joint = info.joint :: any
		local current: CFrame = joint.Transform
		local base = if info.written and current == info.written then info.base else current
		info.base = base
		if name == SHOULDER_NAME then
			target = offset * CFrame.Angles(math.rad(pitch + sway), 0, 0) * target
		end
		joint.Transform = base:Lerp(target, weight)
		info.written = joint.Transform
	end
end

local function handFrame(character: Model): CFrame?
	local hand = character:FindFirstChild(SETTINGS.HandName)
	if not hand or not hand:IsA("BasePart") then
		return nil
	end
	local attachment = hand:FindFirstChild(SETTINGS.GripAttachmentName)
	local grip = if attachment and attachment:IsA("Attachment") then attachment.CFrame else DEFAULT_GRIP
	return hand.CFrame * grip
end

local function removeRigVisual(rig: Rig)
	destroyVisual(rig.visual)
	rig.visual = nil
end

local function inRange(rig: Rig, camera: Camera?): boolean
	if rig.isLocal then
		return true
	end
	local root = rig.character:FindFirstChild("HumanoidRootPart")
	if not camera or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - camera.CFrame.Position).Magnitude <= SETTINGS.Radius
end

local function stepRigs(dt: number)
	dt = math.min(dt, MAX_STEP)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	for character, rig in rigs do
		if not character.Parent then
			continue
		end
		local state = character:GetAttribute(SETTINGS.StateAttribute)
		local held = isHeldState(state) and inRange(rig, camera)
		local rate = if held then dt / math.max(SETTINGS.EquipSeconds, 0.01) else dt / math.max(SETTINGS.UnequipSeconds, 0.01)
		rig.weight = math.clamp(rig.weight + (if held then rate else -rate), 0, 1)
		if rig.weight <= 0 and not held then
			if rig.visual then
				removeRigVisual(rig)
				restoreJoints(rig)
			end
			rig.swingStart = nil
			continue
		end
		if not rig.visual then
			rig.visual = newVisual()
		end
		poseRig(rig, now)
	end
end

local function hoverFrame(pickup: Pickup, now: number): CFrame
	local settings = SETTINGS.Pickup
	local part = pickup.model.PrimaryPart
	local center = if part then part.Position else pickup.model:GetPivot().Position
	local bob = math.sin(now / settings.BobSeconds * math.pi * 2) * settings.BobAmplitude
	local spin = math.rad(now * settings.SpinDegreesPerSecond)
	return CFrame.new(center + Vector3.yAxis * bob) * CFrame.Angles(0, spin, 0) * CFrame.Angles(0, 0, math.rad(settings.TiltDegrees))
end

local function surge(source: Instance?, value: number)
	if source and source.Parent then
		source:SetAttribute(Config.SignalMaze.Screens.SurgeAttribute, if value > 0.01 then value else nil)
	end
end

local function render(dt: number)
	dt = math.min(dt, MAX_STEP)
	local now = os.clock()
	local caught = Players.LocalPlayer:GetAttribute(Config.Monsters.CaughtAttribute) == true
	for character, rig in rigs do
		local visual = rig.visual
		if not visual then
			continue
		end
		local frame = if character.Parent then handFrame(character) else nil
		if not frame then
			placeVisual(visual, CFrame.new(0, -1e4, 0), 1, now, dt)
			continue
		end
		local grip = SETTINGS.Grip
		local pivot = frame * CFrame.new(toVector(grip.Position)) * toAngles(grip.RotationDegrees) * visual.grip:Inverse()
		local transparency = if caught and rig.isLocal then 1 else 1 - math.clamp(rig.weight * 2.5, 0, 1)
		placeVisual(visual, pivot, transparency, now, dt)
	end
	local serverNow = Workspace:GetServerTimeNow()
	for _, pickup in pickups do
		local visual = pickup.visual
		local target = hoverFrame(pickup, now)
		local start = pickup.spawnStart
		local from = pickup.from
		if start and from then
			local t = (serverNow - start) / SETTINGS.Pickup.FlySeconds
			if t < 1 then
				local eased = easeOut(t)
				local position = from:Lerp(target.Position, eased) + Vector3.yAxis * math.sin(eased * math.pi) * 1.2
				target = CFrame.new(position) * target.Rotation * CFrame.Angles(0, 0, math.rad((1 - eased) * 540))
				surge(pickup.source, 1 - t)
			elseif not pickup.surgeDone then
				pickup.surgeDone = true
				surge(pickup.source, 0)
			end
		end
		placeVisual(visual, target * CFrame.new(-visual.center), 0, now, dt)
	end
end

local function bindRender()
	if renderBound then
		return
	end
	renderBound = true
	RunService:BindToRenderStep(RENDER_BIND, Enum.RenderPriority.Last.Value, render)
end

local function unbindRender()
	if not renderBound then
		return
	end
	renderBound = false
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND)
	end)
end

local function removeRig(character: Model)
	local rig = rigs[character]
	if not rig then
		return
	end
	rigs[character] = nil
	for _, connection in rig.connections do
		connection:Disconnect()
	end
	removeRigVisual(rig)
	restoreJoints(rig)
	if rig.isLocal then
		task.defer(refreshBindings)
	end
end

local function addRig(player: Player, character: Model)
	if rigs[character] then
		return
	end
	local rig: Rig = {
		player = player,
		character = character,
		isLocal = player == Players.LocalPlayer,
		visual = nil,
		weight = 0,
		swingStart = nil,
		lastServerSwing = nil,
		joints = {},
		dirty = true,
		connections = {},
	}
	rigs[character] = rig
	table.insert(rig.connections, character.DescendantAdded:Connect(function(descendant)
		if isJoint(descendant) then
			rig.dirty = true
		end
	end))
	table.insert(rig.connections, character.DescendantRemoving:Connect(function(descendant)
		if isJoint(descendant) then
			rig.dirty = true
		end
	end))
	table.insert(rig.connections, character:GetAttributeChangedSignal(SETTINGS.SwingAttribute):Connect(function()
		local value = character:GetAttribute(SETTINGS.SwingAttribute)
		if type(value) ~= "number" or value == rig.lastServerSwing then
			return
		end
		rig.lastServerSwing = value
		if rig.isLocal then
			return
		end
		local elapsed = math.max(Workspace:GetServerTimeNow() - value, 0)
		rig.swingStart = os.clock() - elapsed
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			task.delay(math.max(SWING.WindupSeconds * 0.7 - elapsed, 0), function()
				playSound(AUDIO.SwingName, root, AUDIO.RemoteVolumeScale)
			end)
		end
	end))
	if rig.isLocal then
		table.insert(rig.connections, character:GetAttributeChangedSignal(SETTINGS.StateAttribute):Connect(refreshBindings))
	end
	table.insert(rig.connections, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(Workspace) then
			removeRig(character)
		end
	end))
	if rig.isLocal then
		refreshBindings()
	end
end

local function trackPlayer(player: Player)
	if playerConnections[player] then
		return
	end
	playerConnections[player] = {
		player.CharacterAdded:Connect(function(character)
			addRig(player, character)
		end),
		player.CharacterRemoving:Connect(removeRig),
	}
	if player.Character then
		addRig(player, player.Character)
	end
end

local function untrackPlayer(player: Player)
	local list = playerConnections[player]
	if list then
		playerConnections[player] = nil
		for _, connection in list do
			connection:Disconnect()
		end
	end
	if player.Character then
		removeRig(player.Character)
	end
end

local function startHum(visual: Visual)
	local template = findSound(AUDIO.HumName)
	local body = visual.model:FindFirstChild(SETTINGS.BodyName, true) or visual.parts[1]
	if not template or not body then
		return
	end
	local settings = SETTINGS.Pickup
	local sound = template:Clone()
	sound.Name = "StaticHammerHum"
	sound.Looped = true
	sound.Volume = template.Volume * settings.HumVolumeScale
	sound.PlaybackSpeed = template.PlaybackSpeed * settings.HumSpeed
	sound.RollOffMaxDistance = settings.HumMaxDistance
	sound.Parent = body
	sound:Play()
	visual.hum = sound
end

local function addPickup(instance: Instance)
	if pickups[instance] or not instance:IsA("Model") then
		return
	end
	local visual = newVisual()
	local pickup: Pickup = {
		model = instance,
		visual = visual,
		spawnStart = nil,
		from = nil,
		source = nil,
		surgeDone = false,
	}
	local spawnedAt = instance:GetAttribute(SETTINGS.SpawnedAtAttribute)
	local reference = instance:FindFirstChild(SETTINGS.PickupSourceName)
	local source = if reference and reference:IsA("ObjectValue") then reference.Value else nil
	if type(spawnedAt) == "number" and Workspace:GetServerTimeNow() - spawnedAt < SETTINGS.Pickup.FlySeconds and source then
		local glass = source:FindFirstChild(Config.SignalMaze.Screens.GlassName)
		if glass and glass:IsA("BasePart") then
			pickup.spawnStart = spawnedAt
			pickup.from = glass.Position
			pickup.source = source
			playSound(AUDIO.PickupName, glass, 1.2)
		end
	end
	pickups[instance] = pickup
	startHum(visual)
end

local function removePickup(instance: Instance)
	local pickup = pickups[instance]
	if not pickup then
		return
	end
	pickups[instance] = nil
	surge(pickup.source, 0)
	local body = pickup.visual.parts[1]
	if body then
		local anchor = pointAt(body.Position, AUDIO.Lifetime)
		playSound(AUDIO.PickupName, anchor, 0.8, 1.3)
	end
	destroyVisual(pickup.visual)
end

local function onImpact(data: { userId: number, position: Vector3, normal: Vector3, kind: number })
	local own = data.userId == Players.LocalPlayer.UserId
	if own and data.kind == IMPACT_SURFACE and os.clock() < predictedUntil then
		return
	end
	if own then
		Noise.pushLocal(SWING.Noise)
	end
	playImpact(data.position, data.normal, data.kind, own)
end

function HammerController.start()
	if isStarted then
		return
	end
	isStarted = true
	buildPoses()
	bindRender()
	local player = Players.LocalPlayer
	table.insert(connections, RunService.PreSimulation:Connect(stepRigs))
	table.insert(connections, player:GetAttributeChangedSignal(SETTINGS.OwnerAttribute):Connect(refreshBindings))
	table.insert(connections, Players.PlayerAdded:Connect(trackPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(untrackPlayer))
	for _, other in Players:GetPlayers() do
		trackPlayer(other)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(SETTINGS.PickupTag):Connect(addPickup))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(SETTINGS.PickupTag):Connect(removePickup))
	for _, instance in CollectionService:GetTagged(SETTINGS.PickupTag) do
		addPickup(instance)
	end
	table.insert(connections, (Blink.HammerImpact.On(onImpact) :: any))
	refreshBindings()
end

function HammerController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		if typeof(connection) == "RBXScriptConnection" then
			connection:Disconnect()
		elseif type(connection) == "function" then
			(connection :: any)()
		end
	end
	table.clear(connections)
	for player in playerConnections do
		untrackPlayer(player)
	end
	for character in rigs do
		removeRig(character)
	end
	for instance in pickups do
		removePickup(instance)
	end
	setSwingBound(false)
	setToggleBound(false)
	unbindRender()
end

return HammerController
