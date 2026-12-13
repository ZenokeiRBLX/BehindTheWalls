-- ServerScriptService/Server/Modules/DataService.luau

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = script.Parent
local DataConfig = require(Modules:WaitForChild("DataConfig"))
local ProfileStore = require(Modules:WaitForChild("ProfileStore"))
local ProfileTemplate = require(Modules:WaitForChild("ProfileTemplate"))
local Replica = require(ServerScriptService:WaitForChild("ReplicaServer"))
local SharedModules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules")
local Config = require(SharedModules:WaitForChild("Config"))
local SettingsSchema = require(SharedModules:WaitForChild("SettingsSchema"))

export type PlayerData = ProfileTemplate.PlayerData

type PlayerProfile = ProfileStore.Profile<PlayerData>

local PROFILE_TEMPLATE: PlayerData = ProfileTemplate

local PLAYER_DATA_TOKEN = Replica.Token("PlayerData")
local PROFILE_STORE_NAME = "PlayerData_v1"
local PROFILE_LOAD_FAILURE_MESSAGE = "Unable to load your data. Please rejoin."

local livePlayerStore = ProfileStore.New(PROFILE_STORE_NAME, PROFILE_TEMPLATE)
local playerStore = livePlayerStore
if RunService:IsStudio() and DataConfig.UseMockProfileStoreInStudio == true then
	playerStore = livePlayerStore.Mock
end

local profiles: { [Player]: PlayerProfile } = {}
local playerReplicas: { [Player]: any } = {}
local playerAddedConnection: RBXScriptConnection?
local playerRemovingConnection: RBXScriptConnection?
local readyPlayerConnection: any?
local isStarted = false
local playerDataActionHandlers: { [string]: (Player, ...any) -> () } = {}

local DataService = {}

local function sanitizeCoins(amount: any): number
	return math.max(0, math.floor(tonumber(amount) or 0))
end

local function sanitizePlayTime(amount: any): number
	return math.max(0, math.floor(tonumber(amount) or 0))
end

local function sanitizeCount(amount: any): number
	return math.max(0, math.floor(tonumber(amount) or 0))
end

local function sanitizeTimestamp(amount: any): number
	return math.max(0, math.floor(tonumber(amount) or 0))
end

local function sanitizeBooleanMap(value: any): { [string]: boolean }
	if type(value) ~= "table" then
		return {}
	end

	local result = {}
	for key, mapValue in value do
		if type(key) == "string" and mapValue == true then
			result[key] = true
		end
	end

	return result
end

local function subscribePlayerReplica(player: Player)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and Replica.ReadyPlayers[player] == true then
		replica:Subscribe(player)
	end
end

local function setReplicaCoins(player: Player, coins: number)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and replica.Data.Coins ~= coins then
		replica:Set({ "Coins" }, coins)
	end
end

local function setReplicaWins(player: Player, wins: number)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and replica.Data.Wins ~= wins then
		replica:Set({ "Wins" }, wins)
	end
end

local function setReplicaDonated(player: Player, donated: number)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and replica.Data.Donated ~= donated then
		replica:Set({ "Donated" }, donated)
	end
end

local function createLeaderstats(player: Player, profile: PlayerProfile)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = profile.Data.Wins
	wins.Parent = leaderstats

	if not Config.isGamePlace() then
		local donated = Instance.new("IntValue")
		donated.Name = "Donated"
		donated.Value = profile.Data.Donated
		donated.Parent = leaderstats
	end

	leaderstats.Parent = player
end

