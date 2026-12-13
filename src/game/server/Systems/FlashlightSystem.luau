local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Server"))

local FlashlightSystem = {}

local ASSETS_WAIT = 30
local RAGDOLL_ATTRIBUTE = "Ragdolled"
local HANDLE_ATTRIBUTE = "FlashlightHandle"
local HOLD_TIME_ATTRIBUTE = "FlashlightHoldTime"
local EQUIP_ID_ATTRIBUTE = "FlashlightEquipId"
local GRIP_ATTACHMENT_SUFFIX = "GripAttachment$"
local STATE_EQUIPPING = "Equipping"
local STATE_ON = "On"
local STATE_OFF = "Off"
local STATE_UNEQUIPPING = "Unequipping"
local LIGHT_RATE_SCALE = 0.5

type Session = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	handle: Instance,
	handlePart: BasePart,
	equipTrack: AnimationTrack?,
	held: boolean,
	lit: boolean,
	closing: boolean,
	connections: { RBXScriptConnection },
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local sessions: { [Player]: Session } = {}
local lastToggle: { [Player]: number } = {}
local lastLight: { [Player]: number } = {}
local unequipTokens: { [Model]: number } = {}
local disconnectToggle: (() -> ())? = nil
local disconnectLight: (() -> ())? = nil
local assetsFolder: Instance? = nil
local warned: { [string]: boolean } = {}
local equipHook: ((Player) -> ())? = nil

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn(message)
end

local function findAssets(): Instance?
	if assetsFolder then
		return assetsFolder
	end
	assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	return assetsFolder
end

local function isAssetFolder(instance: Instance): boolean
	if instance.Name ~= Config.Flashlight.AssetFolder then
		return false
	end
	return instance:FindFirstChild(Config.Flashlight.ServerFolder) ~= nil
		or instance:FindFirstChild(Config.Flashlight.ClientFolder) ~= nil
end

local function findAssetFolder(): Instance?
	local assets = findAssets()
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

local function searchRoots(): { Instance }
	local roots = {}
	local folder = findAssetFolder()
	if folder then
		local serverFolder = folder:FindFirstChild(Config.Flashlight.ServerFolder)
		if serverFolder then
			table.insert(roots, serverFolder)
		end
		table.insert(roots, folder)
	end
	local assets = findAssets()
	if assets then
		table.insert(roots, assets)
	end
	return roots
end

local function findIn(root: Instance, className: string, name: string?): Instance?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA(className) and (name == nil or descendant.Name == name) then
			return descendant
		end
	end
	return nil
end

local function findAsset(name: string, className: string): Instance?
	for _, root in searchRoots() do
		local found = findIn(root, className, name)
		if found then
			return found
		end
	end
	return nil
end

local function findHandleTemplate(): Instance?
	local folder = findAssetFolder()
	local serverFolder = if folder then folder:FindFirstChild(Config.Flashlight.ServerFolder) else nil
	if serverFolder then
		return findIn(serverFolder, "Model", Config.Flashlight.ItemName)
			or findIn(serverFolder, "BasePart", Config.Flashlight.ItemName)
			or findIn(serverFolder, "BasePart", Config.Flashlight.HandleName)
			or findIn(serverFolder, "Model")
			or findIn(serverFolder, "BasePart")
	end
	return findAsset(Config.Flashlight.ItemName, "Model") or findAsset(Config.Flashlight.ItemName, "BasePart")
end

local function resolveAnimation(name: string, assetId: string): Animation?
	local found = findAsset(name, "Animation")
	if found then
		return found :: Animation
	end
	if assetId ~= "" then
		local animation = Instance.new("Animation")
		animation.Name = name
		animation.AnimationId = assetId
		return animation
	end
	warnOnce("anim:" .. name, ("FlashlightSystem: no Animation named %s under ReplicatedStorage.Assets and no id in Config.Flashlight.Animations"):format(name))
	return nil
end

local function toVector(values: { number }): Vector3
	return Vector3.new(values[1] or 0, values[2] or 0, values[3] or 0)
