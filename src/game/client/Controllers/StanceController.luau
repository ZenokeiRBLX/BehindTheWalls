local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))
local SprintController = require(script.Parent:WaitForChild("SprintController"))

local StanceController = {}

type Angles = { number }

type JointInfo = {
	joint: Instance,
	base: CFrame,
	written: CFrame?,
}

type Leg = {
	thigh: number,
	shin: number,
}

type Rig = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	isLocal: boolean,
	joints: { [string]: JointInfo },
	legs: { [string]: Leg },
	dirty: boolean,
	posed: boolean,
	crouch: number,
	slide: number,
	sliding: boolean,
	sound: Sound?,
	connections: { RBXScriptConnection },
}

local SIDES = { "Right", "Left" }
local WEIGHT_EPSILON = 0.002
local REACH_MARGIN = 0.05
local SOUND_LIFETIME = 6
local WAIT_SECONDS = 10

local isStarted = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local rigs: { [Model]: Rig } = {}
local wanted: { [string]: boolean } = {}
local suppressed: { [string]: boolean } = {}
local freeArm: { [string]: boolean } = {}
local leanJoints: { [string]: boolean } = {}
local viewArms: { [string]: boolean } = {}
local legRoles: { [string]: { side: string, role: string } } = {}
local missingWarned: { [string]: boolean } = {}
local rng = Random.new()

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false

local function buildLookups()
	local settings = Config.Stance
	table.clear(wanted)
	table.clear(suppressed)
	table.clear(freeArm)
	table.clear(leanJoints)
	table.clear(viewArms)
	table.clear(legRoles)
	for name in settings.Crouch.Joints do
		wanted[name] = true
	end
	for name in settings.Slide.Joints do
		wanted[name] = true
	end
	for name in settings.Slide.BusyJoints do
		wanted[name] = true
	end
	for _, name in settings.Slide.Suppress do
		wanted[name] = true
		suppressed[name] = true
	end
	for _, name in settings.Slide.FreeArm do
		wanted[name] = true
		freeArm[name] = true
	end
	for _, name in settings.LeanJoints do
		leanJoints[name] = true
	end
	for _, name in settings.ViewArmJoints do
		wanted[name] = true
		viewArms[name] = true
	end
	for _, side in SIDES do
		for _, role in { "Hip", "Knee", "Ankle" } do
			local name = side .. role
			wanted[name] = true
			legRoles[name] = { side = side, role = role }
		end
	end
end

local function isJoint(instance: Instance): boolean
	return instance:IsA("AnimationConstraint") or instance:IsA("Motor6D")
end

local function jointOffset(info: JointInfo?, key: string): Vector3?
	if not info then
		return nil
	end
	local ok, value = pcall(function()
		return (info.joint :: any)[key]
	end)
	return if ok and typeof(value) == "CFrame" then value.Position else nil
end

local function collectJoints(rig: Rig)
	local previous = rig.joints
	local joints: { [string]: JointInfo } = {}
	for _, descendant in rig.character:GetDescendants() do
		if wanted[descendant.Name] and isJoint(descendant) and not joints[descendant.Name] then
			local existing = previous[descendant.Name]
			joints[descendant.Name] = if existing and existing.joint == descendant
				then existing
				else { joint = descendant, base = CFrame.identity, written = nil }
		end
	end
	rig.joints = joints
	table.clear(rig.legs)
	for _, side in SIDES do
		local hipEnd = jointOffset(joints[side .. "Hip"], "C1")
		local kneeStart = jointOffset(joints[side .. "Knee"], "C0")
		local kneeEnd = jointOffset(joints[side .. "Knee"], "C1")
		local ankleStart = jointOffset(joints[side .. "Ankle"], "C0")
		if hipEnd and kneeStart and kneeEnd and ankleStart then
			local thigh = (kneeStart - hipEnd).Magnitude
			local shin = (ankleStart - kneeEnd).Magnitude
			if thigh > REACH_MARGIN and shin > REACH_MARGIN then
				rig.legs[side] = { thigh = thigh, shin = shin }
			end
		end
	end
	rig.dirty = false
end

local function bendAngles(leg: Leg, drop: number): (number, number)
	local full = leg.thigh + leg.shin
	local reach = math.clamp(full - drop, math.abs(leg.thigh - leg.shin) + REACH_MARGIN, full)
	if reach >= full - 0.0001 then
		return 0, 0
	end
	local hip = math.acos(math.clamp((leg.thigh ^ 2 + reach ^ 2 - leg.shin ^ 2) / (2 * leg.thigh * reach), -1, 1))
	local ankle = math.acos(math.clamp((leg.shin ^ 2 + reach ^ 2 - leg.thigh ^ 2) / (2 * leg.shin * reach), -1, 1))
	return hip, ankle
