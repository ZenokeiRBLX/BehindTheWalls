local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Client"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))

local SprintController = {}

export type Stance = "Stand" | "Crouch" | "Slide"

type Carry = {
	speed: number,
	startedAt: number,
	airborne: boolean,
}

local HOLD_ACTION = "SprintHold"
local TOGGLE_ACTION = "SprintToggle"
local CROUCH_ACTION = "StanceCrouch"
local CROUCH_HOLD_ACTION = "StanceCrouchHold"
local SLIDE_BIND = "SlideDrive"
local MOVE_EPSILON = 0.1
local BREATH_LIFETIME = 5
local HIP_TOLERANCE = 0.01
local HIP_SETTLE = 0.002
local CARRY_GROUND_GRACE = 0.35
local GROUND_PROBE = 1.5
local STANCE_CODES: { [Stance]: number } = {
	Stand = 0,
	Crouch = 1,
	Slide = 2,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local holding = false
local latched = false
local latchedAt = 0
local sprinting = false
local controlled: Humanoid? = nil
local stamina = Config.Movement.Stamina.Max
local exhausted = false
local regenAt = 0
local exertion = 0
local nextBreathAt = 0
local breathRng = Random.new()

local stance: Stance = "Stand"
local crouchLatched = false
local crouchHeld = false
local crouchPresses = 0
local slideBufferedAt: number? = nil
local slideDirection = Vector3.zAxis
local slideSpeed = 0
local slideStartedAt = 0
local slideReadyAt = 0
local slideAirSince: number? = nil
local slideStallSince: number? = nil
local slideBound = false
local carry: Carry? = nil
local hipBase: number? = nil
local hipWritten: number? = nil
local hipDrop = 0
local crouchTitle = ""

local probeParams = RaycastParams.new()
probeParams.FilterType = Enum.RaycastFilterType.Exclude
probeParams.RespectCanCollide = true

local function playBreath(level: number)
	local settings = Config.Movement.Stamina
	local folder = SoundService:FindFirstChild(settings.BreathFolder)
	if not folder then
		return
	end
	local variants = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Sound") then
			table.insert(variants, child)
		end
	end
	if #variants == 0 then
		return
	end
	local template = variants[breathRng:NextInteger(1, #variants)]
	local sound = template:Clone()
	sound.Volume = template.Volume * settings.BreathVolumeScale * (0.45 + 0.55 * level)
	sound.PlaybackSpeed = template.PlaybackSpeed * breathRng:NextNumber(settings.BreathSpeedRange[1], settings.BreathSpeedRange[2])
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, BREATH_LIFETIME)
end

local function updateBreathing(now: number)
	local settings = Config.Movement.Stamina
	local level = math.clamp((exertion - settings.BreathThreshold) / math.max(1 - settings.BreathThreshold, 0.01), 0, 1)
	if level <= 0 then
		nextBreathAt = 0
		return
	end
	if nextBreathAt == 0 then
		nextBreathAt = now
	end
	if now < nextBreathAt then
		return
	end
	playBreath(level)
	local interval = settings.BreathInterval
	nextBreathAt = now + (interval[1] + (interval[2] - interval[1]) * level) * breathRng:NextNumber(0.85, 1.15)
end

local function updateStamina(dt: number, moving: boolean)
	local settings = Config.Movement.Stamina
	local now = os.clock()
	if sprinting and moving then
		stamina = math.max(stamina - settings.Drain * dt, 0)
		regenAt = now + settings.RegenDelay
		if stamina <= 0 then
			exhausted = true
			latched = false
		end
	elseif now >= regenAt then
		stamina = math.min(stamina + settings.Regen * dt, settings.Max)
	end
	if exhausted and stamina >= settings.RecoverAt then
		exhausted = false
	end
	local fraction = stamina / settings.Max
	local target = if exhausted then 1 else math.clamp((settings.ExertionStart - fraction) / math.max(settings.ExertionStart, 0.01), 0, 1)
	local rate = if target > exertion then settings.ExertionRise else settings.ExertionFall
	exertion += (target - exertion) * (1 - math.exp(-rate * dt))
	FirstPersonCameraController.setExertion(exertion)
	updateBreathing(now)
end

local function resetStamina()
	stamina = Config.Movement.Stamina.Max
	exhausted = false
	regenAt = 0
	exertion = 0
	nextBreathAt = 0
	FirstPersonCameraController.setExertion(0)
end

local function blocked(character: Model): boolean
	for _, name in Config.Movement.BlockAttributes do
		if character:GetAttribute(name) then
			return true
		end
	end
	local player = Players.LocalPlayer
	for _, name in Config.Camera.SuspendAttributes do
		if player:GetAttribute(name) then
			return true
		end
	end
	return false
end

local function flatLook(): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
	if look.Magnitude < MOVE_EPSILON then
		return nil
	end
	return look.Unit
end

local function movingForward(humanoid: Humanoid): boolean
	local move = humanoid.MoveDirection
	if move.Magnitude < MOVE_EPSILON then
		return false
	end
	local look = flatLook()
	local flatMove = Vector3.new(move.X, 0, move.Z)
	if not look or flatMove.Magnitude < MOVE_EPSILON then
		return true
	end
	return look:Dot(flatMove.Unit) >= Config.Movement.ForwardDot
end

local function canAct(character: Model, humanoid: Humanoid): boolean
	if not FirstPersonCameraController.isEnabled() or FirstPersonCameraController.isHudHidden() then
		return false
	end
	return humanoid.Health > 0 and not humanoid.Sit and not blocked(character)
end

local function driveSlide()
	local humanoid = controlled
	if humanoid and humanoid.Parent and stance == "Slide" then
		humanoid:Move(slideDirection, false)
	end
end

local function bindSlide(bound: boolean)
	if bound == slideBound then
		return
	end
	slideBound = bound
	if bound then
		RunService:BindToRenderStep(SLIDE_BIND, Enum.RenderPriority.Input.Value + 1, driveSlide)
	else
		pcall(function()
			RunService:UnbindFromRenderStep(SLIDE_BIND)
		end)
	end
end

local function updateTitle(wantsSlide: boolean)
	local title = if wantsSlide then Config.Movement.Slide.TouchButtonTitle else Config.Movement.Crouch.TouchButtonTitle
	if title == crouchTitle then
		return
	end
	crouchTitle = title
	ContextActionService:SetTitle(CROUCH_ACTION, title)
end

local function applyStance(character: Model?, nextStance: Stance)
	if stance == nextStance then
		return
	end
	stance = nextStance
	bindSlide(nextStance == "Slide")
	FirstPersonCameraController.setStance(nextStance == "Crouch", nextStance == "Slide")
	if character and character.Parent then
		character:SetAttribute(Config.Stance.Attribute, if nextStance == "Stand" then nil else nextStance)
	end
	Blink.StanceChange.Fire(STANCE_CODES[nextStance])
end

local function resetStance(character: Model?)
	crouchLatched = false
	crouchPresses = 0
	slideBufferedAt = nil
	slideAirSince = nil
	slideStallSince = nil
	carry = nil
	hipDrop = 0
	applyStance(character, "Stand")
end

local function hasHeadroom(character: Model, humanoid: Humanoid, root: BasePart): boolean
	local base = hipBase
	if not base then
		return true
	end
	local missing = base - humanoid.HipHeight
	if missing <= HIP_TOLERANCE then
		return true
	end
	local settings = Config.Movement.Crouch
	probeParams.FilterDescendantsInstances = { character }
	probeParams.CollisionGroup = root.CollisionGroup
	local reach = settings.StandHeight
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		reach = math.max(reach, head.Position.Y + head.Size.Y / 2 - root.Position.Y)
	end
	local distance = reach + missing + settings.StandClearance - settings.ProbeRadius
	if distance <= 0 then
		return true
	end
	return Workspace:Spherecast(root.Position, settings.ProbeRadius, Vector3.yAxis * distance, probeParams) == nil
end

local function steer(direction: Vector3, desired: Vector3, limit: number): Vector3
	local turn = math.atan2(direction.Z * desired.X - direction.X * desired.Z, math.clamp(direction:Dot(desired), -1, 1))
	local rotated = CFrame.Angles(0, math.clamp(turn, -limit, limit), 0) * direction
	local flat = Vector3.new(rotated.X, 0, rotated.Z)
	return if flat.Magnitude > MOVE_EPSILON then flat.Unit else direction
end

local function slopeAlong(character: Model, humanoid: Humanoid, root: BasePart): number
	probeParams.FilterDescendantsInstances = { character }
	probeParams.CollisionGroup = root.CollisionGroup
	local reach = humanoid.HipHeight + root.Size.Y / 2 + GROUND_PROBE
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), probeParams)
	if not hit then
		return 0
	end
	return slideDirection:Dot(Vector3.new(hit.Normal.X, 0, hit.Normal.Z))
