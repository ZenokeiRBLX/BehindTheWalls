local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local SettingsSchema = require(Shared:WaitForChild("Modules"):WaitForChild("SettingsSchema"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Server"))
local DataService = require(Server:WaitForChild("Modules"):WaitForChild("DataService"))

local SettingsSystem = {}

type Bucket = {
	tokens: number,
	updatedAt: number,
}

local isStarted = false
local disconnects: { () -> () } = {}
local buckets: { [Player]: Bucket } = {}

local function takeToken(player: Player): boolean
	local settings = Config.Settings
	local now = os.clock()
	local bucket = buckets[player]
	if not bucket then
		bucket = { tokens = settings.ServerBurst, updatedAt = now }
		buckets[player] = bucket
	end
	bucket.tokens = math.min(settings.ServerBurst, bucket.tokens + (now - bucket.updatedAt) * settings.ServerRefillPerSecond)
	bucket.updatedAt = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function onSettingChange(player: Player, data: { key: string, value: number })
	if not takeToken(player) then
		return
	end
	local value = SettingsSchema.sanitize(data.key, data.value)
	if value == nil then
		return
	end
	DataService.setSetting(player, data.key, value)
end

function SettingsSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	table.insert(disconnects, Blink.SettingChange.On(onSettingChange))
	local removing = Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	table.insert(disconnects, function()
		removing:Disconnect()
	end)
end

function SettingsSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, disconnect in disconnects do
		disconnect()
	end
	table.clear(disconnects)
	table.clear(buckets)
end

return SettingsSystem
