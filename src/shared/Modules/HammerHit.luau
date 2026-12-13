local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local HammerHit = {}

local SWING = Config.Hammer.Swing
local GLASS_NAME = Config.SignalMaze.Screens.GlassName
local MIN_FACING = 0.15

export type Hit = {
	position: Vector3,
	normal: Vector3,
	distance: number,
	tv: Model?,
	instance: Instance?,
}

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include

function HammerHit.surfaces(model: Instance): { Instance }
	local list: { Instance } = {}
	for _, name in SWING.SurfaceNames do
		local child = model:FindFirstChild(name)
		if child then
			table.insert(list, child)
		end
	end
	return list
end

local function tvHit(model: Instance, origin: Vector3, look: Vector3): (Model?, number, Vector3, Vector3)
	local folder = model:FindFirstChild(SWING.TvFolderName)
	if not folder then
		return nil, math.huge, Vector3.zero, Vector3.zero
	end
	local slack = SWING.Radius
	local maxDistance = SWING.Reach + slack
	local best: Model? = nil
	local bestDistance = math.huge
	local bestPosition = Vector3.zero
	local bestNormal = Vector3.zero
	for _, tv in folder:GetChildren() do
		if not tv:IsA("Model") or tv:GetAttribute(Config.Hammer.Tv.BrokenAttribute) then
			continue
		end
		local glass = tv:FindFirstChild(GLASS_NAME)
		if not glass or not glass:IsA("BasePart") then
			continue
		end
		local half = glass.Size / 2
		if (glass.Position - origin).Magnitude > maxDistance + half.Magnitude then
			continue
		end
		local normal = glass.CFrame.LookVector
		local facing = look:Dot(normal)
		if math.abs(facing) < MIN_FACING then
			continue
		end
		local distance = (glass.Position - origin):Dot(normal) / facing
		if distance < 0 or distance > maxDistance or distance >= bestDistance then
			continue
		end
		local point = glass.CFrame:PointToObjectSpace(origin + look * distance)
		if math.abs(point.X) > half.X + slack or math.abs(point.Y) > half.Y + slack then
			continue
		end
		local clamped = Vector3.new(math.clamp(point.X, -half.X, half.X), math.clamp(point.Y, -half.Y, half.Y), 0)
		best = tv
		bestDistance = distance
		bestPosition = glass.CFrame:PointToWorldSpace(clamped)
		bestNormal = if normal:Dot(origin - glass.Position) >= 0 then normal else -normal
	end
	return best, bestDistance, bestPosition, bestNormal
end

function HammerHit.cast(model: Instance, origin: Vector3, look: Vector3): Hit?
	castParams.FilterDescendantsInstances = HammerHit.surfaces(model)
	local result = Workspace:Spherecast(origin, SWING.Radius, look * SWING.Reach, castParams)
	local tv, tvDistance, tvPosition, tvNormal = tvHit(model, origin, look)
	if tv and (not result or result.Distance > tvDistance - SWING.OcclusionMargin) then
		return { position = tvPosition, normal = tvNormal, distance = tvDistance, tv = tv, instance = nil }
	end
	if not result then
		return nil
	end
	local position = result.Position
	local collision = model:FindFirstChild(SWING.CollisionName)
	if collision and result.Instance:IsDescendantOf(collision) then
		position -= result.Normal * SWING.CollisionDepth
	end
	return { position = position, normal = result.Normal, distance = result.Distance, tv = nil, instance = result.Instance }
end

return HammerHit