end

local function restore(rig: Rig)
	if not rig.posed then
		return
	end
	rig.posed = false
	for _, info in rig.joints do
		local joint = info.joint :: any
		local written = info.written
		if written and info.joint.Parent and joint.Transform == written then
			joint.Transform = info.base
		end
		info.written = nil
	end
end

local function standingHipHeight(rig: Rig): number
	if rig.isLocal then
		return SprintController.getStandingHipHeight() or rig.humanoid.HipHeight
	end
	return rig.humanoid.HipHeight
end

local function apply(rig: Rig)
	local settings = Config.Stance
	local crouch = settings.Crouch
	local slide = settings.Slide
	local crouchWeight = rig.crouch
	local slideWeight = rig.slide
	local firstPerson = rig.isLocal and FirstPersonCameraController.isEnabled()
	local leanScale = if firstPerson then settings.FirstPersonLean else 1
	local viewDrop = if firstPerson then FirstPersonCameraController.getEyeDrop() * settings.ViewArmDrop else 0
	local busy = false
	for _, attribute in slide.FreeArmBusyAttributes do
		if rig.character:GetAttribute(attribute) ~= nil then
			busy = true
			break
		end
	end
	local drop = standingHipHeight(rig) * Config.Movement.Crouch.HipFraction * crouchWeight
	local rootLean: Angles? = slide.Joints.Root
	local hipLean = if rootLean then rootLean[1] * (1 - leanScale) * slideWeight else 0
	local bends: { [string]: { number } } = {}
	for side, leg in rig.legs do
		local hip, ankle = bendAngles(leg, drop)
		bends[side] = { hip, ankle }
	end

	for name, info in rig.joints do
		local joint = info.joint :: any
		local current: CFrame = joint.Transform
		local written = info.written
		local base = if written and current == written then info.base else current
		info.base = base

		local scale = if leanJoints[name] then leanScale else 1
		local x, y, z = 0, 0, 0
		local crouchAngles: Angles? = crouch.Joints[name]
		if crouchAngles then
			local weight = crouchWeight * scale
			x += crouchAngles[1] * weight
			y += crouchAngles[2] * weight
			z += crouchAngles[3] * weight
		end
		local slideAngles: Angles? = slide.Joints[name]
		local slideScale = scale
		if busy and freeArm[name] then
			slideAngles = slide.BusyJoints[name]
			slideScale = leanScale
		end
		if slideAngles then
			local weight = slideWeight * slideScale
			x += slideAngles[1] * weight
			y += slideAngles[2] * weight
			z += slideAngles[3] * weight
		end
		local role = legRoles[name]
		if role and role.role == "Hip" then
			x += hipLean
		end
		local pose = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
		local bend = if role then bends[role.side] else nil
		if role and bend then
			local angle = if role.role == "Hip"
				then bend[1]
				elseif role.role == "Knee" then -(bend[1] + bend[2])
				else bend[2]
			pose = CFrame.Angles(angle, 0, 0) * pose
		end
		if viewDrop > 0 and viewArms[name] then
			pose = CFrame.new(0, -viewDrop, 0) * pose
		end

		local animated = base
		if slideWeight > 0 and (suppressed[name] or (freeArm[name] and not busy)) then
			animated = base:Lerp(CFrame.identity, slideWeight)
		end
		joint.Transform = pose * animated
		info.written = joint.Transform
	end
	rig.posed = true
end

local function findSound(name: string): Sound?
	local template = SoundService:FindFirstChild(name)
	if template and template:IsA("Sound") then
		return template
	end
	if not missingWarned[name] then
		missingWarned[name] = true
		warn(("StanceController found no Sound named %s in SoundService"):format(name))
	end
	return nil
end

local function playAt(rig: Rig, name: string, volumeScale: number): Sound?
	local template = findSound(name)
	if not template then
		return nil
	end
	local audio = Config.Stance.Audio
	local sound = template:Clone()
	sound.Volume = template.Volume * volumeScale * (if rig.isLocal then 1 else audio.RemoteVolumeScale)
	sound.PlaybackSpeed = template.PlaybackSpeed * rng:NextNumber(audio.SpeedRange[1], audio.SpeedRange[2])
	sound.Parent = rig.root
	sound:Play()
	Debris:AddItem(sound, SOUND_LIFETIME)
	return sound