end

local function canSlide(now: number, grounded: boolean, planarSpeed: number, wantsSprint: boolean): boolean
	if not grounded or now < slideReadyAt or exhausted or stamina <= 0 then
		return false
	end
	return planarSpeed >= Config.Movement.Slide.MinSpeed and (wantsSprint or carry ~= nil)
end

local function beginSlide(now: number, root: BasePart, planarSpeed: number)
	local settings = Config.Movement.Slide
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	slideDirection = if flat.Magnitude > MOVE_EPSILON then flat.Unit else (flatLook() or slideDirection)
	slideSpeed = math.min(math.max(planarSpeed, settings.MinSpeed) * settings.Boost, settings.MaxSpeed)
	root.AssemblyLinearVelocity = slideDirection * slideSpeed + Vector3.new(0, velocity.Y, 0)
	slideStartedAt = now
	slideAirSince = nil
	slideStallSince = nil
	slideBufferedAt = nil
	crouchLatched = false
	carry = nil
	stamina = math.max(stamina - settings.StaminaCost, 0)
	regenAt = now + Config.Movement.Stamina.RegenDelay
	if stamina <= 0 then
		exhausted = true
		latched = false
	end
end

local function endSlide(now: number, intoCrouch: boolean, keepMomentum: boolean)
	slideReadyAt = now + Config.Movement.Slide.Cooldown
	slideAirSince = nil
	slideStallSince = nil
	crouchLatched = intoCrouch
	carry = if keepMomentum then { speed = slideSpeed, startedAt = now, airborne = false } else nil
