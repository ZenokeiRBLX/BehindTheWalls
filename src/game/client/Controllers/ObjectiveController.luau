local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local HudController = require(script.Parent:WaitForChild("HudController"))

local ObjectiveController = {}

local DEFAULT_SET = "Default"
local REFRESH_SECONDS = 0.2
local QUESTS = Config.Quests

type ObjectiveSettings = {
	id: string?,
	text: string,
	progress: number?,
	goal: number?,
	target: (string | { string })?,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local currentSet: string? = nil
local signature: string? = nil
local elapsed = 0

local function objectivesFor(setName: string): { ObjectiveSettings }
	if setName ~= DEFAULT_SET then
		local level = (Config.Maps.Levels :: any)[setName]
		if level and level.Objectives then
			return level.Objectives
		end
	end
	return Config.Objectives.Default :: any
end

local function currentSetName(): string
	local value = Players.LocalPlayer:GetAttribute(Config.Maps.PlayerAttribute)
	return if type(value) == "string" and value ~= "" then value else DEFAULT_SET
end

local function readPosition(name: string): Vector3?
	local value = Workspace:GetAttribute(name)
	if typeof(value) == "Vector3" then
		return value
	elseif typeof(value) == "CFrame" then
		return value.Position
	end
	return nil
end

local function viewPoint(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function resolveTarget(target: (string | { string })?): Vector3?
	if type(target) == "string" then
		return readPosition(target)
	elseif type(target) ~= "table" then
		return nil
	end
	local from = viewPoint()
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, name in target do
		local position = readPosition(name)
		if position then
			local distance = if from then (position - from).Magnitude else 0
			if distance < bestDistance then
				best = position
				bestDistance = distance
			end
		end
	end
	return best
end

local function readProgress(objective: ObjectiveSettings): (number?, number?, boolean)
	local id = objective.id
	local goal = objective.goal
	if not id then
		return objective.progress, goal, false
	end
	local overrideGoal = Workspace:GetAttribute(QUESTS.ProgressPrefix .. id .. QUESTS.GoalSuffix)
	if type(overrideGoal) == "number" then
		goal = overrideGoal
	end
	local value = Workspace:GetAttribute(QUESTS.ProgressPrefix .. id)
	local progress = if type(value) == "number" then value else objective.progress
	if id == QUESTS.Exit.Id then
		local character = Players.LocalPlayer.Character
		if (character and character:GetAttribute(QUESTS.Exit.ExitingAttribute) ~= nil)
			or Players.LocalPlayer:GetAttribute(QUESTS.Exit.EscapedAttribute) == true
		then
			progress = 1
		end
	end
	local complete = (progress or 0) >= (goal or 1)
	if goal then
		return math.min(progress or 0, goal), goal, complete
	end
	return nil, nil, complete
end

local function refresh()
	local setName = currentSetName()
	local entries: { HudController.ObjectiveEntry } = {}
	local guideIndex: number? = nil
	local guideTarget: Vector3? = nil
	local parts: { string } = { setName }
	for index, objective in objectivesFor(setName) do
		local progress, goal, complete = readProgress(objective)
		if not complete and guideIndex == nil then
			guideIndex = index
			guideTarget = resolveTarget(objective.target)
		end
		entries[index] = {
			text = objective.text,
			progress = progress,
			goal = goal,
			complete = complete,
			guide = false,
		}
	end
	if guideIndex and guideTarget then
		entries[guideIndex].guide = true
	end
	for index, entry in entries do
		table.insert(parts, ("%d:%s:%s:%s:%s"):format(
			index,
			tostring(entry.progress),
			tostring(entry.goal),
			tostring(entry.complete),
			tostring(entry.guide)
		))
	end
	local key = table.concat(parts, "|")
	if key ~= signature then
		signature = key
		currentSet = setName
		HudController.setObjectives(entries)
	end
	HudController.setGuideTarget(guideTarget)
end

local function onHeartbeat(dt: number)
	elapsed += dt
	if elapsed < REFRESH_SECONDS then
		return
	end
	elapsed = 0
	refresh()
end

function ObjectiveController.getCurrentSet(): string?
	return currentSet
end

function ObjectiveController.start()
	if isStarted then
		return
	end
	isStarted = true
	table.insert(connections, Players.LocalPlayer:GetAttributeChangedSignal(Config.Maps.PlayerAttribute):Connect(refresh))
	table.insert(connections, Workspace.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, #QUESTS.ProgressPrefix) == QUESTS.ProgressPrefix then
			refresh()
		end
	end))
	table.insert(connections, RunService.Heartbeat:Connect(onHeartbeat))
	refresh()
end

function ObjectiveController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	HudController.setGuideTarget(nil)
	currentSet = nil
	signature = nil
end

return ObjectiveController
