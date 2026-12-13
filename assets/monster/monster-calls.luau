local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")

local OWNER_ATTRIBUTE = "MonsterCallsRecipe"

type Spec = {
	name: string,
	id: number,
	volume: number,
	speed: number,
}

type Pool = {
	minDistance: number,
	maxDistance: number,
	sounds: { Spec },
}

local POOLS: { [string]: Pool } = {
	Monster_Calls = {
		minDistance = 40,
		maxDistance = 600,
		sounds = {
			{ name = "Groan_1", id = 9113980783, volume = 1.7, speed = 0.8 },
			{ name = "Groan_2", id = 9113980869, volume = 1.7, speed = 0.75 },
			{ name = "Gutturals", id = 9116964924, volume = 1.75, speed = 0.8 },
			{ name = "Moan", id = 9116967348, volume = 3.2, speed = 0.75 },
			{ name = "Pipe", id = 9117391560, volume = 2.4, speed = 0.7 },
			{ name = "Scream", id = 9114570562, volume = 5.5, speed = 0.7 },
			{ name = "Vocal", id = 9116967078, volume = 1.8, speed = 0.7 },
			{ name = "Wail", id = 9113123369, volume = 3.5, speed = 0.62 },
		},
	},
	Monster_HuntCalls = {
		minDistance = 50,
		maxDistance = 700,
		sounds = {
			{ name = "Bark", id = 9116967287, volume = 1.9, speed = 0.6 },
			{ name = "Bellow", id = 9113980782, volume = 2.2, speed = 0.85 },
			{ name = "Creak", id = 9113985604, volume = 3.6, speed = 0.7 },
			{ name = "Growl", id = 9114625042, volume = 1.9, speed = 0.6 },
			{ name = "Roar_1", id = 9113987603, volume = 4, speed = 0.75 },
			{ name = "Roar_2", id = 9113980507, volume = 3, speed = 0.7 },
		},
	},
}

local function describe(name: string): { [string]: any }
	local folder = SoundService:FindFirstChild(name)
	if not folder then
		return { exists = false }
	end
	local sounds = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Sound") then
			table.insert(sounds, string.format("%s %s vol=%.2f speed=%.2f %d-%d", child.Name, child.SoundId, child.Volume, child.PlaybackSpeed, child.RollOffMinDistance, child.RollOffMaxDistance))
		end
	end
	table.sort(sounds)
	return { exists = true, owned = folder:GetAttribute(OWNER_ATTRIBUTE) == true, sounds = sounds }
end

local function apply(name: string, pool: Pool)
	local folder = SoundService:FindFirstChild(name)
	if not folder then
		local created = Instance.new("Folder")
		created.Name = name
		created.Parent = SoundService
		folder = created
	end
	local target = folder :: Instance
	target:SetAttribute(OWNER_ATTRIBUTE, true)
	local wanted: { [string]: boolean } = {}
	for _, spec in pool.sounds do
		wanted[spec.name] = true
		local existing = target:FindFirstChild(spec.name)
		local sound = if existing and existing:IsA("Sound") then existing else Instance.new("Sound")
		sound.Name = spec.name
		sound.SoundId = "rbxassetid://" .. spec.id
		sound.Volume = spec.volume
		sound.PlaybackSpeed = spec.speed
		sound.Looped = false
		sound.RollOffMode = Enum.RollOffMode.Linear
		sound.RollOffMinDistance = pool.minDistance
		sound.RollOffMaxDistance = pool.maxDistance
		sound.Parent = target
	end
	for _, child in target:GetChildren() do
		if child:IsA("Sound") and not wanted[child.Name] then
			child:Destroy()
		end
	end
end

return function(mode: "plan" | "apply" | "revert"): string
	local report: { [string]: any } = {}
	for name, pool in POOLS do
		if mode == "apply" then
			apply(name, pool)
		elseif mode == "revert" then
			local folder = SoundService:FindFirstChild(name)
			if folder and folder:GetAttribute(OWNER_ATTRIBUTE) == true then
				folder:Destroy()
			end
		end
		report[name] = describe(name)
	end
	return HttpService:JSONEncode(report)
end
