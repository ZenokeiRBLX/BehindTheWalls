local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local PromptController = {}

local SETTINGS = Config.Prompts
local REFERENCE_HEIGHT = 1080
local MIN_SCALE = 0.7
local MAX_SCALE = 1.4
local GAMEPAD_NAMES: { [string]: string } = {
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonL3 = "L3",
	ButtonR3 = "R3",
	DPadUp = "UP",
	DPadDown = "DOWN",
	DPadLeft = "LEFT",
	DPadRight = "RIGHT",
}

type Mode = "Keyboard" | "Gamepad" | "Touch"

type View = {
	prompt: ProximityPrompt,
	inputType: Enum.ProximityPromptInputType,
	gui: BillboardGui,
	action: TextLabel,
	key: TextLabel,
	glyph: ImageLabel,
	track: Frame,
	fill: Frame,
	button: TextButton,
	connections: { RBXScriptConnection },
	holdTween: Tween?,
	press: InputObject?,
	closing: boolean,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local views: { [ProximityPrompt]: View } = {}

local function viewportScale(): number
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else REFERENCE_HEIGHT
	return math.clamp(height / REFERENCE_HEIGHT, MIN_SCALE, MAX_SCALE)
end

local function currentMode(inputType: Enum.ProximityPromptInputType): Mode
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	elseif preferred == Enum.PreferredInput.Touch then
		return "Touch"
	elseif preferred == Enum.PreferredInput.KeyboardAndMouse then
		return "Keyboard"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return "Gamepad"
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return "Touch"
	end
	return "Keyboard"
end

local function keyboardName(code: Enum.KeyCode): string
	local name = UserInputService:GetStringForKeyCode(code)
	if name == "" then
		name = code.Name
	end
	return string.upper(name)
end

local function gamepadName(code: Enum.KeyCode): string
	return GAMEPAD_NAMES[code.Name] or string.upper(code.Name)
end

local function actionText(prompt: ProximityPrompt): string
	local parts = {}
	if prompt.ActionText ~= "" then
		table.insert(parts, prompt.ActionText)
	end
	if prompt.ObjectText ~= "" then
		table.insert(parts, prompt.ObjectText)
	end
	return string.upper(table.concat(parts, " "))
end

local function newLabel(name: string, weight: Enum.FontWeight, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = Font.new(SETTINGS.Font, weight)
	label.TextColor3 = SETTINGS.TextColor
	label.TextTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = SETTINGS.StrokeColor
	stroke.Thickness = 2
	stroke.Transparency = 1
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function layout(view: View)
	local width = SETTINGS.MaxPixels * viewportScale()
	local height = width * SETTINGS.Size[2] / SETTINGS.Size[1]
	view.gui.Size = UDim2.fromOffset(width, height)
	local row = height * SETTINGS.KeySize
	view.key.TextSize = math.max(math.floor(row), 1)
	local glyph = math.max(math.floor(row * SETTINGS.GlyphScale), 1)
	view.glyph.Size = UDim2.fromOffset(glyph, glyph)
end

local function releasePress(view: View)
	if view.press then
		view.press = nil
		view.prompt:InputHoldEnd()
	end
end

local function refreshInput(view: View)
	local prompt = view.prompt
	local mode = currentMode(view.inputType)
	local holding = prompt.HoldDuration > 0
	local word = if holding then SETTINGS.HoldWord else SETTINGS.PressWord
	local image = ""
	local text
	if mode == "Touch" then
		text = if holding then SETTINGS.TouchHoldText else SETTINGS.TouchPressText
	elseif mode == "Gamepad" then
		image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
		text = if image ~= "" then word else word .. " " .. gamepadName(prompt.GamepadKeyCode)
	else
		text = word .. " " .. keyboardName(prompt.KeyboardKeyCode)
	end
	view.key.Text = text
	view.glyph.Image = image
	view.glyph.Visible = image ~= ""
	local touch = mode == "Touch"
	view.gui.Active = touch
	view.button.Visible = touch
	if not touch then
		releasePress(view)
	end
end

local function fade(view: View, visible: boolean)
	local info = TweenInfo.new(SETTINGS.FadeSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local text = if visible then 0 else 1
	local stroke = if visible then SETTINGS.StrokeTransparency else 1
	for _, label in { view.action, view.key } do
		TweenService:Create(label, info, { TextTransparency = text }):Play()
		local labelStroke = label:FindFirstChildOfClass("UIStroke")
		if labelStroke then
			TweenService:Create(labelStroke, info, { Transparency = stroke }):Play()
		end
	end
	TweenService:Create(view.glyph, info, { ImageTransparency = text }):Play()
	TweenService:Create(view.track, info, { BackgroundTransparency = if visible then 0.75 else 1 }):Play()
	TweenService:Create(view.fill, info, { BackgroundTransparency = if visible then 0 else 1 }):Play()
end

local function resetHold(view: View)
	if view.holdTween then
		view.holdTween:Cancel()
		view.holdTween = nil
	end
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(view.fill, info, { Size = UDim2.fromScale(0, 1) }):Play()
end

local function teardown(view: View)
	view.closing = true
	releasePress(view)
	for _, connection in view.connections do
		connection:Disconnect()
	end
	table.clear(view.connections)
end

local function hide(prompt: ProximityPrompt)
	local view = views[prompt]
	if not view or view.closing then
		return
	end
	teardown(view)
	fade(view, false)
	task.delay(SETTINGS.FadeSeconds, function()
		if views[prompt] == view then
			views[prompt] = nil
		end
		view.gui:Destroy()
	end)
end

local function isPress(input: InputObject): boolean
	local kind = input.UserInputType
	return kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1
end

local function endsPress(view: View, input: InputObject): boolean
	local press = view.press
	if not press then
		return false
	end
	if input == press then
		return true
	end
	return press.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local existing = views[prompt]
	if existing then
		teardown(existing)
		views[prompt] = nil
		existing.gui:Destroy()
	end
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = SETTINGS.GuiName
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local offset = prompt:GetAttribute(SETTINGS.OffsetAttribute)
	gui.StudsOffset = if typeof(offset) == "Vector3"
		then offset
		else Vector3.new(SETTINGS.Offset[1], SETTINGS.Offset[2], SETTINGS.Offset[3])
	gui.Adornee = prompt.Parent
	local keyTop = SETTINGS.ActionSize
	local barTop = keyTop + SETTINGS.KeySize + 0.04
	local action = newLabel("Action", Enum.FontWeight.Bold, gui)
	action.AnchorPoint = Vector2.new(0.5, 0)
	action.Position = UDim2.fromScale(0.5, 0)
	action.Size = UDim2.fromScale(1, SETTINGS.ActionSize)
	action.TextScaled = true
	action.Text = actionText(prompt)
	local keyRow = Instance.new("Frame")
	keyRow.Name = "KeyRow"
	keyRow.BackgroundTransparency = 1
	keyRow.AnchorPoint = Vector2.new(0.5, 0)
	keyRow.Position = UDim2.fromScale(0.5, keyTop)
	keyRow.Size = UDim2.fromScale(1, SETTINGS.KeySize)
	keyRow.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(SETTINGS.GlyphGap, 0)
	list.Parent = keyRow
	local key = newLabel("Key", Enum.FontWeight.Medium, keyRow)
	key.LayoutOrder = 1
	key.AutomaticSize = Enum.AutomaticSize.X
	key.Size = UDim2.fromScale(0, 1)
	key.TextWrapped = false
	local glyph = Instance.new("ImageLabel")
	glyph.Name = "Glyph"
	glyph.LayoutOrder = 2
	glyph.BackgroundTransparency = 1
	glyph.ScaleType = Enum.ScaleType.Fit
	glyph.ImageTransparency = 1
	glyph.Visible = false
	glyph.Parent = keyRow
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.fromScale(0.5, barTop)
	track.Size = UDim2.fromScale(0.62, SETTINGS.BarHeight)
	track.BackgroundColor3 = SETTINGS.BarColor
	track.BackgroundTransparency = 1
	track.BorderSizePixel = 0
	track.Visible = prompt.HoldDuration > 0
	track.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = SETTINGS.BarColor
	fill.BackgroundTransparency = 1
	fill.BorderSizePixel = 0
	fill.Parent = track
	local button = Instance.new("TextButton")
	button.Name = "Hit"
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.Selectable = false
	button.Size = UDim2.fromScale(1, 1)
	button.Parent = gui
	local view: View = {
		prompt = prompt,
		inputType = inputType,
		gui = gui,
		action = action,
		key = key,
		glyph = glyph,
		track = track,
		fill = fill,
		button = button,
		connections = {},
		holdTween = nil,
		press = nil,
		closing = false,
	}
	layout(view)
	refreshInput(view)
	gui.Parent = playerGui
	views[prompt] = view
	table.insert(view.connections, prompt.PromptButtonHoldBegan:Connect(function()
		resetHold(view)
		local info = TweenInfo.new(math.max(prompt.HoldDuration, 0.01), Enum.EasingStyle.Linear)
		local tween = TweenService:Create(fill, info, { Size = UDim2.fromScale(1, 1) })
		view.holdTween = tween
		tween:Play()
	end))
	table.insert(view.connections, prompt.PromptButtonHoldEnded:Connect(function()
		resetHold(view)
	end))
	table.insert(view.connections, prompt.Triggered:Connect(function()
		resetHold(view)
	end))
	table.insert(view.connections, prompt.AncestryChanged:Connect(function()
		if not prompt:IsDescendantOf(Workspace) then
			hide(prompt)
		end
	end))
	table.insert(view.connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		action.Text = actionText(prompt)
	end))
	table.insert(view.connections, prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
		action.Text = actionText(prompt)
	end))
	for _, property in { "HoldDuration", "KeyboardKeyCode", "GamepadKeyCode" } do
		table.insert(view.connections, prompt:GetPropertyChangedSignal(property):Connect(function()
			track.Visible = prompt.HoldDuration > 0
			refreshInput(view)
		end))
	end
	table.insert(view.connections, button.InputBegan:Connect(function(input)
		if view.press or not isPress(input) or input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		view.press = input
		prompt:InputHoldBegin()
	end))
	table.insert(view.connections, button.InputEnded:Connect(function(input)
		if endsPress(view, input) then
			releasePress(view)
		end
	end))
	table.insert(view.connections, UserInputService.InputEnded:Connect(function(input)
		if endsPress(view, input) then
			releasePress(view)
		end
	end))
	fade(view, true)
end

local function resizeAll()
	for _, view in views do
		if not view.closing then
			layout(view)
		end
	end
end

local function refreshAll()
	for _, view in views do
		if not view.closing then
			refreshInput(view)
		end
	end
end

function PromptController.start()
	if isStarted then
		return
	end
	isStarted = true
	table.insert(connections, ProximityPromptService.PromptShown:Connect(show))
	table.insert(connections, ProximityPromptService.PromptHidden:Connect(hide))
	table.insert(connections, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshAll))
	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(resizeAll))
	end
end

function PromptController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for prompt in views do
		hide(prompt)
	end
end

return PromptController
