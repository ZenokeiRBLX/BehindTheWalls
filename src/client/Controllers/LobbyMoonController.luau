local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local LobbyMoonController = {}

local SETTINGS = Config.Lobby.Moon
local SILHOUETTE = SETTINGS.Silhouette
local MONSTERS = Config.Lobby.Monsters
local SILHOUETTE_STEP = "LobbyMoonSilhouette"
local BOX_CORNERS = {
	Vector3.new(-0.5, -0.5, -0.5),
	Vector3.new(0.5, -0.5, -0.5),
	Vector3.new(-0.5, 0.5, -0.5),
	Vector3.new(0.5, 0.5, -0.5),
	Vector3.new(-0.5, -0.5, 0.5),
	Vector3.new(0.5, -0.5, 0.5),
	Vector3.new(-0.5, 0.5, 0.5),
	Vector3.new(0.5, 0.5, 0.5),
}

type PartPair = {
	from: BasePart,
	to: BasePart,
	transparency: number,
}

type BonePair = {
	from: Bone,
	to: Bone,
}

type Layer = {
	source: Model,
	primary: BasePart,
	holder: Model,
	parts: { PartPair },
	bones: { BonePair },
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local screen: ScreenGui? = nil
local holder: Frame? = nil
local discs: { Frame } = {}
local shares: { number } = {}
local visibility = 0
local startedAt = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local solidParams = RaycastParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Exclude
local ignored: { Instance } = {}
local ignoredCharacter: Model? = nil
local silhouetteScreen: ScreenGui? = nil
local silhouetteDisc: CanvasGroup? = nil
local silhouetteView: ViewportFrame? = nil
local silhouetteCamera: Camera? = nil
local silhouetteGradient: UIGradient? = nil
local silhouetteFade = -1
local silhouetteBound = false
local layers: { [Model]: Layer } = {}

local function refreshFilter(character: Model?)
	solidParams.FilterDescendantsInstances = ignored
	local list = table.clone(ignored)
	if character then
		table.insert(list, character)
	end
	rayParams.FilterDescendantsInstances = list
	ignoredCharacter = character
end

local function rayBlocked(origin: Vector3, displacement: Vector3, params: RaycastParams): boolean
	local character = Players.LocalPlayer.Character
	if character ~= ignoredCharacter then
		refreshFilter(character)
	end
	for _ = 1, SETTINGS.MaxSkips do
		local result = Workspace:Raycast(origin, displacement, params)
		if not result then
			return false
		end
		local hit = result.Instance
		if not hit:IsA("BasePart") or hit.Transparency < SETTINGS.SeeThrough then
			return true
		end
		table.insert(ignored, hit)
		refreshFilter(character)
	end
	return false
end

local function build(parent: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = SETTINGS.GuiName
	gui.DisplayOrder = SETTINGS.DisplayOrder
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local frame = Instance.new("Frame")
	frame.Name = "Halo"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	local inner = SETTINGS.InnerDegrees / SETTINGS.OuterDegrees
	local total = 0
	for index = 1, SETTINGS.Discs do
		local share = (1 - (index - 1) / SETTINGS.Discs) ^ SETTINGS.Taper
		total += share
		table.insert(shares, share)
	end
	for index, share in shares do
		shares[index] = share / total
	end
	for index = 1, SETTINGS.Discs do
		local fraction = inner + (1 - inner) * (index / SETTINGS.Discs) ^ SETTINGS.Spread
		local disc = Instance.new("Frame")
		disc.Name = `Disc{index}`
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(fraction, fraction)
		disc.BackgroundColor3 = SETTINGS.Color
		disc.BackgroundTransparency = 1
		disc.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = disc
		disc.Parent = frame
		table.insert(discs, disc)
	end
	gui.Parent = parent
	screen = gui
	holder = frame
end

local function buildSilhouette(parent: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = SILHOUETTE.GuiName
	gui.DisplayOrder = SILHOUETTE.DisplayOrder
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	local disc = Instance.new("CanvasGroup")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.BackgroundTransparency = 1
	disc.BorderSizePixel = 0
	disc.GroupTransparency = 1 - SILHOUETTE.Opacity
	disc.Active = false
	disc.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.BackgroundTransparency = 1
	view.BorderSizePixel = 0
	view.ImageColor3 = SILHOUETTE.Color
	view.Ambient = Color3.new(0, 0, 0)
	view.LightColor = Color3.new(0, 0, 0)
	view.Active = false
	local viewCamera = Instance.new("Camera")
	viewCamera.Parent = view
	view.CurrentCamera = viewCamera
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = view
	view.Parent = disc
	disc.Parent = gui
	gui.Parent = parent
	silhouetteScreen = gui
	silhouetteDisc = disc
	silhouetteView = view
	silhouetteCamera = viewCamera
	silhouetteGradient = gradient
	silhouetteFade = -1
end

local function followsMoon(model: Model): boolean
	local key = model:GetAttribute(MONSTERS.TypeAttribute)
	local entry = MONSTERS.Types[if type(key) == "string" then key else model.Name]
	return entry ~= nil and entry.Moon ~= nil
end

local function detachLayer(model: Model)
	local layer = layers[model]
	if not layer then
		return
	end
	layers[model] = nil
	layer.holder:Destroy()
end

local function attachLayer(model: Model)
	if layers[model] or not silhouetteView or not followsMoon(model) then
		return
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("MeshPart", true)
	if not primary then
		return
	end
	local group = Instance.new("Model")
	group.Name = model.Name
	local layer: Layer = {
		source = model,
		primary = primary,
		holder = group,
		parts = {},
		bones = {},
	}
	for _, descendant in model:GetDescendants() do
		if not (descendant:IsA("BasePart") and descendant.Transparency < 1) then
			continue
		end
		local twin = descendant:Clone()
		if not twin then
			continue
		end
		local from = descendant:GetDescendants()
		local to = twin:GetDescendants()
		if #from == #to then
			for index, instance in from do
				local other = to[index]
				if instance:IsA("Bone") and other:IsA("Bone") then
					table.insert(layer.bones, { from = instance, to = other })
				end
			end
		end
		for _, child in to do
			if child:IsA("BasePart") or child:IsA("LuaSourceContainer") or child:IsA("Light") or child:IsA("Sound") then
				child:Destroy()
			end
		end
		twin.Anchored = true
		twin.LocalTransparencyModifier = 0
		twin.Parent = group
		table.insert(layer.parts, { from = descendant, to = twin, transparency = -1 })
	end
	table.insert(ignored, model)
	refreshFilter(Players.LocalPlayer.Character)
	layers[model] = layer
end

local function watchMonsters(folder: Instance)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			attachLayer(child)
		end
	end
	table.insert(connections, folder.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			task.defer(function()
				if isStarted and child.Parent == folder then
					attachLayer(child)
				end
			end)
		end
	end))
	table.insert(connections, folder.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Model") then
			detachLayer(child)
		end
	end))
end

local function mirrorLayer(layer: Layer, view: ViewportFrame): boolean
	local shown = layer.source.Parent ~= nil and layer.primary.LocalTransparencyModifier < 1
	if not shown then
		layer.holder.Parent = nil
		return false
	end
	for _, pair in layer.parts do
		pair.to.CFrame = pair.from.CFrame
		local transparency = math.max(pair.from.Transparency, pair.from.LocalTransparencyModifier)
		if transparency ~= pair.transparency then
			pair.transparency = transparency
			pair.to.Transparency = transparency
		end
	end
	for _, pair in layer.bones do
		pair.to.Transform = pair.from.Transform
	end
	layer.holder.Parent = view
	return true
end

local function sampleBlocked(camera: Camera, x: number, y: number, depth: number, params: RaycastParams): boolean
	local ray = camera:ViewportPointToRay(x, y)
	local facing = ray.Direction:Dot(camera.CFrame.LookVector)
	if facing <= 0.01 then
		return true
	end
	return rayBlocked(ray.Origin, ray.Direction * (depth / facing), params)
end

local function columnLine(camera: Camera, x: number, top: number, bottom: number, depth: number, params: RaycastParams): number
	local clear = top
	for row = 0, SILHOUETTE.Rows do
		local y = top + (bottom - top) * row / SILHOUETTE.Rows
		if sampleBlocked(camera, x, y, depth, params) then
			if row == 0 then
				return top
			end
			local blocked = y
			for _ = 1, SILHOUETTE.Refine do
				local middle = (clear + blocked) / 2
				if sampleBlocked(camera, x, middle, depth, params) then
					blocked = middle
				else
					clear = middle
				end
			end
			return clear
		end
		clear = y
	end
	return math.huge
end

local function updateSilhouette()
	local camera = Workspace.CurrentCamera
	local disc = silhouetteDisc
	local view = silhouetteView
	local viewCamera = silhouetteCamera
	local gradient = silhouetteGradient
	if not (camera and disc and view and viewCamera and gradient) then
		return
	end
	local cameraFrame = camera.CFrame
	local origin = cameraFrame.Position
	local look = cameraFrame.LookVector
	local viewport = camera.ViewportSize
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local depth = math.huge
	local any = false
	for _, layer in layers do
		if not mirrorLayer(layer, view) then
			continue
		end
		local frame = layer.primary.CFrame
		local size = layer.primary.Size
		local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
		local behind = false
		for _, corner in BOX_CORNERS do
			local point = camera:WorldToViewportPoint(frame * (corner * size))
			if point.Z <= 0 then
				behind = true
				break
			end
			left = math.min(left, point.X)
			top = math.min(top, point.Y)
			right = math.max(right, point.X)
			bottom = math.max(bottom, point.Y)
		end
		if behind then
			layer.holder.Parent = nil
			continue
		end
		minX = math.min(minX, left)
		minY = math.min(minY, top)
		maxX = math.max(maxX, right)
		maxY = math.max(maxY, bottom)
		depth = math.min(depth, (frame.Position - origin):Dot(look))
		any = true
	end
	local direction = Lighting:GetMoonDirection()
	local moon = camera:WorldToViewportPoint(origin + direction * SETTINGS.OcclusionDistance)
	local facing = direction:Dot(look)
	if not any or moon.Z <= 0 or facing <= 0.2 then
		disc.Visible = false
		return
	end
	local pixelsPerUnit = (viewport.Y / 2) / math.tan(math.rad(camera.FieldOfView) / 2)
	local radius = math.tan(math.rad(SILHOUETTE.DiscDegrees)) * pixelsPerUnit / (facing * facing)
	minX = math.max(minX, moon.X - radius, 0)
	maxX = math.min(maxX, moon.X + radius, viewport.X)
	minY = math.max(minY, moon.Y - radius, 0)
	maxY = math.min(maxY, moon.Y + radius, viewport.Y)
	if maxX - minX < 2 or maxY - minY < 2 then
		disc.Visible = false
		return
	end
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	local firstPerson = head ~= nil
		and head:IsA("BasePart")
		and (head.Position - origin).Magnitude < SILHOUETTE.FirstPersonDistance
	local params = if firstPerson then rayParams else solidParams
	local reach = depth * SILHOUETTE.DepthScale
	local line = math.huge
	for column = 1, SILHOUETTE.Columns do
		local x = minX + (maxX - minX) * (column - 0.5) / SILHOUETTE.Columns
		line = math.min(line, columnLine(camera, x, minY, maxY, reach, params))
		if line <= minY then
			break
		end
	end
	if line <= minY then
		disc.Visible = false
		return
	end
	local fade = math.clamp(math.tan(math.rad(SILHOUETTE.FadeDegrees)) * pixelsPerUnit / viewport.Y, 0.002, 0.45)
	if math.abs(fade - silhouetteFade) > 1e-4 then
		silhouetteFade = fade
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5 - fade, 0),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	local offset = 0.5 + fade
	if line < math.huge then
		local clear = math.tan(math.rad(SILHOUETTE.ClearDegrees)) * pixelsPerUnit
		offset = math.clamp((line - clear) / viewport.Y - 0.5, -0.5, 0.5 + fade)
	end
	gradient.Offset = Vector2.new(0, offset)
	viewCamera.CFrame = cameraFrame
	viewCamera.FieldOfView = camera.FieldOfView
	disc.Position = UDim2.fromOffset(moon.X, moon.Y)
	disc.Size = UDim2.fromOffset(radius * 2, radius * 2)
	view.Position = UDim2.fromOffset(radius - moon.X, radius - moon.Y)
	view.Size = UDim2.fromOffset(viewport.X, viewport.Y)
	disc.Visible = true
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local frame = holder
	if not camera or not frame then
		return
	end
	local direction = Lighting:GetMoonDirection()
	local origin = camera.CFrame.Position
	local point = camera:WorldToViewportPoint(origin + direction * SETTINGS.OcclusionDistance)
	local blocked = rayBlocked(origin, direction * SETTINGS.OcclusionDistance, rayParams)
	local wanted = if blocked or point.Z <= 0 or direction.Y < SETTINGS.MinElevation then 0 else 1
	visibility += (wanted - visibility) * (1 - math.exp(-SETTINGS.FadeSpeed * dt))
	if visibility < 0.005 then
		frame.Visible = false
		return
	end
	local viewport = camera.ViewportSize
	local pixelsPerUnit = (viewport.Y / 2) / math.tan(math.rad(camera.FieldOfView) / 2)
	local outer = math.tan(math.rad(SETTINGS.OuterDegrees)) * pixelsPerUnit
	frame.Visible = true
	frame.Position = UDim2.fromOffset(point.X, point.Y)
	frame.Size = UDim2.fromOffset(outer * 2, outer * 2)
	local pulse = 1 + SETTINGS.PulseAmount * math.sin((os.clock() - startedAt) * 2 * math.pi / SETTINGS.PulseSeconds)
	local peak = math.clamp(SETTINGS.Opacity * pulse * visibility, 0, 0.99)
	local remaining = 1 - peak
	for index, disc in discs do
		disc.BackgroundTransparency = remaining ^ shares[index]
	end
