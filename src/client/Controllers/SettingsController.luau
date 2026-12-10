local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("Modules"):WaitForChild("PlayerSettings"))

local SettingsController = {}

local MUSIC_KEY = "MusicVolume"

local isStarted = false
local connections: { RBXScriptConnection } = {}
local disconnects: { () -> () } = {}
local musicGroup: SoundGroup? = nil
local musicNames: { [string]: boolean } = {}

local function route(instance: Instance)
	local group = musicGroup
	if group and instance:IsA("Sound") and musicNames[instance.Name] then
		instance.SoundGroup = group
	end
end

local function unroute()
	for _, child in SoundService:GetChildren() do
		if child:IsA("Sound") and child.SoundGroup == musicGroup then
			child.SoundGroup = nil
		end
	end
end

function SettingsController.start()
	if isStarted then
		return
	end
	isStarted = true
	table.clear(musicNames)
	for _, name in Config.Settings.MusicSounds do
		musicNames[name] = true
	end
	local group = Instance.new("SoundGroup")
	group.Name = Config.Settings.MusicGroupName
	group.Volume = PlayerSettings.get(MUSIC_KEY)
	group.Parent = SoundService
	musicGroup = group
	for _, child in SoundService:GetChildren() do
		route(child)
	end
	table.insert(connections, SoundService.ChildAdded:Connect(route))
	table.insert(disconnects, PlayerSettings.observe(MUSIC_KEY, function(value)
		group.Volume = value
	end))
end

function SettingsController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, disconnect in disconnects do
		disconnect()
	end
	table.clear(disconnects)
	unroute()
	if musicGroup then
		musicGroup:Destroy()
		musicGroup = nil
	end
end

return SettingsController
