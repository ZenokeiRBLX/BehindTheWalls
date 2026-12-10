local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local LobbyMoonController = {}

local SETTINGS = Config.Lobby.Moon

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

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local frame = holder
	if not camera or not frame then
		return
	end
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
