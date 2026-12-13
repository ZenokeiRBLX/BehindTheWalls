local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local HammerHit = require(Shared:WaitForChild("Modules"):WaitForChild("HammerHit"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Server"))
local FlashlightSystem = require(script.Parent:WaitForChild("FlashlightSystem"))
local MapSystem = require(script.Parent:WaitForChild("MapSystem"))
local MonsterSystem = require(script.Parent:WaitForChild("MonsterSystem"))

local HammerSystem = {}

local SETTINGS = Config.Hammer
local TV_SETTINGS = SETTINGS.Tv
local RAGDOLL_ATTRIBUTE = "Ragdolled"
local STATE_EQUIPPING = "Equipping"
local STATE_HELD = "Held"
local STATE_UNEQUIPPING = "Unequipping"
local PROMPT_PART_NAME = "Prompt"
local FLOOR_NAME = "Floor"
local DISTANCE_SLACK = 4
local LEVEL_RADIUS = 200
local MIN_LOOK = 0.5
local MAX_LOOK = 2

HammerSystem.Impact = {
	Surface = 0,
	Crack = 1,
	Break = 2,
	QuestBreak = 3,
}

type Session = {
	character: Model,
	humanoid: Humanoid,
	held: boolean,
	lastSwing: number,
	connections: { RBXScriptConnection },
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local sessions: { [Player]: Session } = {}
local lastToggle: { [Player]: number } = {}
local lastPositions: { [Player]: Vector3 } = {}
local holder: Player? = nil
local pickup: Model? = nil
local homePosition: Vector3? = nil
local pickedCallbacks: { (Player) -> () } = {}
local brokenCallbacks: { (Model, Player, boolean) -> () } = {}
local disconnectToggle: (() -> ())? = nil
local disconnectSwing: (() -> ())? = nil
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
floorParams.IgnoreWater = true
local rng = Random.new()

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function flat(vector: Vector3): Vector3
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > 0.001 then value.Unit else Vector3.zero
end

local function activeLevelModel(): Model?
	local level = MapSystem.getActive()
	return if level and level.model.Parent then level.model else nil
end

local function inLevel(player: Player): boolean
	local level = MapSystem.getActive()
	return level ~= nil and MapSystem.getPlayerMap(player) == level.key
end

local function livingCharacter(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character or not character.Parent then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = if humanoid then humanoid.RootPart else nil
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	if character:GetAttribute(RAGDOLL_ATTRIBUTE) or character:GetAttribute(Config.IntroHole.FallingAttribute) then
		return nil, nil, nil
	end
	if character:GetAttribute(Config.Quests.Exit.ExitingAttribute) or player:GetAttribute(Config.Monsters.CaughtAttribute) then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function setState(character: Model, state: string?)
	if character.Parent then
		character:SetAttribute(SETTINGS.StateAttribute, state)
	end
end

local function stow(player: Player, animate: boolean)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	for _, connection in session.connections do
		connection:Disconnect()
	end
	table.clear(session.connections)
	local character = session.character
	if not character.Parent then
		return
	end
	character:SetAttribute(SETTINGS.SwingAttribute, nil)
	if not animate then
		setState(character, nil)
		return
	end
	setState(character, STATE_UNEQUIPPING)
	task.delay(SETTINGS.UnequipSeconds, function()
		if sessions[player] == nil and character.Parent and character:GetAttribute(SETTINGS.StateAttribute) == STATE_UNEQUIPPING then
			setState(character, nil)
		end
	end)
end

local function equip(player: Player)
	if holder ~= player or sessions[player] then
		return
	end
	local character, humanoid = livingCharacter(player)
	if not character or not humanoid then
		return
	end
	if FlashlightSystem.isEquipped(player) then
		FlashlightSystem.turnOff(player)
	end
	local session: Session = {
		character = character,
		humanoid = humanoid,
		held = false,
		lastSwing = 0,
		connections = {},
	}
	sessions[player] = session
	setState(character, STATE_EQUIPPING)
	table.insert(session.connections, character:GetAttributeChangedSignal(RAGDOLL_ATTRIBUTE):Connect(function()
		if character:GetAttribute(RAGDOLL_ATTRIBUTE) then
			stow(player, false)
		end
	end))
	task.delay(SETTINGS.EquipSeconds, function()
		if sessions[player] == session and character.Parent then
			session.held = true
			setState(character, STATE_HELD)
		end
	end)
end

local function floorBelow(position: Vector3): number?
	local model = activeLevelModel()
	local floor = if model then model:FindFirstChild(FLOOR_NAME) else nil
	if not floor then
		return nil
	end
	floorParams.FilterDescendantsInstances = { floor }
	local probe = SETTINGS.Pickup.FloorProbe
	local hit = Workspace:Raycast(position + Vector3.yAxis * probe, Vector3.yAxis * -(probe * 2), floorParams)
	return if hit then hit.Position.Y else nil
end

local function hoverAt(position: Vector3): Vector3?
	local model = activeLevelModel()
	if not model then
		return nil
	end
	local origin = model:GetAttribute(Config.Maps.OriginAttribute)
	if typeof(origin) == "Vector3" then
		local offset = position - origin
		if Vector2.new(offset.X, offset.Z).Magnitude > LEVEL_RADIUS then
			return nil
		end
	end
	local floorY = floorBelow(position)
	if not floorY then
		return nil
	end
	return Vector3.new(position.X, floorY + SETTINGS.Pickup.HoverHeight, position.Z)
end

local function destroyPickup()
	local current = pickup
	pickup = nil
	if current then
		current:Destroy()
	end
	Workspace:SetAttribute(Config.Quests.Hammer.TargetAttribute, nil)
end

local take: (Player) -> ()

function HammerSystem.spawnPickup(position: Vector3, source: Instance?)
	destroyPickup()
	if not homePosition then
		homePosition = position
	end
	local settings = SETTINGS.Pickup
	local model = Instance.new("Model")
	model.Name = SETTINGS.ItemName .. "Pickup"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local part = Instance.new("Part")
	part.Name = PROMPT_PART_NAME
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1.2, 2.4, 1.2)
	part.CFrame = CFrame.new(position)
	part.Parent = model
	model.PrimaryPart = part
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = settings.ActionText
	prompt.ObjectText = settings.ObjectText
	prompt.HoldDuration = settings.HoldSeconds
	prompt.MaxActivationDistance = settings.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = part
	if source then
		local reference = Instance.new("ObjectValue")
		reference.Name = SETTINGS.PickupSourceName
		reference.Value = source
		reference.Parent = model
	end
	model:SetAttribute(SETTINGS.SpawnedAtAttribute, serverNow())
	model:AddTag(SETTINGS.PickupTag)
	model.Parent = activeLevelModel() or Workspace
	pickup = model
	prompt.Triggered:Connect(function(player)
		take(player)
	end)
	Workspace:SetAttribute(Config.Quests.Hammer.TargetAttribute, position)
end

take = function(player: Player)
	local current = pickup
	if holder or not current or not current.Parent or not inLevel(player) then
		return
	end
	local _, _, root = livingCharacter(player)
	local part = current.PrimaryPart
	if not root or not part then
		return
	end
	if (root.Position - part.Position).Magnitude > SETTINGS.Pickup.PromptDistance + DISTANCE_SLACK then
		return
	end
	holder = player
	player:SetAttribute(SETTINGS.OwnerAttribute, true)
	destroyPickup()
	for _, callback in pickedCallbacks do
		task.spawn(callback, player)
	end
	if SETTINGS.EquipOnPickup then
		equip(player)
	end
end

local function drop(player: Player, position: Vector3?)
	if holder ~= player then
		return
	end
	holder = nil
	player:SetAttribute(SETTINGS.OwnerAttribute, nil)
	stow(player, false)
	local spot = if position then hoverAt(position) else nil
	spot = spot or homePosition
	if spot then
		HammerSystem.spawnPickup(spot, nil)
	end
end

local function crackTv(tv: Model, damage: number)
	local glass = tv:FindFirstChild(Config.SignalMaze.Screens.GlassName)
	local gui = if glass then glass:FindFirstChild(Config.SignalMaze.Screens.GuiName) else nil
	if not glass or not glass:IsA("BasePart") or not gui or not gui:IsA("SurfaceGui") then
		return
	end
	local cracks = gui:FindFirstChild(TV_SETTINGS.CracksName)
	if not cracks then
		local frame = Instance.new("Frame")
		frame.Name = TV_SETTINGS.CracksName
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.ZIndex = 20
		frame.Parent = gui
		cracks = frame
	end
	local aspect = math.max(glass.Size.X / math.max(glass.Size.Y, 0.01), 0.1)
	local cx = rng:NextNumber(0.3, 0.7)
	local cy = rng:NextNumber(0.3, 0.7)
	local lines = TV_SETTINGS.CrackLines + (damage - 1) * 3
	for index = 1, lines do
		local angle = (index / lines) * math.pi * 2 + rng:NextNumber(-0.35, 0.35)
		local length = rng:NextNumber(0.25, 0.75)
		local dx = length * math.cos(angle) / aspect
		local dy = length * math.sin(angle)
		local line = Instance.new("Frame")
		line.Name = "Crack"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(cx + dx / 2, cy + dy / 2)
		line.Size = UDim2.fromScale(length / aspect, TV_SETTINGS.CrackThickness * rng:NextNumber(0.6, 1.4))
		line.Rotation = math.deg(angle)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = TV_SETTINGS.CrackColor
		line.BackgroundTransparency = TV_SETTINGS.CrackTransparency
		line.ZIndex = 21
		line.Parent = cracks
	end
end

local function addShards(glass: BasePart)
	local size = glass.Size
	for index = 1, TV_SETTINGS.ShardCount do
		local edge = index % 4
		local along = rng:NextNumber(-0.42, 0.42)
		local inset = rng:NextNumber(0.05, 0.16)
		local x, y
		if edge == 0 then
			x, y = along * size.X, (0.5 - inset) * size.Y
		elseif edge == 1 then
			x, y = along * size.X, -(0.5 - inset) * size.Y
		elseif edge == 2 then
			x, y = (0.5 - inset) * size.X, along * size.Y
		else
			x, y = -(0.5 - inset) * size.X, along * size.Y
		end
		local shard = Instance.new("WedgePart")
		shard.Name = TV_SETTINGS.ShardName
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanTouch = false
		shard.CanQuery = false
		shard.CastShadow = false
		shard.Material = Enum.Material.Glass
		shard.Color = TV_SETTINGS.ShardColor
		shard.Transparency = TV_SETTINGS.ShardTransparency
		shard.Size = Vector3.new(0.03, rng:NextNumber(0.25, 0.7) * size.Y * 0.5, rng:NextNumber(0.2, 0.5) * size.X * 0.4)
		shard.CFrame = glass.CFrame
			* CFrame.new(x, y, -size.Z / 2 - 0.01)
			* CFrame.Angles(0, math.rad(90), 0)
			* CFrame.Angles(math.rad(rng:NextNumber(0, 360)), 0, 0)
		shard.Parent = glass
	end
end

local function addSparks(glass: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Name = "HammerSparks"
	attachment.Position = Vector3.new(0, 0, -glass.Size.Z / 2)
	attachment.Parent = glass
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Sparks"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(TV_SETTINGS.SparkColor)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.25, 0.6)
	emitter.Speed = NumberRange.new(4, 10)
	emitter.SpreadAngle = Vector2.new(45, 45)
	emitter.Acceleration = Vector3.new(0, -Workspace.Gravity * 0.15, 0)
	emitter.Rate = TV_SETTINGS.SparkRate
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Parent = attachment
end

local function breakTv(tv: Model)
	tv:SetAttribute(TV_SETTINGS.BrokenAttribute, true)
	tv:RemoveTag(Config.SignalMaze.ScreenTag)
	local glass = tv:FindFirstChild(Config.SignalMaze.Screens.GlassName)
	if not glass or not glass:IsA("BasePart") then
		return
	end
	for _, child in glass:GetChildren() do
		if child:IsA("SurfaceGui") or child:IsA("Light") then
			child.Enabled = false
		elseif child:IsA("Sound") then
			child:Destroy()
		end
	end
	glass.Color = TV_SETTINGS.HoleColor
	glass.Material = Enum.Material.SmoothPlastic
	glass.Reflectance = 0
	addShards(glass)
	addSparks(glass)
end

local function damageTv(tv: Model, player: Player): number
	if tv:GetAttribute(TV_SETTINGS.BrokenAttribute) then
		return HammerSystem.Impact.Surface
	end
	local quest = tv:GetAttribute(Config.Quests.Tvs.Attribute) ~= nil
	local needed = if quest then TV_SETTINGS.QuestHits else TV_SETTINGS.Hits
	local previous = tv:GetAttribute(TV_SETTINGS.DamageAttribute)
	local damage = (if type(previous) == "number" then previous else 0) + 1
	tv:SetAttribute(TV_SETTINGS.DamageAttribute, damage)
	if damage < needed then
		crackTv(tv, damage)
		return HammerSystem.Impact.Crack
	end
	breakTv(tv)
	for _, callback in brokenCallbacks do
		task.spawn(callback, tv, player, quest)
	end
	return if quest then HammerSystem.Impact.QuestBreak else HammerSystem.Impact.Break
end

local function resolveHit(player: Player, session: Session, look: Vector3)
	if sessions[player] ~= session or not session.character.Parent then
		return
	end
	local model = activeLevelModel()
	if not model then
		return
	end
	local character = session.character
	local head = character:FindFirstChild("Head")
	local root = session.humanoid.RootPart
	if not root then
		return
	end
	local origin = if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.yAxis * 1.5
	local swing = SETTINGS.Swing
	local hit = HammerHit.cast(model, origin, look)
	if not hit then
		return
	end
	local tv = hit.tv
	local kind = if tv then damageTv(tv, player) else HammerSystem.Impact.Surface
	MonsterSystem.makeNoise(player, if kind == HammerSystem.Impact.Surface then swing.Noise * 0.6 else swing.Noise)
	Blink.HammerImpact.FireAll({
		userId = player.UserId,
		position = hit.position,
		normal = hit.normal,
		kind = kind,
	})
end

local function validLook(look: any): Vector3?
	if typeof(look) ~= "Vector3" then
		return nil
	end
	local vector = look :: Vector3
	if vector.X ~= vector.X or vector.Y ~= vector.Y or vector.Z ~= vector.Z then
		return nil
	end
	local magnitude = vector.Magnitude
	if magnitude < MIN_LOOK or magnitude > MAX_LOOK then
		return nil
	end
	return vector.Unit
end

local function onSwing(player: Player, look: Vector3)
	local session = sessions[player]
	if not session or not session.held then
		return
	end
	local direction = validLook(look)
	local swing = SETTINGS.Swing
	local now = os.clock()
	if not direction or now - session.lastSwing < swing.Cooldown * 0.85 then
		return
	end
	local character, _, root = livingCharacter(player)
	if not character or character ~= session.character or not root then
		return
	end
	session.lastSwing = now
	character:SetAttribute(SETTINGS.SwingAttribute, serverNow())
	MonsterSystem.makeNoise(player, swing.SwingNoise)
	local facing = flat(root.CFrame.LookVector)
	local aim = flat(direction)
	if aim ~= Vector3.zero and facing ~= Vector3.zero and facing:Dot(aim) < math.cos(math.rad(swing.MaxYawDegrees)) then
		return
	end
	task.delay(swing.WindupSeconds + swing.StrikeSeconds * swing.HitFraction, resolveHit, player, session, direction)
end

local function onToggle(player: Player, wanted: boolean)
	local now = os.clock()
	local last = lastToggle[player]
	if last and now - last < SETTINGS.ToggleCooldown then
		return
	end
	lastToggle[player] = now
	if wanted then
		equip(player)
	else
		stow(player, true)
	end
end

local function watchCharacter(player: Player, character: Model)
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid or not humanoid:IsA("Humanoid") or player.Character ~= character then
			return
		end
		humanoid.Died:Once(function()
			local root = humanoid.RootPart
			drop(player, if root then root.Position else lastPositions[player])
		end)
	end)
end

local function onPlayerAdded(player: Player)
	if playerConnections[player] then
		return
	end
	local list: { RBXScriptConnection } = {}
	playerConnections[player] = list
	table.insert(list, player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end))
	table.insert(list, player.CharacterRemoving:Connect(function()
		stow(player, false)
	end))
	if player.Character then
		watchCharacter(player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	drop(player, lastPositions[player])
	stow(player, false)
	lastToggle[player] = nil
	lastPositions[player] = nil
	local list = playerConnections[player]
	if list then
		playerConnections[player] = nil
		for _, connection in list do
			connection:Disconnect()
		end
	end
end

local function trackPositions()
	local current = holder
	if not current then
		return
	end
	local character = current.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") and inLevel(current) then
		lastPositions[current] = root.Position
	end
end

function HammerSystem.getHolder(): Player?
	return holder
end

function HammerSystem.hasPickup(): boolean
	return pickup ~= nil and pickup.Parent ~= nil
end

function HammerSystem.onPickedUp(callback: (Player) -> ())
	table.insert(pickedCallbacks, callback)
end

function HammerSystem.onTvBroken(callback: (Model, Player, boolean) -> ())
	table.insert(brokenCallbacks, callback)
end

function HammerSystem.release(player: Player)
	if holder ~= player then
		return
	end
	holder = nil
	player:SetAttribute(SETTINGS.OwnerAttribute, nil)
	stow(player, false)
end

function HammerSystem.playSound(name: string, parent: Instance, volumeScale: number?)
	local template = SoundService:FindFirstChild(name)
	if not template or not template:IsA("Sound") then
		return
	end
	local sound = template:Clone()
	sound.Volume = template.Volume * (volumeScale or 1)
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, math.max(sound.TimeLength, 1) / math.max(sound.PlaybackSpeed, 0.1) + 2)
end

function HammerSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	disconnectToggle = Blink.HammerToggle.On(onToggle)
	disconnectSwing = Blink.HammerSwing.On(onSwing)
	FlashlightSystem.setEquipHook(function(player)
		stow(player, true)
	end)
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	table.insert(connections, RunService.Heartbeat:Connect(trackPositions))
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function HammerSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	if disconnectToggle then
		disconnectToggle()
		disconnectToggle = nil
	end
	if disconnectSwing then
		disconnectSwing()
		disconnectSwing = nil
	end
	FlashlightSystem.setEquipHook(nil)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in playerConnections do
		onPlayerRemoving(player)
	end
	for player in sessions do
		stow(player, false)
	end
	destroyPickup()
	holder = nil
	homePosition = nil
end

return HammerSystem
