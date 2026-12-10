local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent.Parent
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local DataService = require(Server:WaitForChild("Modules"):WaitForChild("DataService"))

local DiscoverySystem = {}

local isStarted = false

local function discover(player: Player, key: string)
	if not DataService.hasDiscovered(player, key) then
		DataService.setDiscovered(player, key)
	end
end

local function sweepLevels()
	local settings = Config.Index
	for _, player in Players:GetPlayers() do
		local level = player:GetAttribute(Config.Maps.PlayerAttribute)
		if type(level) == "string" and (Config.Maps.Levels :: any)[level] then
			discover(player, settings.LevelPrefix .. level)
		end
	end
end

local function sweepEntities()
	local settings = Config.Index
	local monsters = Config.Monsters
	for _, model in CollectionService:GetTagged(monsters.Tag) do
		local key = model:GetAttribute(monsters.TypeAttribute)
		local state = model:GetAttribute(monsters.StateAttribute)
		local target = model:GetAttribute(monsters.TargetAttribute)
		if type(key) ~= "string" or type(state) ~= "string" or type(target) ~= "number" then
			continue
		end
		if not table.find(settings.EntityStates, state) then
			continue
		end
		local player = Players:GetPlayerByUserId(target)
		if player then
			discover(player, settings.EntityPrefix .. key)
		end
	end
end

function DiscoverySystem.start()
	if isStarted then
		return
	end
	isStarted = true
	task.spawn(function()
		while isStarted do
			sweepLevels()
			sweepEntities()
			task.wait(Config.Index.PollSeconds)
		end
	end)
end

function DiscoverySystem.stop()
	isStarted = false
end

return DiscoverySystem