end

local function gripOffset(): CFrame
	local grip = Config.Flashlight.Grip
	local rotation = grip.RotationDegrees
	return CFrame.new(toVector(grip.Position))
		* CFrame.Angles(math.rad(rotation[1] or 0), math.rad(rotation[2] or 0), math.rad(rotation[3] or 0))
end

local function buildHandle(): BasePart
	local settings = Config.Flashlight.Handle
	local part = Instance.new("Part")
	part.Name = Config.Flashlight.ItemName
	part.Size = toVector(settings.Size)
	part.Color = settings.Color
	part.Material = settings.Material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false

	local attachment = Instance.new("Attachment")
	attachment.Name = Config.Flashlight.LensName
	attachment.CFrame = CFrame.new(0, 0, -part.Size.Z / 2)
	attachment.Parent = part

	return part
end

local function cloneHandle(): (Instance?, BasePart?)
	local template = findHandleTemplate()
	if template then
		local handle = template:Clone()
		local handlePart: BasePart? = nil
		if handle:IsA("BasePart") then
			handlePart = handle
		elseif handle:IsA("Model") then
			local authored = handle:FindFirstChildWhichIsA("Motor6D", true)
			local jointed = if authored then authored.Part1 else nil
			local named = handle:FindFirstChild(Config.Flashlight.HandleName, true)
			handlePart = (if jointed and jointed:IsDescendantOf(handle) then jointed else nil)
				or (if named and named:IsA("BasePart") then named else nil)
				or handle.PrimaryPart
				or handle:FindFirstChildWhichIsA("BasePart", true)
		end
		if handlePart then
			return handle, handlePart
		end
		handle:Destroy()
		warnOnce("handle", "FlashlightSystem: the Flashlight asset has no BasePart to grip, using a generated handle")
	end
	local built = buildHandle()
	return built, built
end

local function preparePart(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

local function setHandlePhysics(handle: Instance)
	preparePart(handle)
	for _, descendant in handle:GetDescendants() do
		preparePart(descendant)
	end
end

local function isToggleable(instance: Instance): boolean
	return instance:IsA("Light") or instance:IsA("Beam") or instance:IsA("ParticleEmitter") or instance:IsA("LayerCollector")
end

local function findLens(handle: Instance, handlePart: BasePart): Attachment
	local found = handle:FindFirstChild(Config.Flashlight.LensName, true)
	if found and found:IsA("Attachment") and found.Parent and found.Parent:IsA("BasePart") then
		return found
	end
	local lens = Instance.new("Attachment")
	lens.Name = Config.Flashlight.LensName
	lens.CFrame = CFrame.new(0, 0, -handlePart.Size.Z / 2)
	lens.Parent = handlePart
	return lens
end

local function buildWorldRig(handle: Instance, handlePart: BasePart)
	local settings = Config.Flashlight.World
	for _, descendant in handle:GetDescendants() do
		if descendant:IsA("Light") or descendant:IsA("Highlight") or descendant:IsA("SelectionBox") then
			descendant:Destroy()
		end
	end
	local lens = findLens(handle, handlePart)
	for _, layer in settings.Layers do
		local light = Instance.new("SpotLight")
		light.Name = layer.Name
		light.Face = Enum.NormalId.Front
		light.Angle = layer.Angle
		light.Range = layer.Range
		light.Brightness = layer.Brightness
		light.Color = settings.Color
		light.Shadows = layer.Shadows
		light.Enabled = false
		light.Parent = lens
	end

	local shaft = settings.Shaft
	if not shaft.Enabled or shaft.Layers < 1 then
		return
	end
	local far = Instance.new("Attachment")
	far.Name = "ShaftEnd"
	far.CFrame = lens.CFrame * CFrame.new(0, 0, -shaft.Length)
	far.Parent = lens.Parent
	for index = 1, shaft.Layers do
		local alpha = index / shaft.Layers
		local beam = Instance.new("Beam")
		beam.Name = "Shaft"
		beam.Attachment0 = lens
		beam.Attachment1 = far
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0 = shaft.StartWidth * alpha
		beam.Width1 = shaft.EndWidth * alpha
		beam.Color = ColorSequence.new(settings.Color)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = shaft.Brightness
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, shaft.Transparency),
			NumberSequenceKeypoint.new(math.clamp(shaft.FadeStart, 0.01, 0.99), shaft.Transparency),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Enabled = false
		beam.Parent = lens.Parent
	end
