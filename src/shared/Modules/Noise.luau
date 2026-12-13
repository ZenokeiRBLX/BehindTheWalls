local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local Noise = {}

export type State = {
	loudness: number,
	peak: number,
	lastVerticalSpeed: number,
	wading: boolean,
	nextWaterCheck: number,
}

local SETTINGS = Config.Noise
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false

function Noise.new(): State
	return {
		loudness = 0,
		peak = 0,
		lastVerticalSpeed = 0,
		wading = false,
		nextWaterCheck = 0,
	}
end

function Noise.target(speed: number, wading: boolean): number
	local idle = SETTINGS.IdleSpeed
	if speed <= idle then
		return 0
	end
	local walk = Config.Movement.WalkSpeed
	local sprint = Config.Movement.SprintSpeed
	local value: number
	if speed <= walk then
		value = SETTINGS.WalkLoudness * (speed - idle) / math.max(walk - idle, 0.001)
	else
		local blend = math.clamp((speed - walk) / math.max(sprint - walk, 0.001), 0, 1)
		value = SETTINGS.WalkLoudness + (SETTINGS.SprintLoudness - SETTINGS.WalkLoudness) * blend
	end
	if wading then
		value += SETTINGS.WaterBonus
	end
	return math.clamp(value, 0, 1)
end

local function checkWater(state: State, character: Model, root: BasePart, now: number)
	if now < state.nextWaterCheck then
		return
	end
	state.nextWaterCheck = now + SETTINGS.WaterCheckSeconds
	waterParams.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -SETTINGS.WaterProbe, 0), waterParams)
	state.wading = hit ~= nil and hit.Material == Enum.Material.Water
end

function Noise.step(state: State, character: Model, root: BasePart, dt: number, now: number): number
	checkWater(state, character, root, now)
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local goal = Noise.target(speed, state.wading)
	local rate = if goal > state.loudness then SETTINGS.Rise else SETTINGS.Fall
	state.loudness += (goal - state.loudness) * (1 - math.exp(-rate * dt))
	local falling = -state.lastVerticalSpeed
	if falling > SETTINGS.LandMinSpeed and velocity.Y > state.lastVerticalSpeed * 0.3 then
		local strength = math.clamp((falling - SETTINGS.LandMinSpeed) / math.max(SETTINGS.LandMaxSpeed - SETTINGS.LandMinSpeed, 0.001), 0.3, 1)
		state.peak = math.max(state.peak, SETTINGS.LandLoudness * strength)
	end
	state.lastVerticalSpeed = velocity.Y
	state.peak = math.max(state.peak - SETTINGS.PeakFall * dt, 0)
	return math.max(state.loudness, state.peak)
end

function Noise.level(state: State): number
	return math.max(state.loudness, state.peak)
end

function Noise.bump(state: State, loudness: number): number
	state.peak = math.max(state.peak, math.clamp(loudness, 0, 1))
	return Noise.level(state)
end

local pendingLocal = 0

function Noise.pushLocal(loudness: number)
	pendingLocal = math.max(pendingLocal, math.clamp(loudness, 0, 1))
end

function Noise.takeLocal(): number
	local value = pendingLocal
	pendingLocal = 0
	return value
end

function Noise.decibels(loudness: number): number
	return SETTINGS.MinDecibels + (SETTINGS.MaxDecibels - SETTINGS.MinDecibels) * math.clamp(loudness, 0, 1)
end

function Noise.hearDistance(loudness: number, hearRange: number): number
	return hearRange * math.clamp(loudness, 0, 1)
end

return Noise
