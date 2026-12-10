local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local SettingsSchema = require(Shared:WaitForChild("Modules"):WaitForChild("SettingsSchema"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Client"))
local PlayerDataController = require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("PlayerDataController"))

local PlayerSettings = {}

type Listener = (value: number, key: string) -> ()

local values: { [string]: number } = {}
local listeners: { [Listener]: string | boolean } = {}
local pending: { [string]: number } = {}
local localSetAt: { [string]: number } = {}
local flushScheduled = false
local lastFlushAt = 0
local isBound = false

local function notify(key: string, value: number)
	for listener, filter in listeners do
		if filter == true or filter == key then
			task.spawn(listener, value, key)
		end
	end
end

local function store(key: string, value: number)
	if values[key] == value then
		return
	end
	values[key] = value
	notify(key, value)
end

local function flush()
	flushScheduled = false
	lastFlushAt = os.clock()
	for key, value in pending do
		Blink.SettingChange.Fire({ key = key, value = value })
	end
	table.clear(pending)
end

local function scheduleFlush()
	if flushScheduled then
		return
	end
	flushScheduled = true
	local wait = math.max(Config.Settings.SendInterval - (os.clock() - lastFlushAt), 0)
	task.delay(wait, flush)
end

local function readReplica(replica: any, key: string)
	local settings = replica.Data.Settings
	local stored = if type(settings) == "table" then settings[key] else nil
	local value = SettingsSchema.sanitize(key, stored)
	if value == nil then
		value = SettingsSchema.default(key)
	end
	local setAt = localSetAt[key]
	if setAt and os.clock() - setAt < Config.Settings.EchoIgnoreSeconds then
		return
	end
	store(key, value :: number)
end

local function bind()
	if isBound then
		return
	end
	isBound = true
	for _, key in SettingsSchema.keys() do
		values[key] = SettingsSchema.default(key)
	end
	PlayerDataController.onReplicaReady(function(replica)
		for _, key in SettingsSchema.keys() do
			readReplica(replica, key)
		end
		replica:OnChange(function(_action, path)
			if path[1] ~= "Settings" then
				return
			end
			local changed = path[2]
			if type(changed) == "string" then
				if SettingsSchema.definition(changed) then
					readReplica(replica, changed)
				end
			else
				for _, key in SettingsSchema.keys() do
					readReplica(replica, key)
				end
			end
		end)
	end)
end

function PlayerSettings.get(key: string): number
	local value = values[key]
	return if value ~= nil then value else SettingsSchema.default(key)
end

function PlayerSettings.isOn(key: string): boolean
	return PlayerSettings.get(key) >= 0.5
end

function PlayerSettings.set(key: string, value: number)
	local sanitized = SettingsSchema.sanitize(key, value)
	if sanitized == nil then
		return
	end
	localSetAt[key] = os.clock()
	if values[key] == sanitized then
		return
	end
	store(key, sanitized)
	pending[key] = sanitized
	scheduleFlush()
end

function PlayerSettings.reset()
	for _, key in SettingsSchema.keys() do
		PlayerSettings.set(key, SettingsSchema.default(key))
	end
end

function PlayerSettings.onChanged(key: string?, listener: Listener): () -> ()
	listeners[listener] = if key then key else true
	return function()
		listeners[listener] = nil
	end
end

function PlayerSettings.observe(key: string, listener: Listener): () -> ()
	local disconnect = PlayerSettings.onChanged(key, listener)
	task.spawn(listener, PlayerSettings.get(key), key)
	return disconnect
end

bind()

return PlayerSettings