end

function LobbyMoonController.start()
	if isStarted then
		return
	end
	isStarted = true
	startedAt = os.clock()
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		if not isStarted then
			return
		end
		build(playerGui)
		table.insert(connections, RunService.RenderStepped:Connect(update))
		if not SILHOUETTE.Enabled then
			return
		end
		buildSilhouette(playerGui)
		RunService:BindToRenderStep(SILHOUETTE_STEP, Enum.RenderPriority.Last.Value, updateSilhouette)
		silhouetteBound = true
		local folder = Workspace:WaitForChild(MONSTERS.FolderName, MONSTERS.FolderWaitSeconds)
		if folder and isStarted then
			watchMonsters(folder)
		end
	end)
end

function LobbyMoonController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if silhouetteBound then
		RunService:UnbindFromRenderStep(SILHOUETTE_STEP)
		silhouetteBound = false
	end
	for model in layers do
		detachLayer(model)
	end
	if silhouetteScreen then
		silhouetteScreen:Destroy()
	end
	silhouetteScreen = nil
	silhouetteDisc = nil
	silhouetteView = nil
	silhouetteCamera = nil
	silhouetteGradient = nil
	if screen then
		screen:Destroy()
	end
	screen = nil
	holder = nil
	table.clear(discs)
	table.clear(shares)
	table.clear(ignored)
	ignoredCharacter = nil
	visibility = 0
end

return LobbyMoonController
