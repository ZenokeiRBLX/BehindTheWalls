local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local HammerSystem = require(script.Parent:WaitForChild("HammerSystem"))
local MapSystem = require(script.Parent:WaitForChild("MapSystem"))
local MatchSystem = require(script.Parent:WaitForChild("MatchSystem"))
local PlayerCollisionSystem = require(script.Parent.Parent:WaitForChild("PlayerCollisionSystem"))

local QuestSystem = {}

local SETTINGS = Config.Quests
local STOVE = SETTINGS.Stove
local TVS = SETTINGS.Tvs
local EXIT = SETTINGS.Exit
local SCREENS = Config.SignalMaze.Screens
local TV_FOLDER_NAME = "EmbeddedTVs"
local SHAFT_NAME = "EntryShaft"
local FLOOR_NAME = "Floor"
local COLLISION_NAME = "Collision"
local CELL_ATTRIBUTE = "CellSize"
local GRID_ATTRIBUTE = "GridSize"
local DEFAULT_GROUP = "Default"
local PROMPT_ATTACHMENT = "QuestPrompt"
local DISTANCE_SLACK = 4
local STAND_HEIGHT = 3
local STAND_RADIUS = 1.6

type Objective = {
	id: string?,
	goal: number?,
}

type Candidate = {
	tv: Model,
	glass: BasePart,
	normal: Vector3,
	floorY: number,
	stand: Vector3,
}

type Exit = {
	character: Model,
	groups: { [BasePart]: string },
	connection: RBXScriptConnection?,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local level: MapSystem.Level? = nil
local objectives: { Objective } = {}
local progress: { [string]: number } = {}
local pot: Instance? = nil
local stove: BasePart? = nil
local stovePrompt: ProximityPrompt? = nil
local questTvs: { [number]: Model } = {}
local exitHole: Model? = nil
local exitCenter: Vector3? = nil
local exitOpen = false
local exits: { [Player]: Exit } = {}
local pollElapsed = 0
local rng = Random.new()
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
floorParams.IgnoreWater = true
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function flat(vector: Vector3): Vector3
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > 0.001 then value.Unit else Vector3.zAxis
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function goalOf(id: string): number
	for _, objective in objectives do
		if objective.id == id then
			return objective.goal or 1
		end
	end
	return 1
end

local function hasObjective(id: string): boolean
	for _, objective in objectives do
		if objective.id == id then
			return true
		end
	end
	return false
end

local function setProgress(id: string, value: number)
	progress[id] = value
	Workspace:SetAttribute(SETTINGS.ProgressPrefix .. id, value)
end

local function isDone(id: string): boolean
	return (progress[id] or 0) >= goalOf(id)
end

local function playSound(name: string, parent: Instance, volumeScale: number?)
	HammerSystem.playSound(name, parent, volumeScale)
end

local function inLevel(player: Player): boolean
	local current = level
	return current ~= nil and MapSystem.getPlayerMap(player) == current.key
end

local function livingRoot(player: Player): (Model?, BasePart?)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil
	end
	if character:GetAttribute("Ragdolled") or character:GetAttribute(Config.IntroHole.FallingAttribute) then
		return nil, nil
	end
	return character, root
end

local function floorAt(model: Model, position: Vector3): number?
	local floor = model:FindFirstChild(FLOOR_NAME)
	if not floor then
		return nil
	end
	floorParams.FilterDescendantsInstances = { floor }
	local probe = TVS.FloorProbe
	local hit = Workspace:Raycast(position + Vector3.yAxis * probe, Vector3.yAxis * -(probe * 2), floorParams)
	return if hit then hit.Position.Y else nil
end

local function standClear(model: Model, stand: Vector3, floorY: number): boolean
	local collision = model:FindFirstChild(COLLISION_NAME)
	if not collision then
		return true
	end
	overlapParams.FilterDescendantsInstances = { collision }
	local parts = Workspace:GetPartBoundsInRadius(Vector3.new(stand.X, floorY + STAND_HEIGHT, stand.Z), STAND_RADIUS, overlapParams)
	return #parts == 0
end

local function candidates(maxGlassHeight: number, standOff: number): { Candidate }
	local current = level
	if not current then
		return {}
	end
	local model = current.model
	local folder = model:FindFirstChild(TV_FOLDER_NAME)
	local shaft = model:FindFirstChild(SHAFT_NAME)
	local list: { Candidate } = {}
	if not folder then
		return list
	end
	for _, tv in folder:GetChildren() do
		if not tv:IsA("Model") or not tv:HasTag(Config.SignalMaze.ScreenTag) then
			continue
		end
		if shaft and tv:IsDescendantOf(shaft) then
			continue
		end
		if tv:GetAttribute(TVS.Attribute) ~= nil or tv:GetAttribute(Config.Hammer.Tv.BrokenAttribute) then
			continue
		end
		local glass = tv:FindFirstChild(SCREENS.GlassName)
		if not glass or not glass:IsA("BasePart") then
			continue
		end
		local normal = flat(tv:GetPivot().LookVector)
		local stand = glass.Position + normal * standOff
		local floorY = floorAt(model, stand)
		if not floorY then
			continue
		end
		local bottom = glass.Position.Y - glass.Size.Y / 2
		if bottom - floorY > maxGlassHeight then
			continue
		end
		if not standClear(model, stand, floorY) then
			continue
		end
		table.insert(list, { tv = tv, glass = glass, normal = normal, floorY = floorY, stand = stand })
	end
	return list
end

local function shuffle<T>(list: { T })
	for index = #list, 2, -1 do
		local other = rng:NextInteger(1, index)
		list[index], list[other] = list[other], list[index]
	end
end

local function entryPosition(): Vector3?
	local current = level
	return if current then current.entry.Position else nil
end

local function cornerOptions(model: Model, pool: { Candidate }): { Candidate }
	local settings = Config.Hammer.Pickup.Corner
	local origin = model:GetAttribute(Config.Maps.OriginAttribute)
	local cell = model:GetAttribute(CELL_ATTRIBUTE)
	local size = model:GetAttribute(GRID_ATTRIBUTE)
	if not settings.Enabled or typeof(origin) ~= "Vector3" or type(cell) ~= "number" or type(size) ~= "number" then
		return {}
	end
	local reach = (size - 1) * cell / 2
	local radius = settings.RadiusCells * cell
	local signs = { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) }
	shuffle(signs)
	for _, sign in signs do
		local corner = origin + Vector3.new(sign.X * reach, 0, sign.Y * reach)
		local near: { Candidate } = {}
		for _, candidate in pool do
			if flatDistance(candidate.stand, corner) <= radius then
				table.insert(near, candidate)
			end
		end
		if #near > 0 then
			return near
		end
	end
	return {}
