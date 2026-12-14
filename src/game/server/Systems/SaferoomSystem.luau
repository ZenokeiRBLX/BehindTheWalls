local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local MapSystem = require(script.Parent:WaitForChild("MapSystem"))

local SaferoomSystem = {}

type Direction = "Enter" | "Leave"

type Door = {
	model: Model,
	glass: BasePart,
	outward: Vector3,
	prompt: ProximityPrompt,
}

type Transit = {
	character: Model,
	direction: Direction,
	target: CFrame,
	door: Door?,
}

type Candidate = {
	tv: Model,
	glass: BasePart,
	stand: Vector3,
}

local SETTINGS = Config.Saferoom
local DOORS = SETTINGS.Doors
local BLOCK_ATTRIBUTES = {
	"Ragdolled",
	Config.IntroHole.FallingAttribute,
	Config.Quests.Exit.ExitingAttribute,
	SETTINGS.TransitAttribute,
}
local SPREAD = { 0, 2.4, -2.4, 4.8, -4.8, 7.2 }
local EPSILON = 1e-4

local isStarted = false
local connections: { RBXScriptConnection } = {}
local template: Model? = nil
local room: Model? = nil
local roomLevel: string? = nil
local exitPrompt: ProximityPrompt? = nil
local exitGlass: BasePart? = nil
local doors: { [Model]: Door } = {}
local random = Random.new()
local transits: { [Player]: Transit } = {}
local lastTransit: { [Player]: number } = {}
local lastDoor: { [Player]: Door } = {}