local function updateLeaderstat(player: Player, statName: string, value: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(statName)
	if stat and stat:IsA("IntValue") then
		stat.Value = value
	end
end

local function setReplicaPlayTime(player: Player, playTime: number)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and replica.Data.PlayTime ~= playTime then
		replica:Set({ "PlayTime" }, playTime)
	end
end

local function setReplicaSetting(player: Player, settingName: string, value: number)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and replica.Data.Settings[settingName] ~= value then
		replica:Set({ "Settings", settingName }, value)
	end
end

local function setReplicaDiscovered(player: Player, key: string)
	local replica = playerReplicas[player]
	if replica and replica:IsActive() and replica.Data.Discovered[key] ~= true then
		replica:Set({ "Discovered", key }, true)
	end
end

local function dispatchPlayerDataAction(player: Player, actionName: any, ...: any)
	if typeof(actionName) ~= "string" then
		return
	end

	local handler = playerDataActionHandlers[actionName]
	if not handler then
		return
	end

	handler(player, ...)
end

local function createPlayerReplica(player: Player, profile: PlayerProfile)
	local replica = Replica.New({
		Token = PLAYER_DATA_TOKEN,
		Tags = {
			UserId = player.UserId,
		},
		Data = {
			Coins = profile.Data.Coins,
			Wins = profile.Data.Wins,
			Donated = profile.Data.Donated,
			PlayTime = profile.Data.PlayTime,
			Settings = table.clone(profile.Data.Settings),
			Discovered = table.clone(profile.Data.Discovered),
		},
	})

	replica.OnServerEvent:Connect(function(playerWhoFired: Player, actionName: any, ...: any)
		if playerWhoFired == player then
			dispatchPlayerDataAction(player, actionName, ...)
		end
	end)

	playerReplicas[player] = replica
	subscribePlayerReplica(player)
end

local function destroyPlayerReplica(player: Player)
	local replica = playerReplicas[player]
	if replica then
		playerReplicas[player] = nil
		replica:Destroy()
	end
end

local function cleanupPlayer(player: Player)
	destroyPlayerReplica(player)
	profiles[player] = nil
end

local function onPlayerAdded(player: Player)
	local profile = (playerStore :: any):StartSessionAsync(`{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	}) :: PlayerProfile?

	if profile == nil then
		player:Kick(PROFILE_LOAD_FAILURE_MESSAGE)
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.Data.Coins = sanitizeCoins(profile.Data.Coins)
	profile.Data.Wins = sanitizeCount(profile.Data.Wins)
	profile.Data.Donated = sanitizeCount(profile.Data.Donated)
	profile.Data.PlayTime = sanitizePlayTime(profile.Data.PlayTime)
	profile.Data.LastLogoutTime = sanitizeTimestamp(profile.Data.LastLogoutTime)
	profile.Data.Settings = SettingsSchema.sanitizeAll(profile.Data.Settings)
	profile.Data.Discovered = sanitizeBooleanMap(profile.Data.Discovered)

	profile.OnSessionEnd:Connect(function()
		cleanupPlayer(player)

		if player.Parent == Players then
			player:Kick("Your data was loaded on another server.")
		end
	end)

	if player.Parent == Players then
		profiles[player] = profile
		createPlayerReplica(player, profile)
		createLeaderstats(player, profile)
	else
		profile:EndSession()
	end
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		profile.Data.LastLogoutTime = os.time()
		profile:EndSession()
	end
end

function DataService.start()
	if isStarted then
		return
	end

	isStarted = true

	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	playerAddedConnection = Players.PlayerAdded:Connect(onPlayerAdded)
	playerRemovingConnection = Players.PlayerRemoving:Connect(onPlayerRemoving)
	readyPlayerConnection = Replica.NewReadyPlayer:Connect(subscribePlayerReplica)
end

function DataService.stop()
	if not isStarted then
		return
	end

	isStarted = false

	if playerAddedConnection then
		playerAddedConnection:Disconnect()
		playerAddedConnection = nil
	end

	if playerRemovingConnection then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end

	if readyPlayerConnection then
		readyPlayerConnection:Disconnect()
		readyPlayerConnection = nil
	end

	local activeProfiles = {}
	for player, profile in profiles do
		table.insert(activeProfiles, {
			player = player,
			profile = profile,
		})
	end

	for _, entry in activeProfiles do
		entry.profile.Data.LastLogoutTime = os.time()
		cleanupPlayer(entry.player)
		entry.profile:EndSession()
	end
end

function DataService.registerActionHandler(actionName: string, handler: (Player, ...any) -> ())
	playerDataActionHandlers[actionName] = handler
end

function DataService.resetData(player: Player): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	for key in profile.Data do
		profile.Data[key] = nil
	end
	profile:Reconcile()

	return true
end

function DataService.getProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function DataService.getData(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService.getCoins(player: Player): number?
	local data = DataService.getData(player)
	return if data then data.Coins else nil
end

function DataService.setCoins(player: Player, amount: number): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	local coins = sanitizeCoins(amount)
	profile.Data.Coins = coins
	setReplicaCoins(player, coins)

	return true
end

function DataService.addCoins(player: Player, amount: number): boolean
	local coins = DataService.getCoins(player)
	if coins == nil then
		return false
	end

	return DataService.setCoins(player, coins + amount)
end

function DataService.getWins(player: Player): number?
	local data = DataService.getData(player)
	return if data then data.Wins else nil
end

function DataService.setWins(player: Player, amount: number): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	local wins = sanitizeCount(amount)
	profile.Data.Wins = wins
	setReplicaWins(player, wins)
	updateLeaderstat(player, "Wins", wins)

	return true
end

function DataService.addWins(player: Player, amount: number): boolean
	local wins = DataService.getWins(player)
	if wins == nil then
		return false
	end

	return DataService.setWins(player, wins + amount)
end

function DataService.getDonated(player: Player): number?
	local data = DataService.getData(player)
	return if data then data.Donated else nil
end

function DataService.setDonated(player: Player, amount: number): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	local donated = sanitizeCount(amount)
	profile.Data.Donated = donated
	setReplicaDonated(player, donated)
	updateLeaderstat(player, "Donated", donated)

	return true
end

function DataService.addDonated(player: Player, amount: number): boolean
	local donated = DataService.getDonated(player)
	if donated == nil then
		return false
	end

	return DataService.setDonated(player, donated + amount)
end

function DataService.getPlayTime(player: Player): number?
	local data = DataService.getData(player)
	return if data then data.PlayTime else nil
end

function DataService.setPlayTime(player: Player, amount: number): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	local playTime = sanitizePlayTime(amount)
	profile.Data.PlayTime = playTime
	setReplicaPlayTime(player, playTime)

	return true
end

function DataService.addPlayTime(player: Player, amount: number): boolean
	local playTime = DataService.getPlayTime(player)
	if playTime == nil then
		return false
	end

	return DataService.setPlayTime(player, playTime + math.max(0, amount))
end

function DataService.getSetting(player: Player, settingName: string): number
	local data = DataService.getData(player)
	local stored = if data then data.Settings[settingName] else nil
	return if stored ~= nil then stored else SettingsSchema.default(settingName)
end

function DataService.setSetting(player: Player, settingName: string, value: number): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	local sanitized = SettingsSchema.sanitize(settingName, value)
	if sanitized == nil then
		return false
	end

	profile.Data.Settings[settingName] = sanitized
	setReplicaSetting(player, settingName, sanitized)

	return true
end

function DataService.hasDiscovered(player: Player, key: string): boolean
	local data = DataService.getData(player)
	return data ~= nil and data.Discovered[key] == true
end

function DataService.setDiscovered(player: Player, key: string): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end

	profile.Data.Discovered[key] = true
	setReplicaDiscovered(player, key)

	return true
end

return DataService