end

local function spawnHammer()
	local current = level
	if not current or not current.model.Parent or HammerSystem.hasPickup() or HammerSystem.getHolder() then
		return
	end
	local settings = Config.Hammer.Pickup
	local stovePosition = if stove then stove.Position else current.model:GetPivot().Position
	local entry = entryPosition()
	local pool: { Candidate } = {}
	local options: { Candidate } = {}
	for _, candidate in candidates(settings.MaxGlassHeight, settings.StandOff) do
		local fromStove = flatDistance(candidate.stand, stovePosition)
		if fromStove < settings.MinStoveDistance then
			continue
		end
		if entry and flatDistance(candidate.stand, entry) < settings.MinEntryDistance then
			continue
		end
		table.insert(pool, candidate)
		if fromStove <= settings.MaxStoveDistance then
			table.insert(options, candidate)
		end
	end
	local corner = cornerOptions(current.model, pool)
	if #corner > 0 then
		options = corner
	end
	if #options == 0 then
		local floorY = floorAt(current.model, stovePosition) or stovePosition.Y
		local fallback = stovePosition + Vector3.zAxis * 6
		HammerSystem.spawnPickup(Vector3.new(fallback.X, floorY + settings.HoverHeight, fallback.Z), nil)
		return
	end
	local chosen = options[rng:NextInteger(1, #options)]
	local position = Vector3.new(chosen.stand.X, chosen.floorY + settings.HoverHeight, chosen.stand.Z)
	HammerSystem.spawnPickup(position, chosen.tv)
	playSound(Config.Hammer.Audio.StaticName, chosen.glass, 1.4)
	playSound(Config.Hammer.Audio.SparkName, chosen.glass, 1)
end

local function decorateTv(tv: Model, glass: BasePart)
	local light = glass:FindFirstChildWhichIsA("Light")
	if light then
		light.Color = TVS.LightColor
	end
	local gui = glass:FindFirstChild(SCREENS.GuiName)
	if gui and gui:IsA("SurfaceGui") then
		local tint = Instance.new("Frame")
		tint.Name = TVS.TintName
		tint.Size = UDim2.fromScale(1, 1)
		tint.BorderSizePixel = 0
		tint.BackgroundColor3 = TVS.TintColor
		tint.BackgroundTransparency = TVS.TintTransparency
		tint.ZIndex = 8
		tint.Parent = gui
		local text = Instance.new("TextLabel")
		text.Name = TVS.TextName
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5)
		text.Size = UDim2.fromScale(0.9, 0.62)
		text.BackgroundTransparency = 1
		text.Text = TVS.Text
		text.TextScaled = true
		text.TextColor3 = TVS.TextColor
		text.FontFace = Font.new(TVS.Font, Enum.FontWeight.Bold)
		text.ZIndex = 9
		local stroke = Instance.new("UIStroke")
		stroke.Color = TVS.StrokeColor
		stroke.Thickness = 3
		stroke.Parent = text
		text.Parent = gui
	end
	local template = SoundService:FindFirstChild(TVS.SignalName)
	if template and template:IsA("Sound") then
		local sound = template:Clone()
		sound.Name = TVS.SignalName
		sound.Looped = true
		sound.Volume = template.Volume * TVS.SignalVolumeScale
		sound.RollOffMaxDistance = TVS.SignalMaxDistance
		sound.Parent = glass
		sound:Play()
	end
end

local function markQuestTvs()
	local current = level
	if not current or next(questTvs) then
		return
	end
	local entry = entryPosition()
	local pool: { Candidate } = {}
	for _, candidate in candidates(TVS.MaxGlassHeight, Config.Hammer.Pickup.StandOff) do
		if entry and flatDistance(candidate.stand, entry) < TVS.MinEntryDistance then
			continue
		end
		if exitCenter and flatDistance(candidate.stand, exitCenter) < TVS.MinHoleDistance then
			continue
		end
		table.insert(pool, candidate)
	end
	local chosen: { Candidate } = {}
	local spacing = TVS.MinSpacing
	for _ = 1, 6 do
		table.clear(chosen)
		shuffle(pool)
		for _, candidate in pool do
			local ok = true
			for _, other in chosen do
				if flatDistance(candidate.stand, other.stand) < spacing then
					ok = false
					break
				end
			end
			if ok then
				table.insert(chosen, candidate)
				if #chosen >= TVS.Count then
					break
				end
			end
		end
		if #chosen >= TVS.Count then
			break
		end
		spacing *= 0.75
	end
	if #chosen < TVS.Count then
		warn(("QuestSystem: only %d of %d TVs could be marked in %s"):format(#chosen, TVS.Count, current.key))
	end
	for index, candidate in chosen do
		questTvs[index] = candidate.tv
		candidate.tv:SetAttribute(TVS.Attribute, index)
		candidate.tv:AddTag(TVS.Tag)
		decorateTv(candidate.tv, candidate.glass)
		Workspace:SetAttribute(TVS.TargetPrefix .. index, candidate.glass.Position + candidate.normal * 0.5)
	end
	if #chosen < goalOf(TVS.Id) then
		objectives = table.clone(objectives)
		for index, objective in objectives do
			if objective.id == TVS.Id then
				objectives[index] = { id = objective.id, goal = #chosen }
			end
		end
		Workspace:SetAttribute(SETTINGS.ProgressPrefix .. TVS.Id .. SETTINGS.GoalSuffix, #chosen)
	end
end

local function setExitCollision(enabled: boolean)
	local hole = exitHole
	local collision = if hole then hole:FindFirstChild(EXIT.CollisionName) else nil
	if not collision then
		return
	end
	local parts = if collision:IsA("BasePart") then { collision } else collision:GetDescendants()
	for _, part in parts do
		if part:IsA("BasePart") then
			part.CanCollide = enabled
		end
	end
end

local function openExit()
	local hole = exitHole
	local center = exitCenter
	if exitOpen or not hole or not center then
		return
	end
	exitOpen = true
	hole:SetAttribute(EXIT.OpenedAtAttribute, serverNow())
	hole:SetAttribute(EXIT.OpenAttribute, true)
	local anchor = hole:FindFirstChild(EXIT.CenterName, true) or hole.PrimaryPart
	if anchor then
		playSound(EXIT.Audio.OpenName, anchor, 1)
		playSound(EXIT.Audio.SquelchName, anchor, 1)
	end
	task.delay(EXIT.Open.Seconds * 0.5, setExitCollision, false)
	Workspace:SetAttribute(EXIT.TargetAttribute, center + Vector3.yAxis)
end

local function onHammerFound(_player: Player)
	if (progress[Config.Quests.Hammer.Id] or 0) >= 1 then
		return
	end
	setProgress(Config.Quests.Hammer.Id, 1)
	markQuestTvs()
end

local function onTvBroken(tv: Model, _player: Player, quest: boolean)
	if not quest then
		return
	end
	tv:RemoveTag(TVS.Tag)
	local index = tv:GetAttribute(TVS.Attribute)
	if type(index) == "number" then
		questTvs[index] = nil
		Workspace:SetAttribute(TVS.TargetPrefix .. index, nil)
	end
	local glass = tv:FindFirstChild(SCREENS.GlassName)
	if glass then
		local sound = glass:FindFirstChild(TVS.SignalName)
		if sound then
			sound:Destroy()
		end
	end
	setProgress(TVS.Id, (progress[TVS.Id] or 0) + 1)
	if isDone(TVS.Id) then
		openExit()
	end
end

local function turnOffStove(player: Player)
	local current = pot
	local part = stove
	if not current or not part or isDone(STOVE.Id) or not inLevel(player) then
		return
	end
	local _, root = livingRoot(player)
	if not root or (root.Position - part.Position).Magnitude > STOVE.Distance + DISTANCE_SLACK then
		return
	end
	current:SetAttribute(Config.FleshPot.BoilingAttribute, false)
	setProgress(STOVE.Id, 1)
	Workspace:SetAttribute(STOVE.TargetAttribute, nil)
	if stovePrompt then
		stovePrompt.Enabled = false
	end
	playSound(STOVE.Audio.OffName, part, 1)
	task.delay(Config.Hammer.Pickup.SpawnDelay, spawnHammer)
end

local function setupStove(model: Model)
	for _, tagged in CollectionService:GetTagged(Config.FleshPot.Tag) do
		if tagged:IsDescendantOf(model) then
			pot = tagged
			break
		end
	end
	local current = pot
	if not current then
		warn("QuestSystem: no " .. Config.FleshPot.Tag .. " in " .. model:GetFullName())
		return
	end
	local part = current:FindFirstChild(STOVE.PartName, true)
	if not part or not part:IsA("BasePart") then
		warn("QuestSystem: the flesh pot has no " .. STOVE.PartName .. " part")
		return
	end
	stove = part
	local front = part.Position
		+ Vector3.zAxis * (part.ExtentsSize.Z / 2 + STOVE.FrontOffset)
		+ Vector3.yAxis * STOVE.Height
	local attachment = Instance.new("Attachment")
	attachment.Name = PROMPT_ATTACHMENT
	attachment.Parent = part
	attachment.WorldPosition = front
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = STOVE.ActionText
	prompt.ObjectText = STOVE.ObjectText
	prompt.HoldDuration = STOVE.HoldSeconds
	prompt.MaxActivationDistance = STOVE.Distance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = attachment
	stovePrompt = prompt
	table.insert(connections, prompt.Triggered:Connect(turnOffStove))
	if current:GetAttribute(Config.FleshPot.BoilingAttribute) == false then
		setProgress(STOVE.Id, 1)
		prompt.Enabled = false
		task.defer(spawnHammer)
	else
		Workspace:SetAttribute(STOVE.TargetAttribute, front)
	end
end

local function setupExit(model: Model)
	for _, tagged in CollectionService:GetTagged(EXIT.Tag) do
		if tagged:IsA("Model") and tagged:IsDescendantOf(model) then
			exitHole = tagged
			break
		end
	end
	local hole = exitHole
	if not hole then
		warn("QuestSystem: no " .. EXIT.Tag .. " model in " .. model:GetFullName() .. ", the level has no exit")
		return
	end
	local anchor = hole:FindFirstChild(EXIT.CenterName, true)
	exitCenter = if anchor and anchor:IsA("BasePart") then anchor.Position else hole:GetPivot().Position
	hole:SetAttribute(EXIT.OpenAttribute, false)
	hole:SetAttribute(EXIT.OpenedAtAttribute, nil)
	setExitCollision(true)
end

local function registerGroup()
	local name = Config.IntroHole.CollisionGroup
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
	PhysicsService:CollisionGroupSetCollidable(name, DEFAULT_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(name, name, false)
	PhysicsService:CollisionGroupSetCollidable(name, PlayerCollisionSystem.register(), false)
end

local function claim(exit: Exit, instance: Instance)
	if not instance:IsA("BasePart") or exit.groups[instance] ~= nil then
		return
	end
	local group = Config.IntroHole.CollisionGroup
	exit.groups[instance] = if instance.CollisionGroup == group or instance.CollisionGroup == DEFAULT_GROUP then Config.Collision.PlayerGroup else instance.CollisionGroup
	instance.CollisionGroup = group
end

local function finishExit(player: Player, exit: Exit)
	if exits[player] ~= exit then
		return
	end
	local character = exit.character
	local root = character:FindFirstChild("HumanoidRootPart")
	local center = exitCenter
	if character.Parent and root and root:IsA("BasePart") and center then
		root.Anchored = true
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(CFrame.new(center - Vector3.yAxis * EXIT.ParkDepth))
	end
	MapSystem.setPlayerMap(player, nil)
	player:SetAttribute(EXIT.EscapedAttribute, true)
	task.delay(math.max(EXIT.ReturnSeconds - EXIT.FallSeconds, 0), function()
		if player.Parent then
			MatchSystem.returnToLobby({ player })
		end
	end)
end

local function beginExit(player: Player, character: Model)
	local exit: Exit = { character = character, groups = {}, connection = nil }
	exits[player] = exit
	for _, descendant in character:GetDescendants() do
		claim(exit, descendant)
	end
	exit.connection = character.DescendantAdded:Connect(function(descendant)
		claim(exit, descendant)
	end)
	HammerSystem.release(player)
	character:SetAttribute(EXIT.ExitingAttribute, serverNow())
	task.delay(EXIT.FallSeconds, finishExit, player, exit)
end

local function clearExit(player: Player)
	local exit = exits[player]
	if not exit then
		return
	end
	exits[player] = nil
	if exit.connection then
		exit.connection:Disconnect()
	end
	for part, group in exit.groups do
		if part.Parent then
			part.CollisionGroup = group
		end
	end
end

local function poll(dt: number)
	pollElapsed += dt
	if pollElapsed < EXIT.PollSeconds then
		return
	end
	pollElapsed = 0
	local center = exitCenter
	if not exitOpen or not center then
		return
	end
	for _, player in Players:GetPlayers() do
		if exits[player] or not inLevel(player) then
			continue
		end
		local character, root = livingRoot(player)
		if not character or not root then
			continue
		end
		local offset = root.Position - center
		if offset.Y > EXIT.TriggerHeight or offset.Y < -EXIT.TriggerDepth then
			continue
		end
		if Vector2.new(offset.X, offset.Z).Magnitude <= EXIT.TriggerRadius then
			beginExit(player, character)
		end
	end
end

function QuestSystem.getProgress(id: string): number
	return progress[id] or 0
end

function QuestSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	local current = MapSystem.getActive()
	if not current then
		return
	end
	local settings = (Config.Maps.Levels :: any)[current.key]
	local list = if settings then settings.Objectives else nil
	if not list then
		return
	end
	level = current
	for _, objective in list do
		table.insert(objectives, { id = objective.id, goal = objective.goal })
		if objective.id then
			setProgress(objective.id, 0)
		end
	end
	Workspace:SetAttribute(SETTINGS.LevelAttribute, current.key)
	registerGroup()
	setupExit(current.model)
	if hasObjective(STOVE.Id) then
		setupStove(current.model)
	end
	HammerSystem.onPickedUp(onHammerFound)
	HammerSystem.onTvBroken(onTvBroken)
	table.insert(connections, RunService.Heartbeat:Connect(poll))
	table.insert(connections, Players.PlayerRemoving:Connect(clearExit))
	table.insert(connections, Players.PlayerAdded:Connect(function(player)
		table.insert(connections, player.CharacterRemoving:Connect(function()
			clearExit(player)
		end))
	end))
	for _, player in Players:GetPlayers() do
		table.insert(connections, player.CharacterRemoving:Connect(function()
			clearExit(player)
		end))
	end
end

function QuestSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in exits do
		clearExit(player)
	end
	level = nil
	table.clear(objectives)
	table.clear(progress)
	table.clear(questTvs)
	pot = nil
	stove = nil
	stovePrompt = nil
	exitHole = nil
	exitCenter = nil
	exitOpen = false
end

return QuestSystem