end

local function setHandleLights(handle: Instance, enabled: boolean)
	local settings = Config.Flashlight.World
	local glowAttribute = Config.Flashlight.LensGlowAttribute
	for _, descendant in handle:GetDescendants() do
		if isToggleable(descendant) then
			(descendant :: any).Enabled = enabled
		elseif descendant:IsA("BasePart") and descendant:GetAttribute(glowAttribute) then
			descendant.Transparency = if enabled then settings.LensTransparency else 1
		end
	end
end

local function findGripAttachment(hand: BasePart): Attachment?
	for _, child in hand:GetChildren() do
		if child:IsA("Attachment") and child.Name:match(GRIP_ATTACHMENT_SUFFIX) then
			return child
		end
	end
	return nil
end

local function attachHandle(hand: BasePart, handle: Instance, handlePart: BasePart)
	local authored = handle:FindFirstChildWhichIsA("Motor6D", true)
	local motor: Motor6D
	if authored then
		motor = authored
		motor.Name = Config.Flashlight.GripName
		motor.Part0 = hand
		motor.Part1 = handlePart
		motor.C1 = motor.C1 * gripOffset()
	else
		motor = Instance.new("Motor6D")
		motor.Name = Config.Flashlight.GripName
		motor.Part0 = hand
		motor.Part1 = handlePart
		local grip = findGripAttachment(hand)
		motor.C0 = if grip then grip.CFrame else CFrame.identity
		local handleGrip = findGripAttachment(handlePart)
		motor.C1 = (if handleGrip then handleGrip.CFrame else CFrame.identity) * gripOffset()
	end
	local target = hand.CFrame * motor.C0 * motor.C1:Inverse()
	if handle:IsA("Model") then
		handle:PivotTo(target * handlePart.CFrame:Inverse() * handle:GetPivot())
	else
		handlePart.CFrame = target
	end
	handle.Parent = hand.Parent
	motor.Parent = hand
end

local function getAnimator(humanoid: Humanoid): Animator
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	return animator :: Animator
end

local function setState(session: Session, state: string?)
	if session.character.Parent then
		session.character:SetAttribute(Config.Flashlight.StateAttribute, state)
	end
end

local function applyLight(session: Session)
	setHandleLights(session.handle, session.held and session.lit)
	if session.held then
		setState(session, if session.lit then STATE_ON else STATE_OFF)
	end
end

local function hold(session: Session)
	if session.held or session.closing then
		return
	end
	session.held = true
	local track = session.equipTrack
	if track then
		track:AdjustSpeed(0)
		local settings = Config.Flashlight.Animations
		local length = track.Length
		if length > 0 then
			local latest = math.max(length - settings.HoldMargin, 0)
			local position = track.TimePosition
			if position > latest or position < length * settings.HoldWrapFraction then
				track.TimePosition = latest
			end
		end
		if session.character.Parent then
			session.character:SetAttribute(HOLD_TIME_ATTRIBUTE, track.TimePosition)
		end
	end
	applyLight(session)
end