local function flatten(vector: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	return if flat.Magnitude > EPSILON then flat.Unit else fallback
end

local function mapsFolder(): Instance
	local folder = Workspace:FindFirstChild(Config.Maps.WorkspaceName)
	if folder then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = Config.Maps.WorkspaceName
	created.Parent = Workspace
	return created
end

local function findTemplate(): Model?
	local stored = ServerStorage:FindFirstChild(SETTINGS.ModelName)
	if stored and stored:IsA("Model") then
		return stored
	end
	local placed = Workspace:FindFirstChild(SETTINGS.ModelName)
	if placed and placed:IsA("Model") then
		placed.Parent = ServerStorage
		return placed
	end
	return nil
end

local function glassOf(model: Model): BasePart?
	local glass = model:FindFirstChild(SETTINGS.Screen.GlassName, true)
	return if glass and glass:IsA("BasePart") then glass else nil
end

local function faceOf(glass: BasePart): Enum.NormalId
	local gui = glass:FindFirstChild(SETTINGS.Screen.GuiName)
	return if gui and gui:IsA("SurfaceGui") then gui.Face else Enum.NormalId.Front
end

local function outwardOf(glass: BasePart): Vector3
	return glass.CFrame:VectorToWorldSpace(Vector3.FromNormalId(faceOf(glass)))
end

local function verticalExtent(part: BasePart): number
	local cf = part.CFrame
	local half = part.Size / 2
	return math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z
end

local function floorBelow(position: Vector3, include: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	params.IgnoreWater = true
	local result = Workspace:Raycast(position, -Vector3.yAxis * SETTINGS.Transit.FloorProbe, params)
	return if result then result.Position.Y else nil
end

local function promptPoint(glass: BasePart, include: { Instance }): Vector3
	local settings = SETTINGS.Prompt
	local normal = Vector3.FromNormalId(faceOf(glass))
	local depth = math.abs(normal:Dot(glass.Size)) / 2
	local front = glass.CFrame:PointToWorldSpace(normal * (depth + settings.Offset))
	local out = flatten(glass.CFrame:VectorToWorldSpace(normal), -Vector3.zAxis)
	local floor = floorBelow(glass.Position + out * SETTINGS.Transit.StandOff, include)
	local height = if floor then floor + settings.Height else glass.Position.Y - verticalExtent(glass)
	return Vector3.new(front.X, math.min(height, glass.Position.Y), front.Z)
end

local function promptPosition(prompt: ProximityPrompt?, glass: BasePart): Vector3
	local anchor = if prompt then prompt.Parent else nil
	return if anchor and anchor:IsA("Attachment") then anchor.WorldPosition else glass.Position
end

local function makePrompt(glass: BasePart, action: string, include: { Instance }): ProximityPrompt
	local settings = SETTINGS.Prompt
	local anchor = Instance.new("Attachment")
	anchor.Name = "SaferoomPrompt"
	anchor.Position = glass.CFrame:PointToObjectSpace(promptPoint(glass, include))
	anchor.Parent = glass
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SaferoomPrompt"
	prompt.ActionText = action
	prompt.ObjectText = settings.ObjectText
	prompt.HoldDuration = settings.HoldSeconds
	prompt.MaxActivationDistance = settings.Distance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute(Config.Prompts.OffsetAttribute, Vector3.new(0, settings.Lift, 0))
	prompt.Parent = anchor
	return prompt
end

local function bodyOf(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function standHeight(humanoid: Humanoid, root: BasePart): number
	return humanoid.HipHeight + root.Size.Y / 2
end

local function blocked(player: Player, character: Model): boolean
	if player:GetAttribute(Config.Monsters.CaughtAttribute) then
		return true
	end
	for _, name in BLOCK_ATTRIBUTES do
		local value = character:GetAttribute(name)
		if value ~= nil and value ~= false then
			return true
		end
	end
	return false
end

local function occupants(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(SETTINGS.Attribute) then
			count += 1
		end
	end
	return count
end

local function arrivalFeet(): CFrame?
	local current = room
	if not current then
		return nil
	end
	local marker = current:FindFirstChild(SETTINGS.ArrivalName, true)
	if not marker or not marker:IsA("BasePart") then
		return nil
	end
	local feet = marker.Position - Vector3.yAxis * (marker.Size.Y / 2)
	local look = flatten(marker.CFrame.LookVector, -Vector3.zAxis)
	return CFrame.lookAt(feet, feet + look)
end

local function floorUnder(position: Vector3, include: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	params.IgnoreWater = true
	local probe = SETTINGS.Transit.FloorProbe
	local result = Workspace:Raycast(position + Vector3.yAxis * (probe / 2), -Vector3.yAxis * probe, params)
	return if result then result.Position else nil
end

local function doorFeet(door: Door, index: number): CFrame?
	local level = MapSystem.getLevel(SETTINGS.Level)
	if not level then
		return nil
	end
	local out = flatten(door.outward, flatten(door.glass.CFrame.LookVector, -Vector3.zAxis))
	local side = out:Cross(Vector3.yAxis)
	local lateral = SPREAD[((index - 1) % #SPREAD) + 1] * 0.5
	local guess = door.glass.Position + out * SETTINGS.Transit.StandOff + side * lateral
	local floor = floorUnder(guess, { level.model, Workspace.Terrain })
	local feet = floor or Vector3.new(guess.X, door.glass.Position.Y - door.glass.Size.Y, guess.Z)
	return CFrame.lookAt(feet, feet + out)
end

local function rootTarget(feet: CFrame, humanoid: Humanoid, root: BasePart): CFrame
	return feet + Vector3.yAxis * standHeight(humanoid, root)
end

local function streamAround(player: Player, position: Vector3)
	task.spawn(function()
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(position, SETTINGS.Transit.StreamTimeout)
		end)
		if not ok then
			warn(("SaferoomSystem: could not stream around %s for %s: %s"):format(tostring(position), player.Name, tostring(err)))
		end
	end)
end

local function clearTransit(player: Player, transit: Transit)
	if transits[player] ~= transit then
		return
	end
	transits[player] = nil
	if transit.character.Parent then
		transit.character:SetAttribute(SETTINGS.TransitAttribute, nil)
	end
end

local function finish(player: Player, transit: Transit)
	if transits[player] ~= transit then
		return
	end
	local character, _, root = bodyOf(player)
	if character ~= transit.character or not root then
		clearTransit(player, transit)
		return
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(transit.target)
	if transit.direction == "Enter" then
		player:SetAttribute(SETTINGS.Attribute, true)
		if transit.door then
			lastDoor[player] = transit.door
		end
	else
		player:SetAttribute(SETTINGS.Attribute, nil)
	end
	task.delay(SETTINGS.Transit.HoldSeconds, clearTransit, player, transit)
end

local function begin(player: Player, direction: Direction, door: Door?)
	if transits[player] then
		return
	end
	local now = os.clock()
	if now - (lastTransit[player] or -math.huge) < SETTINGS.Transit.Cooldown then
		return
	end
	local character, humanoid, root = bodyOf(player)
	if not character or not humanoid or not root or blocked(player, character) then
		return
	end
	if MapSystem.getPlayerMap(player) ~= SETTINGS.Level or roomLevel ~= SETTINGS.Level then
		return
	end
	local inside = player:GetAttribute(SETTINGS.Attribute) == true
	local feet: CFrame?
	local index = occupants() + 1
	if direction == "Enter" then
		if inside or not door then
			return
		end
		if (root.Position - promptPosition(door.prompt, door.glass)).Magnitude > SETTINGS.Prompt.Distance + 6 then
			return
		end
		local arrival = arrivalFeet()
		if arrival then
			local lateral = SPREAD[((index - 1) % #SPREAD) + 1]
			feet = arrival + arrival.RightVector * lateral
		end
	else
		local glass = exitGlass
		if not inside or not glass or (root.Position - promptPosition(exitPrompt, glass)).Magnitude > SETTINGS.Prompt.Distance + 6 then
			return
		end
		local back = lastDoor[player]
		if not back or not back.model.Parent then
			back = nil
			for _, candidate in doors do
				back = candidate
				break
			end
		end
		door = back
		if back then
			feet = doorFeet(back, index)
		end
	end
	if not feet then
		warn(("SaferoomSystem: no %s destination for %s"):format(direction, player.Name))
		return
	end
	lastTransit[player] = now
	local target = rootTarget(feet, humanoid, root)
	local transit: Transit = {
		character = character,
		direction = direction,
		target = target,
		door = door,
	}
	transits[player] = transit
	character:SetAttribute(SETTINGS.ArrivalAttribute, target)
	character:SetAttribute(SETTINGS.TransitAttribute, direction)
	streamAround(player, target.Position)
	task.delay(SETTINGS.Transit.InSeconds, finish, player, transit)
end

local function partsUnder(root: Instance?): { BasePart }
	local list = {}
	if root then
		for _, part in root:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(list, part)
			end
		end
	end
	return list
end

local function floorTopOf(level: MapSystem.Level): number
	local top = -math.huge
	for _, part in partsUnder(level.model:FindFirstChild(DOORS.FloorName)) do
		top = math.max(top, part.Position.Y + part.Size.Y / 2)
	end
	return if top > -math.huge then top else level.entry.Position.Y
end

local function insideAny(boxes: { BasePart }, point: Vector3, margin: number): boolean
	for _, part in boxes do
		local p = part.CFrame:PointToObjectSpace(point)
		local half = part.Size / 2
		if math.abs(p.X) <= half.X + margin and math.abs(p.Y) <= half.Y + margin and math.abs(p.Z) <= half.Z + margin then
			return true
		end
	end
	return false
end

local function taggedPositions(level: Model, tag: string): { Vector3 }
	local list = {}
	for _, tagged in CollectionService:GetTagged(tag) do
		if tagged:IsDescendantOf(level) then
			if tagged:IsA("Model") then
				table.insert(list, tagged:GetPivot().Position)
			elseif tagged:IsA("BasePart") then
				table.insert(list, tagged.Position)
			end
		end
	end
	return list
end

local function nearAny(points: { Vector3 }, position: Vector3, distance: number): boolean
	for _, point in points do
		if (Vector3.new(point.X, position.Y, point.Z) - position).Magnitude < distance then
			return true
		end
	end
	return false
end

local function doorCandidates(level: MapSystem.Level): { Candidate }
	local folder = level.model:FindFirstChild(DOORS.TvFolder)
	if not folder then
		return {}
	end
	local floorTop = floorTopOf(level)
	local boxes = partsUnder(level.model:FindFirstChild(DOORS.CollisionName))
	local entry = { level.entry.Position }
	local stoves = taggedPositions(level.model, Config.FleshPot.Tag)
	local exits = taggedPositions(level.model, Config.Quests.Exit.Tag)
	local list: { Candidate } = {}
	for _, tv in folder:GetChildren() do
		if not tv:IsA("Model") or not tv:HasTag(Config.SignalMaze.ScreenTag) then
			continue
		end
		local glass = glassOf(tv)
		if not glass or math.abs(glass.CFrame.LookVector.Y) > DOORS.MaxTilt then
			continue
		end
		if glass.Position.Y - verticalExtent(glass) - floorTop > DOORS.MaxGlassBottom then
			continue
		end
		local look = flatten(outwardOf(glass), flatten(glass.CFrame.LookVector, -Vector3.zAxis))
		local standXZ = glass.Position + look * DOORS.StandOff
		local stand = Vector3.new(standXZ.X, floorTop + DOORS.ProbeHeight, standXZ.Z)
		local probe = Vector3.new(glass.Position.X, floorTop + DOORS.ProbeHeight, glass.Position.Z) + look * DOORS.Probe
		if insideAny(boxes, stand, DOORS.Clearance) or insideAny(boxes, probe, DOORS.Clearance) then
			continue
		end
		if nearAny(entry, stand, DOORS.MinEntryDistance) or nearAny(stoves, stand, DOORS.MinStoveDistance) or nearAny(exits, stand, DOORS.MinExitDistance) then
			continue
		end
		table.insert(list, { tv = tv, glass = glass, stand = stand })
	end
	return list
end

local function pickDoors(candidates: { Candidate }): { Candidate }
	local pool = table.clone(candidates)
	local chosen: { Candidate } = {}
	while #chosen < DOORS.Count and #pool > 0 do
		local spaced: { Candidate } = {}
		for _, candidate in pool do
			local apart = true
			for _, picked in chosen do
				if (candidate.stand - picked.stand).Magnitude < DOORS.MinSpacing then
					apart = false
					break
				end
			end
			if apart then
				table.insert(spaced, candidate)
			end
		end
		local from = if #spaced > 0 then spaced else pool
		local pick = from[random:NextInteger(1, #from)]
		table.insert(chosen, pick)
		table.remove(pool, table.find(pool, pick) :: number)
	end
	return chosen
end

local function whiten(glass: BasePart)
	local look = DOORS.Look
	local gui = glass:FindFirstChild(SETTINGS.Screen.GuiName)
	if gui and gui:IsA("SurfaceGui") then
		gui.Brightness = look.Brightness
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = look.PixelsPerStud
		gui:SetAttribute("BaseBrightness", look.Brightness)
		for _, child in gui:GetChildren() do
			if child.Name == DOORS.SilhouetteName then
				child:Destroy()
			end
		end
		local static = gui:FindFirstChild(SETTINGS.Screen.StaticName)
		if not static or not static:IsA("ImageLabel") then
			if static then
				static:Destroy()
			end
			local label = Instance.new("ImageLabel")
			label.Name = SETTINGS.Screen.StaticName
			label.Size = UDim2.fromScale(1, 1)
			label.BorderSizePixel = 0
			label.ZIndex = 1
			label.Parent = gui
			static = label
		end
		local label = static :: ImageLabel
		label.Image = look.StaticImage
		label.ImageRectSize = Vector2.new(SETTINGS.Screen.Frame, SETTINGS.Screen.Frame)
		label.ImageRectOffset = Vector2.zero
		label.ImageColor3 = look.StaticColor
		label.ImageTransparency = look.StaticTransparency
		label.BackgroundColor3 = look.Background
		label.BackgroundTransparency = 0
		label.ScaleType = Enum.ScaleType.Stretch
		local roll = gui:FindFirstChild(SETTINGS.Screen.RollName)
		if roll and roll:IsA("Frame") then
			roll.BackgroundColor3 = look.RollColor
			roll.BackgroundTransparency = look.RollTransparency
		end
	end
	glass.Color = look.Background
	local light = glass:FindFirstChildOfClass("SurfaceLight")
	if not light then
		local created = Instance.new("SurfaceLight")
		created.Parent = glass
		light = created
	end
	local surfaceLight = light :: SurfaceLight
	surfaceLight.Color = look.LightColor
	surfaceLight.Brightness = look.LightBrightness
	surfaceLight.Range = look.LightRange
	surfaceLight.Angle = look.LightAngle
	surfaceLight.Face = faceOf(glass)
	surfaceLight.Shadows = false
	surfaceLight:SetAttribute("BaseLightBrightness", nil)
	surfaceLight:SetAttribute("BaseLightRange", nil)
	surfaceLight:SetAttribute("BaseBrightness", look.LightBrightness)
	surfaceLight:SetAttribute("BaseRange", look.LightRange)
end

local function convertDoors(level: MapSystem.Level): { Model }
	local folder = level.model:FindFirstChild(DOORS.ModelName)
	if not folder then
		local created = Instance.new("Model")
		created.Name = DOORS.ModelName
		created.Parent = level.model
		folder = created
	end
	local converted = {}
	for index, candidate in pickDoors(doorCandidates(level)) do
		local tv = candidate.tv
		tv:RemoveTag(Config.SignalMaze.ScreenTag)
		tv:AddTag(SETTINGS.DoorTag)
		tv:AddTag(SETTINGS.ScreenTag)
		tv:SetAttribute(DOORS.IndexAttribute, index)
		whiten(candidate.glass)
		local spawn = candidate.glass:FindFirstChild(DOORS.SpawnName)
		if spawn then
			spawn:Destroy()
		end
		if not candidate.glass:FindFirstChild(DOORS.AudioName) then
			local audio = Instance.new("Attachment")
			audio.Name = DOORS.AudioName
			audio.Parent = candidate.glass
		end
		tv.Parent = folder
		table.insert(converted, tv)
	end
	return converted
end

local function bindDoor(model: Model, level: Model)
	if doors[model] then
		return
	end
	local glass = glassOf(model)
	if not glass then
		warn(("SaferoomSystem: door %s has no %s"):format(model:GetFullName(), SETTINGS.Screen.GlassName))
		return
	end
	local prompt = makePrompt(glass, SETTINGS.Prompt.EnterAction, { level, Workspace.Terrain })
	local door: Door = {
		model = model,
		glass = glass,
		outward = outwardOf(glass),
		prompt = prompt,
	}
	doors[model] = door
	table.insert(connections, prompt.Triggered:Connect(function(player)
		begin(player, "Enter", door)
	end))
end

local function bindExit(model: Model, placed: Model)
	local glass = glassOf(model)
	if not glass then
		warn(("SaferoomSystem: %s has no %s"):format(model:GetFullName(), SETTINGS.Screen.GlassName))
		return
	end
	exitGlass = glass
	local prompt = makePrompt(glass, SETTINGS.Prompt.LeaveAction, { placed, Workspace.Terrain })
	exitPrompt = prompt
	table.insert(connections, prompt.Triggered:Connect(function(player)
		begin(player, "Leave", nil)
	end))
end

local function placeRoom(level: MapSystem.Level): Model?
	local source = template
	if not source then
		return nil
	end
	local origin = level.model:GetAttribute(Config.Maps.OriginAttribute)
	local base = if typeof(origin) == "Vector3" then origin else level.model:GetPivot().Position
	local clone = source:Clone()
	local box = clone:GetBoundingBox()
	clone:PivotTo(clone:GetPivot() + (base + SETTINGS.Offset - box.Position))
	clone.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	clone.Parent = mapsFolder()
	return clone
end

local function resolve()
	local level = MapSystem.getLevel(SETTINGS.Level)
	local active = MapSystem.getActive()
	if room or not level or not active or active.key ~= SETTINGS.Level then
		return
	end
	local placed = placeRoom(level)
	if not placed then
		return
	end
	room = placed
	roomLevel = SETTINGS.Level
	for _, model in placed:GetDescendants() do
		if model:IsA("Model") and CollectionService:HasTag(model, SETTINGS.ExitTag) then
			bindExit(model, placed)
			break
		end
	end
	if not exitPrompt then
		warn(("SaferoomSystem: %s has no model tagged %s, run assets/saferoom/saferoom-v1.luau apply"):format(placed:GetFullName(), SETTINGS.ExitTag))
	end
	for _, model in convertDoors(level) do
		bindDoor(model, level.model)
	end
	if next(doors) == nil then
		warn(("SaferoomSystem: no TV in %s.%s could become a saferoom door"):format(level.model:GetFullName(), DOORS.TvFolder))
	end
end

local function watchPlayer(player: Player)
	table.insert(connections, player.CharacterAdded:Connect(function()
		player:SetAttribute(SETTINGS.Attribute, nil)
		transits[player] = nil
	end))
end

function SaferoomSystem.isInside(player: Player): boolean
	return player:GetAttribute(SETTINGS.Attribute) == true
end

function SaferoomSystem.getRoom(): Model?
	return room
end

function SaferoomSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	template = findTemplate()
	if not template then
		warn(("SaferoomSystem: no %s model in Workspace or ServerStorage"):format(SETTINGS.ModelName))
		return
	end
	resolve()
	task.spawn(function()
		while isStarted and not room do
			task.wait(SETTINGS.ResolveSeconds)
			resolve()
		end
	end)
	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player)
		transits[player] = nil
		lastTransit[player] = nil
		lastDoor[player] = nil
	end))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

function SaferoomSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, door in doors do
		local anchor = door.prompt.Parent
		if anchor then
			anchor:Destroy()
		end
	end
	table.clear(doors)
	if exitPrompt and exitPrompt.Parent then
		exitPrompt.Parent:Destroy()
	end
	exitPrompt = nil
	exitGlass = nil
	if room then
		room:Destroy()
	end
	room = nil
	roomLevel = nil
	table.clear(transits)
	table.clear(lastTransit)
	table.clear(lastDoor)
end

return SaferoomSystem