end

local function isWading(rig: Rig): boolean
	waterParams.FilterDescendantsInstances = { rig.character }
	local hit = Workspace:Raycast(rig.root.Position, Vector3.new(0, -Config.Stance.Audio.WaterProbe, 0), waterParams)
	return hit ~= nil and hit.Material == Enum.Material.Water
end

local function fadeSound(rig: Rig)
	local sound = rig.sound
	rig.sound = nil
	if not sound or not sound.Parent then
		return
	end
	local seconds = Config.Stance.Audio.FadeSeconds
	TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Volume = 0 }):Play()
	Debris:AddItem(sound, seconds + 0.05)
end

local function setSliding(rig: Rig, sliding: boolean)
	if rig.sliding == sliding then
		return
	end
	rig.sliding = sliding
	if not sliding then
		fadeSound(rig)
		return
	end
	local audio = Config.Stance.Audio
	fadeSound(rig)
	rig.sound = playAt(rig, audio.SlideName, 1)
	if isWading(rig) then
		playAt(rig, audio.SplashName, audio.SplashVolumeScale)
	end
end

local function stanceOf(rig: Rig): string?
	if rig.humanoid.Health <= 0 then
		return nil
	end
	for _, name in Config.Stance.BlockAttributes do
		if rig.character:GetAttribute(name) then
			return nil
		end
	end
	if rig.isLocal then
		local stance = SprintController.getStance()
		return if stance == "Stand" then nil else stance
	end
	local value = rig.character:GetAttribute(Config.Stance.Attribute)
	return if type(value) == "string" then value else nil
end

local function inRange(rig: Rig): boolean
	if rig.isLocal then
		return true
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return true
	end
	return (rig.root.Position - camera.CFrame.Position).Magnitude <= Config.Stance.Radius
end

local function update(dt: number)
	local blend = 1 - math.exp(-Config.Stance.Smoothing * dt)
	for character, rig in rigs do
		if not character.Parent or not rig.root.Parent then
			continue
		end
		local stance = if inRange(rig) then stanceOf(rig) else nil
		local crouchTarget = if stance == "Crouch" then 1 else 0
		local slideTarget = if stance == "Slide" then 1 else 0
		rig.crouch += (crouchTarget - rig.crouch) * blend
		rig.slide += (slideTarget - rig.slide) * blend
		setSliding(rig, stance == "Slide")
		if crouchTarget == 0 and rig.crouch < WEIGHT_EPSILON then
			rig.crouch = 0
		end
		if slideTarget == 0 and rig.slide < WEIGHT_EPSILON then
			rig.slide = 0
		end
		if rig.crouch == 0 and rig.slide == 0 then
			restore(rig)
			continue
		end
		if rig.dirty then
			collectJoints(rig)
		end
		apply(rig)
	end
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
	fadeSound(rig)
	restore(rig)
end

local function addRig(player: Player, character: Model)
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", WAIT_SECONDS)
		local root = character:WaitForChild("HumanoidRootPart", WAIT_SECONDS)
		if not humanoid or not root or not humanoid:IsA("Humanoid") or not root:IsA("BasePart") then
			return
		end
		if not isStarted or rigs[character] or player.Character ~= character then
			return
		end
		local rig: Rig = {
			character = character,
			humanoid = humanoid,
			root = root,
			isLocal = player == Players.LocalPlayer,
			joints = {},
			legs = {},
			dirty = true,
			posed = false,
			crouch = 0,
			slide = 0,
			sliding = false,
			sound = nil,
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
		table.insert(rig.connections, character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(Workspace) then
				removeRig(character)
			end
		end))
	end)
end

local function untrackPlayer(player: Player)
	local list = playerConnections[player]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
		playerConnections[player] = nil
	end
	local character = player.Character
	if character then
		removeRig(character)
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
	local character = player.Character
	if character then
		addRig(player, character)
	end
end

function StanceController.getWeights(character: Model): (number, number)
	local rig = rigs[character]
	if not rig then
		return 0, 0
	end
	return rig.crouch, rig.slide
end

function StanceController.start()
	if isStarted then
		return
	end
	isStarted = true
	buildLookups()
	table.insert(connections, Players.PlayerAdded:Connect(trackPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(untrackPlayer))
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
	end
	table.insert(connections, RunService.PreSimulation:Connect(update))
end

function StanceController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in playerConnections do
		untrackPlayer(player)
	end
	for character in rigs do
		removeRig(character)
	end
end

return StanceController