end

local function updateSlide(
	dt: number,
	now: number,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	grounded: boolean,
	planarSpeed: number,
	pressed: boolean
): boolean
	local settings = Config.Movement.Slide
	local look = flatLook()
	if look then
		slideDirection = steer(slideDirection, look, math.rad(settings.SteerDegreesPerSecond) * dt)
	end
	local slope = if grounded then slopeAlong(character, humanoid, root) else 0
	local change = slope * settings.SlopeGain - settings.Friction - settings.Drag * slideSpeed
	slideSpeed = math.clamp(slideSpeed + change * dt, 0, settings.MaxSpeed)
	local elapsed = now - slideStartedAt

	if humanoid:GetState() == Enum.HumanoidStateType.Jumping then
		endSlide(now, false, true)
		return false
	end
	if grounded then
		slideAirSince = nil
	else
		local since = slideAirSince or now
		slideAirSince = since
		if now - since >= settings.AirSeconds then
			endSlide(now, false, true)
			return false
		end
	end
	if pressed and elapsed >= settings.MinSeconds then
		endSlide(now, true, false)
		return false
	end
	if planarSpeed < slideSpeed * settings.StallFraction and elapsed >= settings.MinSeconds then
		local since = slideStallSince or now
		slideStallSince = since
		if now - since >= settings.StallSeconds then
			endSlide(now, false, false)
			return false
		end
	else
		slideStallSince = nil
	end
	if slideSpeed <= settings.EndSpeed or elapsed >= settings.MaxSeconds then
		endSlide(now, false, false)
		return false
	end
	return true
