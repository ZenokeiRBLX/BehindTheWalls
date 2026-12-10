local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local Noise = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Noise"))
local FirstPersonCameraController = require(script.Parent:WaitForChild("FirstPersonCameraController"))
local FlashlightController = require(script.Parent:WaitForChild("FlashlightController"))
local SprintController = require(script.Parent:WaitForChild("SprintController"))

local HudController = {}

local RAGDOLL_ATTRIBUTE = "Ragdolled"
local GUIDE_BIND = "HudGuide"
local GUIDE_EPSILON = 0.001

export type ObjectiveEntry = {
	text: string,
	progress: number?,
	goal: number?,
	complete: boolean?,
	guide: boolean?,
}

type Guide = {
	group: CanvasGroup,
	arrow: GuiObject,
	chevron: GuiObject,
	distance: TextLabel,
}

type Waypoint = {
	group: CanvasGroup,
	pointer: GuiObject,
	distance: TextLabel,
	position: Vector2?,
	alpha: number,
}

type StaminaBar = {
	group: CanvasGroup,
	fill: Frame,
	shown: number,
	alpha: number,
	fullSince: number,
}

type NoiseBar = {
	frame: Frame,
	fraction: number,
	tone: Color3,
	seed: number,
}

type NoiseMeter = {
	group: CanvasGroup,
	bars: { NoiseBar },
	peaks: { Frame },
	core: Frame,
	label: TextLabel,
	center: number,
	shown: number,
	peak: number,
	alpha: number,
	heard: number,
	quietSince: number,
	state: Noise.State,
}

type Line = {
	mark: Frame,
	markStroke: UIStroke,
	number: TextLabel,
	check: { Frame },
	progress: Frame,
	pips: { Frame },
	pipStrokes: { UIStroke },
	chip: TextLabel,
	progressWidth: number,
	current: number,
	done: number,
	typed: number,
}

type Step = {
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
}

type IconState = {
	image: ImageLabel,
	transparency: number,
}

type MainView = {
	gui: ScreenGui,
	connections: { RBXScriptConnection },
	objective: GuiObject?,
	objectiveBase: UDim2,
	title: TextLabel?,
	titleTransparency: number,
	rule: Frame?,
	backdrop: Frame?,
	counter: TextLabel?,
	counterStroke: UIStroke?,
	counterShown: number,
	icons: { IconState },
	list: GuiObject?,
	template: TextLabel?,
	labels: { TextLabel },
	texts: { string },
	completed: { boolean },
	lines: { [TextLabel]: Line },
	current: number?,
	idleTransparency: number,
	baseColor: Color3,
	statBar: GuiObject?,
	statBase: UDim2,
	revives: TextLabel?,
	revivesColor: Color3,
	revivesTransparency: number,
	revivesScale: UIScale?,
	heart: ImageLabel?,
	heartSize: UDim2,
	heartColor: Color3,
	heartTransparency: number,
	guides: { [TextLabel]: Guide },
	waypoint: Waypoint?,
	stamina: StaminaBar?,
	noise: NoiseMeter?,
}

type SlotSettings = {
	Attribute: string,
	Active: { string },
	Lit: { string },
}

type Slot = {
	button: GuiButton,
	settings: SlotSettings?,
	icon: ImageLabel?,
	stroke: UIStroke?,
	hotkey: TextLabel?,
	key: UIStroke?,
	name: TextLabel?,
	namePosition: UDim2,
	aura: UIStroke?,
	pip: Frame?,
	shine: Frame?,
	shineGradient: UIGradient?,
	corner: UDim,
	iconSize: UDim2,
	iconPosition: UDim2,
	iconColor: Color3,
	iconTransparency: number,
	strokeColor: Color3,
	strokeTransparency: number,
	strokeThickness: number,
	background: Color3,
	backgroundTransparency: number,
	hotkeyColor: Color3,
	hovered: boolean,
	pressed: boolean,
	active: boolean,
	lit: boolean,
	token: number,
}

type HotbarView = {
	gui: ScreenGui,
	connections: { RBXScriptConnection },
	bar: GuiObject?,
	barBase: UDim2,
	slots: { Slot },
}