local function playEquip(session: Session)
	local settings = Config.Flashlight.Animations
	local animation = resolveAnimation(settings.EquipName, settings.EquipId)
	if not animation then
		hold(session)
		return
	end
	local track = getAnimator(session.humanoid):LoadAnimation(animation)
	track.Priority = settings.Priority
	track.Looped = true
	session.equipTrack = track
	if session.character.Parent then
		session.character:SetAttribute(EQUIP_ID_ATTRIBUTE, animation.AnimationId)
	end

	table.insert(session.connections, track:GetMarkerReachedSignal(settings.HoldMarker):Connect(function()
		hold(session)
	end))
	table.insert(session.connections, track.Stopped:Connect(function()
		if session.closing or session.held then
			return
		end
		track:Play(0)
		track:AdjustSpeed(0)
		track.TimePosition = math.max(track.Length * settings.HoldFraction - settings.HoldMargin, 0)
		hold(session)
	end))
	track:Play(settings.FadeSeconds)
	track:AdjustSpeed(settings.EquipSpeed)

	task.spawn(function()
		local deadline = os.clock() + settings.LoadTimeout
		while track.Length <= 0 and os.clock() < deadline and not session.closing do
			task.wait(0.05)
		end
		if session.closing or session.held or not track.IsPlaying then
			return
		end
		local holdTime = math.max(track.Length * math.clamp(settings.HoldFraction, 0, 1) - settings.HoldMargin, 0)
		local remaining = math.max((holdTime - track.TimePosition) / math.max(track.Speed, 0.01), 0)
		task.wait(remaining)
		if session.closing or session.held or not track.IsPlaying then
			return
		end
		track:AdjustSpeed(0)
		track.TimePosition = holdTime
		hold(session)
	end)
end

local function playUnequip(session: Session): number
	local settings = Config.Flashlight.Animations
	local animation = resolveAnimation(settings.UnequipName, settings.UnequipId)
	if not animation or session.humanoid.Health <= 0 then
		return 0
	end
	local track = getAnimator(session.humanoid):LoadAnimation(animation)
	track.Priority = settings.Priority
	track.Looped = false
	track:Play(settings.FadeSeconds)
	track:AdjustSpeed(settings.UnequipSpeed)
	track.Stopped:Once(function()
		track:Destroy()
	end)
	local speed = math.max(settings.UnequipSpeed, 0.01)
	return if track.Length > 0 then track.Length / speed else settings.UnequipFallbackSeconds
end

local function finishUnequip(character: Model, seconds: number)
	local token = (unequipTokens[character] or 0) + 1
	unequipTokens[character] = token
	task.delay(seconds, function()
		if unequipTokens[character] ~= token then
			return
		end
		unequipTokens[character] = nil
		local attribute = Config.Flashlight.StateAttribute
		if character.Parent and character:GetAttribute(attribute) == STATE_UNEQUIPPING then
			character:SetAttribute(attribute, nil)
		end
	end)
end

local function endSession(player: Player, animate: boolean)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	session.closing = true
	for _, connection in session.connections do
		connection:Disconnect()
	end
	table.clear(session.connections)
	if session.equipTrack then
		session.equipTrack:Stop(Config.Flashlight.Animations.FadeSeconds)
		session.equipTrack:Destroy()
		session.equipTrack = nil
	end
	local hand = session.character:FindFirstChild(Config.Flashlight.HandName)
	if hand then
		local grip = hand:FindFirstChild(Config.Flashlight.GripName)
		if grip then
			grip:Destroy()
		end
	end
	session.handle:Destroy()
	if session.character.Parent then
		session.character:SetAttribute(HOLD_TIME_ATTRIBUTE, nil)
		session.character:SetAttribute(EQUIP_ID_ATTRIBUTE, nil)
	end
	if animate and session.character.Parent then
		setState(session, STATE_UNEQUIPPING)
		finishUnequip(session.character, playUnequip(session))
	else
		unequipTokens[session.character] = nil
		setState(session, nil)
	end
end

