local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local MonsterPath = {}

export type Key = {
	cframe: CFrame,
	time: number,
}

export type Path = {
	id: number,
	start: number,
	keys: { Key },
}

local ATTRIBUTES = Config.Monsters.Path

local STILL = 0.01

local function velocityAt(keys: { Key }, index: number): Vector3
	local previous = keys[index - 1]
	local nextKey = keys[index + 1]
	if not previous or not nextKey then
		return Vector3.zero
	end
	local position = keys[index].cframe.Position
	if (previous.cframe.Position - position).Magnitude < STILL or (nextKey.cframe.Position - position).Magnitude < STILL then
		return Vector3.zero
	end
	local span = nextKey.time - previous.time
	if span <= 0 then
		return Vector3.zero
	end
	return (nextKey.cframe.Position - previous.cframe.Position) / span
end

local function twist(from: CFrame, to: CFrame): Vector3
	local axis, angle = (from:Inverse() * to):ToAxisAngle()
	if angle ~= angle or math.abs(angle) < 1e-4 then
		return Vector3.zero
	end
	return axis * angle
end

local function spinAt(keys: { Key }, index: number): Vector3
	local previous = keys[index - 1]
	local nextKey = keys[index + 1]
	if not previous or not nextKey then
		return Vector3.zero
	end
	local span = nextKey.time - previous.time
	if span <= 0 then
		return Vector3.zero
	end
	local rotation = keys[index].cframe.Rotation
	local before = twist(previous.cframe.Rotation, rotation)
	local after = twist(rotation, nextKey.cframe.Rotation)
	if before.Magnitude < STILL or after.Magnitude < STILL then
		return Vector3.zero
	end
	return (before + after) / span
end

local function turned(rotation: CFrame, spin: Vector3): CFrame
	local angle = spin.Magnitude
	if angle < 1e-4 then
		return rotation
	end
	return rotation * CFrame.fromAxisAngle(spin / angle, angle)
end

local function rotationAt(keys: { Key }, index: number, alpha: number, span: number): CFrame
	local from = keys[index].cframe.Rotation
	local to = keys[index + 1].cframe.Rotation
	local third = span / 3
	local leave = turned(from, spinAt(keys, index) * third)
	local arrive = turned(to, spinAt(keys, index + 1) * -third)
	local a = from:Lerp(leave, alpha)
	local b = leave:Lerp(arrive, alpha)
	local c = arrive:Lerp(to, alpha)
	return a:Lerp(b, alpha):Lerp(b:Lerp(c, alpha), alpha)
end

function MonsterPath.duration(keys: { Key }): number
	local last = keys[#keys]
	return if last then last.time else 0
end

function MonsterPath.evaluate(keys: { Key }, t: number): CFrame
	local count = #keys
	local first = keys[1]
	if count == 1 or t <= first.time then
		return first.cframe
	end
	local last = keys[count]
	if t >= last.time then
		return last.cframe
	end
	local index = 1
	for candidate = 1, count - 1 do
		if keys[candidate + 1].time > t then
			index = candidate
			break
		end
	end
	local a = keys[index]
	local b = keys[index + 1]
	local span = b.time - a.time
	if span <= 0 then
		return b.cframe
	end
	local alpha = (t - a.time) / span
	local alpha2 = alpha * alpha
	local alpha3 = alpha2 * alpha
	local p0 = a.cframe.Position
	local p1 = b.cframe.Position
	local m0 = velocityAt(keys, index) * span
	local m1 = velocityAt(keys, index + 1) * span
	local position = p0 * (2 * alpha3 - 3 * alpha2 + 1)
		+ m0 * (alpha3 - 2 * alpha2 + alpha)
		+ p1 * (-2 * alpha3 + 3 * alpha2)
		+ m1 * (alpha3 - alpha2)
	return CFrame.new(position) * rotationAt(keys, index, alpha, span)
end

function MonsterPath.publish(model: Model, id: number, start: number, keys: { Key })
	for index, key in keys do
		model:SetAttribute(ATTRIBUTES.KeyPrefix .. index, key.cframe)
		model:SetAttribute(ATTRIBUTES.TimePrefix .. index, key.time)
	end
	model:SetAttribute(ATTRIBUTES.CountAttribute, #keys)
	model:SetAttribute(ATTRIBUTES.StartAttribute, start)
	model:SetAttribute(ATTRIBUTES.IdAttribute, id)
end

function MonsterPath.clear(model: Model, id: number)
	model:SetAttribute(ATTRIBUTES.CountAttribute, 0)
	model:SetAttribute(ATTRIBUTES.IdAttribute, id)
end

function MonsterPath.read(model: Model): (Path?, boolean)
	local id = model:GetAttribute(ATTRIBUTES.IdAttribute)
	local count = model:GetAttribute(ATTRIBUTES.CountAttribute)
	local start = model:GetAttribute(ATTRIBUTES.StartAttribute)
	if type(id) ~= "number" or type(count) ~= "number" then
		return nil, true
	end
	if count <= 0 then
		return nil, true
	end
	if type(start) ~= "number" then
		return nil, false
	end
	local keys: { Key } = {}
	for index = 1, count do
		local cframe = model:GetAttribute(ATTRIBUTES.KeyPrefix .. index)
		local time = model:GetAttribute(ATTRIBUTES.TimePrefix .. index)
		if typeof(cframe) ~= "CFrame" or type(time) ~= "number" then
			return nil, false
		end
		table.insert(keys, { cframe = cframe, time = time })
	end
	return { id = id, start = start, keys = keys }, true
end

return MonsterPath
