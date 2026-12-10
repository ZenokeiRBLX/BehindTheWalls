local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Client"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))

local FlashlightController = {}

local EQUIP_ACTION = "ToggleFlashlight"
local LIGHT_ACTION = "ToggleFlashlightLight"
local RENDER_BIND = "FlashlightView"
local RAGDOLL_ATTRIBUTE = "Ragdolled"
local HANDLE_ATTRIBUTE = "FlashlightHandle"
local HOLD_TIME_ATTRIBUTE = "FlashlightHoldTime"
local EQUIP_ID_ATTRIBUTE = "FlashlightEquipId"
local STATE_EQUIPPING = "Equipping"
local STATE_ON = "On"
local STATE_OFF = "Off"
local STATE_UNEQUIPPING = "Unequipping"
local MAX_STEP = 0.1
local MAX_CAST_SKIPS = 6
local SEE_THROUGH = 0.95
local TREMOR_SEED = 41.7
local FLICKER_SEED = 12.3

type Layer = {
	light: SpotLight,
	brightness: number,
}

type View = {
	item: Model?,
	itemParts: { BasePart },
	glowParts: { BasePart },
	lens: Attachment?,
	rig: BasePart,
	layers: { Layer },
	lensLight: PointLight?,
	lensBrightness: number,
	hitPart: BasePart,
	hitLight: PointLight,
	dustPart: BasePart?,
	dust: ParticleEmitter?,
	look: Vector3?,
	anchorOffset: Vector3?,
	lit: boolean,
	shining: boolean,
	level: number,
	near: number,
	raise: number,
	stowing: boolean,
	litToken: number,
	dipUntil: number,
	bobPhase: number,
	clock: number,
	reach: number,
	tuck: number,
	equipQueued: boolean,
	armParts: { BasePart },
	armShown: number,
	settled: boolean,
	settledAt: number,
}

