local BoneClip = {}

export type Track = {
	times: { number },
	frames: { CFrame },
}

export type Clip = {
	name: string,
	length: number,
	tracks: { [string]: Track },
}

type Sample = { time: number, cframe: CFrame }

function BoneClip.build(sequence: KeyframeSequence, rootName: string?, rootScale: number, scale: number): Clip
	local samples: { [string]: { Sample } } = {}
	local length = 0
	for _, keyframe in sequence:GetChildren() do
		if keyframe:IsA("Keyframe") then
			length = math.max(length, keyframe.Time)
			for _, pose in keyframe:GetDescendants() do
				if pose:IsA("Pose") and pose.Weight > 0 then
					local list = samples[pose.Name]
					if not list then
						list = {}
						samples[pose.Name] = list
					end
					table.insert(list, { time = keyframe.Time, cframe = pose.CFrame })
				end
			end
		end
	end
	local tracks: { [string]: Track } = {}
	for name, list in samples do
		table.sort(list, function(a: Sample, b: Sample): boolean
			return a.time < b.time
		end)
		local isRoot = name == rootName
		local mean = Vector3.zero
		if isRoot then
			for _, sample in list do
				mean += sample.cframe.Position
			end
			mean /= #list
		end
		local times = table.create(#list)
		local frames = table.create(#list)
		for index, sample in list do
			local position = sample.cframe.Position
			if isRoot then
				position = (position - mean) * rootScale
			end
			times[index] = sample.time
			frames[index] = sample.cframe.Rotation + position * scale
		end
		tracks[name] = { times = times, frames = frames }
	end
	return { name = sequence.Name, length = math.max(length, 1 / 30), tracks = tracks }
end

function BoneClip.sample(track: Track, time: number): CFrame
	local times = track.times
	local frames = track.frames
	local count = #times
	if count == 1 or time <= times[1] then
		return frames[1]
	end
	if time >= times[count] then
		return frames[count]
	end
	local low, high = 1, count
	while high - low > 1 do
		local middle = (low + high) // 2
		if times[middle] <= time then
			low = middle
		else
			high = middle
		end
	end
	local span = times[high] - times[low]
	local alpha = if span > 0 then (time - times[low]) / span else 0
	return frames[low]:Lerp(frames[high], alpha)
end

return BoneClip