end

local function updateHip(humanoid: Humanoid, dt: number, snap: boolean)
	local written = hipWritten
	if not hipBase or (written and math.abs(humanoid.HipHeight - written) > HIP_TOLERANCE) then
		hipBase = humanoid.HipHeight
		if written then
			hipDrop = 0
		end
	end
	local base = hipBase :: number
	local crouch = Config.Movement.Crouch
	local slide = Config.Movement.Slide
	local fraction = if stance == "Slide" then slide.HipFraction elseif stance == "Crouch" then crouch.HipFraction else 0
	local target = base * fraction
	if snap then
		hipDrop = target
	else
		local rate = if target < hipDrop
			then crouch.RiseSmoothing
			elseif stance == "Slide" then slide.DropSmoothing
			else crouch.DropSmoothing
		hipDrop += (target - hipDrop) * (1 - math.exp(-rate * dt))
		if math.abs(target - hipDrop) < HIP_SETTLE then
			hipDrop = target
		end
	end
	local value = base - hipDrop
	if math.abs(humanoid.HipHeight - value) > HIP_SETTLE / 2 then
		humanoid.HipHeight = value
	end
	hipWritten = humanoid.HipHeight
end

local function restoreHip(humanoid: Humanoid?)
	local base = hipBase
	if humanoid and humanoid.Parent and base and hipWritten then
		humanoid.HipHeight = base
	end
	hipBase = nil
	hipWritten = nil
	hipDrop = 0
end

local function step(dt: number)
	local character = Players.LocalPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not character or not humanoid or not root then
		sprinting = false
		controlled = nil
		hipBase = nil
		hipWritten = nil
		resetStance(nil)
		updateTitle(false)
		return
	end
	local settings = Config.Movement
	if controlled ~= humanoid then
		controlled = humanoid
		latched = false
		hipBase = nil
		hipWritten = nil
		resetStamina()
		resetStance(character)
		humanoid.WalkSpeed = settings.WalkSpeed
	end

	local now = os.clock()
	local moving = humanoid.MoveDirection.Magnitude >= MOVE_EPSILON
	if latched and not moving and now - latchedAt > settings.LatchGraceSeconds then
		latched = false
	end
	local allowed = canAct(character, humanoid)
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local velocity = root.AssemblyLinearVelocity
	local planarSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local wantsSprint = allowed and (holding or latched) and not exhausted and stamina > 0 and movingForward(humanoid)
	local pressed = crouchPresses > 0
	crouchPresses = 0

	local nextStance: Stance = stance
	if not allowed then
		if stance == "Slide" then
			endSlide(now, false, false)
		end
		crouchLatched = false
		slideBufferedAt = nil
		carry = nil
		nextStance = "Stand"
	else
		if stance == "Slide" then
			if not updateSlide(dt, now, character, humanoid, root, grounded, planarSpeed, pressed) then
				nextStance = "Crouch"
			end
		elseif pressed then
			if canSlide(now, grounded, planarSpeed, wantsSprint) then
				beginSlide(now, root, planarSpeed)
				nextStance = "Slide"
			elseif not grounded and wantsSprint and planarSpeed >= settings.Slide.MinSpeed then
				slideBufferedAt = now
			else
				crouchLatched = not (crouchLatched or stance == "Crouch")
			end
		elseif slideBufferedAt then
			if now - slideBufferedAt > settings.Slide.BufferSeconds then
				slideBufferedAt = nil
			elseif canSlide(now, grounded, planarSpeed, wantsSprint) then
				beginSlide(now, root, planarSpeed)
				nextStance = "Slide"
			end
		end
		if nextStance ~= "Slide" then
			if wantsSprint and not crouchHeld then
				crouchLatched = false
			end
			local crouching = crouchLatched or crouchHeld
			if not crouching and nextStance == "Crouch" then
				crouching = not hasHeadroom(character, humanoid, root)
			end
			nextStance = if crouching then "Crouch" else "Stand"
		end
	end
	applyStance(character, nextStance)

	sprinting = wantsSprint and stance == "Stand"
	updateStamina(dt, moving)
	updateHip(humanoid, dt, not allowed and blocked(character))
	updateTitle(stance == "Stand" and wantsSprint and planarSpeed >= settings.Slide.MinSpeed)

	if stance == "Slide" then
		humanoid.WalkSpeed = slideSpeed
		return
	end
	local target = if stance == "Crouch"
		then settings.Crouch.Speed
		elseif sprinting then settings.SprintSpeed
		else settings.WalkSpeed
	local carried = carry
	if carried then
		local age = now - carried.startedAt
		if not grounded then
			carried.airborne = true
		end
		local landed = grounded and (carried.airborne or age > CARRY_GROUND_GRACE)
		if landed or age > settings.Slide.CarrySeconds or stance == "Crouch" then
			carry = nil
		else
			target = math.max(target, carried.speed)
		end
	end
	local current = humanoid.WalkSpeed
	if current == target then
		return
	end
	local rate = if target > current then settings.SpeedUp else settings.SlowDown
	local change = rate * dt
	humanoid.WalkSpeed = if math.abs(target - current) <= change then target else current + math.sign(target - current) * change