local SLOT_ACTIONS: { [string]: () -> () } = {
	Flashlight = FlashlightController.toggle,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local characterConnections: { RBXScriptConnection } = {}
local mainView: MainView? = nil
local hotbarView: HotbarView? = nil
local shown = false
local visibilityToken = 0
local rollToken = 0
local reviveCount = 0
local objectives: { ObjectiveEntry }? = nil
local guideTarget: Vector3? = nil
local typeTokens: { [TextLabel]: number } = setmetatable({}, { __mode = "k" }) :: any

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local info = TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end

local function apply(instance: Instance, goal: { [string]: any }, seconds: number, style: Enum.EasingStyle?)
	if seconds <= 0 then
		for property, value in goal do
			(instance :: any)[property] = value
		end
	end
	tween(instance, seconds, goal, style)
end

local function loop(instance: Instance, seconds: number, goal: { [string]: any }): Tween
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end

local function step(seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Step
	return { seconds = seconds, goal = goal, style = style, direction = direction }
end

local function chain(instance: Instance, steps: { Step })
	local function play(index: number)
		local current = steps[index]
		if not current or not instance.Parent then
			return
		end
		local created = tween(instance, current.seconds, current.goal, current.style, current.direction)
		created.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then
				play(index + 1)
			end
		end)
	end
	play(1)
end

local function animate(seconds: number, style: Enum.EasingStyle, callback: (number) -> ())
	local driver = Instance.new("NumberValue")
	local connection = driver.Changed:Connect(callback)
	local created = TweenService:Create(driver, TweenInfo.new(math.max(seconds, 0.01), style, Enum.EasingDirection.Out), { Value = 1 })
	created.Completed:Once(function()
		connection:Disconnect()
		driver:Destroy()
	end)
	created:Play()
end

local function later(delay: number, callback: () -> ())
	local token = visibilityToken
	task.delay(delay, function()
		if visibilityToken == token then
			callback()
		end
	end)
end

local function scaleUDim2(value: UDim2, factor: number): UDim2
	return UDim2.new(value.X.Scale * factor, value.X.Offset * factor, value.Y.Scale * factor, value.Y.Offset * factor)
end

local function centerAnchor(gui: GuiObject)
	local anchor = gui.AnchorPoint
	local size = gui.Size
	local position = gui.Position
	local dx = 0.5 - anchor.X
	local dy = 0.5 - anchor.Y
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.Position = UDim2.new(
		position.X.Scale + size.X.Scale * dx,
		position.X.Offset + size.X.Offset * dx,
		position.Y.Scale + size.Y.Scale * dy,
		position.Y.Offset + size.Y.Offset * dy
	)
end

local function findPath(root: Instance, path: { string }): Instance?
	local current: Instance? = root
	for _, name in path do
		current = if current then current:FindFirstChild(name) else nil
	end
	return current
end

local function newCorner(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function graphemeCount(label: TextLabel): number
	return utf8.len(label.ContentText) or #label.ContentText
end

local function conceal(label: TextLabel)
	typeTokens[label] = (typeTokens[label] or 0) + 1
	label.MaxVisibleGraphemes = 0
	label.TextTransparency = 1
end

local function typeIn(label: TextLabel, delay: number, transparency: number)
	local token = (typeTokens[label] or 0) + 1
	typeTokens[label] = token
	label.MaxVisibleGraphemes = 0
	label.TextTransparency = 1
	task.delay(delay, function()
		if typeTokens[label] ~= token or not label.Parent then
			return
		end
		local intro = Config.Hud.Intro
		local count = graphemeCount(label)
		tween(label, intro.FadeSeconds, { TextTransparency = transparency }, Enum.EasingStyle.Quad)
		animate(count / intro.TypeCharactersPerSecond, Enum.EasingStyle.Linear, function(alpha)
			if typeTokens[label] == token then
				label.MaxVisibleGraphemes = if alpha >= 1 then -1 else math.floor(alpha * count)
			end
		end)
	end)
end

local function wantsHud(): boolean
	if not FirstPersonCameraController.isEnabled() or FirstPersonCameraController.isHudHidden() then
		return false
	end
	local character = Players.LocalPlayer.Character
	if not character or character:GetAttribute(RAGDOLL_ATTRIBUTE) then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function escapeRichText(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function isComplete(entry: ObjectiveEntry): boolean
	if entry.complete ~= nil then
		return entry.complete
	end
	return entry.goal ~= nil and (entry.progress or 0) >= entry.goal
end

local function objectiveText(index: number, entry: ObjectiveEntry): string
	local text = ("%d. %s"):format(index, entry.text)
	local goal = entry.goal
	if goal then
		text ..= (" (%d/%d)"):format(math.clamp(entry.progress or 0, 0, goal), goal)
	end
	return text
end

local function currentIndex(entries: { ObjectiveEntry }): number?
	for index, entry in entries do
		if not isComplete(entry) then
			return index
		end
	end
	return nil
end

local function labelTransparency(view: MainView, complete: boolean, current: boolean?): number
	local settings = Config.Hud.Objectives
	if complete then
		return settings.CompleteTransparency
	end
	return if current then settings.CurrentTransparency else view.idleTransparency
end

local function writeLabel(view: MainView, label: TextLabel, text: string, complete: boolean)
	label.RichText = complete
	label.Text = if complete then "<s>" .. escapeRichText(text) .. "</s>" else text
	label.TextColor3 = if complete then Config.Hud.Objectives.CompleteColor else view.baseColor
end

local function flashLabel(view: MainView, label: TextLabel, complete: boolean, finished: boolean, current: boolean)
	local settings = Config.Hud.Objectives
	typeTokens[label] = (typeTokens[label] or 0) + 1
	label.MaxVisibleGraphemes = -1
	label.TextTransparency = 0
	label.TextColor3 = if finished then settings.CompleteColor else Config.Hud.AccentColor
	tween(label, settings.PulseSeconds, {
		TextTransparency = labelTransparency(view, complete, current),
		TextColor3 = if complete then settings.CompleteColor else view.baseColor,
	}, Enum.EasingStyle.Quad)
end

local function removeLabel(label: TextLabel)
	local seconds = Config.Hud.Objectives.RemoveSeconds
	typeTokens[label] = (typeTokens[label] or 0) + 1
	tween(label, seconds, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
	for _, descendant in label:GetDescendants() do
		if descendant:IsA("UIStroke") then
			tween(descendant, seconds, { Transparency = 1 }, Enum.EasingStyle.Quad)
		elseif descendant:IsA("TextLabel") then
			tween(descendant, seconds, { TextTransparency = 1, BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		elseif descendant:IsA("GuiObject") then
			tween(descendant, seconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		end
	end
	Debris:AddItem(label, seconds)
end

local function newStroke(parent: Instance, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = transparency
	stroke.Parent = parent
end

local function newSquare(name: string, parent: Instance, size: UDim2, position: UDim2, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = frame
	frame.Parent = parent
	return frame
end

local function buildChevron(parent: Instance, zIndex: number): Frame
	local settings = Config.Hud.Guide
	local holder = newSquare("Chevron", parent, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), zIndex)
	for _, side in { -1, 1 } do
		local bar = Instance.new("Frame")
		bar.Name = if side < 0 then "Left" else "Right"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5 + side * 0.15, 0.42)
		bar.Size = UDim2.fromScale(0.5, settings.BarThickness)
		bar.Rotation = side * 45
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Config.Hud.AccentColor
		bar.ZIndex = zIndex
		newCorner(bar, UDim.new(1, 0))
		newStroke(bar, settings.StrokeTransparency)
		bar.Parent = holder
	end
	return holder
end

local function guideText(name: string, parent: Instance, template: TextLabel?, zIndex: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.TextColor3 = Config.Hud.AccentColor
	label.Text = ""
	label.ZIndex = zIndex
	if template then
		label.FontFace = template.FontFace
	end
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = Config.Hud.Guide.StrokeTransparency
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function buildLineGuide(view: MainView, label: TextLabel): Guide
	local settings = Config.Hud.Guide
	local group = Instance.new("CanvasGroup")
	group.Name = settings.ArrowName
	group.AnchorPoint = Vector2.new(0, 0.5)
	group.Position = UDim2.fromScale(0, 0.5)
	group.Size = UDim2.fromScale(0, settings.LineArrowScale)
	group.BackgroundTransparency = 1
	group.GroupTransparency = 1
	group.Visible = false
	group.ZIndex = label.ZIndex
	local share = 1 / (1 + settings.LineDistanceWidth)
	local arrow = Instance.new("Frame")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(share, 1)
	arrow.ZIndex = label.ZIndex
	arrow.Parent = group
	local chevron = buildChevron(arrow, label.ZIndex)
	local distance = guideText("Distance", group, view.template, label.ZIndex)
	distance.TextXAlignment = Enum.TextXAlignment.Left
	distance.Position = UDim2.new(share, 4, 0.1, 0)
	distance.Size = UDim2.new(1 - share, -4, 0.8, 0)
	group.Parent = label
	return { group = group, arrow = arrow, chevron = chevron, distance = distance }
end

local function buildWaypoint(view: MainView): Waypoint
	local settings = Config.Hud.Guide
	local group = Instance.new("CanvasGroup")
	group.Name = settings.WaypointName
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Size = UDim2.fromScale(settings.MarkerSize * 3, settings.MarkerSize * 3)
	group.SizeConstraint = Enum.SizeConstraint.RelativeYY
	group.BackgroundTransparency = 1
	group.GroupTransparency = 1
	group.Visible = false
	group.ZIndex = 50
	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(settings.MarkerMinPixels * 3, settings.MarkerMinPixels * 3)
	minimum.Parent = group
	local diamond = newSquare("Diamond", group, UDim2.fromScale(0.2, 0.2), UDim2.fromScale(0.5, 0.5), 51)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = Color3.new(0, 0, 0)
	diamond.BackgroundTransparency = settings.DiamondTransparency
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Config.Hud.AccentColor
	ring.Thickness = 2
	ring.Parent = diamond
	local dot = newSquare("Dot", group, UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.5, 0.5), 52)
	dot.BackgroundColor3 = Config.Hud.AccentColor
	dot.BackgroundTransparency = 0
	newCorner(dot, UDim.new(1, 0))
	local pointer = newSquare("Pointer", group, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), 52)
	local tip = newSquare("Tip", pointer, UDim2.fromScale(0.22, 0.22), UDim2.fromScale(0.5, 0.2), 52)
	buildChevron(tip, 52)
	local distance = guideText("Distance", group, view.template, 52)
	distance.AnchorPoint = Vector2.new(0.5, 0)
	distance.Position = UDim2.fromScale(0.5, 0.66)
	distance.Size = UDim2.fromScale(0.9, 0.16)
	group.Parent = view.gui
	return { group = group, pointer = pointer, distance = distance, position = nil, alpha = 0 }
end

local function setGroupTransparency(group: CanvasGroup, transparency: number)
	group.GroupTransparency = transparency
	group.Visible = transparency < 0.995
end

local function syncGuides(view: MainView)
	local entries = objectives
	local wanted: { [TextLabel]: boolean } = {}
	if entries then
		for index, entry in entries do
			local label = view.labels[index]
			if entry.guide and label then
				wanted[label] = true
				if not view.guides[label] then
					view.guides[label] = buildLineGuide(view, label)
				end
			end
		end
	end
	for label, guide in view.guides do
		if not wanted[label] then
			guide.group:Destroy()
			view.guides[label] = nil
		end
	end
end

local function textEnd(label: TextLabel): number
	local bounds = label.TextBounds.X
	local width = label.AbsoluteSize.X
	if label.TextXAlignment == Enum.TextXAlignment.Left then
		return bounds
	elseif label.TextXAlignment == Enum.TextXAlignment.Right then
		return width
	end
	return (width + bounds) / 2
end

local function fadeSequence(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

local function newOutline(parent: Instance, color: Color3, transparency: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = 1
	stroke.Transparency = transparency
	stroke.Parent = parent
	return stroke
end

local function backdropSize(count: number): UDim2
	local settings = Config.Hud.Objectives.Backdrop
	return UDim2.fromScale(settings.Width, settings.BaseHeight + settings.LineHeight * math.max(count, 1))
end

local function buildBackdrop(objective: GuiObject): Frame
	local settings = Config.Hud.Objectives.Backdrop
	local backdrop = Instance.new("Frame")
	backdrop.Name = settings.Name
	backdrop.Position = UDim2.fromScale(settings.Left, settings.Top)
	backdrop.Size = backdropSize(1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = settings.Transparency
	backdrop.BorderSizePixel = 0
	backdrop.ZIndex = 0
	newCorner(backdrop, UDim.new(0, settings.Corner))
	local fade = Instance.new("UIGradient")
	fade.Transparency = fadeSequence({ { 0, 0 }, { 0.45, 0.3 }, { 1, 1 } })
	fade.Parent = backdrop
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.fromScale(0, 0.5)
	bar.Size = UDim2.new(0, settings.BarWidth, 0.8, 0)
	bar.BackgroundColor3 = Config.Hud.AccentColor
	bar.BackgroundTransparency = settings.BarTransparency
	bar.BorderSizePixel = 0
	bar.ZIndex = 1
	local barFade = Instance.new("UIGradient")
	barFade.Rotation = 90
	barFade.Transparency = fadeSequence({ { 0, 1 }, { 0.25, 0 }, { 0.75, 0 }, { 1, 1 } })
	barFade.Parent = bar
	bar.Parent = backdrop
	backdrop.Parent = objective
	return backdrop
end

local function buildCounter(title: TextLabel): (TextLabel, UIStroke)
	local settings = Config.Hud.Objectives.Counter
	local counter = Instance.new("TextLabel")
	counter.Name = settings.Name
	counter.AnchorPoint = Vector2.new(0, 0.5)
	counter.Position = UDim2.fromScale(0, 0.52)
	counter.Size = UDim2.fromScale(0, settings.Height)
	counter.AutomaticSize = Enum.AutomaticSize.X
	counter.BackgroundTransparency = 1
	counter.FontFace = Font.new(Config.Hud.Font, Enum.FontWeight.SemiBold)
	counter.TextColor3 = Config.Hud.AccentColor
	counter.TextTransparency = 1
	counter.TextSize = 12
	counter.Text = ""
	counter.Visible = false
	counter.ZIndex = title.ZIndex
	newCorner(counter, UDim.new(0, 4))
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = counter
	local stroke = newOutline(counter, Config.Hud.AccentColor, 1)
	counter.Parent = title
	return counter, stroke
end

local function buildLine(label: TextLabel): Line
	local settings = Config.Hud.Objectives
	local mark = settings.Mark
	local accent = Config.Hud.AccentColor
	local zIndex = label.ZIndex
	local gutter = mark.Gutter
	local size = label.Size
	label.Size = UDim2.new(size.X.Scale / (1 - gutter), size.X.Offset, size.Y.Scale, size.Y.Offset)
	local padding = Instance.new("UIPadding")
	padding.Name = "HudGutter"
	padding.PaddingLeft = UDim.new(gutter, 0)
	padding.Parent = label

	local frame = Instance.new("Frame")
	frame.Name = mark.Name
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.fromScale(-gutter / (1 - gutter), 0.5)
	frame.Size = UDim2.fromScale(mark.Size, mark.Size)
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.BackgroundColor3 = accent
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	newCorner(frame, UDim.new(mark.Corner, 0))
	local stroke = newOutline(frame, accent, 1)
	local number = Instance.new("TextLabel")
	number.Name = "Number"
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.fromScale(0.5, 0.5)
	number.Size = UDim2.fromScale(mark.NumberSize, mark.NumberSize)
	number.BackgroundTransparency = 1
	number.FontFace = Font.new(Config.Hud.Font, Enum.FontWeight.SemiBold)
	number.TextScaled = true
	number.TextColor3 = accent
	number.TextTransparency = 1
	number.Text = ""
	number.ZIndex = zIndex + 1
	number.Parent = frame
	local check: { Frame } = {}
	for _, spec in { { 0.37, 0.6, 0.3, 45 }, { 0.59, 0.49, 0.52, -52 } } do
		local bar = Instance.new("Frame")
		bar.Name = "Check"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(spec[1], spec[2])
		bar.Size = UDim2.fromScale(spec[3], 0.13)
		bar.Rotation = spec[4]
		bar.BackgroundColor3 = mark.CheckColor
		bar.BackgroundTransparency = 1
		bar.BorderSizePixel = 0
		bar.ZIndex = zIndex + 1
		newCorner(bar, UDim.new(1, 0))
		bar.Parent = frame
		table.insert(check, bar)
	end
	frame.Parent = label

	local holder = Instance.new("Frame")
	holder.Name = settings.Progress.Name
	holder.AnchorPoint = Vector2.new(0, 0.5)
	holder.Position = UDim2.fromScale(0, 0.5)
	holder.Size = UDim2.fromScale(0, 1)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.ZIndex = zIndex
	local chip = Instance.new("TextLabel")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(0, 0.5)
	chip.Position = UDim2.fromScale(0, 0.5)
	chip.Size = UDim2.fromScale(0, 1)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.BackgroundTransparency = 1
	chip.FontFace = Font.new(Config.Hud.Font, Enum.FontWeight.Medium)
	chip.TextColor3 = accent
	chip.TextTransparency = 1
	chip.TextSize = 12
	chip.Text = ""
	chip.Visible = false
	chip.ZIndex = zIndex
	chip.Parent = holder
	holder.Parent = label

	return {
		mark = frame,
		markStroke = stroke,
		number = number,
		check = check,
		progress = holder,
		pips = {},
		pipStrokes = {},
		chip = chip,
		progressWidth = 0,
		current = 0,
		done = 0,
		typed = 0,
	}
end

local function syncProgress(line: Line, label: TextLabel, entry: ObjectiveEntry)
	local settings = Config.Hud.Objectives.Progress
	local goal = entry.goal
	local wanted = if goal and goal > 0 and goal <= settings.MaxPips then goal else 0
	for index = #line.pips, wanted + 1, -1 do
		line.pips[index]:Destroy()
		table.remove(line.pips, index)
		table.remove(line.pipStrokes, index)
	end
	for index = #line.pips + 1, wanted do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. index
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Rotation = 45
		pip.BackgroundColor3 = Config.Hud.AccentColor
		pip.BackgroundTransparency = 1
		pip.BorderSizePixel = 0
		pip.ZIndex = label.ZIndex
		line.pipStrokes[index] = newOutline(pip, Config.Hud.AccentColor, 1)
		pip.Parent = line.progress
		line.pips[index] = pip
	end
	line.chip.Text = if goal and goal > settings.MaxPips
		then settings.ChipFormat:format(math.clamp(entry.progress or 0, 0, goal), goal)
		else ""
end

local function decorate(view: MainView, label: TextLabel, index: number, entry: ObjectiveEntry)
	local line = view.lines[label]
	if not line then
		line = buildLine(label)
		view.lines[label] = line
	end
	line.number.Text = tostring(index)
	syncProgress(line, label, entry)
end

local function updateProgress(line: Line, label: TextLabel, entry: ObjectiveEntry, tone: Color3, alpha: number)
	local settings = Config.Hud.Objectives.Progress
	local holder = line.progress
	local goal = entry.goal
	if not goal or goal <= 0 or alpha <= 0.01 then
		holder.Visible = false
		line.progressWidth = 0
		return
	end
	local height = label.AbsoluteSize.Y
	local width = 0
	if #line.pips > 0 then
		local side = math.max(math.floor(height * settings.PipSize + 0.5), 3)
		local pitch = side * 1.414 * (1 + settings.PipGap)
		local value = math.clamp(entry.progress or 0, 0, goal)
		for index, pip in line.pips do
			local filled = index <= value
			pip.Size = UDim2.fromOffset(side, side)
			pip.Position = UDim2.new(0, math.floor((index - 0.5) * pitch + 0.5), 0.5, 0)
			pip.BackgroundColor3 = tone
			pip.BackgroundTransparency = if filled then 1 - alpha else 1
			local stroke = line.pipStrokes[index]
			stroke.Color = tone
			stroke.Transparency = 1 - alpha * (if filled then 1 else 1 - settings.EmptyTransparency)
		end
		width = #line.pips * pitch
		line.chip.Visible = false
	else
		line.chip.Visible = true
		line.chip.TextSize = math.max(math.floor(height * 0.62), 8)
		line.chip.TextColor3 = tone
		line.chip.TextTransparency = 1 - alpha * 0.8
		width = line.chip.TextBounds.X
	end
	holder.Visible = true
	holder.Position = UDim2.new(0, math.floor(textEnd(label) + settings.Gap), 0.5, 0)
	holder.Size = UDim2.fromOffset(width, height)
	line.progressWidth = settings.Gap + width
end

local function updateCounter(view: MainView, done: number, blend: number)
	local counter = view.counter
	local title = view.title
	local stroke = view.counterStroke
	if not counter or not title or not stroke then
		return
	end
	local settings = Config.Hud.Objectives.Counter
	local total = #view.labels
	local wanted = objectives ~= nil and total >= 2 and title.MaxVisibleGraphemes < 0
	view.counterShown += ((if wanted then 1 else 0) - view.counterShown) * blend
	local alpha = view.counterShown * (1 - math.clamp(title.TextTransparency, 0, 1))
	counter.Visible = alpha > 0.01
	if not counter.Visible then
		return
	end
	counter.Text = settings.Format:format(done, total)
	counter.TextSize = math.max(math.floor(title.AbsoluteSize.Y * settings.Height * 0.78), 8)
	counter.Position = UDim2.new(0, math.floor(textEnd(title) + settings.Gap), 0.52, 0)
	counter.TextTransparency = 1 - alpha * (1 - settings.Transparency)
	stroke.Transparency = 1 - alpha * (1 - settings.StrokeTransparency)
end

local function updateLines(view: MainView, dt: number)
	local settings = Config.Hud.Objectives
	local mark = settings.Mark
	local accent = Config.Hud.AccentColor
	local entries = objectives
	local blend = 1 - math.exp(-mark.Smoothing * dt)
	local done = 0
	for index, label in view.labels do
		local complete = view.completed[index] == true
		if complete then
			done += 1
		end
		local line = view.lines[label]
		local entry = if entries then entries[index] else nil
		if not line or not entry then
			continue
		end
		local isCurrent = view.current == index
		line.current += ((if isCurrent then 1 else 0) - line.current) * blend
		line.done += ((if complete then 1 else 0) - line.done) * blend
		line.typed += ((if label.MaxVisibleGraphemes < 0 then 1 else 0) - line.typed) * blend
		local textAlpha = 1 - math.clamp(label.TextTransparency, 0, 1)
		local target = labelTransparency(view, complete, isCurrent)
		local visible = math.clamp(textAlpha / math.max(1 - target, GUIDE_EPSILON), 0, 1)
		local tone = accent:Lerp(settings.CompleteColor, line.done)
		local emphasis = math.max(line.current, line.done * 0.5)
		local outline = mark.PendingStroke + (mark.CurrentStroke - mark.PendingStroke) * emphasis
		local fill = (1 - mark.CurrentFill) * line.current * (1 - line.done) + (1 - mark.CompleteFill) * line.done
		line.markStroke.Color = tone
		line.markStroke.Transparency = 1 - visible * (1 - outline)
		line.mark.BackgroundColor3 = tone
		line.mark.BackgroundTransparency = 1 - visible * fill
		line.number.TextTransparency = 1 - visible * (1 - line.done) * (1 - mark.PendingText * (1 - line.current))
		for _, bar in line.check do
			bar.BackgroundTransparency = 1 - visible * line.done
		end
		updateProgress(line, label, entry, tone, textAlpha * line.typed)
	end
	updateCounter(view, done, blend)
end

local function updateLineGuides(view: MainView, angle: number, meters: string, proximity: number)
	local settings = Config.Hud.Guide
	for label, guide in view.guides do
		if not label.Parent then
			continue
		end
		local line = view.lines[label]
		local height = label.AbsoluteSize.Y * settings.LineArrowScale
		guide.group.Size = UDim2.fromOffset(height * (1 + settings.LineDistanceWidth), height)
		guide.group.Position = UDim2.new(0, textEnd(label) + settings.LineGap + (if line then line.progressWidth else 0), 0.5, 0)
		guide.chevron.Rotation = angle
		guide.distance.Text = meters
		local hidden = math.clamp((label.TextTransparency - view.idleTransparency) / math.max(1 - view.idleTransparency, GUIDE_EPSILON), 0, 1)
		local typed = label.MaxVisibleGraphemes < 0
		local transparency = if typed then settings.ArrowTransparency + (1 - settings.ArrowTransparency) * hidden else 1
		setGroupTransparency(guide.group, 1 - (1 - transparency) * proximity)
	end
end

local function hideGuides(view: MainView)
	for _, guide in view.guides do
		setGroupTransparency(guide.group, 1)
	end
	local waypoint = view.waypoint
	if waypoint then
		waypoint.alpha = 0
		waypoint.position = nil
		setGroupTransparency(waypoint.group, 1)
	end
end

local function updateWaypoint(view: MainView, camera: Camera, target: Vector3, meters: string, proximity: number, dt: number)
	local settings = Config.Hud.Guide
	local waypoint = view.waypoint
	if not waypoint then
		return
	end
	local viewport = camera.ViewportSize
	local center = viewport / 2
	local projected = camera:WorldToViewportPoint(target)
	local relative = camera.CFrame:PointToObjectSpace(target)
	local point = Vector2.new(projected.X, projected.Y)
	local margin = settings.EdgeMargin * math.min(viewport.X, viewport.Y)
	local inFront = relative.Z < 0
	local onScreen = inFront
		and point.X >= margin
		and point.X <= viewport.X - margin
		and point.Y >= margin
		and point.Y <= viewport.Y - margin
	local goal = point
	local angle: number? = nil
	if not onScreen then
		local direction = if inFront
			then point - center
			else Vector2.new(if relative.X >= 0 then 1 else -1, settings.BehindDrop)
		if direction.Magnitude < GUIDE_EPSILON then
			direction = Vector2.new(0, 1)
		end
		goal = center + direction.Unit * settings.OrbitRadius * math.min(viewport.X, viewport.Y)
		angle = math.deg(math.atan2(direction.Y, direction.X)) + 90
	end
	local previous = waypoint.position
	local position = if previous then previous:Lerp(goal, 1 - math.exp(-settings.Smoothing * dt)) else goal
	waypoint.position = position
	local bob = if onScreen then math.sin(os.clock() / settings.BobSeconds * math.pi * 2) * settings.BobPixels else 0
	waypoint.group.Position = UDim2.fromOffset(position.X, position.Y + bob)
	waypoint.pointer.Visible = angle ~= nil
	if angle then
		waypoint.pointer.Rotation = angle
	end
	waypoint.distance.Text = meters
	waypoint.alpha += (proximity - waypoint.alpha) * (1 - math.exp(-dt / math.max(settings.FadeSeconds, GUIDE_EPSILON) * 3))
	setGroupTransparency(waypoint.group, 1 - waypoint.alpha)
end

local function buildStamina(view: MainView): StaminaBar
	local settings = Config.Hud.Stamina
	local group = Instance.new("CanvasGroup")
	group.Name = settings.Name
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(settings.Position[1], settings.Position[2])
	group.Size = UDim2.new(settings.Width, 0, 0, settings.Height)
	group.BackgroundColor3 = Color3.new(0, 0, 0)
	group.BackgroundTransparency = settings.BackgroundTransparency
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	group.Visible = false
	group.ZIndex = 40
	newCorner(group, UDim.new(1, 0))
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.Position = UDim2.fromScale(0.5, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Config.Hud.AccentColor
	fill.BorderSizePixel = 0
	fill.ZIndex = 41
	newCorner(fill, UDim.new(1, 0))
	fill.Parent = group
	group.Parent = view.gui
	return { group = group, fill = fill, shown = 1, alpha = 0, fullSince = -math.huge }
end

local function updateStamina(view: MainView, dt: number)
	local bar = view.stamina
	if not bar then
		return
	end
	local settings = Config.Hud.Stamina
	local value, maximum, exhausted = SprintController.getStamina()
	local fraction = math.clamp(value / math.max(maximum, 1), 0, 1)
	bar.shown += (fraction - bar.shown) * (1 - math.exp(-settings.Smoothing * dt))
	bar.fill.Size = UDim2.fromScale(bar.shown, 1)
	local now = os.clock()
	if fraction < 0.999 then
		bar.fullSince = math.huge
	elseif bar.fullSince == math.huge then
		bar.fullSince = now
	end
	local wanted = shown and view.gui.Enabled and (fraction < 0.999 or now - bar.fullSince < settings.HideDelay)
	local fade = dt / math.max(settings.FadeSeconds, 0.01)
	bar.alpha = if wanted then math.min(bar.alpha + fade, 1) else math.max(bar.alpha - fade, 0)
	local color = Config.Hud.AccentColor
	if exhausted then
		local pulse = 0.5 + 0.5 * math.sin(now / settings.ExhaustedPulseSeconds * math.pi * 2)
		color = settings.LowColor:Lerp(Color3.new(0.35, 0.08, 0.08), pulse)
	elseif fraction < settings.LowFraction then
		color = settings.LowColor:Lerp(Config.Hud.AccentColor, fraction / settings.LowFraction)
	end
	bar.fill.BackgroundColor3 = color
	setGroupTransparency(bar.group, 1 - bar.alpha)
end

local function noiseTone(fraction: number): Color3
	local settings = Config.Hud.Noise
	local blend = math.max(settings.ToneBlend, GUIDE_EPSILON)
	local tone = Config.Hud.AccentColor:Lerp(settings.LoudColor, math.clamp((fraction - settings.LoudAt) / blend, 0, 1))
	return tone:Lerp(settings.DangerColor, math.clamp((fraction - settings.DangerAt) / blend, 0, 1))
end

local function buildNoise(view: MainView): NoiseMeter
	local settings = Config.Hud.Noise
	local accent = Config.Hud.AccentColor
	local pitch = settings.BarWidth + settings.BarGap
	local half = settings.CenterGap / 2 + settings.Bars * pitch
	local width = 2 * math.ceil(half + 12)
	local zone = settings.BarHeight + 8
	local center = zone / 2
	local group = Instance.new("CanvasGroup")
	group.Name = settings.Name
	group.AnchorPoint = Vector2.new(0.5, 0)
	group.Position = UDim2.new(settings.Position[1], 0, settings.Position[2], -center)
	group.Size = UDim2.fromOffset(width, zone + settings.LabelGap + settings.LabelSize + 4)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	group.Visible = false
	group.ZIndex = 40

	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.new(1, 0, 0, zone)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = settings.ShadeTransparency
	shade.BorderSizePixel = 0
	shade.ZIndex = 40
	newCorner(shade, UDim.new(1, 0))
	local shadeFade = Instance.new("UIGradient")
	shadeFade.Transparency = fadeSequence({ { 0, 1 }, { 0.5, 0 }, { 1, 1 } })
	shadeFade.Parent = shade
	shade.Parent = group

	local core = Instance.new("Frame")
	core.Name = "Core"
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.new(0.5, 0, 0, center)
	core.Size = UDim2.fromOffset(settings.CoreSize, settings.CoreSize)
	core.Rotation = 45
	core.BackgroundColor3 = accent
	core.BorderSizePixel = 0
	core.ZIndex = 42
	core.Parent = group

	local bars: { NoiseBar } = {}
	local peaks: { Frame } = {}
	for _, side in { -1, 1 } do
		for index = 1, settings.Bars do
			local fraction = (index - 0.5) / settings.Bars
			local inner = settings.CenterGap / 2 + (index - 1) * pitch
			local bar = Instance.new("Frame")
			bar.Name = (if side < 0 then "Left" else "Right") .. index
			bar.AnchorPoint = Vector2.new(0, 0.5)
			bar.Position = UDim2.new(0.5, if side < 0 then -inner - settings.BarWidth else inner, 0, center)
			bar.Size = UDim2.fromOffset(settings.BarWidth, settings.DotHeight)
			bar.BackgroundColor3 = accent
			bar.BackgroundTransparency = settings.IdleTransparency
			bar.BorderSizePixel = 0
			bar.ZIndex = 41
			newCorner(bar, UDim.new(1, 0))
			bar.Parent = group
			table.insert(bars, { frame = bar, fraction = fraction, tone = noiseTone(fraction), seed = side * 7.3 + index * 0.61 })
		end
		local tick = Instance.new("Frame")
		tick.Name = if side < 0 then "PeakLeft" else "PeakRight"
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = UDim2.new(0.5, 0, 0, center)
		tick.Size = UDim2.fromOffset(1, 2 * math.floor(settings.BarHeight * 0.22))
		tick.BackgroundColor3 = accent
		tick.BackgroundTransparency = 1
		tick.BorderSizePixel = 0
		tick.ZIndex = 41
		tick.Parent = group
		table.insert(peaks, tick)
	end

	local label = Instance.new("TextLabel")
	label.Name = "Decibels"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, zone + settings.LabelGap)
	label.Size = UDim2.new(1, 0, 0, settings.LabelSize + 2)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new(Config.Hud.Font, Enum.FontWeight.Medium)
	label.TextSize = settings.LabelSize
	label.TextColor3 = accent
	label.TextTransparency = settings.LabelTransparency
	label.Text = ""
	label.ZIndex = 42
	local labelStroke = Instance.new("UIStroke")
	labelStroke.Color = Color3.new(0, 0, 0)
	labelStroke.Transparency = 0.7
	labelStroke.Parent = label
	label.Parent = group
	group.Parent = view.gui
	return {
		group = group,
		bars = bars,
		peaks = peaks,
		core = core,
		label = label,
		center = center,
		shown = 0,
		peak = 0,
		alpha = 0,
		heard = 0,
		quietSince = -math.huge,
		state = Noise.new(),
	}
end

local function heardByMonster(position: Vector3, level: number): boolean
	local monsters = Config.Monsters
	for _, model in CollectionService:GetTagged(monsters.Tag) do
		if not model:IsA("Model") or model:GetAttribute(monsters.StateAttribute) == "Hidden" then
			continue
		end
		local key = model:GetAttribute(monsters.TypeAttribute)
		local settings = if type(key) == "string" then (monsters.Types :: any)[key] else nil
		local primary = model.PrimaryPart
		if settings and primary and level >= settings.Senses.HearMinimum then
			if (primary.Position - position).Magnitude <= Noise.hearDistance(level, settings.Senses.HearRange) then
				return true
			end
		end
	end
	return false
end

local function updateNoise(view: MainView, dt: number)
	local meter = view.noise
	if not meter then
		return
	end
	local settings = Config.Hud.Noise
	local accent = Config.Hud.AccentColor
	local now = os.clock()
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local level = 0
	if character and root and root:IsA("BasePart") then
		level = Noise.step(meter.state, character, root, dt, now)
	end
	meter.shown += (level - meter.shown) * (1 - math.exp(-settings.Smoothing * dt))
	meter.peak = math.max(meter.peak - settings.PeakFall * dt, meter.shown)
	local loud = level > settings.ShowAbove
	if loud then
		meter.quietSince = math.huge
	elseif meter.quietSince == math.huge then
		meter.quietSince = now
	end
	local wanted = shown and view.gui.Enabled and (loud or now - meter.quietSince < settings.HideDelay)
	local fade = dt / math.max(settings.FadeSeconds, 0.01)
	meter.alpha = if wanted then math.min(meter.alpha + fade, 1) else math.max(meter.alpha - fade, 0)
	setGroupTransparency(meter.group, 1 - meter.alpha)
	if meter.alpha <= 0 then
		meter.heard = 0
		return
	end
	local heard = root ~= nil and root:IsA("BasePart") and heardByMonster(root.Position, level)
	meter.heard += ((if heard then 1 else 0) - meter.heard) * (1 - math.exp(-settings.HeardSmoothing * dt))
	local alarm = meter.heard
	local pulse = 0.5 + 0.5 * math.sin(now / settings.HeardPulseSeconds * math.pi * 2)
	local reach = meter.shown
	local softness = math.max(settings.EdgeSoftness, GUIDE_EPSILON)
	local span = settings.BarHeight - settings.DotHeight
	for _, bar in meter.bars do
		local edge = math.clamp((reach * (1 + softness) - bar.fraction) / softness, 0, 1)
		edge = edge * edge * (3 - 2 * edge)
		local ripple = 0.5 + 0.5 * math.sin(now * settings.WaveSpeed - bar.fraction * settings.Bars * settings.WaveStep)
		local shape = math.clamp(0.45 + 0.45 * ripple + settings.Grain * math.noise(now * 4.3, bar.seed), 0.12, 1)
		local size = settings.DotHeight + span * edge * (1 - settings.Taper * bar.fraction) * shape * (0.55 + 0.45 * reach)
		bar.frame.Size = UDim2.fromOffset(settings.BarWidth, math.max(settings.DotHeight, 2 * math.floor(size / 2 + 0.5)))
		bar.frame.BackgroundColor3 = bar.tone:Lerp(settings.DangerColor, alarm)
		bar.frame.BackgroundTransparency = settings.IdleTransparency * (1 - edge)
	end
	local pitch = settings.BarWidth + settings.BarGap
	local offset = settings.CenterGap / 2 + meter.peak * settings.Bars * pitch + 2
	local peakAlpha = math.clamp((meter.peak - reach) / 0.08, 0, 1) * (1 - settings.PeakTransparency)
	local peakTone = noiseTone(meter.peak):Lerp(settings.DangerColor, alarm)
	for index, tick in meter.peaks do
		tick.Position = UDim2.new(0.5, math.floor((if index == 1 then -offset else offset) + 0.5), 0, meter.center)
		tick.BackgroundColor3 = peakTone
		tick.BackgroundTransparency = 1 - peakAlpha
	end
	local coreScale = 1 + 0.3 * reach + (settings.HeardCoreScale - 1) * alarm * (0.6 + 0.4 * pulse)
	local coreSize = math.floor(settings.CoreSize * coreScale + 0.5)
	meter.core.Size = UDim2.fromOffset(coreSize, coreSize)
	meter.core.BackgroundColor3 = accent:Lerp(settings.DangerColor, alarm)
	meter.label.Text = if alarm > 0.5 then settings.HeardText else settings.Format:format(math.floor(Noise.decibels(reach) + 0.5))
	meter.label.TextColor3 = noiseTone(reach):Lerp(settings.DangerColor, alarm)
	meter.label.TextTransparency = settings.LabelTransparency + (0.4 * (1 - pulse) - settings.LabelTransparency) * alarm
end

local function updateGuide(dt: number)
	local view = mainView
	if not view then
		return
	end
	updateStamina(view, dt)
	updateNoise(view, dt)
	updateLines(view, dt)
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local target = guideTarget
	if not shown or not view.gui.Enabled or not target or not camera or not root or not root:IsA("BasePart") then
		hideGuides(view)
		return
	end
	local settings = Config.Hud.Guide
	local distance = (target - root.Position).Magnitude
	local proximity = math.clamp((distance - settings.HideDistance) / math.max(settings.ShowDistance - settings.HideDistance, GUIDE_EPSILON), 0, 1)
	local meters = settings.DistanceFormat:format(math.floor(distance * settings.DistanceScale + 0.5))
	local flat = Vector3.new(target.X - camera.CFrame.Position.X, 0, target.Z - camera.CFrame.Position.Z)
	local relative = camera.CFrame:VectorToObjectSpace(flat)
	local angle = math.deg(math.atan2(relative.X, -relative.Z))
	updateLineGuides(view, angle, meters, proximity)
	updateWaypoint(view, camera, target, meters, proximity, dt)
end

local function renderObjectives(view: MainView)
	local entries = objectives
	local list = view.list
	local template = view.template
	if not entries or not list or not template then
		return
	end
	local settings = Config.Hud.Objectives
	local live = shown and view.gui.Enabled
	local stagger = Config.Hud.Intro.Stagger
	local current = currentIndex(entries)
	local previous = view.current
	view.current = current
	local touched: { [number]: boolean } = {}
	local added = 0
	for index, entry in entries do
		local key = objectiveText(index, entry)
		local complete = isComplete(entry)
		local label = view.labels[index]
		if not label then
			local created = template:Clone()
			created.LayoutOrder = index
			view.labels[index] = created
			view.texts[index] = key
			view.completed[index] = complete
			writeLabel(view, created, entry.text, complete)
			created.Parent = list
			decorate(view, created, index, entry)
			touched[index] = true
			if live then
				typeIn(created, added * stagger, labelTransparency(view, complete, index == current))
				added += 1
			else
				conceal(created)
			end
		elseif view.texts[index] ~= key or view.completed[index] ~= complete then
			local finished = complete and not view.completed[index]
			view.texts[index] = key
			view.completed[index] = complete
			label.LayoutOrder = index
			writeLabel(view, label, entry.text, complete)
			decorate(view, label, index, entry)
			touched[index] = true
			if live then
				flashLabel(view, label, complete, finished, index == current)
			else
				conceal(label)
			end
		end
	end
	for index = #view.labels, #entries + 1, -1 do
		local label = table.remove(view.labels, index)
		table.remove(view.texts, index)
		table.remove(view.completed, index)
		if label then
			view.lines[label] = nil
			if live then
				removeLabel(label)
			else
				label:Destroy()
			end
		end
	end
	if live and previous ~= current then
		for _, index in { previous or 0, current or 0 } do
			local label = view.labels[index]
			if label and not touched[index] then
				tween(label, settings.CurrentSeconds, {
					TextTransparency = labelTransparency(view, view.completed[index] == true, index == current),
				}, Enum.EasingStyle.Quad)
			end
		end
	end
	local backdrop = view.backdrop
	if backdrop then
		apply(backdrop, { Size = backdropSize(#entries) }, if live then settings.Backdrop.Seconds else 0)
	end
	syncGuides(view)
end

local function applyHeart(view: MainView, seconds: number)
	local settings = Config.Hud.Revives
	local alive = reviveCount > 0
	local heart = view.heart
	if heart then
		apply(heart, {
			ImageColor3 = if alive then view.heartColor else settings.EmptyColor,
			ImageTransparency = if alive then view.heartTransparency else settings.EmptyTransparency,
		}, seconds, Enum.EasingStyle.Quad)
	end
	local label = view.revives
	if label then
		apply(label, { TextTransparency = if alive then view.revivesTransparency else settings.EmptyTransparency }, seconds, Enum.EasingStyle.Quad)
	end
end

local function rollRevives(view: MainView, from: number, to: number, delay: number)
	local label = view.revives
	if not label then
		return
	end
	rollToken += 1
	local token = rollToken
	task.delay(delay, function()
		if rollToken ~= token or mainView ~= view then
			return
		end
		animate(Config.Hud.Revives.CountSeconds, Enum.EasingStyle.Quart, function(alpha)
			if rollToken == token and label.Parent then
				label.Text = tostring(math.floor(from + (to - from) * alpha + 0.5))
			end
		end)
	end)
end

local function popHeart(view: MainView, factor: number)
	local heart = view.heart
	if not heart then
		return
	end
	chain(heart, {
		step(0.1, { Size = scaleUDim2(view.heartSize, factor) }, Enum.EasingStyle.Quad),
		step(0.45, { Size = view.heartSize }, Enum.EasingStyle.Back),
	})
end

local function flashRevives(view: MainView, gained: boolean)
	local settings = Config.Hud.Revives
	local label = view.revives
	if label then
		label.TextColor3 = if gained then settings.GainColor else settings.LossColor
		tween(label, settings.FlashSeconds, { TextColor3 = view.revivesColor }, Enum.EasingStyle.Quad)
	end
	local scale = view.revivesScale
	if scale then
		chain(scale, {
			step(0.1, { Scale = settings.PopScale }, Enum.EasingStyle.Quad),
			step(0.45, { Scale = 1 }, Enum.EasingStyle.Back),
		})
	end
	local heart = view.heart
	if heart then
		if gained then
			popHeart(view, settings.PopScale + 0.15)
		else
			heart.ImageColor3 = settings.LossColor
			local steps = {}
			for _, degrees in settings.ShakeDegrees do
				table.insert(steps, step(0.06, { Rotation = degrees }, Enum.EasingStyle.Sine))
			end
			chain(heart, steps)
		end
	end
	applyHeart(view, settings.FlashSeconds)
end

local function readRevives(): number?
	local value = Players.LocalPlayer:GetAttribute(Config.Hud.Revives.Attribute)
	return if typeof(value) == "number" then math.max(math.floor(value), 0) else nil
end

local function refreshRevives()
	local value = readRevives()
	if value == nil then
		return
	end
	local previous = reviveCount
	reviveCount = value
	local view = mainView
	if not view or not view.revives then
		return
	end
	if not shown or not view.gui.Enabled then
		rollToken += 1
		view.revives.Text = tostring(value)
		applyHeart(view, 0)
		return
	end
	if value == previous then
		return
	end
	rollRevives(view, previous, value, 0)
	flashRevives(view, value > previous)
end

local function heartbeat(view: MainView)
	task.spawn(function()
		local settings = Config.Hud.Revives
		while mainView == view do
			local heart = view.heart
			if heart and shown and view.gui.Enabled and reviveCount > 0 then
				local strong = settings.HeartbeatScale
				local soft = 1 + (strong - 1) * 0.6
				chain(heart, {
					step(0.08, { Size = scaleUDim2(view.heartSize, strong) }, Enum.EasingStyle.Quad),
					step(0.12, { Size = view.heartSize }, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					step(0.07, { Size = scaleUDim2(view.heartSize, soft) }, Enum.EasingStyle.Quad),
					step(0.22, { Size = view.heartSize }, Enum.EasingStyle.Sine),
				})
			end
			task.wait(settings.HeartbeatInterval)
		end
	end)
end

local function buildRule(objective: GuiObject, title: TextLabel): Frame
	local settings = Config.Hud.Objectives
	local rule = Instance.new("Frame")
	rule.Name = "HudRule"
	rule.AnchorPoint = Vector2.new(0, 0.5)
	rule.Position = UDim2.new(title.Position.X.Scale, title.Position.X.Offset, settings.RuleY, 0)
	rule.Size = UDim2.fromOffset(0, 1)
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = Config.Hud.AccentColor
	rule.BackgroundTransparency = settings.RuleTransparency
	rule.ZIndex = title.ZIndex
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new(0, 1)
	gradient.Parent = rule
	rule.Parent = objective
	return rule
end

local function objectiveHidden(view: MainView): UDim2
	return view.objectiveBase - UDim2.fromScale(Config.Hud.Objectives.SlideScale, 0)
end

local function statHidden(view: MainView): UDim2
	return view.statBase + UDim2.fromScale(Config.Hud.Revives.SlideScale, 0)
end

local function concealMain(view: MainView)
	view.gui.Enabled = false
	local objective = view.objective
	if objective then
		apply(objective, { Position = objectiveHidden(view) }, 0)
	end
	if view.title then
		conceal(view.title)
	end
	if view.rule then
		apply(view.rule, { Size = UDim2.fromOffset(0, 1) }, 0)
	end
	for _, icon in view.icons do
		apply(icon.image, { ImageTransparency = 1 }, 0)
	end
	for _, label in view.labels do
		conceal(label)
	end
	local statBar = view.statBar
	if statBar then
		apply(statBar, { Position = statHidden(view) }, 0)
	end
	rollToken += 1
	if view.revives then
		view.revives.Text = tostring(reviveCount)
	end
	applyHeart(view, 0)
end

local function introMain(view: MainView)
	local intro = Config.Hud.Intro
	local settings = Config.Hud.Objectives
	view.gui.Enabled = true
	local objective = view.objective
	if objective then
		objective.Position = objectiveHidden(view)
		tween(objective, intro.Seconds, { Position = view.objectiveBase })
	end
	for index, icon in view.icons do
		icon.image.ImageTransparency = 1
		later(intro.Delay, function()
			tween(icon.image, intro.FadeSeconds, { ImageTransparency = icon.transparency }, Enum.EasingStyle.Quad)
			if index == 1 and #view.icons > 1 then
				later(intro.FadeSeconds, function()
					loop(icon.image, settings.IconPulseSeconds, { ImageTransparency = settings.IconPulseTransparency })
				end)
			end
		end)
	end
	if view.title then
		typeIn(view.title, intro.Delay, view.titleTransparency)
	end
	local rule = view.rule
	if rule then
		rule.Size = UDim2.fromOffset(0, 1)
		later(intro.Delay + 0.2, function()
			tween(rule, intro.Seconds, { Size = UDim2.new(settings.RuleWidth, 0, 0, 1) })
		end)
	end
	for index, label in view.labels do
		typeIn(
			label,
			intro.Delay + 0.3 + (index - 1) * intro.Stagger,
			labelTransparency(view, view.completed[index] == true, view.current == index)
		)
	end
	local statBar = view.statBar
	if statBar then
		statBar.Position = statHidden(view)
		later(intro.Delay, function()
			tween(statBar, intro.Seconds, { Position = view.statBase })
		end)
	end
	if view.revives then
		view.revives.Text = "0"
		rollRevives(view, 0, reviveCount, intro.Delay + intro.Seconds * 0.4)
		later(intro.Delay + intro.Seconds * 0.4, function()
			popHeart(view, Config.Hud.Revives.PopScale)
		end)
	end
	applyHeart(view, 0)
end

local function outroMain(view: MainView)
	local seconds = Config.Hud.Outro.Seconds
	local objective = view.objective
	if objective then
		tween(objective, seconds, { Position = objectiveHidden(view) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	end
	local statBar = view.statBar
	if statBar then
		tween(statBar, seconds, { Position = statHidden(view) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	end
	later(seconds, function()
		if mainView == view then
			concealMain(view)
		end
	end)
end

local function unbindMain()
	local view = mainView
	if not view then
		return
	end
	mainView = nil
	for _, connection in view.connections do
		connection:Disconnect()
	end
	for _, guide in view.guides do
		guide.group:Destroy()
	end
	table.clear(view.guides)
	if view.waypoint then
		view.waypoint.group:Destroy()
		view.waypoint = nil
	end
	if view.stamina then
		view.stamina.group:Destroy()
		view.stamina = nil
	end
	if view.noise then
		view.noise.group:Destroy()
		view.noise = nil
	end
	table.clear(view.lines)
end

local function bindMain(gui: ScreenGui)
	unbindMain()
	local settings = Config.Hud
	local view: MainView = {
		gui = gui,
		connections = {},
		objectiveBase = UDim2.new(),
		titleTransparency = 0,
		counterShown = 0,
		icons = {},
		labels = {},
		texts = {},
		completed = {},
		lines = {},
		idleTransparency = 0.5,
		baseColor = Color3.new(1, 1, 1),
		statBase = UDim2.new(),
		revivesColor = Color3.new(1, 1, 1),
		revivesTransparency = 0,
		heartSize = UDim2.new(),
		heartColor = Color3.new(1, 1, 1),
		heartTransparency = 0,
		guides = {},
	}

	local objective = findPath(gui, settings.Objectives.FramePath)
	if objective and objective:IsA("GuiObject") then
		view.objective = objective
		view.objectiveBase = objective.Position
		view.backdrop = buildBackdrop(objective)
		local title = objective:FindFirstChild(settings.Objectives.TitleName)
		if title and title:IsA("TextLabel") then
			if settings.Objectives.TitleText ~= "" then
				title.Text = settings.Objectives.TitleText
			end
			view.title = title
			view.titleTransparency = title.TextTransparency
			view.rule = buildRule(objective, title)
			view.counter, view.counterStroke = buildCounter(title)
		end
		local folder = objective:FindFirstChild(settings.Objectives.IconFolderName)
		if folder then
			for _, child in folder:GetChildren() do
				if child:IsA("ImageLabel") then
					table.insert(view.icons, { image = child, transparency = child.ImageTransparency })
				end
			end
			table.sort(view.icons, function(a, b)
				return a.image.ZIndex < b.image.ZIndex
			end)
		end
		local list = objective:FindFirstChild(settings.Objectives.ListName)
		if list and list:IsA("GuiObject") then
			view.list = list
			local existing: { TextLabel } = {}
			for _, child in list:GetChildren() do
				if child:IsA("TextLabel") then
					table.insert(existing, child)
				end
			end
			table.sort(existing, function(a, b)
				if a.LayoutOrder ~= b.LayoutOrder then
					return a.LayoutOrder < b.LayoutOrder
				end
				return a.Text < b.Text
			end)
			local first = existing[1]
			if first then
				local template = first:Clone()
				template.MaxVisibleGraphemes = -1
				view.template = template
				view.idleTransparency = first.TextTransparency
				view.baseColor = first.TextColor3
			end
			for index, label in existing do
				if objectives then
					label:Destroy()
				else
					label.LayoutOrder = index
					view.labels[index] = label
					view.texts[index] = label.Text
					view.completed[index] = false
				end
			end
		end
	end

	local statBar = gui:FindFirstChild(settings.Revives.StatBarName, true)
	if statBar and statBar:IsA("GuiObject") then
		view.statBar = statBar
		view.statBase = statBar.Position
		local revives = statBar:FindFirstChild(settings.Revives.LabelName)
		if revives and revives:IsA("TextLabel") then
			view.revives = revives
			view.revivesColor = revives.TextColor3
			view.revivesTransparency = revives.TextTransparency
			local scale = Instance.new("UIScale")
			scale.Name = "HudScale"
			scale.Parent = revives
			view.revivesScale = scale
			if readRevives() == nil then
				reviveCount = tonumber(revives.Text) or reviveCount
			end
			local heart = revives:FindFirstChild(settings.Revives.IconName)
			if heart and heart:IsA("ImageLabel") then
				centerAnchor(heart)
				view.heart = heart
				view.heartSize = heart.Size
				view.heartColor = heart.ImageColor3
				view.heartTransparency = heart.ImageTransparency
			end
		end
	end

	view.waypoint = buildWaypoint(view)
	view.stamina = buildStamina(view)
	view.noise = buildNoise(view)
	mainView = view
	renderObjectives(view)
	table.insert(view.connections, gui.AncestryChanged:Connect(function()
		if not gui:IsDescendantOf(Players.LocalPlayer) and mainView == view then
			unbindMain()
		end
	end))
	concealMain(view)
	if shown then
		introMain(view)
	end
	heartbeat(view)
end

local function slotIconSize(slot: Slot): UDim2
	local settings = Config.Hud.Hotbar
	local factor = 1
	if slot.active then
		factor *= settings.ActiveIconScale
	end
	if slot.hovered then
		factor *= settings.HoverScale
	end
	if slot.pressed then
		factor *= settings.PressScale
	end
	return scaleUDim2(slot.iconSize, factor)
end

local function slotIconPosition(slot: Slot): UDim2
	if slot.active then
		return slot.iconPosition - UDim2.fromScale(0, Config.Hud.Hotbar.ActiveIconLift)
	end
	return slot.iconPosition
end

local function slotIconColor(slot: Slot): Color3
	return if slot.lit then Config.Hud.Hotbar.LitIconColor else slot.iconColor
end

local function settleIcon(slot: Slot, seconds: number, style: Enum.EasingStyle?)
	local icon = slot.icon
	if icon then
		apply(icon, {
			Size = slotIconSize(slot),
			Position = slotIconPosition(slot),
			ImageColor3 = slotIconColor(slot),
		}, seconds, style)
	end
end

local function settleFrame(slot: Slot, seconds: number)
	local settings = Config.Hud.Hotbar
	local accent = Config.Hud.AccentColor
	apply(slot.button, {
		BackgroundColor3 = if slot.active then settings.ActiveBackground else slot.background,
		BackgroundTransparency = if slot.active then settings.ActiveBackgroundTransparency else slot.backgroundTransparency,
	}, seconds)
	local stroke = slot.stroke
	if stroke then
		apply(stroke, {
			Color = if slot.active then accent else slot.strokeColor,
			Transparency = if slot.active
				then settings.ActiveStrokeTransparency
				elseif slot.hovered then settings.HoverStrokeTransparency
				else slot.strokeTransparency,
			Thickness = if slot.active then settings.ActiveStrokeThickness else slot.strokeThickness,
		}, seconds)
	end
	local hotkey = slot.hotkey
	if hotkey then
		apply(hotkey, { TextColor3 = if slot.active then accent else slot.hotkeyColor }, seconds)
	end
	local key = slot.key
	if key then
		apply(key, {
			Transparency = if slot.active or slot.hovered
				then settings.Key.ActiveStrokeTransparency
				else settings.Key.StrokeTransparency,
		}, seconds)
	end
	local name = slot.name
	if name then
		apply(name, {
			TextTransparency = if slot.active then settings.Label.Transparency else 1,
			Position = if slot.active then slot.namePosition else slot.namePosition + UDim2.fromOffset(0, settings.Label.Rise),
		}, if slot.active then settings.Label.Seconds else seconds)
	end
	local pip = slot.pip
	if pip then
		local width = if slot.active then settings.PipWidth else 0
		apply(pip, { Size = UDim2.new(width, 0, 0, settings.PipHeight) }, seconds, if slot.active then Enum.EasingStyle.Back else Enum.EasingStyle.Quint)
	end
end

local function settleAura(slot: Slot, seconds: number)
	local aura = slot.aura
	if not aura then
		return
	end
	local settings = Config.Hud.Hotbar
	local target = if slot.lit then settings.AuraPulse[2] elseif slot.active then settings.AuraActiveTransparency else 1
	apply(aura, { Transparency = target }, seconds, Enum.EasingStyle.Quad)
	if slot.lit then
		local token = slot.token
		task.delay(seconds, function()
			if slot.token == token and slot.lit and aura.Parent then
				loop(aura, settings.AuraPulseSeconds, { Transparency = settings.AuraPulse[1] })
			end
		end)
	end
end

local function ripple(slot: Slot, from: number, to: number, seconds: number, transparency: number)
	local ring = Instance.new("Frame")
	ring.Name = "HudRipple"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(from, from)
	ring.BackgroundTransparency = 1
	ring.ZIndex = slot.button.ZIndex
	newCorner(ring, slot.corner)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Config.Hud.AccentColor
	stroke.Thickness = 2
	stroke.Transparency = transparency
	stroke.Parent = ring
	ring.Parent = slot.button
	tween(ring, seconds, { Size = UDim2.fromScale(to, to) })
	tween(stroke, seconds, { Transparency = 1, Thickness = 0.5 }, Enum.EasingStyle.Quad)
	Debris:AddItem(ring, seconds + 0.1)
end

local function sweep(slot: Slot)
	local shine = slot.shine
	local gradient = slot.shineGradient
	if not shine or not gradient then
		return
	end
	shine.Visible = true
	gradient.Offset = Vector2.new(-1.2, 0)
	local created = tween(gradient, Config.Hud.Hotbar.ShineSeconds, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	created.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			shine.Visible = false
		end
	end)
end

local function flicker(slot: Slot, pattern: { { number } }, token: number): number
	local total = 0
	for _, frame in pattern do
		total += frame[2]
	end
	task.spawn(function()
		for _, frame in pattern do
			local icon = slot.icon
			if slot.token ~= token or not icon or not icon.Parent then
				return
			end
			icon.ImageTransparency = frame[1]
			task.wait(frame[2])
		end
		if slot.token == token and slot.icon then
			slot.icon.ImageTransparency = slot.iconTransparency
		end
	end)
	return total
end

local function applySlotInstant(slot: Slot)
	slot.token += 1
	local icon = slot.icon
	if icon then
		icon.Rotation = 0
		icon.ImageTransparency = slot.iconTransparency
	end
	settleIcon(slot, 0)
	settleFrame(slot, 0)
	settleAura(slot, 0)
end

local function playEquip(slot: Slot)
	slot.token += 1
	local settings = Config.Hud.Hotbar
	local icon = slot.icon
	if icon then
		icon.Rotation = -16
		tween(icon, 0.7, { Rotation = 0 }, Enum.EasingStyle.Elastic)
		tween(icon, 0.35, { Position = slotIconPosition(slot), ImageColor3 = slotIconColor(slot) })
		chain(icon, {
			step(0.1, { Size = scaleUDim2(slot.iconSize, settings.PopScale) }, Enum.EasingStyle.Quad),
			step(0.45, { Size = slotIconSize(slot) }, Enum.EasingStyle.Back),
		})
	end
	settleFrame(slot, 0.35)
	settleAura(slot, 0.35)
	ripple(slot, 1, 1.45, 0.45, 0.45)
end

local function playLit(slot: Slot)
	slot.token += 1
	local token = slot.token
	local settings = Config.Hud.Hotbar
	local wait = flicker(slot, settings.LitFlicker, token)
	task.delay(wait, function()
		if slot.token ~= token or not slot.button.Parent then
			return
		end
		local button = slot.button
		button.BackgroundColor3 = Config.Hud.AccentColor
		button.BackgroundTransparency = 0.3
		tween(button, 0.6, {
			BackgroundColor3 = settings.ActiveBackground,
			BackgroundTransparency = settings.ActiveBackgroundTransparency,
		}, Enum.EasingStyle.Quad)
		ripple(slot, 1, settings.RippleScale, settings.RippleSeconds, 0.2)
		task.delay(0.12, function()
			if slot.token == token and slot.button.Parent then
				ripple(slot, 1, settings.RippleScale * 0.8, settings.RippleSeconds, 0.45)
			end
		end)
		sweep(slot)
		local icon = slot.icon
		if icon then
			tween(icon, 0.3, { ImageColor3 = slotIconColor(slot) }, Enum.EasingStyle.Quad)
			chain(icon, {
				step(0.08, { Size = scaleUDim2(slotIconSize(slot), 1.12) }, Enum.EasingStyle.Quad),
				step(0.4, { Size = slotIconSize(slot) }, Enum.EasingStyle.Back),
			})
		end
		settleAura(slot, 0.25)
	end)
end

local function playUnequip(slot: Slot)
	slot.token += 1
	local token = slot.token
	local settings = Config.Hud.Hotbar
	flicker(slot, settings.OffFlicker, token)
	local icon = slot.icon
	if icon then
		chain(icon, {
			step(0.08, { Rotation = 10 }, Enum.EasingStyle.Quad),
			step(0.4, { Rotation = 0 }, Enum.EasingStyle.Back),
		})
		chain(icon, {
			step(0.1, { Size = scaleUDim2(slot.iconSize, 0.86) }, Enum.EasingStyle.Quad),
			step(0.4, { Size = slotIconSize(slot) }, Enum.EasingStyle.Back),
		})
		tween(icon, 0.35, { Position = slotIconPosition(slot), ImageColor3 = slotIconColor(slot) })
	end
	settleFrame(slot, 0.4)
	settleAura(slot, 0.3)
	ripple(slot, settings.RippleScale * 0.75, 1, 0.35, 0.55)
end

local function updateSlot(slot: Slot, instant: boolean)
	local settings = slot.settings
	if not settings then
		return
	end
	local character = Players.LocalPlayer.Character
	local state = if character then character:GetAttribute(settings.Attribute) else nil
	local active = typeof(state) == "string" and table.find(settings.Active, state) ~= nil
	local lit = typeof(state) == "string" and table.find(settings.Lit, state) ~= nil
	local wasActive = slot.active
	local wasLit = slot.lit
	slot.active = active
	slot.lit = lit
	if instant or not shown then
		applySlotInstant(slot)
		return
	end
	if active and not wasActive then
		playEquip(slot)
	end
	if lit and not wasLit then
		playLit(slot)
	elseif not active and wasActive then
		playUnequip(slot)
	elseif wasLit and not lit then
		settleIcon(slot, 0.3)
		settleAura(slot, 0.3)
	end
end

local function refreshSlots(instant: boolean)
	local view = hotbarView
	if not view then
		return
	end
	for _, slot in view.slots do
		updateSlot(slot, instant)
	end
end

local function buildSlot(button: GuiButton): Slot
	local settings = Config.Hud.Hotbar
	local icon = button:FindFirstChild(settings.IconName)
	local hotkey = button:FindFirstChild(settings.HotkeyName)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	local corner = button:FindFirstChildOfClass("UICorner")
	local slotIcon = if icon and icon:IsA("ImageLabel") then icon else nil
	local slotHotkey = if hotkey and hotkey:IsA("TextLabel") then hotkey else nil
	local slot: Slot = {
		button = button,
		settings = (settings.Slots :: any)[button.Name],
		icon = slotIcon,
		stroke = stroke,
		hotkey = slotHotkey,
		corner = if corner then corner.CornerRadius else UDim.new(0, 0),
		iconSize = if slotIcon then slotIcon.Size else UDim2.new(),
		iconPosition = if slotIcon then slotIcon.Position else UDim2.new(),
		iconColor = if slotIcon then slotIcon.ImageColor3 else Color3.new(1, 1, 1),
		iconTransparency = if slotIcon then slotIcon.ImageTransparency else 0,
		strokeColor = if stroke then stroke.Color else Color3.new(1, 1, 1),
		strokeTransparency = if stroke then stroke.Transparency else 1,
		strokeThickness = if stroke then stroke.Thickness else 1,
		background = button.BackgroundColor3,
		backgroundTransparency = button.BackgroundTransparency,
		hotkeyColor = if slotHotkey then slotHotkey.TextColor3 else Color3.new(1, 1, 1),
		namePosition = UDim2.new(0.5, 0, 0, -settings.Label.Gap),
		hovered = false,
		pressed = false,
		active = false,
		lit = false,
		token = 0,
	}

	local front = (if slotIcon then slotIcon.ZIndex else button.ZIndex) + 2
	if slotHotkey then
		local key = settings.Key
		local cap = Instance.new("Frame")
		cap.Name = key.Name
		cap.AnchorPoint = Vector2.new(0.5, 0.5)
		cap.Position = UDim2.fromScale(key.Center[1], key.Center[2])
		cap.Size = UDim2.fromScale(key.Size, key.Size)
		cap.BackgroundColor3 = Color3.new(0, 0, 0)
		cap.BackgroundTransparency = key.BackgroundTransparency
		cap.BorderSizePixel = 0
		cap.ZIndex = front
		newCorner(cap, UDim.new(key.Corner, 0))
		slot.key = newOutline(cap, Config.Hud.AccentColor, key.StrokeTransparency)
		cap.Parent = button
		slotHotkey.AnchorPoint = Vector2.new(0.5, 0.5)
		slotHotkey.Position = cap.Position
		slotHotkey.Size = UDim2.fromScale(key.Size * key.TextSize, key.Size * key.TextSize)
		slotHotkey.FontFace = Font.new(Config.Hud.Font, Enum.FontWeight.SemiBold)
		slotHotkey.ZIndex = front + 1
	end

	local gloss = Instance.new("Frame")
	gloss.Name = settings.Gloss.Name
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0, 1)
	gloss.Size = UDim2.new(settings.Gloss.Width, 0, 0, 1)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = settings.Gloss.Transparency
	gloss.BorderSizePixel = 0
	gloss.ZIndex = button.ZIndex
	local glossFade = Instance.new("UIGradient")
	glossFade.Transparency = fadeSequence({ { 0, 1 }, { 0.5, 0 }, { 1, 1 } })
	glossFade.Parent = gloss
	gloss.Parent = button

	local name = Instance.new("TextLabel")
	name.Name = settings.Label.Name
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = slot.namePosition + UDim2.fromOffset(0, settings.Label.Rise)
	name.Size = UDim2.fromScale(3, settings.Label.Height)
	name.BackgroundTransparency = 1
	name.FontFace = Font.new(Config.Hud.Font, Enum.FontWeight.Medium)
	name.TextScaled = true
	name.TextColor3 = Config.Hud.AccentColor
	name.TextTransparency = 1
	name.Text = string.upper(button.Name)
	name.ZIndex = button.ZIndex
	name.Parent = button
	slot.name = name

	local aura = Instance.new("Frame")
	aura.Name = "HudAura"
	aura.AnchorPoint = Vector2.new(0.5, 0.5)
	aura.Position = UDim2.fromScale(0.5, 0.5)
	aura.Size = UDim2.new(1, settings.AuraPadding, 1, settings.AuraPadding)
	aura.BackgroundTransparency = 1
	aura.ZIndex = button.ZIndex
	newCorner(aura, slot.corner)
	local auraStroke = Instance.new("UIStroke")
	auraStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	auraStroke.Color = Config.Hud.AccentColor
	auraStroke.Thickness = settings.AuraThickness
	auraStroke.Transparency = 1
	auraStroke.Parent = aura
	aura.Parent = button
	slot.aura = auraStroke

	local pip = Instance.new("Frame")
	pip.Name = "HudPip"
	pip.AnchorPoint = Vector2.new(0.5, 0)
	pip.Position = UDim2.new(0.5, 0, 1, settings.PipGap)
	pip.Size = UDim2.fromOffset(0, settings.PipHeight)
	pip.BorderSizePixel = 0
	pip.BackgroundColor3 = Config.Hud.AccentColor
	pip.ZIndex = button.ZIndex
	newCorner(pip, UDim.new(1, 0))
	pip.Parent = button
	slot.pip = pip

	local shine = Instance.new("Frame")
	shine.Name = "HudShine"
	shine.Size = UDim2.fromScale(1, 1)
	shine.BorderSizePixel = 0
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0
	shine.Visible = false
	shine.ZIndex = (if slotIcon then slotIcon.ZIndex else button.ZIndex) + 1
	newCorner(shine, slot.corner)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 20
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = Vector2.new(-1.2, 0)
	gradient.Parent = shine
	shine.Parent = button
	slot.shine = shine
	slot.shineGradient = gradient
	return slot
end

local function bindSlotInput(view: HotbarView, slot: Slot)
	local button = slot.button
	local function setHovered(hovered: boolean)
		slot.hovered = hovered
		if not hovered then
			slot.pressed = false
		end
		settleIcon(slot, 0.2)
		settleFrame(slot, 0.2)
	end
	table.insert(view.connections, button.MouseEnter:Connect(function()
		setHovered(true)
	end))
	table.insert(view.connections, button.MouseLeave:Connect(function()
		setHovered(false)
	end))
	table.insert(view.connections, button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			slot.pressed = true
			settleIcon(slot, 0.08, Enum.EasingStyle.Quad)
		end
	end))
	table.insert(view.connections, button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			slot.pressed = false
			settleIcon(slot, 0.35, Enum.EasingStyle.Back)
		end
	end))
	table.insert(view.connections, button.Activated:Connect(function()
		local action = SLOT_ACTIONS[button.Name]
		if action then
			action()
		end
	end))
end

local function barHidden(view: HotbarView): UDim2
	return view.barBase + UDim2.fromScale(0, Config.Hud.Hotbar.SlideScale)
end

local function concealHotbar(view: HotbarView)
	view.gui.Enabled = false
	local bar = view.bar
	if bar then
		apply(bar, { Position = barHidden(view) }, 0)
	end
end

local function introHotbar(view: HotbarView)
	local intro = Config.Hud.Intro
	view.gui.Enabled = true
	local bar = view.bar
	if bar then
		bar.Position = barHidden(view)
		later(intro.Delay * 2, function()
			tween(bar, intro.Seconds, { Position = view.barBase })
		end)
	end
	for index, slot in view.slots do
		local icon = slot.icon
		if icon then
			apply(icon, { Size = UDim2.new() }, 0)
			later(intro.Delay * 2 + intro.Seconds * 0.4 + (index - 1) * intro.Stagger, function()
				tween(icon, 0.5, { Size = slotIconSize(slot) }, Enum.EasingStyle.Back)
			end)
		end
	end
end

local function outroHotbar(view: HotbarView)
	local seconds = Config.Hud.Outro.Seconds
	local bar = view.bar
	if bar then
		tween(bar, seconds, { Position = barHidden(view) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	end
	later(seconds, function()
		if hotbarView == view then
			concealHotbar(view)
		end
	end)
end

local function unbindHotbar()
	local view = hotbarView
	if not view then
		return
	end
	hotbarView = nil
	for _, connection in view.connections do
		connection:Disconnect()
	end
end

local function bindHotbar(gui: ScreenGui)
	unbindHotbar()
	local view: HotbarView = {
		gui = gui,
		connections = {},
		barBase = UDim2.new(),
		slots = {},
	}
	local bar = gui:FindFirstChild(Config.Hud.Hotbar.BarName)
	if bar and bar:IsA("GuiObject") then
		view.bar = bar
		view.barBase = bar.Position
		for _, child in bar:GetChildren() do
			if child:IsA("GuiButton") then
				local slot = buildSlot(child)
				table.insert(view.slots, slot)
				bindSlotInput(view, slot)
			end
		end
		table.sort(view.slots, function(a, b)
			return a.button.LayoutOrder < b.button.LayoutOrder
		end)
	end
	hotbarView = view
	table.insert(view.connections, gui.AncestryChanged:Connect(function()
		if not gui:IsDescendantOf(Players.LocalPlayer) and hotbarView == view then
			unbindHotbar()
		end
	end))
	concealHotbar(view)
	refreshSlots(true)
	if shown then
		introHotbar(view)
	end
end

local function onGuiAdded(child: Instance)
	if not child:IsA("ScreenGui") then
		return
	end
	if child.Name == Config.Hud.MainGuiName then
		bindMain(child)
	elseif child.Name == Config.Hud.HotbarGuiName then
		bindHotbar(child)
	end
end

local function setShown(visible: boolean)
	shown = visible
	visibilityToken += 1
	local main = mainView
	if main then
		if visible then
			introMain(main)
		else
			outroMain(main)
		end
	end
	local hotbar = hotbarView
	if hotbar then
		if visible then
			introHotbar(hotbar)
		else
			outroHotbar(hotbar)
		end
	end
end

local function watchCharacter(character: Model?)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	if character then
		task.spawn(function()
			local humanoid = character:WaitForChild("Humanoid", 5)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.NameDisplayDistance = 0
				humanoid.HealthDisplayDistance = 0
			end
		end)
		local watched: { [string]: boolean } = {}
		for _, settings: SlotSettings in Config.Hud.Hotbar.Slots do
			if not watched[settings.Attribute] then
				watched[settings.Attribute] = true
				table.insert(characterConnections, character:GetAttributeChangedSignal(settings.Attribute):Connect(function()
					refreshSlots(false)
				end))
			end
		end
	end
	refreshSlots(true)
end

function HudController.isShown(): boolean
	return shown
end

function HudController.setObjectives(entries: { ObjectiveEntry })
	local copy: { ObjectiveEntry } = {}
	for index, entry in entries do
		copy[index] = table.clone(entry)
	end
	objectives = copy
	if mainView then
		renderObjectives(mainView)
	end
end

function HudController.setGuideTarget(target: Vector3?)
	guideTarget = target
end

function HudController.updateObjective(index: number, progress: number?, complete: boolean?)
	local entries = objectives
	local current = if entries then entries[index] else nil
	if not entries or not current then
		return
	end
	local entry = table.clone(current)
	entry.progress = progress
	if complete ~= nil then
		entry.complete = complete
	end
	entries[index] = entry
	if mainView then
		renderObjectives(mainView)
	end
end

function HudController.start()
	if isStarted then
		return
	end
	isStarted = true
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	reviveCount = readRevives() or 0
	table.insert(connections, playerGui.ChildAdded:Connect(onGuiAdded))
	for _, child in playerGui:GetChildren() do
		onGuiAdded(child)
	end
	table.insert(connections, player:GetAttributeChangedSignal(Config.Hud.Revives.Attribute):Connect(refreshRevives))
	table.insert(connections, player.CharacterAdded:Connect(watchCharacter))
	table.insert(connections, player.CharacterRemoving:Connect(function()
		watchCharacter(nil)
	end))
	watchCharacter(player.Character)
	table.insert(connections, RunService.Heartbeat:Connect(function()
		local wanted = wantsHud()
		if wanted ~= shown then
			setShown(wanted)
		end
	end))
	RunService:BindToRenderStep(GUIDE_BIND, Enum.RenderPriority.Camera.Value + 10, updateGuide)
end

function HudController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	pcall(function()
		RunService:UnbindFromRenderStep(GUIDE_BIND)
	end)
	watchCharacter(nil)
	unbindMain()
	unbindHotbar()
	shown = false
	visibilityToken += 1
end

return HudController
