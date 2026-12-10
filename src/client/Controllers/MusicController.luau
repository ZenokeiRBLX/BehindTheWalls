local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local MusicController = {}

local SETTINGS = Config.Lobby.Music
local POLL_SECONDS = 0.25

local isStarted = false
local playing: Sound? = nil

local function buildOrder(): { string }
	local tracks = table.clone(SETTINGS.Tracks)
	if SETTINGS.ShuffleAfterFirst and #tracks > 2 then
		local rng = Random.new()
		for index = #tracks, 3, -1 do
			local swap = rng:NextInteger(2, index)
			tracks[index], tracks[swap] = tracks[swap], tracks[index]
		end
	end
	return tracks
end

local function fadeTo(sound: Sound, volume: number, seconds: number): Tween
	local tween = TweenService:Create(
		sound,
		TweenInfo.new(math.max(seconds, 0.01), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Volume = volume }
	)
	tween:Play()
	return tween
end

local function retire(sound: Sound, seconds: number)
	if playing == sound then
		playing = nil
	end
	fadeTo(sound, 0, seconds).Completed:Once(function()
		sound:Destroy()
	end)
end

local function load(id: string): Sound?
	local sound = Instance.new("Sound")
	sound.Name = SETTINGS.SoundName
	sound.SoundId = id
	sound.Volume = 0
	sound.Looped = false
	sound.Parent = SoundService
	local deadline = os.clock() + SETTINGS.LoadTimeoutSeconds
	while not sound.IsLoaded and os.clock() < deadline and isStarted do
		task.wait(POLL_SECONDS)
	end
	if not sound.IsLoaded or sound.TimeLength <= 0 then
		sound:Destroy()
		return nil
	end
	return sound
end

local function run()
	local order = buildOrder()
	local index = 1
	local failures = 0
	local fadeIn = SETTINGS.FadeInSeconds
	local crossfade = SETTINGS.CrossfadeSeconds
	while isStarted do
		local sound = load(order[index])
		index = index % #order + 1
		if not sound then
			failures += 1
			if failures >= #order then
				warn("MusicController could not load any lobby music track")
				return
			end
			continue
		end
		failures = 0
		if not isStarted then
			sound:Destroy()
			return
		end
		playing = sound
		sound:Play()
		fadeTo(sound, SETTINGS.Volume, fadeIn)
		local fadeAt = math.max(sound.TimeLength - crossfade, sound.TimeLength * 0.5)
		while isStarted and sound.Parent and sound.IsPlaying and sound.TimePosition < fadeAt do
			task.wait(POLL_SECONDS)
		end
		if sound.Parent then
			retire(sound, crossfade)
		end
		fadeIn = crossfade
	end
end

function MusicController.start()
	if isStarted then
		return
	end
	isStarted = true

	task.spawn(function()
		local player = Players.LocalPlayer
		if not player.Character then
			player.CharacterAdded:Wait()
		end
		if isStarted then
			run()
		end
	end)
end

function MusicController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	local sound = playing
	if sound then
		retire(sound, SETTINGS.CrossfadeSeconds)
	end
end

return MusicController