end

local function onHold(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if input.UserInputType == Enum.UserInputType.Touch and Config.Movement.TouchSprintToggle then
		if state == Enum.UserInputState.Begin then
			latched = not latched
			latchedAt = os.clock()
		end
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		holding = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		holding = false
	end
	return Enum.ContextActionResult.Pass
end

local function onToggle(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		latched = not latched
		latchedAt = os.clock()
	end
	return Enum.ContextActionResult.Pass
end

local function onCrouch(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		crouchPresses += 1
	end
	return Enum.ContextActionResult.Pass
end

local function onCrouchHold(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		crouchHeld = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		crouchHeld = false
	end
	return Enum.ContextActionResult.Pass
end

function SprintController.isSprinting(): boolean
	return sprinting
end

function SprintController.getStamina(): (number, number, boolean)
	return stamina, Config.Movement.Stamina.Max, exhausted
end

function SprintController.getStance(): Stance
	return stance
end

function SprintController.getStandingHipHeight(): number?
	return hipBase
end

function SprintController.getSlideSpeed(): number
	return if stance == "Slide" then slideSpeed else 0
end

function SprintController.start()
	if isStarted then
		return
	end
	isStarted = true
	local settings = Config.Movement
	local priority = Enum.ContextActionPriority.High.Value + 1
	ContextActionService:BindActionAtPriority(HOLD_ACTION, onHold, true, priority, table.unpack(settings.SprintKeys))
	ContextActionService:BindActionAtPriority(TOGGLE_ACTION, onToggle, false, priority, table.unpack(settings.ToggleKeys))
	ContextActionService:SetTitle(HOLD_ACTION, settings.TouchButtonTitle)
	ContextActionService:BindActionAtPriority(CROUCH_ACTION, onCrouch, true, priority, table.unpack(settings.Crouch.ToggleKeys))
	ContextActionService:BindActionAtPriority(CROUCH_HOLD_ACTION, onCrouchHold, false, priority, table.unpack(settings.Crouch.HoldKeys))
	crouchTitle = ""
	updateTitle(false)
	table.insert(connections, RunService.Heartbeat:Connect(step))
end

function SprintController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	ContextActionService:UnbindAction(HOLD_ACTION)
	ContextActionService:UnbindAction(TOGGLE_ACTION)
	ContextActionService:UnbindAction(CROUCH_ACTION)
	ContextActionService:UnbindAction(CROUCH_HOLD_ACTION)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	holding = false
	latched = false
	sprinting = false
	crouchHeld = false
	resetStamina()
	local humanoid = controlled
	resetStance(Players.LocalPlayer.Character)
	restoreHip(humanoid)
	if humanoid and humanoid.Parent then
		humanoid.WalkSpeed = Config.Movement.WalkSpeed
	end
	controlled = nil
end

return SprintController
