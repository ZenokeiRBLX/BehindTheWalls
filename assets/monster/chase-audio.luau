local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")

local PREVIOUS_ATTRIBUTE = "PreviousSoundId"
local PREVIOUS_VOLUME_ATTRIBUTE = "PreviousVolume"
local EQ_NAME = "ChaseDarken"

type Spec = {
	id: string,
	volume: number,
	playback: NumberRange?,
	loop: NumberRange?,
	equalizer: { low: number, mid: number, high: number }?,
}

local SOUNDS: { [string]: Spec } = {
	Monster_ChaseMusic = {
		id = "rbxassetid://72995265072887",
		volume = 1,
		playback = NumberRange.new(1.3, 75.2),
		loop = NumberRange.new(2.72, 75.2),
	},
	Monster_ChaseDrone = {
		id = "rbxassetid://9112795295",
		volume = 3,
	},
}

local function describe(sound: Sound?): { [string]: any }
	if not sound then
		return { exists = false }
	end
	return {
		exists = true,
		id = sound.SoundId,
		volume = sound.Volume,
		looped = sound.Looped,
		regions = sound.PlaybackRegionsEnabled,
		playbackRegion = tostring(sound.PlaybackRegion),
		loopRegion = tostring(sound.LoopRegion),
		equalizer = sound:FindFirstChild(EQ_NAME) ~= nil,
		previous = sound:GetAttribute(PREVIOUS_ATTRIBUTE),
	}
end

local function find(name: string): Sound?
	local sound = SoundService:FindFirstChild(name)
	return if sound and sound:IsA("Sound") then sound else nil
end

local function apply(name: string, spec: Spec): Sound
	local sound = find(name)
	if not sound then
		local created = Instance.new("Sound")
		created.Name = name
		created.Parent = SoundService
		sound = created
	end
	local s = sound :: Sound
	if s.SoundId ~= spec.id and s.SoundId ~= "" and s:GetAttribute(PREVIOUS_ATTRIBUTE) == nil then
		s:SetAttribute(PREVIOUS_ATTRIBUTE, s.SoundId)
		s:SetAttribute(PREVIOUS_VOLUME_ATTRIBUTE, s.Volume)
	end
	s.SoundId = spec.id
	s.Volume = spec.volume
	s.Looped = true
	s.PlaybackSpeed = 1
	if spec.playback then
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = spec.playback
		s.LoopRegion = spec.loop or spec.playback
	else
		s.PlaybackRegionsEnabled = false
	end
	local existing = s:FindFirstChild(EQ_NAME)
	if spec.equalizer then
		local eq = if existing and existing:IsA("EqualizerSoundEffect") then existing else Instance.new("EqualizerSoundEffect")
		eq.Name = EQ_NAME
		eq.LowGain = spec.equalizer.low
		eq.MidGain = spec.equalizer.mid
		eq.HighGain = spec.equalizer.high
		eq.Parent = s
	elseif existing then
		existing:Destroy()
	end
	return s
end

return function(mode: "plan" | "apply" | "revert"): string
	local report: { [string]: any } = {}
	for name, spec in SOUNDS do
		if mode == "apply" then
			apply(name, spec)
		elseif mode == "revert" then
			local sound = find(name)
			local previous = sound and sound:GetAttribute(PREVIOUS_ATTRIBUTE)
			if sound and typeof(previous) == "string" then
				sound.SoundId = previous
				local volume = sound:GetAttribute(PREVIOUS_VOLUME_ATTRIBUTE)
				if typeof(volume) == "number" then
					sound.Volume = volume
				end
				sound.PlaybackRegionsEnabled = false
				sound:SetAttribute(PREVIOUS_ATTRIBUTE, nil)
				sound:SetAttribute(PREVIOUS_VOLUME_ATTRIBUTE, nil)
				local eq = sound:FindFirstChild(EQ_NAME)
				if eq then
					eq:Destroy()
				end
			end
		end
		report[name] = describe(find(name))
	end
	return HttpService:JSONEncode(report)
end
