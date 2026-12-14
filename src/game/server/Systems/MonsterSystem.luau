local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules")
local Config = require(Modules:WaitForChild("Config"))
local MonsterPath = require(Modules:WaitForChild("MonsterPath"))
local Noise = require(Modules:WaitForChild("Noise"))
local MazeGraph = require(script.Parent.Parent.Parent:WaitForChild("Modules"):WaitForChild("MazeGraph"))
local MapSystem = require(script.Parent:WaitForChild("MapSystem"))

local MonsterSystem = {}

local SETTINGS = Config.Monsters
local HIDDEN = "Hidden"
local EMERGING = "Emerging"
local ROAMING = "Roaming"
local NOTICING = "Noticing"
local CHASING = "Chasing"
local SEARCHING = "Searching"
local ATTACKING = "Attacking"
local CAUGHT = "Caught"
local RETREATING = "Retreating"
local ENTERING = "Entering"
local CLIMBING = "Climbing"
local DROPPING = "Dropping"
local VANISHED = "Vanished"
local LURKING = "Lurking"
local TV_KIND = "Tv"
local FLANKING = "Flanking"
local AMBUSHING = "Ambushing"
local FERAL = "Feral"
local CUNNING = "Cunning"
local ROOT_NAME = "HumanoidRootPart"
local COLLISION_NAME = "Collision"
local FLOOR_NAME = "Floor"
local FLOOR_PROBE = 40
local FACE_RATE = 8
local SEARCH_WANDER = 15
local NEAR_ENTER_DISTANCE = 14
local LEAD_MIN_SPEED = 1
local WALL_NORMAL_LIMIT = 0.3
local PLANE_TOLERANCE = 1.5
local MIN_CLIMB_HEIGHT = 4
local EYE_INSET = 0.5
local SCREEN_INSET = 1.25
local GROUND_UP = 0.9
local GROUND_SLACK = 0.8
local EPSILON = 0.001
local UP = Vector3.yAxis
local CLIMB_TURNS = { 0, 40, -40, 80, -80, 130, -130, 180 }
local DISABLED_STATES = {
	Enum.HumanoidStateType.Jumping,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Flying,
}

type Spot = {
	tv: Model,
	glass: Vector3,
	normal: Vector3,
	floorY: number,
	housingBottom: number,
	wallOffset: number?,
	stand: CFrame,
}

type Pose = {
	cframe: CFrame,
	kind: string,
	hold: number?,
}

type ClimbOptions = {
	directions: { Vector3 }?,
	height: { number }?,
	minRoom: number?,
	watch: Vector3?,
}

type FlankPlan = {
	route: { number },
	intercept: number,
	ambush: Vector3,
	face: Vector3,
	approach: Vector3,
}

type Victim = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: Vector3,
}

type Kinematic = {
	keys: { MonsterPath.Key },
	start: number,
	finish: number,
	holding: boolean,
}

type Monster = {
	key: string,
	settings: any,
	level: string,
	levelModel: Model,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	rootHeight: number,
	spots: { Spot },
	collision: Instance?,
	surfaces: { Instance },
	obstacles: { Instance },
	floorMin: Vector2,
	floorMax: Vector2,
	floorY: number,
	state: string,
	stateStart: number,
	target: Player?,
	lastSeen: Vector3?,
	lastSeenAt: number,
	noticed: { [Player]: number },
	waypoints: { PathWaypoint },
	waypointIndex: number,
	pathBusy: boolean,
	pathToken: number,
	pathFailures: number,
	pathLength: number,
	chaseHopAt: number,
	nextRepath: number,
	emergeAt: number,
	viewWaitUntil: number?,
	nextHopAt: number,
	climbAt: number,
	hopTarget: Player?,
	lureAt: number?,
	lureTarget: Player?,
	chaseAfterEmerge: boolean,
	retreatSpot: Spot?,
	resumeState: string,
	activeSince: number?,
	progressAt: number,
	progressPosition: Vector3,
	searchUntil: number,
	searchGoal: Vector3?,
	thinkElapsed: number,
	kinematic: Kinematic?,
	pathId: number,
	trickAt: number,
	trickArmed: Player?,
	trickBehindSince: number?,
	trickUntil: number,
	trickArmedAt: number,
	trickAhead: Vector3?,
	noticeHold: number?,
	graph: MazeGraph.Graph?,
	phase: string,
	phaseUntil: number,
	flankAt: number,
	flankPoints: { Vector3 },
	flankCell: number?,
	flankFace: Vector3?,
	flankApproach: Vector3?,
	flankCheckAt: number,
	ambushUntil: number,
	perched: boolean,
	searchHeard: Vector3?,
	lastHeading: Vector3?,
	rng: Random,
}

type Lurk = {
	spot: Spot,
	victim: Player,
	strikeAt: number,
}

type GrabMemory = {
	armed: boolean,
	nextAt: number,
	lurk: Lurk?,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local monsters: { Monster } = {}
local grabStates: { [Monster]: GrabMemory } = setmetatable({}, { __mode = "k" }) :: any
local noiseStates: { [Player]: Noise.State } = {}
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

local function flat(vector: Vector3): Vector3
	local value = Vector3.new(vector.X, 0, vector.Z)
	return if value.Magnitude > EPSILON then value.Unit else Vector3.zAxis
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function range(rng: Random, values: { number }): number
	return rng:NextNumber(values[1], values[2])
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function frame(position: Vector3, forward: Vector3, up: Vector3): CFrame
	return CFrame.lookAt(position, position + forward, up)
end

local function cast(list: { Instance }, origin: Vector3, direction: Vector3): RaycastResult?
	if #list == 0 or direction.Magnitude < EPSILON then
		return nil
	end
	castParams.FilterDescendantsInstances = list
	return Workspace:Raycast(origin, direction, castParams)
end

local function monstersFolder(): Instance
	local folder = Workspace:FindFirstChild(SETTINGS.FolderName)
	if folder then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = SETTINGS.FolderName
	created.Parent = Workspace
	return created
end

local function findTemplate(name: string): Model?
	local storage = ServerStorage:FindFirstChild(SETTINGS.StorageName)
	local stored = if storage then storage:FindFirstChild(name) else nil
	if stored and stored:IsA("Model") then
		return stored
	end
	local placed = Workspace:FindFirstChild(name)
	if placed and placed:IsA("Model") then
		warn(("MonsterSystem: Workspace.%s should live in ServerStorage.%s; moving it there for this server"):format(name, SETTINGS.StorageName))
		if not storage then
			storage = Instance.new("Folder")
			storage.Name = SETTINGS.StorageName
			storage.Parent = ServerStorage
		end
		placed.Parent = storage
		return placed
	end
	warn(("MonsterSystem: ServerStorage.%s.%s not found"):format(SETTINGS.StorageName, name))
	return nil
end

local function setTrick(monster: Monster, player: Player?)
	monster.trickArmed = player
	monster.trickBehindSince = nil
	monster.trickArmedAt = os.clock()
	monster.model:SetAttribute(SETTINGS.TrickAttribute, if player then player.UserId else nil)
end

local function setState(monster: Monster, state: string, target: Player?)
	if state ~= CHASING and monster.trickArmed then
		setTrick(monster, nil)
	end
	monster.noticeHold = nil
	monster.perched = false
	monster.state = state
	monster.stateStart = os.clock()
	monster.target = target
	local model = monster.model
	model:SetAttribute(SETTINGS.StateAttribute, state)
	model:SetAttribute(SETTINGS.StateTimeAttribute, serverNow())
	model:SetAttribute(SETTINGS.TargetAttribute, if target then target.UserId else 0)
end

local function setPhase(monster: Monster, phase: string, now: number)
	local cunning = monster.settings.Cunning
	monster.phase = phase
	monster.phaseUntil = now + range(monster.rng, if phase == CUNNING then cunning.CunningSeconds else cunning.FeralSeconds)
	monster.model:SetAttribute(SETTINGS.PhaseAttribute, phase)
end

local function updatePhase(monster: Monster, now: number)
	local cunning = monster.settings.Cunning
	if not cunning or not cunning.Enabled then
		return
	end
	if monster.phaseUntil == math.huge then
		setPhase(monster, FERAL, now)
	elseif now >= monster.phaseUntil then
		setPhase(monster, if monster.phase == CUNNING then FERAL else CUNNING, now)
	end
end

local function setAnchored(monster: Monster, anchored: boolean)
	monster.root.Anchored = anchored
	if not anchored then
		pcall(function()
			monster.root:SetNetworkOwner(nil)
		end)
	end
end

local function clearPath(monster: Monster)
	monster.pathToken += 1
	table.clear(monster.waypoints)
	monster.waypointIndex = 1
	monster.pathLength = 0
end

local function stop(monster: Monster)
	clearPath(monster)
	if not monster.root.Anchored then
		monster.humanoid:MoveTo(monster.root.Position)
	end
end

local function runPath(monster: Monster, keys: { MonsterPath.Key }, holding: boolean?, skip: number?)
	clearPath(monster)
	setAnchored(monster, true)
	monster.pathId += 1
	local now = serverNow()
	local start = if skip then now - skip else now + SETTINGS.Path.Lead
	monster.kinematic = {
		keys = keys,
		start = start,
		finish = start + MonsterPath.duration(keys),
		holding = holding == true,
	}
	monster.root.CFrame = MonsterPath.evaluate(keys, now - start)
	MonsterPath.publish(monster.model, monster.pathId, start, keys)
end

local function endPath(monster: Monster)
	local kinematic = monster.kinematic
	if not kinematic then
		return
	end
	monster.kinematic = nil
	monster.root.CFrame = kinematic.keys[#kinematic.keys].cframe
	monster.pathId += 1
	MonsterPath.clear(monster.model, monster.pathId)
end

local function pathDone(monster: Monster): boolean
	local kinematic = monster.kinematic
	return kinematic == nil or (not kinematic.holding and serverNow() >= kinematic.finish)
end

local function freeze(monster: Monster)
	runPath(monster, { { cframe = monster.root.CFrame, time = 0 } }, true)
end

local function release(monster: Monster)
	endPath(monster)
	local current = monster.root.CFrame
	monster.root.CFrame = frame(current.Position, flat(current.LookVector), UP)
	monster.root.AssemblyLinearVelocity = Vector3.zero
	monster.root.AssemblyAngularVelocity = Vector3.zero
	setAnchored(monster, false)
end

local function timeKeys(monster: Monster, poses: { Pose }, speeds: { [string]: number }, hold: number?): { MonsterPath.Key }
	local turnRate = monster.settings.Speeds.TurnRadiansPerSecond
	local keys: { MonsterPath.Key } = {}
	local time = 0
	for index, pose in poses do
		if index > 1 then
			local previous = poses[index - 1].cframe
			local distance = (pose.cframe.Position - previous.Position).Magnitude
			local _, angle = (previous.Rotation:Inverse() * pose.cframe.Rotation):ToAxisAngle()
			local speed = speeds[pose.kind] or monster.settings.Speeds.Climb
			time += math.max(distance / speed, math.abs(angle) / turnRate, 0.05)
		end
		table.insert(keys, { cframe = pose.cframe, time = time })
		local wait = if index == 1 and hold then hold else pose.hold
		if wait and wait > 0 then
			time += wait
			table.insert(keys, { cframe = pose.cframe, time = time })
		end
	end
	return keys
end

local function flowKeys(monster: Monster, poses: { Pose }, speed: number, hold: number?, lead: Vector3?): ({ MonsterPath.Key }, number?)
	local tv = monster.settings.Tv
	local turnRate = monster.settings.Speeds.WarpTurn
	local first = poses[1].cframe
	local keys: { MonsterPath.Key } = {}
	local time = 0
	local skip: number? = nil
	if lead then
		skip = tv.LeadIn
		table.insert(keys, { cframe = first - lead * tv.LeadIn, time = 0 })
		time = tv.LeadIn
	end
	table.insert(keys, { cframe = first, time = time })
	if hold and hold > 0 then
		time += hold
		table.insert(keys, { cframe = first, time = time })
	end
	local count = #poses
	for index = 2, count do
		local previous = poses[index - 1].cframe
		local cframe = poses[index].cframe
		local distance = (cframe.Position - previous.Position).Magnitude
		local _, angle = (previous.Rotation:Inverse() * cframe.Rotation):ToAxisAngle()
		local span = math.max(distance / speed, math.abs(angle) / turnRate, 0.05)
		if index == count or (index == 2 and not lead) then
			span *= tv.Ease
		end
		time += span
		table.insert(keys, { cframe = cframe, time = time })
	end
	return keys, skip
end

local function requestPath(monster: Monster, goal: Vector3)
	if monster.pathBusy or monster.root.Anchored then
		return
	end
	local settings = monster.settings.Path
	monster.pathBusy = true
	monster.pathToken += 1
	local token = monster.pathToken
	local start = monster.root.Position
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = settings.AgentRadius,
			AgentHeight = settings.AgentHeight,
			AgentCanJump = false,
			WaypointSpacing = settings.WaypointSpacing,
		})
		local ok = pcall(function()
			path:ComputeAsync(start, goal)
		end)
		monster.pathBusy = false
		if monster.pathToken ~= token or not monster.model.Parent then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			local waypoints = path:GetWaypoints()
			local length = 0
			for index = 2, #waypoints do
				length += (waypoints[index].Position - waypoints[index - 1].Position).Magnitude
			end
			monster.waypoints = waypoints
			monster.waypointIndex = 2
			monster.pathFailures = 0
			monster.pathLength = length
		else
			table.clear(monster.waypoints)
			monster.pathFailures += 1
		end
	end)