local function beginSession(player: Player, character: Model, humanoid: Humanoid): boolean
	local hand = character:FindFirstChild(Config.Flashlight.HandName)
	if not hand or not hand:IsA("BasePart") then
		warnOnce("hand", "FlashlightSystem: character has no " .. Config.Flashlight.HandName .. " part, flashlight needs an R15 rig")
		return false
	end
	local handle, handlePart = cloneHandle()
	if not handle or not handlePart then
		return false
	end
	buildWorldRig(handle, handlePart)
	setHandlePhysics(handle)
	setHandleLights(handle, false)
	handle:SetAttribute(HANDLE_ATTRIBUTE, true)
	attachHandle(hand, handle, handlePart)
	unequipTokens[character] = nil

	local session: Session = {
		player = player,
		character = character,
		humanoid = humanoid,
		handle = handle,
		handlePart = handlePart,
		equipTrack = nil,
		held = false,
		lit = Config.Flashlight.LightOnEquip,
		closing = false,
		connections = {},
	}
	sessions[player] = session
	setState(session, STATE_EQUIPPING)

	table.insert(session.connections, humanoid.Died:Connect(function()
		endSession(player, false)
	end))
	table.insert(session.connections, character:GetAttributeChangedSignal(RAGDOLL_ATTRIBUTE):Connect(function()
		if character:GetAttribute(RAGDOLL_ATTRIBUTE) then
			endSession(player, false)
		end
	end))
	table.insert(session.connections, handle.AncestryChanged:Connect(function()
		if not handle:IsDescendantOf(character) then
			endSession(player, false)
		end
	end))

	playEquip(session)
	return true
end

local function canToggle(player: Player): (Model?, Humanoid?)
	local character = player.Character
	if not character or not character.Parent then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil, nil
	end
	if character:GetAttribute(RAGDOLL_ATTRIBUTE) then
		return nil, nil
	end
	return character, humanoid
end

local function onToggle(player: Player, wanted: boolean)
	local now = os.clock()
	local last = lastToggle[player]
	if last and now - last < Config.Flashlight.ToggleCooldown then
		return
	end
	lastToggle[player] = now

	local session = sessions[player]
	if wanted then
		if session then
			return
		end
		local character, humanoid = canToggle(player)
		if not character or not humanoid then
			return
		end
		if equipHook then
			equipHook(player)
		end
		beginSession(player, character, humanoid)
	else
		if not session then
			return
		end
		endSession(player, true)
	end
end

local function onLight(player: Player, wanted: boolean)
	local session = sessions[player]
	if not session or session.closing or session.lit == wanted then
		return
	end
	local now = os.clock()
	local last = lastLight[player]
	if last and now - last < Config.Flashlight.LightCooldown * LIGHT_RATE_SCALE then
		return
	end
	lastLight[player] = now
	session.lit = wanted
	applyLight(session)
end

function FlashlightSystem.isEquipped(player: Player): boolean
	return sessions[player] ~= nil
end

function FlashlightSystem.isOn(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.held and session.lit
end

function FlashlightSystem.turnOff(player: Player)
	endSession(player, true)
end

function FlashlightSystem.setEquipHook(hook: ((Player) -> ())?)
	equipHook = hook
end

local function onPlayerRemoving(player: Player)
	endSession(player, false)
	lastToggle[player] = nil
	lastLight[player] = nil
	local list = playerConnections[player]
	if list then
		playerConnections[player] = nil
		for _, connection in list do
			connection:Disconnect()
		end
	end
end

local function onPlayerAdded(player: Player)
	local list = {}
	playerConnections[player] = list
	table.insert(list, player.CharacterRemoving:Connect(function()
		endSession(player, false)
	end))
end

function FlashlightSystem.start()
	if isStarted then
		return
	end
	isStarted = true

	task.spawn(function()
		assetsFolder = ReplicatedStorage:WaitForChild("Assets", ASSETS_WAIT)
		if not assetsFolder then
			warnOnce("assets", "FlashlightSystem: ReplicatedStorage.Assets not found, using generated flashlight assets")
		end
	end)

	disconnectToggle = Blink.FlashlightToggle.On(onToggle)
	disconnectLight = Blink.FlashlightLight.On(onLight)
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function FlashlightSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	if disconnectToggle then
		disconnectToggle()
		disconnectToggle = nil
	end
	if disconnectLight then
		disconnectLight()
		disconnectLight = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in playerConnections do
		onPlayerRemoving(player)
	end
	for player in sessions do
		endSession(player, false)
	end
end

return FlashlightSystem
