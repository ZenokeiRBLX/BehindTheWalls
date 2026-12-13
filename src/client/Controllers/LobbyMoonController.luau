local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local LobbyMonstersController = require(script.Parent:WaitForChild("LobbyMonstersController"))

local LobbyMoonController = {}

local SETTINGS = Config.Lobby.Moon
local SILHOUETTE = SETTINGS.Silhouette
local MONSTERS = Config.Lobby.Monsters
local SILHOUETTE_STEP = "LobbyMoonSilhouette"

type PartPair = {
	from: BasePart,
	to: BasePart,
}

type BonePair = {
	from: Bone,
	to: Bone,
}

type Layer = {
	source: Model,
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
local ignored: { Instance } = {}
local ignoredCharacter: Model? = nil
local silhouettePart: Part? = nil
local silhouetteSurface: SurfaceGui? = nil
local silhouetteView: ViewportFrame? = nil
local silhouetteCamera: Camera? = nil
local silhouetteBound = false
local silhouetteShown = 0
local glowDim = 0
local layers: { [Model]: Layer } = {}

local function refreshFilter(character: Model?)
	local list = table.clone(ignored)
	if character then
		table.insert(list, character)
	end
	rayParams.FilterDescendantsInstances = list
	ignoredCharacter = character
end

local function moonBlocked(origin: Vector3, direction: Vector3): boolean
	local character = Players.LocalPlayer.Character
	if character ~= ignoredCharacter then
		refreshFilter(character)
	end
	for _ = 1, SETTINGS.MaxSkips do
		local result = Workspace:Raycast(origin, direction * SETTINGS.OcclusionDistance, rayParams)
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
	local side = SILHOUETTE.Distance * math.tan(math.rad(SILHOUETTE.DiscDegrees)) * 2
	local part = Instance.new("Part")
	part.Name = SILHOUETTE.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(side, side, 0.05)
	local surface = Instance.new("SurfaceGui")
	surface.Name = SILHOUETTE.Name
	surface.ResetOnSpawn = false
	surface.Adornee = part
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = Vector2.new(SILHOUETTE.CanvasPixels, SILHOUETTE.CanvasPixels)
	surface.LightInfluence = 0
	surface.MaxDistance = SILHOUETTE.Distance * 2
	surface.Enabled = false
	local view = Instance.new("ViewportFrame")
	view.Name = "Disc"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.BorderSizePixel = 0
	view.ImageColor3 = SILHOUETTE.Color
	view.ImageTransparency = 1
	view.Ambient = Color3.new(0, 0, 0)
	view.LightColor = Color3.new(0, 0, 0)
	view.Active = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = view
	local viewCamera = Instance.new("Camera")
	viewCamera.FieldOfView = SILHOUETTE.DiscDegrees * 2
	viewCamera.Parent = view
	view.CurrentCamera = viewCamera
	view.Parent = surface
	part.Parent = Workspace
	surface.Parent = parent
	silhouettePart = part
	silhouetteSurface = surface
	silhouetteView = view
	silhouetteCamera = viewCamera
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
	local group = Instance.new("Model")
	group.Name = model.Name
	local layer: Layer = {
		source = model,
		holder = group,
		parts = {},
		bones = {},
	}
	for _, descendant in model:GetDescendants() do
		if not descendant:IsA("MeshPart") then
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
		twin.Transparency = 0
		twin.LocalTransparencyModifier = 0
		twin.Parent = group
		table.insert(layer.parts, { from = descendant, to = twin })
	end
	if #layer.parts == 0 then
		group:Destroy()
		return
	end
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

local function mirrorLayer(layer: Layer, view: ViewportFrame): number
	local veil = if layer.source.Parent then LobbyMonstersController.getMoonVeil(layer.source) or 1 else 1
	if veil > 0.995 then
		layer.holder.Parent = nil
		return 1
	end
	for _, pair in layer.parts do
		pair.to.CFrame = pair.from.CFrame
	end
	for _, pair in layer.bones do
		pair.to.Transform = pair.from.Transform
	end
	layer.holder.Parent = view
	return veil
end

local function updateSilhouette()
	local camera = Workspace.CurrentCamera
	local part = silhouettePart
	local surface = silhouetteSurface
	local view = silhouetteView
	local viewCamera = silhouetteCamera
	if not (camera and part and surface and view and viewCamera) then
		return
	end
	local veil = 1
	for _, layer in layers do
		veil = math.min(veil, mirrorLayer(layer, view))
	end
	local direction = Lighting:GetMoonDirection()
	if veil >= 1 or direction.Y < SETTINGS.MinElevation then
		surface.Enabled = false
		silhouetteShown = 0
		return
	end
	local eye = MONSTERS.Moon.Eye
	local origin = camera.CFrame.Position
	viewCamera.CFrame = CFrame.lookAt(eye, eye + direction)
	part.CFrame = CFrame.lookAt(origin + direction * SILHOUETTE.Distance, origin)
	silhouetteShown = SILHOUETTE.Opacity * (1 - veil)
	view.ImageTransparency = 1 - silhouetteShown
	surface.Enabled = true
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local frame = holder
	if not camera or not frame then
		return
	end
	local dimSeconds = math.max(SILHOUETTE.GlowDimSeconds or 0, 1e-3)
	glowDim += (silhouetteShown - glowDim) * (1 - math.exp(-dt / dimSeconds))
	local direction = Lighting:GetMoonDirection()
	local origin = camera.CFrame.Position
	local point = camera:WorldToViewportPoint(origin + direction * SETTINGS.OcclusionDistance)
	local blocked = moonBlocked(origin, direction)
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
	local dim = 1 - (SILHOUETTE.GlowDim or 0) * glowDim
	local peak = math.clamp(SETTINGS.Opacity * pulse * visibility * dim, 0, 0.99)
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
	if silhouetteSurface then
		silhouetteSurface:Destroy()
	end
	if silhouettePart then
		silhouettePart:Destroy()
	end
	silhouettePart = nil
	silhouetteSurface = nil
	silhouetteView = nil
	silhouetteCamera = nil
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
	silhouetteShown = 0
	glowDim = 0
end

return LobbyMoonController