end

local function requestRoute(monster: Monster, points: { Vector3 })
	if monster.pathBusy or monster.root.Anchored or #points == 0 then
		return
	end
	local settings = monster.settings.Path
	monster.pathBusy = true
	monster.pathToken += 1
	local token = monster.pathToken
	local start = monster.root.Position
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = settings.AgentRadius,
			AgentHeight = settings.AgentHeight,
			AgentCanJump = false,
			WaypointSpacing = settings.WaypointSpacing,
		})
		local combined: { PathWaypoint } = { PathWaypoint.new(start, Enum.PathWaypointAction.Walk, "") }
		local length = 0
		local from = start
		local complete = true
		for _, point in points do
			local ok = pcall(function()
				path:ComputeAsync(from, point)
			end)
			if monster.pathToken ~= token or not monster.model.Parent then
				monster.pathBusy = false
				return
			end
			if not ok or path.Status ~= Enum.PathStatus.Success then
				complete = false
				break
			end
			local waypoints = path:GetWaypoints()
			for index = 2, #waypoints do
				length += (waypoints[index].Position - combined[#combined].Position).Magnitude
				table.insert(combined, waypoints[index])
			end
			from = point
		end
		monster.pathBusy = false
		if monster.pathToken ~= token or not monster.model.Parent then
			return
		end
		if complete and #combined > 1 then
			monster.waypoints = combined
			monster.waypointIndex = 2
			monster.pathFailures = 0
			monster.pathLength = length
		else
			table.clear(monster.waypoints)
			monster.pathFailures += 1
		end
	end)
end

local function followPath(monster: Monster): string
	local waypoints = monster.waypoints
	local waypoint = waypoints[monster.waypointIndex]
	if not waypoint then
		return if monster.pathBusy then "waiting" else "idle"
	end
	if flatDistance(waypoint.Position, monster.root.Position) <= monster.settings.Path.ReachDistance then
		monster.waypointIndex += 1
		waypoint = waypoints[monster.waypointIndex]
		if not waypoint then
			table.clear(waypoints)
			return "arrived"
		end
	end
	monster.humanoid:MoveTo(waypoint.Position)
	return "moving"
end

local function checkStuck(monster: Monster, now: number)
	local position = monster.root.Position
	if (position - monster.progressPosition).Magnitude > 1 then
		monster.progressPosition = position
		monster.progressAt = now
		return
	end
	if #monster.waypoints > 0 and now - monster.progressAt > monster.settings.Path.StuckSeconds then
		monster.progressAt = now
		clearPath(monster)
		monster.pathFailures += 1
	end
end

local function victims(monster: Monster): { Victim }
	local list: { Victim } = {}
	for _, player in Players:GetPlayers() do
		if MapSystem.getPlayerMap(player) ~= monster.level or player:GetAttribute(SETTINGS.CaughtAttribute) then
			continue
		end
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if humanoid then humanoid.RootPart else nil
		if not character or not humanoid or not root or humanoid.Health <= 0 or character:GetAttribute(Config.IntroHole.FallingAttribute) then
			continue
		end
		if character:GetAttribute(Config.Quests.Exit.ExitingAttribute) or player:GetAttribute(Config.Saferoom.Attribute) or character:GetAttribute(Config.Saferoom.TransitAttribute) then
			continue
		end
		local head = character:FindFirstChild("Head")
		table.insert(list, {
			player = player,
			character = character,
			humanoid = humanoid,
			root = root,
			head = if head and head:IsA("BasePart") then head.Position else root.Position + UP * 1.5,
		})
	end
	return list
end

local function victimOf(monster: Monster, player: Player?): Victim?
	if not player then
		return nil
	end
	for _, victim in victims(monster) do
		if victim.player == player then
			return victim
		end
	end
	return nil
end

local function loudnessOf(player: Player): number
	local state = noiseStates[player]
	return if state then Noise.level(state) else 0
end

local function eyePosition(monster: Monster): Vector3
	local settings = monster.settings
	local cframe = monster.root.CFrame
	local base = cframe:PointToWorldSpace(Vector3.new(0, settings.EyeHeight - settings.RootHeight, 0))
	local reach = cframe.LookVector * settings.EyeForward
	local collision = monster.collision
	if collision then
		sightParams.FilterDescendantsInstances = { collision }
		local hit = Workspace:Raycast(base, reach, sightParams)
		if hit then
			return base + reach.Unit * math.max(hit.Distance - EYE_INSET, 0)
		end
	end
	return base + reach
end

local function onWall(monster: Monster): boolean
	return monster.root.CFrame.UpVector.Y < 0.7
end

local function blocked(monster: Monster, from: Vector3, to: Vector3): boolean
	if not monster.collision then
		return false
	end
	sightParams.FilterDescendantsInstances = { monster.collision }
	return Workspace:Raycast(from, to - from, sightParams) ~= nil
end

local function canSee(monster: Monster, victim: Victim): boolean
	local senses = monster.settings.Senses
	local eye = eyePosition(monster)
	local toTarget = victim.head - eye
	local distance = toTarget.Magnitude
	if distance > senses.SightRange then
		return false
	end
	if distance > senses.CloseRange and not onWall(monster) then
		local forward = flat(monster.root.CFrame.LookVector)
		local angle = math.deg(math.acos(math.clamp(forward:Dot(flat(toTarget)), -1, 1)))
		if angle > senses.SightAngle / 2 then
			return false
		end
	end
	return not blocked(monster, eye, victim.head)
end

local function nearestVisible(monster: Monster): Victim?
	local best: Victim? = nil
	local bestDistance = math.huge
	for _, victim in victims(monster) do
		local distance = (victim.root.Position - monster.root.Position).Magnitude
		if distance < bestDistance and canSee(monster, victim) then
			best = victim
			bestDistance = distance
		end
	end
	return best
end

local function hearReach(monster: Monster, victim: Victim, eye: Vector3): number?
	local senses = monster.settings.Senses
	local loudness = loudnessOf(victim.player)
	if loudness < senses.HearMinimum then
		return nil
	end
	local reach = Noise.hearDistance(loudness, senses.HearRange)
	local distance = (victim.root.Position - monster.root.Position).Magnitude
	if distance > reach then
		return nil
	end
	if blocked(monster, eye, victim.head) then
		reach *= senses.HearThroughWalls
		if distance > reach then
			return nil
		end
	end
	return reach
end

local function heardVictim(monster: Monster): Victim?
	local eye = eyePosition(monster)
	local best: Victim? = nil
	local bestScore = 0
	for _, victim in victims(monster) do
		local reach = hearReach(monster, victim, eye)
		if not reach then
			continue
		end
		local score = reach - (victim.root.Position - monster.root.Position).Magnitude
		if score > bestScore then
			best = victim
			bestScore = score
		end
	end
	return best
end

local function headingOf(victim: Victim): Vector3
	local velocity = victim.root.AssemblyLinearVelocity
	local moving = Vector3.new(velocity.X, 0, velocity.Z)
	return if moving.Magnitude > 4 then moving.Unit else flat(victim.root.CFrame.LookVector)
end

local function sense(monster: Monster, victim: Victim, now: number): boolean
	local visible = canSee(monster, victim)
	if visible or hearReach(monster, victim, eyePosition(monster)) then
		monster.lastSeen = victim.root.Position
		monster.lastSeenAt = now
		monster.lastHeading = headingOf(victim)
	end
	return visible
end

local function floorAt(monster: Monster, position: Vector3, height: number): number?
	local floorModel = monster.levelModel:FindFirstChild(FLOOR_NAME)
	floorParams.FilterDescendantsInstances = { floorModel or monster.levelModel }
	local hit = Workspace:Raycast(Vector3.new(position.X, height, position.Z), Vector3.new(0, -FLOOR_PROBE, 0), floorParams)
	return if hit then hit.Position.Y else nil
end

local function grounded(monster: Monster): boolean
	local cframe = monster.root.CFrame
	if cframe.UpVector.Y < GROUND_UP then
		return false
	end
	local floorY = floorAt(monster, cframe.Position, cframe.Position.Y + 1)
	return floorY ~= nil and cframe.Position.Y - floorY <= monster.rootHeight + GROUND_SLACK
end

local function clear(monster: Monster, center: Vector3, size: Vector3): boolean
	if not monster.collision then
		return true
	end
	overlapParams.FilterDescendantsInstances = { monster.collision }
	return #Workspace:GetPartBoundsInBox(CFrame.new(center), size, overlapParams) == 0
end

local function wallHit(monster: Monster, origin: Vector3, direction: Vector3): RaycastResult?
	local hit = cast(monster.surfaces, origin, direction)
	if hit and math.abs(hit.Normal.Y) < WALL_NORMAL_LIMIT then
		return hit
	end
	return nil
end

local function wallContinues(monster: Monster, base: Vector3, normal: Vector3, point: Vector3): boolean
	local snap = monster.settings.Tv.WallSnap
	local hit = wallHit(monster, point + normal * 3, -normal * (3 + snap))
	return hit ~= nil and math.abs((hit.Position - base):Dot(normal)) <= PLANE_TOLERANCE
end

local function collectSpots(monster: Monster)
	local settings = monster.settings
	local tv = settings.Tv
	local r = settings.RootHeight
	local inset = settings.Climb.CornerInset
	local clearance = Vector3.new(tv.Clearance[1], tv.Clearance[2], tv.Clearance[3])
	local shaft = monster.levelModel:FindFirstChild("EntryShaft")
	for _, model in CollectionService:GetTagged(SETTINGS.TvTag) do
		if not model:IsA("Model") or not model:IsDescendantOf(monster.levelModel) or (shaft and model:IsDescendantOf(shaft)) then
			continue
		end
		local glass = model:FindFirstChild(SETTINGS.TvGlassName)
		if not glass or not glass:IsA("BasePart") then
			continue
		end
		local normal = flat(model:GetPivot().LookVector)
		local standXZ = glass.Position + normal * tv.StandOff
		local floorY = floorAt(monster, standXZ, glass.Position.Y)
		if not floorY or glass.Position.Y - floorY > tv.MaxGlassHeight then
			continue
		end
		if not clear(monster, Vector3.new(standXZ.X, floorY + clearance.Y / 2 + 1, standXZ.Z), clearance) then
			continue
		end
		local housing = model:FindFirstChild(SETTINGS.TvHousingName)
		local housingBottom = if housing and housing:IsA("BasePart")
			then housing.Position.Y - housing.Size.Y / 2
			else glass.Position.Y - glass.Size.Y / 2 - 1
		local wallOffset: number? = nil
		local probeY = housingBottom - 1.5
		if probeY > floorY + r + inset then
			local origin = Vector3.new(glass.Position.X, probeY, glass.Position.Z) + normal * 4
			local hit = wallHit(monster, origin, -normal * tv.WallProbe)
			if hit then
				wallOffset = math.clamp((hit.Position - glass.Position):Dot(normal), -3, 1.5)
			end
		end
		local standPosition = Vector3.new(standXZ.X, floorY + r, standXZ.Z)
		table.insert(monster.spots, {
			tv = model,
			glass = glass.Position,
			normal = normal,
			floorY = floorY,
			housingBottom = housingBottom,
			wallOffset = wallOffset,
			stand = frame(standPosition, normal, UP),
		})
	end
end

local function routeOut(monster: Monster, spot: Spot, depth: number): { Pose }
	local settings = monster.settings
	local tv = settings.Tv
	local r = settings.RootHeight
	local inset = settings.Climb.CornerInset
	local glass = spot.glass
	local normal = spot.normal
	local floorTop = spot.floorY + r
	local down = (normal - UP).Unit
	local tilt = (normal + UP).Unit
	local function at(offset: number, y: number): Vector3
		return Vector3.new(glass.X, y, glass.Z) + normal * offset
	end
	local poses: { Pose } = {
		{ cframe = frame(at(-depth, glass.Y), normal, UP), kind = "inside" },
		{ cframe = frame(at(r * 0.6, glass.Y), normal, UP), kind = "push" },
	}
	if glass.Y - floorTop >= tv.LowHeight then
		local clearOffset = r + 0.3
		local wall = if spot.wallOffset then math.max(spot.wallOffset + r, r * 0.6) else clearOffset
		local lastY = glass.Y - 0.5
		table.insert(poses, { cframe = frame(at(clearOffset * 0.8, lastY), down, tilt), kind = "lip" })
		local wallTop = glass.Y - 1.8
		local wallBottom = floorTop + inset
		if wallTop > wallBottom + 0.4 then
			table.insert(poses, { cframe = frame(at(clearOffset, wallTop), -UP, normal), kind = "lip" })
			local below = spot.housingBottom - 1.2
			if below < wallTop - 0.4 and below > wallBottom + 0.4 then
				table.insert(poses, { cframe = frame(at(wall, below), -UP, normal), kind = "climb" })
			end
			table.insert(poses, { cframe = frame(at(wall, wallBottom), -UP, normal), kind = "climb" })
		end
		table.insert(poses, { cframe = frame(at(wall + inset * 0.7, floorTop + inset * 0.3), down, tilt), kind = "climb" })
	end
	table.insert(poses, { cframe = spot.stand, kind = "climb" })
	return poses
end

local function planDrop(monster: Monster, start: CFrame, startTime: number, toward: Vector3?): { MonsterPath.Key }
	local settings = monster.settings
	local r = settings.RootHeight
	local gravity = settings.Climb.Gravity
	local normal = start.UpVector
	local away = flat(normal)
	local origin = start.Position + normal * 0.8
	local hit = cast(monster.obstacles, origin, Vector3.new(0, -FLOOR_PROBE * 2, 0))
	local floorTop = (if hit then hit.Position.Y else monster.floorY) + r
	local land = Vector3.new(origin.X, floorTop, origin.Z) + away * 2.2
	local facing = if toward then flat(toward - land) else away
	local landing = frame(land, facing, UP)
	local height = math.max(origin.Y - floorTop, 0.5)
	local fall = math.sqrt(2 * height / gravity)
	local keys: { MonsterPath.Key } = { { cframe = start, time = startTime } }
	local steps = 4
	for index = 1, steps do
		local alpha = index / steps
		local t = fall * alpha
		local position: Vector3
		if index == steps then
			position = land
		else
			local horizontal = origin:Lerp(land, alpha)
			position = Vector3.new(horizontal.X, math.max(origin.Y - 0.5 * gravity * t * t, floorTop), horizontal.Z)
		end
		local rotation = start.Rotation:Lerp(landing.Rotation, math.min(alpha * 1.6, 1))
		table.insert(keys, { cframe = CFrame.new(position) * rotation, time = startTime + 0.12 + t })
	end
	return keys
end

local function arcPoses(poses: { Pose }, center: Vector3, a: Vector3, b: Vector3, radius: number, steps: number, reverse: boolean)
	for step = 1, steps - 1 do
		local t = step / steps
		local theta = (if reverse then 1 - t else t) * math.pi / 2
		local offset = a * math.cos(theta) + b * math.sin(theta)
		local tangent = b * math.cos(theta) - a * math.sin(theta)
		table.insert(poses, {
			cframe = frame(center + offset * radius, if reverse then -tangent else tangent, -offset),
			kind = "climb",
		})
	end
end

local function planClimb(monster: Monster, options: ClimbOptions?): ({ MonsterPath.Key }?, boolean)
	local settings = monster.settings
	local climb = settings.Climb
	local r = settings.RootHeight
	local inset = climb.CornerInset
	local steps = climb.CornerSteps or 2
	local rng = monster.rng
	local root = monster.root
	local origin = root.Position
	local floorY = origin.Y - r
	local forward = flat(root.CFrame.LookVector)
	local speeds = { climb = settings.Speeds.Climb }
	local minRoom = if options and options.minRoom then options.minRoom else climb.MinRoom
	local directions: { Vector3 } = {}
	if options and options.directions then
		directions = options.directions
	else
		for _, degrees in CLIMB_TURNS do
			table.insert(directions, CFrame.Angles(0, math.rad(degrees + rng:NextNumber(-10, 10)), 0):VectorToWorldSpace(forward))
		end
	end
	for _, direction in directions do
		local hit = wallHit(monster, origin, direction * climb.Approach)
		if not hit or (hit.Position - origin).Magnitude < r + minRoom then
			continue
		end
		local normal = flat(hit.Normal)
		local base = Vector3.new(hit.Position.X, floorY, hit.Position.Z)
		local foot = base + normal * (r + inset) + UP * r
		if cast(monster.obstacles, origin, foot - origin) then
			continue
		end
		local height = range(rng, if options and options.height then options.height else climb.Height)
		for h = 2, height, climb.Step do
			if not wallContinues(monster, base, normal, base + UP * h) then
				height = h - climb.Step
				break
			end
		end
		local columnStart = base + normal * r + UP * (r + inset)
		local column = cast(monster.obstacles, columnStart, UP * math.max(height - r - inset + 2, 0.5))
		if column then
			height = math.min(height, column.Position.Y - floorY - 2.5)
		end
		if height < MIN_CLIMB_HEIGHT then
			continue
		end
		local top = base + normal * r + UP * height
		local poses: { Pose } = {
			{ cframe = root.CFrame, kind = "climb" },
			{ cframe = frame(foot, -normal, UP), kind = "climb" },
		}
		arcPoses(poses, base + normal * (r + inset) + UP * (r + inset), -UP, -normal, inset, steps, false)
		table.insert(poses, { cframe = frame(base + normal * r + UP * (r + inset), UP, normal), kind = "climb" })
		table.insert(poses, { cframe = frame(top, UP, normal), kind = "climb" })
		local watch = if options then options.watch else nil
		if watch then
			local look = watch - top
			look -= normal * look:Dot(normal)
			table.insert(poses, { cframe = frame(top, if look.Magnitude > EPSILON then look.Unit else -UP, normal), kind = "climb" })
			return timeKeys(monster, poses, speeds, nil), true
		end
		local side = normal:Cross(UP).Unit * (if rng:NextNumber() < 0.5 then 1 else -1)
		local perch = climb.Perch
		if perch and rng:NextNumber() < perch.Chance then
			table.insert(poses, {
				cframe = frame(top, (side * perch.Lean - UP).Unit, normal),
				kind = "climb",
				hold = range(rng, perch.Seconds),
			})
		end
		local lateral = range(rng, climb.Lateral)
		local reach = 0
		local distance = climb.Step
		while distance <= lateral do
			if not wallContinues(monster, base, normal, base + UP * height + side * distance) then
				break
			end
			reach = distance
			distance += climb.Step
		end
		if reach > 0 then
			local blocker = cast(monster.obstacles, top, side * (reach + 1))
			if blocker then
				reach = math.max((blocker.Position - top):Dot(side) - 2.5, 0)
			end
		end
		local finish = top
		if reach >= 2 then
			finish = top + side * reach
			table.insert(poses, { cframe = frame(top, side, normal), kind = "climb" })
			table.insert(poses, { cframe = frame(finish, side, normal), kind = "climb" })
		end
		local bottom = Vector3.new(finish.X, floorY + r + inset, finish.Z)
		local descentBlocked = cast(monster.obstacles, finish, bottom - finish) ~= nil
		if descentBlocked or rng:NextNumber() < climb.DropChance then
			local keys = timeKeys(monster, poses, speeds, nil)
			local last = keys[#keys]
			local drop = planDrop(monster, last.cframe, last.time, nil)
			for index = 2, #drop do
				table.insert(keys, drop[index])
			end
			return keys, false
		end
		local wallBase = finish - normal * r - UP * (finish.Y - floorY)
		table.insert(poses, { cframe = frame(finish, -UP, normal), kind = "climb" })
		table.insert(poses, { cframe = frame(bottom, -UP, normal), kind = "climb" })
		arcPoses(poses, wallBase + normal * (r + inset) + UP * (r + inset), -UP, -normal, inset, steps, true)
		table.insert(poses, { cframe = frame(wallBase + normal * (r + inset + 2.5) + UP * r, normal, UP), kind = "climb" })
		return timeKeys(monster, poses, speeds, nil), false
	end
	return nil, false
end

local function viewPenalty(monster: Monster, spot: Spot, target: Victim): (number, boolean)
	local tv = monster.settings.Tv
	local view = tv.View
	local screen = spot.glass + spot.normal * SCREEN_INSET
	local offset = screen - target.head
	local toward = flat(offset)
	local facing = flat(target.root.CFrame.LookVector)
	local yaw = math.deg(math.acos(math.clamp(facing:Dot(toward), -1, 1)))
	local pitch = math.deg(math.atan2(offset.Y, Vector2.new(offset.X, offset.Z).Magnitude))
	local penalty = yaw * view.AngleWeight
	local visible = true
	if yaw > view.Angle / 2 then
		penalty += view.BehindPenalty
		visible = false
	end
	if pitch > view.MaxPitch or spot.glass.Y - spot.floorY > view.MaxGlassHeight then
		penalty += view.AbovePenalty
		visible = false
	end
	if spot.normal:Dot(-toward) < view.FacingDot or blocked(monster, target.head, screen) then
		penalty += tv.BlockedPenalty
		visible = false
	end
	return penalty, visible
end

local function usableSpots(monster: Monster): { Spot }
	local list: { Spot } = {}
	for _, spot in monster.spots do
		if spot.tv.Parent and spot.tv:HasTag(SETTINGS.TvTag) then
			table.insert(list, spot)
		end
	end
	return list
end

local function pickSpot(monster: Monster, target: Victim?, near: boolean, patient: boolean): Spot?
	local tv = monster.settings.Tv
	local spots = usableSpots(monster)
	if #spots == 0 then
		return nil
	end
	if target then
		local minimum = if near then tv.ChaseMinDistance else tv.MinDistance
		local maximum = if near then tv.ChaseMaxDistance else tv.MaxDistance
		local ideal = if near then (minimum + maximum) / 2 else tv.IdealDistance
		local farthest = math.max(maximum, tv.View.MaxDistance)
		local best: Spot? = nil
		local bestScore = math.huge
		local seen: Spot? = nil
		local seenScore = math.huge
		for _, spot in spots do
			local distance = (spot.stand.Position - target.root.Position).Magnitude
			if distance >= minimum and distance <= farthest then
				local penalty, visible = viewPenalty(monster, spot, target)
				local score = math.abs(distance - ideal) + monster.rng:NextNumber(0, 12) + penalty
				if visible and score < seenScore then
					seen = spot
					seenScore = score
				end
				if distance <= maximum and score < bestScore then
					best = spot
					bestScore = score
				end
			end
		end
		if seen then
			return seen
		end
		if patient then
			return nil
		end
		if best then
			return best
		end
	end
	return spots[monster.rng:NextInteger(1, #spots)]
end

local function nearestSpot(monster: Monster): (Spot?, number)
	local best: Spot? = nil
	local bestDistance = math.huge
	for _, spot in usableSpots(monster) do
		local distance = (spot.stand.Position - monster.root.Position).Magnitude
		if distance < bestDistance then
			best = spot
			bestDistance = distance
		end
	end
	return best, bestDistance
end

local function setTv(monster: Monster, spot: Spot)
	monster.model:SetAttribute(SETTINGS.TvGlassAttribute, spot.glass)
	monster.model:SetAttribute(SETTINGS.TvNormalAttribute, spot.normal)
end

local function emergeAt(monster: Monster, spot: Spot, target: Victim?, chase: boolean, lurking: boolean)
	local settings = monster.settings
	local route = routeOut(monster, spot, settings.Tv.Depth)
	if lurking then
		route[1] = { cframe = monster.root.CFrame, kind = "inside" }
	end
	setTv(monster, spot)
	local keys = flowKeys(monster, route, settings.Speeds.Emerge, if lurking then nil else settings.Timing.EmergeHold)
	runPath(monster, keys)
	monster.chaseAfterEmerge = chase and target ~= nil
	if target then
		monster.lastSeen = target.root.Position
		monster.lastSeenAt = os.clock()
	end
	setState(monster, EMERGING, if target then target.player else nil)
end

local function emerge(monster: Monster, target: Victim?, near: boolean, chase: boolean, patient: boolean): boolean
	local spot = pickSpot(monster, target, near, patient)
	if not spot then
		return false
	end
	emergeAt(monster, spot, target, chase, false)
	return true
end

local function enter(monster: Monster, spot: Spot)
	local settings = monster.settings
	local root = monster.root
	local lead: Vector3? = nil
	if not root.Anchored then
		local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if velocity.Magnitude > LEAD_MIN_SPEED then
			lead = velocity.Unit * math.min(velocity.Magnitude, settings.Speeds.Retreat)
		end
	end
	local route = routeOut(monster, spot, settings.Tv.EnterDepth)
	local poses: { Pose } = { { cframe = root.CFrame, kind = "climb" } }
	for index = #route, 1, -1 do
		local pose = route[index]
		local cframe = pose.cframe
		table.insert(poses, { cframe = frame(cframe.Position, -cframe.LookVector, cframe.UpVector), kind = pose.kind })
	end
	setTv(monster, spot)
	local keys, skip = flowKeys(monster, poses, settings.Speeds.Enter, nil, lead)
	runPath(monster, keys, nil, skip)
	setState(monster, ENTERING, monster.target)
end

local function armGrab(monster: Monster)
	local grab = monster.settings.Grab
	if not grab or not grab.Enabled then
		return
	end
	local memory = grabStates[monster]
	if not memory then
		memory = { armed = false, nextAt = 0, lurk = nil }
		grabStates[monster] = memory
	end
	memory.lurk = nil
	memory.armed = monster.rng:NextNumber() < grab.Chance
	if memory.armed and not monster.hopTarget and os.clock() >= memory.nextAt then
		monster.emergeAt += range(monster.rng, grab.Linger)
	end
end

local function hide(monster: Monster)
	local timing = monster.settings.Timing
	endPath(monster)
	setAnchored(monster, true)
	local duration = if monster.hopTarget then range(monster.rng, timing.ChaseHop) else range(monster.rng, timing.InTv)
	monster.emergeAt = os.clock() + duration
	armGrab(monster)
	monster.viewWaitUntil = nil
	setState(monster, HIDDEN, monster.hopTarget)
end

local function retreat(monster: Monster, hopTarget: Player?)
	monster.hopTarget = hopTarget
	local spot, distance = nearestSpot(monster)
	if not spot then
		hide(monster)
		return
	end
	monster.retreatSpot = spot
	if monster.root.Anchored then
		if distance <= NEAR_ENTER_DISTANCE then
			enter(monster, spot)
		else
			hide(monster)
		end
		return
	end
	monster.humanoid.WalkSpeed = monster.settings.Speeds.Retreat
	monster.humanoid.AutoRotate = true
	setState(monster, RETREATING, monster.target)
	clearPath(monster)
	monster.pathFailures = 0
	requestPath(monster, spot.stand.Position)
end

local function tvHop(monster: Monster, target: Player)
	monster.hopTarget = target
	local spot, distance = nearestSpot(monster)
	local position = monster.root.Position
	stop(monster)
	if spot and distance <= NEAR_ENTER_DISTANCE and not blocked(monster, position + UP, spot.stand.Position + UP) then
		monster.retreatSpot = spot
		enter(monster, spot)
	else
		hide(monster)
	end
end

local function randomRoamGoal(monster: Monster): Vector3?
	local path = monster.settings.Path
	local list = victims(monster)
	for _ = 1, 8 do
		local candidate: Vector3
		if #list > 0 and monster.rng:NextNumber() < 0.65 then
			local victim = list[monster.rng:NextInteger(1, #list)]
			local angle = monster.rng:NextNumber(0, math.pi * 2)
			local distance = range(monster.rng, path.RoamRadius)
			candidate = victim.root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		else
			candidate = Vector3.new(
				monster.rng:NextNumber(monster.floorMin.X, monster.floorMax.X),
				monster.floorY,
				monster.rng:NextNumber(monster.floorMin.Y, monster.floorMax.Y)
			)
		end
		local floorY = floorAt(monster, candidate, monster.floorY + 30)
		if floorY then
			local goal = Vector3.new(candidate.X, floorY + 3, candidate.Z)
			if clear(monster, goal + UP * 2, Vector3.new(4, 6, 4)) then
				return goal
			end
		end
	end
	return nil
end

local function startChase(monster: Monster, victim: Victim)
	monster.lastSeen = victim.root.Position
	monster.lastSeenAt = os.clock()
	monster.noticed[victim.player] = os.clock()
	monster.humanoid.WalkSpeed = monster.settings.Speeds.Chase
	monster.humanoid.AutoRotate = true
	monster.nextRepath = 0
	monster.pathFailures = 0
	setState(monster, CHASING, victim.player)
end

local function drop(monster: Monster, victim: Victim?)
	local start = monster.root.CFrame
	runPath(monster, planDrop(monster, start, 0, if victim then victim.root.Position else nil))
	setState(monster, DROPPING, if victim then victim.player else nil)
end

local function mustDrop(monster: Monster): boolean
	if not monster.root.Anchored then
		return false
	end
	if grounded(monster) then
		release(monster)
		return false
	end
	return true
end

local function notice(monster: Monster, victim: Victim)
	local last = monster.noticed[victim.player]
	monster.lastSeen = victim.root.Position
	monster.lastSeenAt = os.clock()
	if last and os.clock() - last < monster.settings.Senses.NoticeCooldown then
		if mustDrop(monster) then
			drop(monster, victim)
		else
			startChase(monster, victim)
		end
		return
	end
	stop(monster)
	monster.humanoid.AutoRotate = false
	monster.noticed[victim.player] = os.clock()
	setState(monster, NOTICING, victim.player)
end

local function search(monster: Monster, position: Vector3?)
	monster.searchHeard = nil
	monster.searchGoal = position
	monster.searchUntil = os.clock() + monster.settings.Timing.Search
	monster.humanoid.WalkSpeed = monster.settings.Speeds.Search
	monster.humanoid.AutoRotate = true
	clearPath(monster)
	if position then
		requestPath(monster, position)
	end
	setState(monster, SEARCHING, nil)
end

local function roam(monster: Monster)
	monster.humanoid.WalkSpeed = monster.settings.Speeds.Roam
	monster.humanoid.AutoRotate = true
	clearPath(monster)
	setState(monster, ROAMING, nil)
end

local function floorPoint(monster: Monster, position: Vector3): Vector3?
	local floorY = floorAt(monster, position, monster.floorY + 30)
	return if floorY then Vector3.new(position.X, floorY + 3, position.Z) else nil
end

local function predictedGoal(monster: Monster, position: Vector3, heading: Vector3?): Vector3
	local settings = monster.settings.Cunning
	if not heading or heading.Magnitude < EPSILON then
		return position
	end
	local graph = monster.graph
	local cell = if graph then MazeGraph.cellAt(graph, position) else nil
	if graph and cell then
		local path = MazeGraph.predict(graph, cell, heading, settings.PredictCells)
		local last = path[#path]
		local goal = MazeGraph.center(graph, last)
		if #path > 1 then
			local doorway = MazeGraph.door(graph, path[#path - 1], last)
			goal = doorway + flat(goal - doorway) * graph.cell * 0.25
		end
		return floorPoint(monster, goal) or position
	end
	return floorPoint(monster, position + flat(heading) * settings.PredictCells * 8) or position
end

local function huntGoal(monster: Monster): Vector3?
	local last = monster.lastSeen
	if last and monster.phase == CUNNING then
		return predictedGoal(monster, last, monster.lastHeading)
	end
	return last
end

local function behindGoal(monster: Monster, victim: Victim): Vector3
	local origin = victim.root.Position
	local back = -flat(victim.root.CFrame.LookVector)
	local reach = monster.settings.Cunning.BehindDistance
	if monster.collision then
		sightParams.FilterDescendantsInstances = { monster.collision }
		local hit = Workspace:Raycast(origin, back * (reach + 4), sightParams)
		if hit then
			reach = hit.Distance - 4
		end
	end
	if reach < 4 then
		return origin
	end
	return floorPoint(monster, origin + back * reach) or origin
end

local function catch(monster: Monster, victim: Victim)
	stop(monster)
	monster.humanoid.AutoRotate = false
	freeze(monster)
	monster.model:SetAttribute(SETTINGS.Jumpscare.KindAttribute, nil)
	victim.root.Anchored = true
	victim.player:SetAttribute(SETTINGS.CaughtAttribute, true)
	setState(monster, CAUGHT, victim.player)
	local player = victim.player
	local humanoid = victim.humanoid
	task.delay(monster.settings.Timing.Caught, function()
		if humanoid.Parent then
			humanoid.Health = 0
		end
		if player.Parent then
			player:SetAttribute(SETTINGS.CaughtAttribute, nil)
		end
	end)
end

local function faceToward(monster: Monster, position: Vector3, dt: number)
	local root = monster.root
	if root.Anchored then
		return
	end
	local direction = flat(position - root.Position)
	local goal = CFrame.lookAt(root.Position, root.Position + direction)
	root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-FACE_RATE * dt))
end

local function tryClimb(monster: Monster, now: number): boolean
	local climb = monster.settings.Climb
	if now < monster.climbAt or monster.root.Anchored then
		return false
	end
	monster.climbAt = now + range(monster.rng, climb.Cooldown)
	if monster.rng:NextNumber() >= climb.Chance then
		return false
	end
	local keys = planClimb(monster)
	if not keys then
		return false
	end
	monster.resumeState = monster.state
	stop(monster)
	runPath(monster, keys)
	setState(monster, CLIMBING, nil)
	return true
end

local function grabDistance(monster: Monster, spot: Spot, victim: Victim, limit: number): number?
	local grab = monster.settings.Grab
	local offset = victim.root.Position - spot.glass
	local ahead = offset:Dot(spot.normal)
	local height = spot.glass.Y - victim.root.Position.Y
	if ahead < grab.MinAhead or height < grab.Height[1] or height > grab.Height[2] then
		return nil
	end
	local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if distance > limit or distance < EPSILON or ahead / distance < grab.ConeDot then
		return nil
	end
	if blocked(monster, spot.glass + spot.normal * SCREEN_INSET, victim.head) then
		return nil
	end
	return distance
end

local function grabVictim(monster: Monster, spot: Spot, list: { Victim }, limit: number): (Victim?, number)
	local best: Victim? = nil
	local bestDistance = limit
	for _, victim in list do
		local distance = grabDistance(monster, spot, victim, bestDistance)
		if distance then
			best = victim
			bestDistance = distance
		end
	end
	return best, bestDistance
end

local function tryLurk(monster: Monster, list: { Victim }, now: number): boolean
	local grab = monster.settings.Grab
	local memory = grabStates[monster]
	local active = monster.activeSince
	if not grab or not grab.Enabled or not memory or not memory.armed or now < memory.nextAt then
		return false
	end
	if not active or now - active < grab.FirstDelay then
		return false
	end
	local chosen: Spot? = nil
	local chosenVictim: Victim? = nil
	local nearest = grab.Range
	for _, spot in usableSpots(monster) do
		if spot.glass.Y - spot.floorY <= grab.MaxGlassHeight then
			local victim, distance = grabVictim(monster, spot, list, nearest)
			if victim then
				chosen = spot
				chosenVictim = victim
				nearest = distance
			end
		end
	end
	if not chosen or not chosenVictim then
		return false
	end
	memory.armed = false
	memory.nextAt = now + range(monster.rng, grab.Cooldown)
	memory.lurk = { spot = chosen, victim = chosenVictim.player, strikeAt = now + range(monster.rng, grab.Windup) }
	setTv(monster, chosen)
	runPath(monster, {
		{ cframe = frame(chosen.glass - chosen.normal * monster.settings.Tv.Depth, chosen.normal, UP), time = 0 },
		{ cframe = frame(chosen.glass - chosen.normal * grab.LurkDepth, chosen.normal, UP), time = grab.CreepSeconds },
	}, true)
	setState(monster, LURKING, chosenVictim.player)
	return true
end

local function grabCatch(monster: Monster, spot: Spot, victim: Victim)
	local grab = monster.settings.Grab
	local normal = spot.normal
	local ahead = (victim.head - spot.glass):Dot(normal)
	local depth = math.clamp(ahead - grab.FaceLead - grab.FaceGap, grab.DepthRange[1], grab.DepthRange[2])
	local strike = frame(spot.glass + normal * depth, normal, UP)
	local inside = frame(spot.glass - normal * monster.settings.Tv.Depth, normal, UP)
	local player = victim.player
	local humanoid = victim.humanoid
	local character = victim.character
	victim.root.Anchored = true
	monster.model:SetAttribute(SETTINGS.Jumpscare.KindAttribute, TV_KIND)
	runPath(monster, {
		{ cframe = monster.root.CFrame, time = 0 },
		{ cframe = strike, time = grab.StrikeSeconds },
		{ cframe = strike, time = grab.DragAt },
		{ cframe = inside, time = grab.DragAt + grab.DragSeconds },
	})
	setState(monster, CAUGHT, player)
	player:SetAttribute(SETTINGS.CaughtAttribute, true)
	local from = character:GetPivot()
	local goal = spot.glass + normal * grab.DragStandOff
	task.delay(grab.DragAt, function()
		local started = os.clock()
		while character.Parent and humanoid.Health > 0 and monster.state == CAUGHT do
			local alpha = math.clamp((os.clock() - started) / grab.DragSeconds, 0, 1)
			character:PivotTo(from.Rotation + from.Position:Lerp(goal, alpha * alpha))
			if alpha >= 1 then
				break
			end
			task.wait()
		end
	end)
	task.delay(grab.CaughtSeconds, function()
		if character.Parent then
			for _, descendant in character:GetDescendants() do
				if descendant:IsA("BasePart") or descendant:IsA("Decal") then
					descendant.Transparency = 1
				end
			end
			character:PivotTo(from.Rotation + (spot.glass - normal * grab.CorpseDepth))
		end
		if humanoid.Parent then
			humanoid.Health = 0
		end
		if player.Parent then
			player:SetAttribute(SETTINGS.CaughtAttribute, nil)
		end
	end)
end

local function thinkLurking(monster: Monster, now: number)
	local grab = monster.settings.Grab
	local memory = grabStates[monster]
	local lurk = if memory then memory.lurk else nil
	if not memory or not lurk or not lurk.spot.tv.Parent or not lurk.spot.tv:HasTag(SETTINGS.TvTag) then
		hide(monster)
		return
	end
	if now < lurk.strikeAt then
		return
	end
	memory.lurk = nil
	local caught = grabVictim(monster, lurk.spot, victims(monster), grab.Reach)
	if caught then
		grabCatch(monster, lurk.spot, caught)
		return
	end
	local chased = victimOf(monster, lurk.victim)
	if chased and (chased.root.Position - lurk.spot.glass).Magnitude <= grab.ChaseRange then
		emergeAt(monster, lurk.spot, chased, true, true)
	else
		hide(monster)
	end
end

local function afterCatch(monster: Monster, elapsed: number)
	local timing = monster.settings.Timing
	local model = monster.model
	if model:GetAttribute(SETTINGS.Jumpscare.KindAttribute) == TV_KIND then
		local grab = monster.settings.Grab
		if elapsed >= grab.CaughtSeconds + grab.AfterSeconds then
			model:SetAttribute(SETTINGS.Jumpscare.KindAttribute, nil)
			hide(monster)
		end
	elseif elapsed >= timing.Caught + timing.AfterCatch then
		if grounded(monster) then
			release(monster)
		end
		retreat(monster, nil)
	end
end

local function thinkHidden(monster: Monster, now: number)
	local list = victims(monster)
	if #list == 0 then
		return
	end
	if tryLurk(monster, list, now) then
		return
	end
	local senses = monster.settings.Senses
	local active = monster.activeSince
	if not monster.lureAt and active and now - active >= monster.settings.Timing.FirstDelay then
		for _, victim in list do
			if loudnessOf(victim.player) >= senses.LureLoudness then
				monster.lureAt = now + range(monster.rng, senses.LureDelay)
				monster.lureTarget = victim.player
				break
			end
		end
	end
	local lureAt = monster.lureAt
	local lured = lureAt ~= nil and now >= lureAt
	if now < monster.emergeAt and not lured then
		return
	end
	local lureVictim = if lured then victimOf(monster, monster.lureTarget) else nil
	local hop = victimOf(monster, monster.hopTarget)
	local target = hop or lureVictim or list[monster.rng:NextInteger(1, #list)]
	local view = monster.settings.Tv.View
	local waitUntil = monster.viewWaitUntil
	if not waitUntil then
		waitUntil = now + view.WaitSeconds
		monster.viewWaitUntil = waitUntil
	end
	local patient = now < waitUntil
	if emerge(monster, target, hop ~= nil or lureVictim ~= nil, hop ~= nil, patient) then
		monster.viewWaitUntil = nil
	elseif patient then
		monster.emergeAt = now + view.RetrySeconds
		if lured then
			monster.lureAt = monster.emergeAt
		end
		return
	else
		monster.viewWaitUntil = nil
		monster.emergeAt = now + 2
	end
	monster.lureAt = nil
	monster.lureTarget = nil
	monster.hopTarget = nil
end

local function thinkWander(monster: Monster, now: number)
	local seen = nearestVisible(monster)
	if seen then
		notice(monster, seen)
		return
	end
	local heard = heardVictim(monster)
	if heard and (monster.state == ROAMING or not monster.searchHeard or (heard.root.Position - monster.searchHeard).Magnitude > 6) then
		monster.lastHeading = headingOf(heard)
		search(monster, if monster.phase == CUNNING then behindGoal(monster, heard) else heard.root.Position)
		monster.searchHeard = heard.root.Position
		return
	end
	if monster.state == ROAMING then
		if now >= monster.nextHopAt then
			monster.nextHopAt = now + range(monster.rng, monster.settings.Timing.RoamHop)
			retreat(monster, nil)
			return
		end
	elseif now >= monster.searchUntil then
		roam(monster)
		return
	end
	local status = followPath(monster)
	if status == "idle" or status == "arrived" then
		if tryClimb(monster, now) then
			return
		end
		local goal: Vector3?
		if monster.state == SEARCHING then
			local center = monster.searchGoal or monster.root.Position
			local angle = monster.rng:NextNumber(0, math.pi * 2)
			goal = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * monster.rng:NextNumber(4, SEARCH_WANDER)
		else
			goal = randomRoamGoal(monster)
		end
		if goal then
			requestPath(monster, goal)
		end
	end
	checkStuck(monster, now)
end

local function thinkClimb(monster: Monster, now: number)
	local seen = nearestVisible(monster)
	if seen then
		if grounded(monster) then
			release(monster)
		else
			freeze(monster)
		end
		notice(monster, seen)
		return
	end
	if not pathDone(monster) then
		return
	end
	release(monster)
	if monster.resumeState == SEARCHING and now < monster.searchUntil then
		monster.humanoid.WalkSpeed = monster.settings.Speeds.Search
		monster.humanoid.AutoRotate = true
		setState(monster, SEARCHING, nil)
	else
		roam(monster)
	end
end

local function facingAngle(victim: Victim, position: Vector3): number
	local facing = flat(victim.root.CFrame.LookVector)
	local toward = flat(position - victim.root.Position)
	return math.deg(math.acos(math.clamp(facing:Dot(toward), -1, 1)))
end

local function witnessed(monster: Monster, victim: Victim, points: { Vector3 }): boolean
	local witness = monster.settings.Trick.Witness
	for _, other in victims(monster) do
		if other.player == victim.player then
			continue
		end
		for _, point in points do
			local distance = (other.head - point).Magnitude
			if distance <= witness.Near or (distance <= witness.Range and not blocked(monster, other.head, point)) then
				return true
			end
		end
	end
	return false
end

local function trickSpot(monster: Monster, victim: Victim): (CFrame?, number)
	local reappear = monster.settings.Trick.Reappear
	local rng = monster.rng
	local origin = victim.root.Position
	local back = -flat(victim.root.CFrame.LookVector)
	local ahead = monster.trickAhead
	local clearance = Vector3.new(reappear.Clearance[1], reappear.Clearance[2], reappear.Clearance[3])
	local best: CFrame? = nil
	local bestScore = math.huge
	local bestAlign = -1
	for _, degrees in reappear.Spread do
		local turn = degrees + rng:NextNumber(-reappear.Jitter, reappear.Jitter)
		local direction = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(back)
		local want = range(rng, reappear.Distance)
		local reach = want
		if monster.collision then
			sightParams.FilterDescendantsInstances = { monster.collision }
			local hit = Workspace:Raycast(origin, direction * (want + reappear.WallMargin), sightParams)
			if hit then
				reach = hit.Distance - reappear.WallMargin
			end
		end
		if reach < reappear.MinDistance then
			continue
		end
		local point = origin + direction * reach
		local floorY = floorAt(monster, point, origin.Y + 4)
		if not floorY then
			continue
		end
		local position = Vector3.new(point.X, floorY + monster.rootHeight, point.Z)
		if facingAngle(victim, position) < reappear.HiddenDegrees then
			continue
		end
		if not clear(monster, Vector3.new(position.X, floorY + 1 + clearance.Y / 2, position.Z), clearance) then
			continue
		end
		if witnessed(monster, victim, { position }) then
			continue
		end
		local align = if ahead then direction:Dot(ahead) else 1
		local score = math.abs(turn) * reappear.TurnWeight + (want - reach) + (1 - align) * reappear.AheadWeight
		if score < bestScore then
			best = frame(position, flat(origin - position), UP)
			bestScore = score
			bestAlign = align
		end
	end
	return best, bestAlign
end

local function hiddenFrom(monster: Monster, eye: Vector3, position: Vector3, radius: number): boolean
	local side = flat(position - eye):Cross(UP) * radius
	return blocked(monster, eye, position) and blocked(monster, eye, position + side) and blocked(monster, eye, position - side)
end

local function cornerSpot(monster: Monster, victim: Victim): CFrame?
	local trick = monster.settings.Trick
	local reappear = trick.Reappear
	local corner = reappear.Corner
	local graph = monster.graph
	if not corner or not graph or not monster.collision then
		return nil
	end
	local origin = victim.root.Position
	local cell = MazeGraph.cellAt(graph, origin)
	if not cell then
		return nil
	end
	local clearance = Vector3.new(reappear.Clearance[1], reappear.Clearance[2], reappear.Clearance[3])
	local path = MazeGraph.predict(graph, cell, headingOf(victim), corner.Depth)
	for index = 2, #path do
		local center = MazeGraph.center(graph, path[index])
		local distance = flatDistance(center, origin)
		if distance > corner.Distance[2] then
			break
		end
		if distance < corner.Distance[1] then
			continue
		end
		local floorY = floorAt(monster, center, origin.Y + 4)
		if not floorY then
			continue
		end
		local position = Vector3.new(center.X, floorY + monster.rootHeight, center.Z)
		if not hiddenFrom(monster, victim.head, position, trick.BodyRadius * trick.EdgeScale) then
			continue
		end
		if not clear(monster, Vector3.new(position.X, floorY + 1 + clearance.Y / 2, position.Z), clearance) then
			continue
		end
		if witnessed(monster, victim, { position }) then
			continue
		end
		return frame(position, flat(MazeGraph.center(graph, path[index - 1]) - center), UP)
	end
	return nil
end

local function trickVanish(monster: Monster, victim: Victim, now: number)
	local trick = monster.settings.Trick
	stop(monster)
	monster.humanoid.AutoRotate = false
	monster.root.AssemblyLinearVelocity = Vector3.zero
	setAnchored(monster, true)
	monster.trickAhead = flat(victim.root.Position - monster.root.Position)
	monster.lastSeen = victim.root.Position
	monster.lastSeenAt = now
	monster.trickUntil = now + range(monster.rng, trick.VanishSeconds)
	monster.trickAt = now + range(monster.rng, trick.Cooldown)
	setState(monster, VANISHED, victim.player)
end

local function trickReappear(monster: Monster, victim: Victim, spot: CFrame, now: number)
	monster.root.CFrame = spot
	monster.noticed[victim.player] = now
	monster.lastSeen = victim.root.Position
	monster.lastSeenAt = now
	monster.humanoid.WalkSpeed = monster.settings.Speeds.Chase
	monster.humanoid.AutoRotate = false
	setState(monster, NOTICING, victim.player)
	monster.noticeHold = monster.settings.Trick.RevealSeconds
	monster.root.AssemblyLinearVelocity = Vector3.zero
	setAnchored(monster, false)
end

local function updateTrick(monster: Monster, victim: Victim, distance: number, visible: boolean, now: number): boolean
	local trick = monster.settings.Trick
	if not trick or not trick.Enabled then
		return false
	end
	local position = monster.root.Position
	local angle = facingAngle(victim, position)
	if monster.trickArmed == victim.player then
		local spread = math.deg(math.atan2(trick.BodyRadius, math.max(distance, EPSILON)))
		if angle <= trick.TurnDegrees + spread then
			trickVanish(monster, victim, now)
			return true
		end
		local expired = now - monster.trickArmedAt > trick.ArmedSeconds
		if expired or distance < trick.Distance[1] or distance > trick.Distance[2] or witnessed(monster, victim, { position }) then
			setTrick(monster, nil)
			monster.trickAt = now + (if expired then range(monster.rng, trick.ArmedCooldown) else trick.RetrySeconds)
			monster.humanoid.WalkSpeed = monster.settings.Speeds.Chase
			return false
		end
		local stalk = trick.Stalk
		if stalk then
			monster.humanoid.WalkSpeed = if distance <= stalk.Distance then stalk.Speed else monster.settings.Speeds.Chase
		end
		return false
	end
	if monster.trickArmed then
		setTrick(monster, nil)
		monster.humanoid.WalkSpeed = monster.settings.Speeds.Chase
	end
	if now < monster.trickAt then
		return false
	end
	if not visible or angle < trick.BehindDegrees or distance < trick.Distance[1] or distance > trick.Distance[2] then
		monster.trickBehindSince = nil
		return false
	end
	local since = monster.trickBehindSince
	if not since then
		monster.trickBehindSince = now
		return false
	end
	if now - since < trick.ArmSeconds then
		return false
	end
	monster.trickBehindSince = nil
	if witnessed(monster, victim, { position }) or monster.rng:NextNumber() >= trick.Chance then
		monster.trickAt = now + trick.RetrySeconds
		return false
	end
	setTrick(monster, victim.player)
	return false
end

local function thinkVanished(monster: Monster, now: number)
	local victim = victimOf(monster, monster.target)
	if not victim then
		hide(monster)
		return
	end
	if now < monster.trickUntil then
		return
	end
	local reappear = monster.settings.Trick.Reappear
	local spot, align = trickSpot(monster, victim)
	if not spot or align < reappear.AheadDot then
		local corner = cornerSpot(monster, victim)
		if corner then
			spot = corner
		elseif spot and now < monster.trickUntil + reappear.AheadWaitSeconds then
			return
		end
	end
	if spot then
		trickReappear(monster, victim, spot, now)
	elseif now >= monster.trickUntil + monster.settings.Trick.GiveUpSeconds then
		monster.hopTarget = victim.player
		hide(monster)
	end
end

local function planFlank(monster: Monster, position: Vector3?, heading: Vector3?): FlankPlan?
	local graph = monster.graph
	local cunning = monster.settings.Cunning
	if not graph or not cunning or not position or not heading then
		return nil
	end
	local flank = cunning.Flank
	local playerCell = MazeGraph.cellAt(graph, position)
	local monsterCell = MazeGraph.cellAt(graph, monster.root.Position)
	if not playerCell or not monsterCell then
		return nil
	end
	local apart = MazeGraph.distance(graph, monsterCell, playerCell, flank.MaxRoute)
	if apart and apart < flank.MinCells then
		return nil
	end
	local predicted = MazeGraph.predict(graph, playerCell, heading, flank.Lookahead)
	if table.find(predicted, monsterCell) then
		return nil
	end
	local speed = monster.settings.Speeds.Flank
	local avoid: { [number]: boolean } = {}
	local best: FlankPlan? = nil
	local bestScore = math.huge
	for depth = 1, #predicted - 1 do
		avoid[predicted[depth]] = true
		if depth < flank.MinDepth then
			continue
		end
		local intercept = predicted[depth + 1]
		local route = MazeGraph.route(graph, monsterCell, intercept, avoid, flank.MaxRoute)
		if not route or #route < 3 then
			continue
		end
		local monsterTime = (#route - 1) * graph.cell / speed
		local playerTime = depth * graph.cell / flank.PlayerSpeed
		if monsterTime > playerTime * flank.Slack then
			continue
		end
		local score = math.abs(monsterTime - playerTime) + depth * 0.25
		if score < bestScore then
			bestScore = score
			local pre = route[#route - 1]
			local doorway = MazeGraph.door(graph, pre, intercept)
			local inward = flat(MazeGraph.center(graph, pre) - doorway)
			local approach = flat(MazeGraph.center(graph, intercept) - MazeGraph.center(graph, predicted[depth]))
			local side = approach - inward * approach:Dot(inward)
			local shift = if side.Magnitude > EPSILON then side.Unit * flank.AmbushSide else Vector3.zero
			best = {
				route = route,
				intercept = intercept,
				ambush = doorway + inward * flank.AmbushInset - shift,
				face = doorway,
				approach = approach,
			}
		end
	end
	return best
end

local function onCourse(monster: Monster): boolean
	local graph = monster.graph
	local cell = monster.flankCell
	local last = monster.lastSeen
	local heading = monster.lastHeading
	if not graph or not cell or not last or not heading then
		return false
	end
	local playerCell = MazeGraph.cellAt(graph, last)
	if not playerCell then
		return false
	end
	return table.find(MazeGraph.predict(graph, playerCell, heading, monster.settings.Cunning.Flank.Lookahead), cell) ~= nil
end

local function startFlank(monster: Monster, victim: Victim, plan: FlankPlan, now: number)
	local graph = monster.graph :: MazeGraph.Graph
	local flank = monster.settings.Cunning.Flank
	local route = plan.route
	local points: { Vector3 } = {}
	for index = 2, #route - 1 do
		local doorway = MazeGraph.door(graph, route[index - 1], route[index])
		table.insert(points, floorPoint(monster, doorway) or doorway)
	end
	table.insert(points, floorPoint(monster, plan.ambush) or plan.ambush)
	monster.flankPoints = points
	monster.flankCell = plan.intercept
	monster.flankFace = plan.face
	monster.flankApproach = plan.approach
	monster.flankCheckAt = now + flank.ReplanSeconds
	monster.flankAt = now + range(monster.rng, flank.Cooldown)
	monster.humanoid.WalkSpeed = monster.settings.Speeds.Flank
	monster.humanoid.AutoRotate = true
	clearPath(monster)
	monster.pathFailures = 0
	requestRoute(monster, points)
	if monster.state ~= FLANKING then
		setState(monster, FLANKING, victim.player)
	end
end

local function tryFlank(monster: Monster, victim: Victim, visible: boolean, distance: number, now: number): boolean
	local cunning = monster.settings.Cunning
	if monster.phase ~= CUNNING or not cunning or now < monster.flankAt then
		return false
	end
	local flank = cunning.Flank
	if visible and distance < flank.MinDistance then
		return false
	end
	monster.flankAt = now + flank.RetrySeconds
	if monster.rng:NextNumber() >= flank.Chance then
		return false
	end
	local position = if visible then victim.root.Position else monster.lastSeen
	local heading = if visible then headingOf(victim) else monster.lastHeading
	local plan = planFlank(monster, position, heading)
	if not plan then
		return false
	end
	startFlank(monster, victim, plan, now)
	return true
end

local function startAmbush(monster: Monster, victim: Victim, now: number)
	local flank = monster.settings.Cunning.Flank
	stop(monster)
	monster.humanoid.AutoRotate = false
	monster.ambushUntil = now + range(monster.rng, flank.AmbushSeconds)
	monster.flankCheckAt = now + flank.ReplanSeconds
	local keys: { MonsterPath.Key }? = nil
	local holding = false
	local face = monster.flankFace
	local approach = monster.flankApproach
	if face and approach and monster.rng:NextNumber() < flank.WallChance then
		keys, holding = planClimb(monster, {
			directions = { -approach, approach, flat(monster.root.Position - face) },
			height = flank.WallHeight,
			minRoom = 0,
			watch = face,
		})
	end
	setState(monster, AMBUSHING, victim.player)
	if keys then
		runPath(monster, keys, holding)
		monster.perched = true
	end
end

local function thinkFlank(monster: Monster, now: number)
	local flank = monster.settings.Cunning.Flank
	local victim = victimOf(monster, monster.target)
	if not victim then
		search(monster, huntGoal(monster))
		return
	end
	local visible = sense(monster, victim, now)
	local distance = (victim.root.Position - monster.root.Position).Magnitude
	if (visible and distance <= flank.EngageRange) or now - monster.stateStart > flank.MaxSeconds then
		startChase(monster, victim)
		return
	end
	if now >= monster.flankCheckAt then
		monster.flankCheckAt = now + flank.ReplanSeconds
		if not onCourse(monster) then
			local plan = planFlank(monster, monster.lastSeen, monster.lastHeading)
			if plan then
				startFlank(monster, victim, plan, now)
			else
				startChase(monster, victim)
			end
			return
		end
	end
	local status = followPath(monster)
	if status == "arrived" then
		startAmbush(monster, victim, now)
		return
	elseif status == "idle" then
		if monster.pathFailures > 0 then
			startChase(monster, victim)
		else
			requestRoute(monster, monster.flankPoints)
		end
		return
	end
	checkStuck(monster, now)
end

local function thinkAmbush(monster: Monster, now: number)
	local flank = monster.settings.Cunning.Flank
	local victim = victimOf(monster, monster.target)
	if not victim then
		if monster.perched then
			drop(monster, nil)
		else
			search(monster, huntGoal(monster))
		end
		return
	end
	local visible = sense(monster, victim, now)
	local distance = (victim.root.Position - monster.root.Position).Magnitude
	if visible and distance <= flank.AmbushRange then
		monster.noticed[victim.player] = now
		if monster.perched then
			drop(monster, victim)
		else
			setState(monster, NOTICING, victim.player)
			monster.noticeHold = flank.BurstSeconds
		end
		return
	end
	if now >= monster.ambushUntil then
		if monster.perched then
			drop(monster, nil)
		else
			search(monster, huntGoal(monster))
		end
		return
	end
	if now >= monster.flankCheckAt then
		monster.flankCheckAt = now + flank.ReplanSeconds
		if not monster.perched and not onCourse(monster) then
			local plan = planFlank(monster, monster.lastSeen, monster.lastHeading)
			if plan then
				startFlank(monster, victim, plan, now)
			else
				search(monster, huntGoal(monster))
			end
		end
	end
end

local function thinkChase(monster: Monster, now: number)
	local settings = monster.settings
	local victim = victimOf(monster, monster.target)
	if not victim then
		if monster.lastSeen then
			search(monster, huntGoal(monster))
		else
			roam(monster)
		end
		return
	end
	local visible = canSee(monster, victim)
	if visible then
		monster.lastSeen = victim.root.Position
		monster.lastSeenAt = now
		monster.lastHeading = headingOf(victim)
	end
	local distance = (victim.root.Position - monster.root.Position).Magnitude
	if updateTrick(monster, victim, distance, visible, now) then
		return
	end
	if visible and distance <= settings.Attack.Range then
		monster.humanoid.WalkSpeed = settings.Speeds.Lunge
		monster.humanoid.AutoRotate = false
		clearPath(monster)
		setState(monster, ATTACKING, victim.player)
		return
	end
	if now - monster.lastSeenAt > settings.Senses.LoseSeconds then
		local cunning = settings.Cunning
		if cunning and cunning.Enabled and monster.phase == FERAL and monster.rng:NextNumber() < cunning.EscapeChance then
			setPhase(monster, CUNNING, now)
		end
		search(monster, huntGoal(monster))
		return
	end
	if not monster.trickArmed and tryFlank(monster, victim, visible, distance, now) then
		return
	end
	if visible and distance <= settings.Path.DirectChaseDistance then
		clearPath(monster)
		monster.humanoid:MoveTo(victim.root.Position)
	else
		if now >= monster.nextRepath then
			monster.nextRepath = now + settings.Path.RepathSeconds
			requestPath(monster, victim.root.Position)
		end
		followPath(monster)
		checkStuck(monster, now)
		local detour = settings.Path.Detour
		local long = monster.pathLength > detour.Length and monster.pathLength > distance * detour.Ratio
		if monster.pathFailures >= settings.Path.FailuresBeforeHop or (long and now >= monster.chaseHopAt) then
			monster.pathFailures = 0
			monster.chaseHopAt = now + detour.Cooldown
			tvHop(monster, victim.player)
		end
	end
end

local function thinkAttack(monster: Monster, now: number)
	local victim = victimOf(monster, monster.target)
	if not victim then
		roam(monster)
		return
	end
	monster.humanoid:MoveTo(victim.root.Position)
	if now - monster.stateStart < monster.settings.Timing.AttackWindup then
		return
	end
	if (victim.root.Position - monster.root.Position).Magnitude <= monster.settings.Attack.Reach then
		catch(monster, victim)
	else
		startChase(monster, victim)
	end
end

local function think(monster: Monster, now: number)
	local list = victims(monster)
	local state = monster.state
	if #list == 0 then
		monster.activeSince = nil
		monster.lureAt = nil
		monster.viewWaitUntil = nil
		if state == CAUGHT then
			afterCatch(monster, now - monster.stateStart)
		elseif state ~= HIDDEN then
			hide(monster)
		end
		return
	end
	local timing = monster.settings.Timing
	if not monster.activeSince then
		monster.activeSince = now
		if state == HIDDEN then
			monster.emergeAt = now + timing.FirstDelay
		end
	end
	updatePhase(monster, now)
	local elapsed = now - monster.stateStart
	if state == HIDDEN then
		thinkHidden(monster, now)
	elseif state == EMERGING then
		if pathDone(monster) then
			release(monster)
			monster.nextHopAt = now + range(monster.rng, timing.RoamHop)
			local victim = victimOf(monster, monster.target)
			if monster.chaseAfterEmerge and victim then
				startChase(monster, victim)
			else
				roam(monster)
			end
		end
	elseif state == ENTERING then
		if pathDone(monster) then
			hide(monster)
		end
	elseif state == LURKING then
		thinkLurking(monster, now)
	elseif state == CAUGHT then
		afterCatch(monster, elapsed)
	elseif state == VANISHED then
		thinkVanished(monster, now)
	elseif state == FLANKING then
		thinkFlank(monster, now)
	elseif state == AMBUSHING then
		thinkAmbush(monster, now)
	elseif state == NOTICING then
		if elapsed >= (monster.noticeHold or timing.Notice) then
			local victim = victimOf(monster, monster.target)
			if mustDrop(monster) then
				drop(monster, victim)
			elseif victim then
				startChase(monster, victim)
			else
				search(monster, huntGoal(monster))
			end
		end
	elseif state == DROPPING then
		if pathDone(monster) then
			release(monster)
			local victim = victimOf(monster, monster.target)
			if victim then
				startChase(monster, victim)
			else
				search(monster, huntGoal(monster))
			end
		end
	elseif state == CLIMBING then
		thinkClimb(monster, now)
	elseif state == RETREATING then
		local spot = monster.retreatSpot
		if not spot then
			hide(monster)
			return
		end
		local status = followPath(monster)
		local distance = flatDistance(spot.stand.Position, monster.root.Position)
		if distance <= monster.settings.Tv.EnterDistance or status == "arrived" then
			enter(monster, spot)
			return
		elseif monster.pathFailures > 0 then
			if distance <= NEAR_ENTER_DISTANCE then
				enter(monster, spot)
			else
				stop(monster)
				hide(monster)
			end
			return
		elseif status == "idle" then
			requestPath(monster, spot.stand.Position)
		end
		checkStuck(monster, now)
	elseif state == ROAMING or state == SEARCHING then
		thinkWander(monster, now)
	elseif state == CHASING then
		thinkChase(monster, now)
	elseif state == ATTACKING then
		thinkAttack(monster, now)
	end
end

local function targetPosition(monster: Monster): Vector3?
	local player = monster.target
	local character = if player then player.Character else nil
	local root = if character then character:FindFirstChild(ROOT_NAME) else nil
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function updateNoise(dt: number, now: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild(ROOT_NAME) else nil
		if not character or not root or not root:IsA("BasePart") then
			continue
		end
		local state = noiseStates[player]
		if not state then
			state = Noise.new()
			noiseStates[player] = state
		end
		Noise.step(state, character, root, dt, now)
	end
end

local function onHeartbeat(dt: number)
	local now = os.clock()
	updateNoise(dt, now)
	local time = serverNow()
	for _, monster in monsters do
		if not monster.model.Parent then
			continue
		end
		local kinematic = monster.kinematic
		if kinematic then
			monster.root.CFrame = MonsterPath.evaluate(kinematic.keys, time - kinematic.start)
		end
		local state = monster.state
		if state == NOTICING or state == ATTACKING or state == CAUGHT then
			local position = targetPosition(monster)
			if position then
				faceToward(monster, position, dt)
			end
		elseif state == AMBUSHING and monster.flankFace then
			faceToward(monster, monster.flankFace, dt)
		end
		monster.thinkElapsed += dt
		if monster.thinkElapsed >= monster.settings.Timing.Think then
			monster.thinkElapsed = 0
			think(monster, now)
		end
	end
end

local function childrenNamed(parent: Instance, names: { string }, list: { Instance })
	for _, name in names do
		local child = parent:FindFirstChild(name)
		if child then
			table.insert(list, child)
		end
	end
end

local function build(key: string, levelKey: string, levelModel: Model): Monster?
	local settings = (SETTINGS.Types :: any)[key]
	if not settings then
		warn("MonsterSystem: Config.Monsters.Types." .. key .. " not found")
		return nil
	end
	local template = findTemplate(settings.ModelName)
	if not template then
		return nil
	end
	local model = template:Clone()
	model:ScaleTo(settings.Scale)
	local mesh = model:FindFirstChildWhichIsA("MeshPart")
	if not mesh then
		warn("MonsterSystem: " .. settings.ModelName .. " has no MeshPart")
		return nil
	end
	local anchorBone = mesh:FindFirstChild(settings.AnchorBone, true)
	local anchorY = if anchorBone and anchorBone:IsA("Bone") then mesh.CFrame:PointToObjectSpace(anchorBone.WorldPosition).Y else 0
	local rootSize = Vector3.new(settings.RootSize[1], settings.RootSize[2], settings.RootSize[3])
	local root = Instance.new("Part")
	root.Name = ROOT_NAME
	root.Size = rootSize
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Anchored = true
	root.CFrame = frame(mesh.Position, flat(mesh.CFrame.LookVector), UP)
	local proneMesh = root.CFrame * CFrame.new(0, 0, anchorY) * CFrame.Angles(-math.pi / 2, 0, 0)
	local shift = proneMesh * mesh.CFrame:Inverse()
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = shift * descendant.CFrame
		end
	end
	root.Parent = model
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= root then
			descendant.Anchored = false
			descendant.Massless = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = root
		end
	end
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = math.max(settings.RootHeight - rootSize.Y / 2, 0)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.NameDisplayDistance = 0
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.AutoJumpEnabled = false
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge
	humanoid.WalkSpeed = settings.Speeds.Roam
	humanoid.Parent = model
	for _, state in DISABLED_STATES do
		humanoid:SetStateEnabled(state, false)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute(SETTINGS.TypeAttribute, key)
	CollectionService:AddTag(model, SETTINGS.Tag)

	local floorModel = levelModel:FindFirstChild(FLOOR_NAME)
	local floorPart = if floorModel then floorModel:FindFirstChildWhichIsA("BasePart", true) else nil
	local floorCFrame, floorSize = levelModel:GetBoundingBox()
	if floorPart then
		floorCFrame, floorSize = floorPart.CFrame, floorPart.Size
	end
	local floorTop = floorCFrame.Position.Y + floorSize.Y / 2
	local surfaces: { Instance } = {}
	childrenNamed(levelModel, SETTINGS.SurfaceNames, surfaces)
	local obstacles = table.clone(surfaces)
	childrenNamed(levelModel, SETTINGS.ObstacleNames, obstacles)

	local monster: Monster = {
		key = key,
		settings = settings,
		level = levelKey,
		levelModel = levelModel,
		model = model,
		root = root,
		humanoid = humanoid,
		rootHeight = settings.RootHeight,
		spots = {},
		collision = levelModel:FindFirstChild(COLLISION_NAME),
		surfaces = surfaces,
		obstacles = obstacles,
		floorMin = Vector2.new(floorCFrame.Position.X - floorSize.X / 2, floorCFrame.Position.Z - floorSize.Z / 2),
		floorMax = Vector2.new(floorCFrame.Position.X + floorSize.X / 2, floorCFrame.Position.Z + floorSize.Z / 2),
		floorY = floorTop,
		state = HIDDEN,
		stateStart = os.clock(),
		target = nil,
		lastSeen = nil,
		lastSeenAt = 0,
		noticed = {},
		waypoints = {},
		waypointIndex = 1,
		pathBusy = false,
		pathToken = 0,
		pathFailures = 0,
		pathLength = 0,
		chaseHopAt = 0,
		nextRepath = 0,
		emergeAt = math.huge,
		viewWaitUntil = nil,
		nextHopAt = math.huge,
		climbAt = 0,
		hopTarget = nil,
		lureAt = nil,
		lureTarget = nil,
		chaseAfterEmerge = false,
		retreatSpot = nil,
		resumeState = ROAMING,
		activeSince = nil,
		progressAt = os.clock(),
		progressPosition = Vector3.zero,
		searchUntil = 0,
		searchGoal = nil,
		thinkElapsed = 0,
		kinematic = nil,
		pathId = 0,
		trickAt = 0,
		trickArmed = nil,
		trickBehindSince = nil,
		trickUntil = 0,
		trickArmedAt = 0,
		trickAhead = nil,
		noticeHold = nil,
		graph = MazeGraph.build(levelModel, levelModel:FindFirstChild(COLLISION_NAME)),
		phase = FERAL,
		phaseUntil = math.huge,
		flankAt = 0,
		flankPoints = {},
		flankCell = nil,
		flankFace = nil,
		flankApproach = nil,
		flankCheckAt = 0,
		ambushUntil = 0,
		perched = false,
		searchHeard = nil,
		lastHeading = nil,
		rng = Random.new(),
	}
	collectSpots(monster)
	if #monster.spots == 0 then
		warn("MonsterSystem: no usable TVs for " .. key .. " in " .. levelKey)
		model:Destroy()
		return nil
	end
	local first = monster.spots[1]
	model:PivotTo(frame(first.glass - first.normal * settings.Tv.Depth, first.normal, UP))
	model.Parent = monstersFolder()
	armGrab(monster)
	setState(monster, HIDDEN, nil)
	return monster
end

local function onCharacterAdded(player: Player)
	player:SetAttribute(SETTINGS.CaughtAttribute, nil)
	noiseStates[player] = nil
end

local function watchPlayer(player: Player)
	table.insert(connections, player.CharacterAdded:Connect(function()
		onCharacterAdded(player)
	end))
end

function MonsterSystem.getMonsters(): { Model }
	local list = {}
	for _, monster in monsters do
		table.insert(list, monster.model)
	end
	return list
end

function MonsterSystem.getLoudness(player: Player): number
	return loudnessOf(player)
end

function MonsterSystem.makeNoise(player: Player, loudness: number)
	local state = noiseStates[player]
	if not state then
		state = Noise.new()
		noiseStates[player] = state
	end
	Noise.bump(state, loudness)
end

function MonsterSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	local level = MapSystem.getActive()
	if level then
		local settings = (Config.Maps.Levels :: any)[level.key]
		for _, key in (if settings then settings.Monsters else nil) or {} do
			local monster = build(key, level.key, level.model)
			if monster then
				table.insert(monsters, monster)
			end
		end
	end
	table.insert(connections, RunService.Heartbeat:Connect(onHeartbeat))
	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player)
		noiseStates[player] = nil
	end))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

function MonsterSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, monster in monsters do
		monster.model:Destroy()
	end
	table.clear(monsters)
	table.clear(noiseStates)
end

return MonsterSystem
