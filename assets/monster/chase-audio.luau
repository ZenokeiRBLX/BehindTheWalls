local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")

local PREVIOUS_ATTRIBUTE = "PreviousSoundId"
local PREVIOUS_VOLUME_ATTRIBUTE = "PreviousVolume"
local PREVIOUS_ROLLOFF_ATTRIBUTE = "PreviousRollOff"
local LEGACY_EQ_NAME = "ChaseDarken"
local VOLUME_EPSILON = 0.001

type RollOff = {
	mode: Enum.RollOffMode,
	min: number,
	max: number,
}

type Spec = {
	id: string?,
	volume: number,
	playback: NumberRange?,
	loop: NumberRange?,
	rollOff: RollOff?,
}

local SOUNDS: { [string]: Spec } = {
	Monster_ChaseMusic = {
		id = "rbxassetid://9043584891",
		volume = 0.9,
		playback = NumberRange.new(37.3, 118),
		loop = NumberRange.new(37.3, 118),
	},
	Monster_ChaseDrone = {
		id = "rbxassetid://9112795295",
		volume = 1.6,
	},
	Monster_Tension = {
		id = "rbxassetid://1840021049",
		volume = 0.75,
		playback = NumberRange.new(1.2, 57.3),
		loop = NumberRange.new(1.2, 57.3),
	},
	Monster_Stinger = {
		volume = 0.6,
	},
	Monster_Screech = {
		volume = 3.2,
		rollOff = { mode = Enum.RollOffMode.Linear, min = 25, max = 280 },
	},
	Monster_Notice = {
		volume = 2.4,
		rollOff = { mode = Enum.RollOffMode.Linear, min = 25, max = 240 },
	},
	Monster_Growl = {
		volume = 3,
		rollOff = { mode = Enum.RollOffMode.InverseTapered, min = 14, max = 130 },
	},
	Monster_Hiss = {
		volume = 1.8,
		rollOff = { mode = Enum.RollOffMode.InverseTapered, min = 8, max = 90 },
	},
}

local function rollOffText(sound: Sound): string
	return string.format("%s %s %s", sound.RollOffMode.Name, tostring(sound.RollOffMinDistance), tostring(sound.RollOffMaxDistance))
end

local function describe(sound: Sound?): { [string]: any }
	if not sound then
		return { exists = false }
	end
	return {
		exists = true,
		id = sound.SoundId,
		volume = sound.Volume,
		looped = sound.Looped,
		rollOff = rollOffText(sound),
		regions = sound.PlaybackRegionsEnabled,
		playbackRegion = tostring(sound.PlaybackRegion),
		loopRegion = tostring(sound.LoopRegion),
		previousId = sound:GetAttribute(PREVIOUS_ATTRIBUTE),
		previousVolume = sound:GetAttribute(PREVIOUS_VOLUME_ATTRIBUTE),
		previousRollOff = sound:GetAttribute(PREVIOUS_ROLLOFF_ATTRIBUTE),
	}
end

local function find(name: string): Sound?
	local sound = SoundService:FindFirstChild(name)
	return if sound and sound:IsA("Sound") then sound else nil
end

local function remember(sound: Sound, attribute: string, value: any)
	if sound:GetAttribute(attribute) == nil then
		sound:SetAttribute(attribute, value)
	end
end

local function apply(name: string, spec: Spec)
	local sound = find(name)
	if not sound then
		if not spec.id then
			return
		end
		local created = Instance.new("Sound")
		created.Name = name
		created.Volume = spec.volume
		created.Parent = SoundService
		sound = created
	end
	local s = sound :: Sound
	if spec.id then
		if s.SoundId ~= spec.id and s.SoundId ~= "" then
			remember(s, PREVIOUS_ATTRIBUTE, s.SoundId)
		end
		s.SoundId = spec.id
		s.Looped = true
		s.PlaybackSpeed = 1
		if spec.playback then
			s.PlaybackRegionsEnabled = true
			s.PlaybackRegion = spec.playback
			s.LoopRegion = spec.loop or spec.playback
		else
			s.PlaybackRegionsEnabled = false
		end
		local equalizer = s:FindFirstChild(LEGACY_EQ_NAME)
		if equalizer then
			equalizer:Destroy()
		end
	end
	if math.abs(s.Volume - spec.volume) > VOLUME_EPSILON then
		remember(s, PREVIOUS_VOLUME_ATTRIBUTE, s.Volume)
		s.Volume = spec.volume
	end
	local rollOff = spec.rollOff
	if rollOff then
		local changed = s.RollOffMode ~= rollOff.mode
			or math.abs(s.RollOffMinDistance - rollOff.min) > VOLUME_EPSILON
			or math.abs(s.RollOffMaxDistance - rollOff.max) > VOLUME_EPSILON
		if changed then
			remember(s, PREVIOUS_ROLLOFF_ATTRIBUTE, rollOffText(s))
			s.RollOffMode = rollOff.mode
			s.RollOffMinDistance = rollOff.min
			s.RollOffMaxDistance = rollOff.max
		end
	end
end

local function revert(name: string)
	local sound = find(name)
	if not sound then
		return
	end
	local previousId = sound:GetAttribute(PREVIOUS_ATTRIBUTE)
	if typeof(previousId) == "string" then
		sound.SoundId = previousId
		sound.PlaybackRegionsEnabled = false
	end
	local previousVolume = sound:GetAttribute(PREVIOUS_VOLUME_ATTRIBUTE)
	if typeof(previousVolume) == "number" then
		sound.Volume = previousVolume
	end
	local previousRollOff = sound:GetAttribute(PREVIOUS_ROLLOFF_ATTRIBUTE)
	if typeof(previousRollOff) == "string" then
		local mode, min, max = string.match(previousRollOff, "^(%a+) ([%d%.]+) ([%d%.]+)$")
		local minDistance = tonumber(min)
		local maxDistance = tonumber(max)
		if mode and minDistance and maxDistance then
			for _, item in Enum.RollOffMode:GetEnumItems() do
				if item.Name == mode then
					sound.RollOffMode = item
				end
			end
			sound.RollOffMinDistance = minDistance
			sound.RollOffMaxDistance = maxDistance
		end
	end
	sound:SetAttribute(PREVIOUS_ATTRIBUTE, nil)
	sound:SetAttribute(PREVIOUS_VOLUME_ATTRIBUTE, nil)
	sound:SetAttribute(PREVIOUS_ROLLOFF_ATTRIBUTE, nil)
end

return function(mode: "plan" | "apply" | "revert"): string
	local report: { [string]: any } = {}
	for name, spec in SOUNDS do
		if mode == "apply" then
			apply(name, spec)
		elseif mode == "revert" then
			revert(name)
		end
		report[name] = describe(find(name))
	end
	return HttpService:JSONEncode(report)
end