type ArmJoint = {
	target: Instance,
	part0: BasePart,
	original: CFrame,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local characterConnections: { RBXScriptConnection } = {}
local hiddenHandleParts: { BasePart } = {}
local view: View? = nil
local armJoint: ArmJoint? = nil
local offArmJoint: ArmJoint? = nil
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local heldCharacters: { [Model]: { RBXScriptConnection } } = {}
local snapTokens: { [Model]: number } = {}
local lastPress = 0
local lastLightPress = 0
local predictedLit: boolean? = nil
local predictedUntil = 0
local renderBound = false
local lightBound = false
local warned: { [string]: boolean } = {}
local random = Random.new()
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.RespectCanCollide = true

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn(message)
end

local function stateAttribute(): string
	return Config.Flashlight.StateAttribute
end

local function toVector(values: { number }): Vector3
	return Vector3.new(values[1] or 0, values[2] or 0, values[3] or 0)
end

local function toAngles(values: { number }): CFrame
	return CFrame.Angles(math.rad(values[1] or 0), math.rad(values[2] or 0), math.rad(values[3] or 0))
end

local function approach(current: number, target: number, seconds: number, dt: number): number
	if seconds <= 0 then
		return target
	end
	local step = dt / seconds
	if current < target then
		return math.min(current + step, target)
	end
	return math.max(current - step, target)
end

local function easeOut(alpha: number): number
	local inverse = 1 - math.clamp(alpha, 0, 1)
	return 1 - inverse * inverse * inverse
end

local function isHeldState(state: any): boolean
	return state == STATE_EQUIPPING or state == STATE_ON or state == STATE_OFF
end

local function isAssetFolder(instance: Instance): boolean
	if instance.Name ~= Config.Flashlight.AssetFolder then
		return false
	end
	return instance:FindFirstChild(Config.Flashlight.ServerFolder) ~= nil
		or instance:FindFirstChild(Config.Flashlight.ClientFolder) ~= nil
end

local function findAssetFolder(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if assets then
		if isAssetFolder(assets) then
			return assets
		end
		for _, descendant in assets:GetDescendants() do
			if isAssetFolder(descendant) then
				return descendant
			end
		end
	end
	for _, descendant in ReplicatedStorage:GetDescendants() do
		if isAssetFolder(descendant) then
			return descendant
		end
	end
	return nil
end

local function findClientItem(name: string): PVInstance?
	local folder = findAssetFolder()
	local clientFolder = if folder then folder:FindFirstChild(Config.Flashlight.ClientFolder) else nil
	if not clientFolder then
		warnOnce("clientFolder", ("FlashlightController: no %s.%s folder found under ReplicatedStorage"):format(Config.Flashlight.AssetFolder, Config.Flashlight.ClientFolder))
		return nil
	end
	for _, descendant in clientFolder:GetDescendants() do
		if descendant.Name == name and (descendant:IsA("Model") or descendant:IsA("BasePart")) then
			return descendant
		end
	end
	warnOnce("item:" .. name, ("FlashlightController: no Model or BasePart named %s in the %s folder"):format(name, Config.Flashlight.ClientFolder))
	return nil
end

local function findClickTemplate(): Sound?
	local audio = Config.Flashlight.Audio
	local found = SoundService:FindFirstChild(audio.ClickName, true)
	if found and found:IsA("Sound") then
		return found
	end
	local folder = findAssetFolder()
	if folder then
		local named = folder:FindFirstChild(audio.AssetClickName, true)
		if named and named:IsA("Sound") then
			return named
		end
		local any = folder:FindFirstChildWhichIsA("Sound", true)
		if any then
			return any
		end
	end
	warnOnce("click", ("FlashlightController: no Sound named %s in SoundService or %s in the flashlight assets"):format(audio.ClickName, audio.AssetClickName))
	return nil
end

local function playClick(character: Model, on: boolean, volumeScale: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	local template = findClickTemplate()
	if not template or not root or not root:IsA("BasePart") then
		return
	end
	local audio = Config.Flashlight.Audio
	local range = if on then audio.OnSpeed else audio.OffSpeed
	local sound = template:Clone()
	sound.Name = "FlashlightClick"
	sound.Looped = false
	sound.Volume = template.Volume * audio.Volume * volumeScale
	sound.PlaybackSpeed = random:NextNumber(range[1], range[2])
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = audio.MinDistance
	sound.RollOffMaxDistance = audio.MaxDistance
	sound.Parent = root
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(audio.Lifetime, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function findHud(): GuiObject?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local current: Instance? = playerGui
	for _, name in Config.Flashlight.Local.HudPath do
		current = if current then current:FindFirstChild(name) else nil
	end
	return if current and current:IsA("GuiObject") then current else nil
end

local function tweenHud(shown: boolean)
	local hud = findHud()
	if not hud then
		return
	end
	local settings = Config.Flashlight.Local
	local seconds = if shown then settings.HudShowSeconds else settings.HudHideSeconds
	local goal: { [string]: any } = {}
	if hud:IsA("ImageLabel") or hud:IsA("ImageButton") then
		goal.ImageTransparency = if shown then 0 else 1
	else
		goal.BackgroundTransparency = if shown then 0 else 1
	end
	TweenService:Create(hud, TweenInfo.new(seconds, Enum.EasingStyle.Quad), goal):Play()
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

local function prepareItem(source: PVInstance): (Model, { BasePart }, { BasePart })
	local clone = source:Clone()
	local model: Model
	if clone:IsA("Model") then
		model = clone
	else
		model = Instance.new("Model")
		model.Name = clone.Name
		clone.Parent = model
		model.PrimaryPart = clone :: BasePart
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Highlight")
			or descendant:IsA("SelectionBox")
			or descendant:IsA("Light")
			or descendant:IsA("Beam")
			or descendant:IsA("ParticleEmitter")
			or descendant:IsA("LayerCollector")
			or descendant:IsA("Sound")
			or descendant:IsA("LuaSourceContainer")
		then
			descendant:Destroy()
		end
	end
	local scale = Config.Flashlight.Local.ItemScale
	if scale > 0 and math.abs(scale - 1) > 0.001 then
		model:ScaleTo(model:GetScale() * scale)
	end
	local parts: { BasePart } = {}
	local glow: { BasePart } = {}
	local glowAttribute = Config.Flashlight.LensGlowAttribute
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
			descendant.CastShadow = false
			if descendant:GetAttribute(glowAttribute) then
				descendant.Transparency = 1
				table.insert(glow, descendant)
			else
				table.insert(parts, descendant)
			end
		end
	end
	return model, parts, glow
end

local function findLens(model: Model): Attachment
	local found = model:FindFirstChild(Config.Flashlight.LensName, true)
	if found and found:IsA("Attachment") then
		return found
	end
	local pivot = model:GetPivot()
	local _, size = model:GetBoundingBox()
	local parent = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local lens = Instance.new("Attachment")
	lens.Name = Config.Flashlight.LensName
	if parent then
		lens.Parent = parent
		lens.WorldCFrame = pivot * CFrame.new(0, 0, -size.Z / 2)
	end
	return lens
end

local function buildRig(): (BasePart, { Layer }, PointLight?, number)
	local settings = Config.Flashlight.Local
	local rig = Instance.new("Part")
	rig.Name = "FlashlightRig"
	rig.Size = Vector3.new(0.2, 0.2, 0.2)
	rig.Transparency = 1
	rig.Anchored = true
	rig.CanCollide = false
	rig.CanQuery = false
	rig.CanTouch = false
	rig.CastShadow = false

	local source = Instance.new("Attachment")
	source.Name = "Source"
	source.Parent = rig

	local layers: { Layer } = {}
	for _, layerSettings in settings.Layers do
		local light = Instance.new("SpotLight")
		light.Name = layerSettings.Name
		light.Face = Enum.NormalId.Front
		light.Angle = layerSettings.Angle
		light.Range = layerSettings.Range
		light.Brightness = 0
		light.Color = settings.Color
		light.Shadows = layerSettings.Shadows
		light.Enabled = false
		light.Parent = source
		table.insert(layers, { light = light, brightness = layerSettings.Brightness })
	end

	local lensSettings = settings.LensLight
	local lensLight: PointLight? = nil
	if lensSettings.Brightness > 0 then
		local back = Instance.new("Attachment")
		back.Name = "LensLight"
		back.CFrame = CFrame.new(0, 0, settings.LensLead + lensSettings.Back)
		back.Parent = rig
		local light = Instance.new("PointLight")
		light.Name = "Light"
		light.Range = lensSettings.Range
		light.Brightness = 0
		light.Color = settings.Color
		light.Shadows = false
		light.Enabled = false
		light.Parent = back
		lensLight = light
	end
	return rig, layers, lensLight, lensSettings.Brightness
end

local function buildHitLight(): (BasePart, PointLight)
	local settings = Config.Flashlight.Local.HitLight
	local part = Instance.new("Part")
	part.Name = "FlashlightHit"
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Range = settings.Range
	light.Brightness = 0
	light.Color = settings.Color
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	return part, light
end

local function buildDust(): (BasePart?, ParticleEmitter?)
	local settings = Config.Flashlight.Local.Dust
	if not settings.Enabled then
		return nil, nil
	end
	local part = Instance.new("Part")
	part.Name = "FlashlightDust"
	part.Size = toVector(settings.Volume)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Dust"
	emitter.Texture = settings.Texture
	emitter.Rate = settings.Rate
	emitter.Lifetime = NumberRange.new(settings.Lifetime[1], settings.Lifetime[2])
	emitter.Speed = NumberRange.new(settings.Speed[1], settings.Speed[2])
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Acceleration = toVector(settings.Drift)
	emitter.Size = NumberSequence.new(settings.Size[1], settings.Size[2])
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, settings.Transparency),
		NumberSequenceKeypoint.new(0.8, settings.Transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(Config.Flashlight.Local.Color)
	emitter.LightInfluence = 1
	emitter.LightEmission = 0
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Enabled = false
	emitter.Parent = part
	return part, emitter
end

local function castVisible(origin: Vector3, direction: Vector3): RaycastResult?
	for _ = 1, MAX_CAST_SKIPS do
		local hit = Workspace:Raycast(origin, direction, castParams)
		if not hit then
			return nil
		end
		local instance = hit.Instance
		if instance:IsA("Terrain") or instance.Transparency < SEE_THROUGH then
			return hit
		end
		castParams:AddToFilter(instance)
	end
	return nil
end

local function planarSpeed(): number
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return 0
	end
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

local function beamLook(current: View, camera: Camera, dt: number): Vector3
	local settings = Config.Flashlight.Local.Sway
	local target = camera.CFrame.LookVector
	local look = current.look
	if not look or settings.Speed <= 0 then
		look = target
	else
		look = look:Lerp(target, 1 - math.exp(-settings.Speed * dt))
		look = if look.Magnitude > 0.001 then look.Unit else target
	end
	current.look = look

	local walkSpeed = math.max(Config.Movement.WalkSpeed, 1)
	local pace = math.clamp(planarSpeed() / walkSpeed, 0, settings.BobSprintScale)
	current.bobPhase += dt * settings.BobFrequency * pace
	local bob = math.rad(settings.BobDegrees) * pace
	local tremor = math.rad(settings.TremorDegrees) * 2
	local time = current.clock * settings.TremorSpeed
	local pitch = math.noise(time, TREMOR_SEED) * tremor + math.sin(current.bobPhase * 2) * bob * 0.5
	local yaw = math.noise(TREMOR_SEED, time) * tremor + math.sin(current.bobPhase) * bob
	local frame = CFrame.lookAt(Vector3.zero, look, camera.CFrame.UpVector) * CFrame.Angles(pitch, yaw, 0)
	return frame.LookVector
end

local function handGrip(current: View): Vector3?
	local character = Players.LocalPlayer.Character
	local hand = if character then character:FindFirstChild(Config.Flashlight.HandName) else nil
	if not hand or not hand:IsA("BasePart") then
		return nil
	end
	local grip = hand:FindFirstChild(Config.Flashlight.GripName)
	if grip and grip:IsA("Motor6D") and grip.Part1 then
		current.anchorOffset = hand.CFrame:PointToObjectSpace(grip.Part1.Position)
		return grip.Part1.Position
	end
	if current.anchorOffset then
		return hand.CFrame:PointToWorldSpace(current.anchorOffset)
	end
	return hand.Position
end

local function restoreJoint(joint: ArmJoint?)
	if not joint then
		return
	end
	local target = joint.target
	if target:IsA("Motor6D") then
		target.C0 = joint.original
	elseif target:IsA("Attachment") then
		target.CFrame = joint.original
	end
end

local function restoreArm()
	local joint = armJoint
	local offJoint = offArmJoint
	armJoint = nil
	offArmJoint = nil
	restoreJoint(joint)
	restoreJoint(offJoint)
end

local function findJoint(character: Model, name: string): ArmJoint?
	local joint = character:FindFirstChild(name, true)
	if joint and joint:IsA("Motor6D") and joint.Part0 then
		return { target = joint, part0 = joint.Part0, original = joint.C0 }
	elseif joint and joint:IsA("AnimationConstraint") then
		local attachment = joint.Attachment0
		local parent = if attachment then attachment.Parent else nil
		if attachment and parent and parent:IsA("BasePart") then
			return { target = attachment, part0 = parent, original = attachment.CFrame }
		end
	end
	return nil
end

local function collectArm(character: Model, current: View)
	restoreArm()
	local settings = Config.Flashlight.Local.View
	armJoint = findJoint(character, settings.ArmJointName)
	local offJoint = findJoint(character, settings.OffArm.JointName)
	if offJoint then
		offArmJoint = offJoint
		local lowered = offJoint.original * CFrame.new(toVector(settings.OffArm.Offset))
		local target = offJoint.target
		if target:IsA("Motor6D") then
			target.C0 = lowered
		elseif target:IsA("Attachment") then
			target.CFrame = lowered
		end
	end
	table.clear(current.armParts)
	for _, name in settings.ArmParts do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(current.armParts, part)
		end
	end
end

local function lockArm(current: View, camera: Camera, gripTarget: Vector3)
	local joint = armJoint
	if not joint or not joint.target.Parent or not joint.part0.Parent then
		return
	end
	local held = handGrip(current)
	if not held then
		return
	end
	local part0 = joint.part0
	local target = joint.target
	local now = if target:IsA("Motor6D") then part0.CFrame * target.C0 else (target :: Attachment).WorldCFrame
	local relative = now:PointToObjectSpace(held)
	local look = camera.CFrame.LookVector
	local pitch = math.asin(math.clamp(look.Y, -1, 1)) * Config.Flashlight.Local.View.PitchFollow
	local rotated = CFrame.fromAxisAngle(camera.CFrame.RightVector, pitch) * (part0.CFrame * joint.original).Rotation
	local placed = rotated + (gripTarget - rotated:PointToWorldSpace(relative))
	local frame = part0.CFrame:ToObjectSpace(placed)
	if target:IsA("Motor6D") then
		target.C0 = frame
	else
		(target :: Attachment).CFrame = frame
	end
end

local function limitAim(look: Vector3, direction: Vector3): Vector3
	local limit = math.rad(Config.Flashlight.Local.View.MaxAimDegrees)
	local angle = math.acos(math.clamp(look:Dot(direction), -1, 1))
	if angle <= limit or angle < 0.0001 then
		return direction
	end
	local blended = look:Lerp(direction, limit / angle)
	return if blended.Magnitude > 0.001 then blended.Unit else look
end

local function flickerScale(current: View, dt: number): number
	local settings = Config.Flashlight.Local.Flicker
	local scale = 1 + math.noise(current.clock * settings.Speed, FLICKER_SEED) * 2 * settings.Amount
	if current.clock < current.dipUntil then
		return scale * settings.DipScale
	end
	if settings.DipChance > 0 and random:NextNumber() < settings.DipChance * dt then
		current.dipUntil = current.clock + settings.DipSeconds
	end
	return scale
end

local function surfaceColor(hit: RaycastResult): Color3
	local instance = hit.Instance
	if instance:IsA("Terrain") then
		local ok, color = pcall(instance.GetMaterialColor, instance, hit.Material)
		return if ok then color else Config.Flashlight.Local.HitLight.Color
	end
	return instance.Color
end

local function updateHitLight(current: View, camera: Camera, hit: RaycastResult?, power: number, dt: number)
	local light = current.hitLight
	local part = current.hitPart
	local settings = Config.Flashlight.Local.HitLight
	if not hit or not settings.Enabled or power <= 0.001 then
		light.Enabled = false
		return
	end
	local distance = (hit.Position - camera.CFrame.Position).Magnitude
	local fade = 1 - math.clamp((distance - settings.FadeStart) / math.max(settings.FadeEnd - settings.FadeStart, 0.001), 0, 1)
	if fade <= 0.001 then
		light.Enabled = false
		return
	end
	local target = hit.Position + hit.Normal * settings.SurfaceOffset
	if light.Enabled and settings.Smoothing > 0 then
		part.Position = part.Position:Lerp(target, 1 - math.exp(-settings.Smoothing * dt))
	else
		part.Position = target
	end
	light.Color = settings.Color:Lerp(surfaceColor(hit), settings.SurfaceTint)
	light.Brightness = settings.Brightness * fade * power
	light.Enabled = true
end

local function updateView(dt: number)
	for _, part in hiddenHandleParts do
		part.LocalTransparencyModifier = 1
	end
	local current = view
	local camera = Workspace.CurrentCamera
	if not current or not camera then
		return
	end
	dt = math.min(dt, MAX_STEP)
	current.clock += dt
	local settings = Config.Flashlight.Local

	local viewSettings = settings.View
	local raiseSeconds = if current.stowing then viewSettings.StowSeconds else viewSettings.RaiseSeconds
	current.raise = approach(current.raise, if current.stowing then 0 else 1, raiseSeconds, dt)
	local raised = easeOut(current.raise)
	local lowered = 1 - raised

	local origin = camera.CFrame.Position
	local cameraLook = camera.CFrame.LookVector
	local look = beamLook(current, camera, dt)
	local hit = castVisible(origin, look * settings.AimDistance)
	local target = if hit then hit.Position else origin + look * settings.AimDistance

	local lag = camera.CFrame:VectorToObjectSpace(look)
	local bobShift = viewSettings.BobShift
	local pace = math.clamp(planarSpeed() / math.max(Config.Movement.WalkSpeed, 1), 0, settings.Sway.BobSprintScale)
	local baseGrip = toVector(viewSettings.Grip)
	local tuckSettings = viewSettings.Tuck
	local tuckLength = current.reach - baseGrip.Z + tuckSettings.Margin
	local tuckOrigin = camera.CFrame:PointToWorldSpace(Vector3.new(baseGrip.X, baseGrip.Y, 0))
	local tuckWanted = 0
	if castVisible(origin, tuckOrigin - origin) then
		tuckWanted = tuckSettings.Max
	else
		local ahead = castVisible(tuckOrigin, cameraLook * tuckLength)
		if ahead then
			tuckWanted = math.min(tuckLength - ahead.Distance, tuckSettings.Max)
		end
	end
	current.tuck += (tuckWanted - current.tuck) * (1 - math.exp(-tuckSettings.Smoothing * dt))
	local gripLocal = baseGrip
		+ toVector(viewSettings.Lowered) * lowered
		+ Vector3.new(0, -tuckSettings.Drop, 1) * current.tuck
		+ Vector3.new(lag.X, lag.Y, 0) * viewSettings.SwayShift
		+ Vector3.new(math.sin(current.bobPhase) * bobShift[1], math.abs(math.cos(current.bobPhase)) * bobShift[2], 0) * pace
	local grip = camera.CFrame:PointToWorldSpace(gripLocal)
	local toTarget = target - grip
	local aimDirection = limitAim(cameraLook, if toTarget.Magnitude > 0.05 then toTarget.Unit else look)
	local itemAim = CFrame.lookAt(grip, grip + aimDirection, camera.CFrame.UpVector)
		* CFrame.Angles(-math.rad(viewSettings.LoweredPitchDegrees) * lowered, 0, 0)

	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local lead = if root and root:IsA("BasePart") then root.AssemblyLinearVelocity * dt else Vector3.zero
	lockArm(current, camera, grip + camera.CFrame:VectorToWorldSpace(toVector(viewSettings.HandOffset)) - lead)
	if current.stowing or not current.settled then
		current.armShown = 0
	elseif current.clock - current.settledAt >= viewSettings.ArmShowDelay then
		current.armShown = approach(current.armShown, 1, viewSettings.ArmShowSeconds, dt)
	end
	for _, part in current.armParts do
		part.LocalTransparencyModifier = 1 - current.armShown
	end

	local lensPosition = grip
	local item = current.item
	if item and item.Parent then
		item:PivotTo(itemAim * toAngles(settings.ItemRotationDegrees))
		local fade = if current.stowing then lowered else 0
		for _, part in current.itemParts do
			part.LocalTransparencyModifier = fade
		end
		local lens = current.lens
		if lens and lens.Parent then
			lensPosition = lens.WorldPosition
		end
	end

	local beam = target - lensPosition
	local beamDirection = if beam.Magnitude > 0.05 then beam.Unit else look
	local source = lensPosition + beamDirection * settings.LensLead
	local toSource = source - origin
	if toSource.Magnitude > 0.05 then
		local blocked = castVisible(origin, toSource)
		if blocked then
			source = blocked.Position - toSource.Unit * settings.WallMargin
		end
	end
	local aimed = target - source
	if aimed.Magnitude > 0.05 then
		beamDirection = aimed.Unit
	end
	current.rig.CFrame = CFrame.lookAt(source, source + beamDirection)

	current.level = approach(current.level, if current.shining then 1 else 0, if current.shining then settings.OnSeconds else settings.OffSeconds, dt)
	local reach = (target - source).Magnitude
	local nearTarget = settings.NearDim.Scale + (1 - settings.NearDim.Scale) * math.clamp(reach / math.max(settings.NearDim.Distance, 0.01), 0, 1)
	current.near += (nearTarget - current.near) * (1 - math.exp(-settings.NearDim.Smoothing * dt))
	local power = current.level * flickerScale(current, dt)
	local shown = power > 0.001

	for _, layer in current.layers do
		layer.light.Brightness = layer.brightness * power * current.near
		layer.light.Enabled = shown
	end
	local lensLight = current.lensLight
	if lensLight then
		lensLight.Brightness = current.lensBrightness * power
		lensLight.Enabled = shown
	end
	local glowTransparency = 1 - current.level * (1 - settings.LensTransparency)
	for _, part in current.glowParts do
		part.Transparency = glowTransparency
		part.LocalTransparencyModifier = 0
	end
	updateHitLight(current, camera, hit, power * current.near, dt)

	local dust = current.dust
	local dustPart = current.dustPart
	if dust and dustPart then
		dustPart.CFrame = CFrame.lookAt(source, source + beamDirection) * CFrame.new(0, 0, -settings.Dust.Distance)
		dust.Enabled = current.shining
	end
end

local function bindRender()
	if renderBound then
		return
	end
	renderBound = true
	RunService:BindToRenderStep(RENDER_BIND, Enum.RenderPriority.Last.Value, updateView)
end

local function releaseRenderIfIdle()
	if view == nil and #hiddenHandleParts == 0 then
		unbindRender()
	end
end

local function findEquipTrack(character: Model): AnimationTrack?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not animator then
		return nil
	end
	local wantedId = character:GetAttribute(EQUIP_ID_ATTRIBUTE)
	for _, track in animator:GetPlayingAnimationTracks() do
		local animation = track.Animation
		if animation and (wantedId == nil or animation.AnimationId == wantedId) then
			if wantedId ~= nil or track.Priority == Config.Flashlight.Animations.Priority then
				return track
			end
		end
	end
	return nil
end

local function isHolding(character: Model): boolean
	local state = character:GetAttribute(stateAttribute())
	return state == STATE_ON or state == STATE_OFF
end

local function snapHold(character: Model)
	local token = (snapTokens[character] or 0) + 1
	snapTokens[character] = token
	task.spawn(function()
		local deadline = os.clock() + Config.Flashlight.Animations.HoldSnapTimeout
		while snapTokens[character] == token and os.clock() < deadline do
			if not isHolding(character) then
				return
			end
			local holdTime = character:GetAttribute(HOLD_TIME_ATTRIBUTE)
			local track = findEquipTrack(character)
			if track and typeof(holdTime) == "number" then
				track:AdjustSpeed(0)
				track.TimePosition = holdTime
				return
			end
			task.wait(0.05)
		end
	end)
end

local function unholdCharacter(character: Model)
	local list = heldCharacters[character]
	if list then
		heldCharacters[character] = nil
		for _, connection in list do
			connection:Disconnect()
		end
	end
	snapTokens[character] = nil
end

local function holdCharacter(character: Model)
	if heldCharacters[character] then
		return
	end
	local list = {}
	heldCharacters[character] = list
	local wasHolding = isHolding(character)
	local wasLit = character:GetAttribute(stateAttribute()) == STATE_ON
	local function refresh()
		local holding = isHolding(character)
		if holding and not wasHolding then
			snapHold(character)
		elseif not holding then
			snapTokens[character] = (snapTokens[character] or 0) + 1
		end
		wasHolding = holding
		local lit = character:GetAttribute(stateAttribute()) == STATE_ON
		if lit ~= wasLit then
			wasLit = lit
			if character ~= Players.LocalPlayer.Character then
				playClick(character, lit, Config.Flashlight.Audio.RemoteVolumeScale)
			end
		end
	end
	table.insert(list, character:GetAttributeChangedSignal(stateAttribute()):Connect(refresh))
	table.insert(list, character:GetAttributeChangedSignal(HOLD_TIME_ATTRIBUTE):Connect(function()
		if isHolding(character) then
			snapHold(character)
		end
	end))
	table.insert(list, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(Workspace) then
			unholdCharacter(character)
		end
	end))
	if wasHolding then
		snapHold(character)
	end
end

local function onPlayerRemoving(player: Player)
	local list = playerConnections[player]
	if list then
		playerConnections[player] = nil
		for _, connection in list do
			connection:Disconnect()
		end
	end
	if player.Character then
		unholdCharacter(player.Character)
	end
end

local function onPlayerAdded(player: Player)
	local list = {}
	playerConnections[player] = list
	table.insert(list, player.CharacterAdded:Connect(holdCharacter))
	table.insert(list, player.CharacterRemoving:Connect(unholdCharacter))
	if player.Character then
		holdCharacter(player.Character)
	end
end

local function showView(): View?
	if view then
		return view
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local settings = Config.Flashlight.Local
	local character = Players.LocalPlayer.Character
	castParams.FilterDescendantsInstances = if character then { character, camera } else { camera }

	local item: Model? = nil
	local itemParts: { BasePart } = {}
	local glowParts: { BasePart } = {}
	local lens: Attachment? = nil
	local template = findClientItem(settings.ItemName)
	if template then
		item, itemParts, glowParts = prepareItem(template)
		lens = findLens(item :: Model)
	end

	local rig, layers, lensLight, lensBrightness = buildRig()
	local hitPart, hitLight = buildHitLight()
	local dustPart, dust = buildDust()

	local current: View = {
		item = item,
		itemParts = itemParts,
		glowParts = glowParts,
		lens = lens,
		rig = rig,
		layers = layers,
		lensLight = lensLight,
		lensBrightness = lensBrightness,
		hitPart = hitPart,
		hitLight = hitLight,
		dustPart = dustPart,
		dust = dust,
		look = nil,
		anchorOffset = nil,
		lit = false,
		shining = false,
		level = 0,
		near = 1,
		raise = 0,
		stowing = false,
		litToken = 0,
		dipUntil = 0,
		bobPhase = 0,
		clock = 0,
		reach = if item and lens then (lens.WorldPosition - item:GetPivot().Position).Magnitude else 0,
		tuck = 0,
		equipQueued = false,
		armParts = {},
		armShown = 0,
		settled = false,
		settledAt = 0,
	}
	view = current
	if character then
		collectArm(character, current)
	end
	if item then
		item.Parent = camera
	end
	rig.Parent = camera
	hitPart.Parent = camera
	if dustPart then
		dustPart.Parent = camera
	end
	updateView(0)
	bindRender()
	return current
end

local function setLit(lit: boolean)
	local current = view
	if not current or current.lit == lit then
		return
	end
	current.lit = lit
	current.litToken += 1
	local token = current.litToken
	tweenHud(lit)
	local character = Players.LocalPlayer.Character
	if character then
		playClick(character, lit, 1)
	end
	if not lit then
		current.shining = false
		return
	end
	task.spawn(function()
		for _, frame in Config.Flashlight.Local.TurnOnFlicker do
			if view ~= current or current.litToken ~= token then
				return
			end
			current.shining = frame[1]
			task.wait(frame[2])
		end
		if view == current and current.litToken == token then
			current.shining = true
		end
	end)
end

local function hideView()
	local current = view
	if not current then
		return
	end
	view = nil
	if current.lit then
		tweenHud(false)
	end
	restoreArm()
	current.rig:Destroy()
	current.hitPart:Destroy()
	if current.dustPart then
		current.dustPart:Destroy()
	end
	if current.item then
		current.item:Destroy()
	end
	releaseRenderIfIdle()
end

local function hideHandlePart(part: Instance)
	if part:IsA("BasePart") then
		part.LocalTransparencyModifier = 1
		part.CastShadow = false
		if not table.find(hiddenHandleParts, part) then
			table.insert(hiddenHandleParts, part)
		end
	elseif part:IsA("Light") or part:IsA("Beam") or part:IsA("ParticleEmitter") or part:IsA("LayerCollector") then
		(part :: any).Enabled = false
		table.insert(characterConnections, part:GetPropertyChangedSignal("Enabled"):Connect(function()
			if (part :: any).Enabled then
				(part :: any).Enabled = false
			end
		end))
	end
end

local function hideServerHandle(handle: Instance)
	hideHandlePart(handle)
	for _, descendant in handle:GetDescendants() do
		hideHandlePart(descendant)
	end
	table.insert(characterConnections, handle.DescendantAdded:Connect(function(descendant)
		task.defer(hideHandlePart, descendant)
	end))
	table.insert(characterConnections, handle.AncestryChanged:Connect(function()
		if handle.Parent then
			return
		end
		for index = #hiddenHandleParts, 1, -1 do
			local part = hiddenHandleParts[index]
			if part == handle or part:IsDescendantOf(handle) then
				table.remove(hiddenHandleParts, index)
			end
		end
		releaseRenderIfIdle()
	end))
	bindRender()
end

local function queueEquipLight(character: Model, current: View)
	if current.lit or current.equipQueued or not Config.Flashlight.LightOnEquip then
		return
	end
	current.equipQueued = true
	local settings = Config.Flashlight.Local.View
	task.delay(settings.RaiseSeconds * settings.LightAtRaise, function()
		current.equipQueued = false
		if view ~= current or current.stowing or character:GetAttribute(stateAttribute()) ~= STATE_EQUIPPING then
			return
		end
		setLit(true)
	end)
end

local function resolveLit(state: any): boolean
	local serverLit = state == STATE_ON
	if predictedLit == nil then
		return serverLit
	end
	if state == STATE_EQUIPPING or serverLit == predictedLit or os.clock() >= predictedUntil then
		predictedLit = nil
		return serverLit
	end
	return predictedLit
end

local function onLightAction(_actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if FlashlightController.toggleLight() then
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

local function setLightBound(bound: boolean)
	if lightBound == bound then
		return
	end
	lightBound = bound
	if bound then
		ContextActionService:BindAction(LIGHT_ACTION, onLightAction, true, table.unpack(Config.Flashlight.LightKeys))
		ContextActionService:SetTitle(LIGHT_ACTION, Config.Flashlight.LightTouchButtonTitle)
	else
		ContextActionService:UnbindAction(LIGHT_ACTION)
	end
end

local function refreshState(character: Model)
	local state = character:GetAttribute(stateAttribute())
	if isHeldState(state) then
		local current = showView()
		if current then
			current.stowing = false
			local settled = state ~= STATE_EQUIPPING
			if settled and not current.settled then
				current.settledAt = current.clock
			end
			current.settled = settled
		end
		setLightBound(isStarted)
		if state == STATE_EQUIPPING then
			predictedLit = nil
			if current then
				queueEquipLight(character, current)
			end
		else
			setLit(resolveLit(state))
		end
	elseif state == STATE_UNEQUIPPING and view then
		predictedLit = nil
		setLightBound(false)
		setLit(false)
		view.stowing = true
		view.settled = false
	else
		predictedLit = nil
		setLightBound(false)
		setLit(false)
		hideView()
	end
end

local function watchCharacter(character: Model?)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	table.clear(hiddenHandleParts)
	predictedLit = nil
	setLightBound(false)
	hideView()
	armJoint = nil
	offArmJoint = nil
	if not character then
		releaseRenderIfIdle()
		return
	end
	table.insert(characterConnections, character:GetAttributeChangedSignal(stateAttribute()):Connect(function()
		refreshState(character)
	end))
	table.insert(characterConnections, character.DescendantAdded:Connect(function(descendant)
		if descendant:GetAttribute(HANDLE_ATTRIBUTE) then
			task.defer(hideServerHandle, descendant)
		end
	end))
	for _, descendant in character:GetDescendants() do
		if descendant:GetAttribute(HANDLE_ATTRIBUTE) then
			hideServerHandle(descendant)
		end
	end
	refreshState(character)
end

local function canToggle(): Model?
	if not FirstPersonCameraController.isEnabled() then
		return nil
	end
	local character = Players.LocalPlayer.Character
	if not character or not character.Parent then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	if character:GetAttribute(RAGDOLL_ATTRIBUTE) then
		return nil
	end
	return character
end

function FlashlightController.isEquipped(): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and isHeldState(character:GetAttribute(stateAttribute()))
end

function FlashlightController.isOn(): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and character:GetAttribute(stateAttribute()) == STATE_ON
end

function FlashlightController.toggle(): boolean
	local now = os.clock()
	if now - lastPress < Config.Flashlight.ToggleCooldown then
		return false
	end
	local character = canToggle()
	if not character then
		return false
	end
	lastPress = now
	Blink.FlashlightToggle.Fire(not isHeldState(character:GetAttribute(stateAttribute())))
	return true
end

function FlashlightController.toggleLight(): boolean
	local now = os.clock()
	if now - lastLightPress < Config.Flashlight.LightCooldown then
		return false
	end
	local character = canToggle()
	if not character or not isHolding(character) then
		return false
	end
	lastLightPress = now
	local wanted = not resolveLit(character:GetAttribute(stateAttribute()))
	predictedLit = wanted
	predictedUntil = now + Config.Flashlight.PredictSeconds
	Blink.FlashlightLight.Fire(wanted)
	refreshState(character)
	task.delay(Config.Flashlight.PredictSeconds + 0.05, function()
		if predictedLit ~= nil and Players.LocalPlayer.Character == character and character.Parent then
			refreshState(character)
		end
	end)
	return true
end

local function onEquipAction(_actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	FlashlightController.toggle()
	return Enum.ContextActionResult.Sink
end

function FlashlightController.start()
	if isStarted then
		return
	end
	isStarted = true

	ContextActionService:BindAction(EQUIP_ACTION, onEquipAction, true, table.unpack(Config.Flashlight.ToggleKeys))
	ContextActionService:SetTitle(EQUIP_ACTION, Config.Flashlight.TouchButtonTitle)

	local player = Players.LocalPlayer
	table.insert(connections, player.CharacterAdded:Connect(function(character)
		watchCharacter(character)
	end))
	table.insert(connections, player.CharacterRemoving:Connect(function()
		watchCharacter(nil)
	end))
	if player.Character then
		watchCharacter(player.Character)
	end
	for _, other in Players:GetPlayers() do
		onPlayerAdded(other)
	end
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
end

function FlashlightController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	ContextActionService:UnbindAction(EQUIP_ACTION)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	watchCharacter(nil)
	for player in playerConnections do
		onPlayerRemoving(player)
	end
	for character in heldCharacters do
		unholdCharacter(character)
	end
	unbindRender()
end

return FlashlightController
