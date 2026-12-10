local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local LobbyUi = require(script.Parent.Parent:WaitForChild("Modules"):WaitForChild("LobbyUi"))

local MenuButtonsController = {}

local UI = Config.Lobby.Ui
local MENU = Config.Lobby.Menu
local MENU_KEYWORDS = { "shop", "index", "badges", "settings" }
local CLOSE_KEYWORDS = { "exit", "close" }
local IGNORED_SCREEN_GUIS = { PRELOADING = true, LoadingScreen = true, Intro_Screen = true, Black_Transition = true, PartyGui = true }
local PANEL_SUFFIXES = { "Frame", "_Frame", "Panel", "_Panel", "Menu", "_Menu", "" }
local HOVER_ICON_TILT = 6
local POP_IN_SPIN = 14
local POP_IN_BATCH_GAP = 1
local SELECTED_TINT = 0.16
local CLOSER_HOVER_TRANSPARENCY = 0.88

type ButtonState = {
	button: GuiButton,
	scale: UIScale,
	icon: GuiObject?,
	stroke: UIStroke?,
	title: TextLabel?,
	baseRotation: number,
	baseIconRotation: number,
	tiltDirection: number,
	baseBackgroundColor: Color3,
	baseBackgroundTransparency: number,
	baseStrokeTransparency: number,
	baseStrokeThickness: number,
	baseTitleTransparency: number,
	hovered: boolean,
	pressed: boolean,
	idleResumeAt: number,
	keyword: string?,
	isCloser: boolean,
	connections: { RBXScriptConnection },
}

local isStarted = false
local bound: { [GuiButton]: ButtonState } = {}
local openPanel: GuiObject?
local backdrop: GuiButton?
local watchConnections: { RBXScriptConnection } = {}
local disconnects: { () -> () } = {}
local panelTokens: { [GuiObject]: number } = {}
local panelListeners: { [number]: (GuiObject?) -> () } = {}
local nextListenerId = 0
local wobbleIndex = 0
local popIndex = 0
local lastPopAt = 0

local function findKeyword(name: string, keywords: { string }): string?
	local lowered = string.lower(name)
	for _, keyword in keywords do
		if string.find(lowered, keyword, 1, true) then
			return keyword
		end
	end
	return nil
end

local function getScreenGui(instance: Instance): ScreenGui?
	return instance:FindFirstAncestorOfClass("ScreenGui")
end

local function ensureScale(gui: GuiObject): UIScale
	local existing = gui:FindFirstChildOfClass("UIScale")
	if existing then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = "MenuButtonScale"
	scale.Parent = gui
	return scale
end

local function findIcon(button: GuiButton): GuiObject?
	for _, child in button:GetChildren() do
		if child:IsA("ImageLabel") and string.find(string.lower(child.Name), "image", 1, true) then
			return child
		end
	end
	return button:FindFirstChildWhichIsA("ImageLabel")
end

local function findPanel(button: GuiButton, keyword: string): GuiObject?
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return nil
	end
	local explicit = button:GetAttribute("Panel")
	local baseNames = if typeof(explicit) == "string"
		then { explicit }
		else { string.upper(string.sub(keyword, 1, 1)) .. string.sub(keyword, 2), keyword, string.upper(keyword) }
	for _, baseName in baseNames do
		for _, suffix in PANEL_SUFFIXES do
			local candidate = playerGui:FindFirstChild(baseName .. suffix, true)
			if candidate and candidate:IsA("GuiObject") and candidate ~= button and not candidate:IsA("GuiButton") then
				return candidate
			end
		end
	end
	return nil
end

local function findContainingPanel(button: GuiButton): GuiObject?
	local current = button.Parent
	while current and not current:IsA("ScreenGui") do
		if current:IsA("GuiObject") and current.Parent and current.Parent:IsA("ScreenGui") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function isSelected(state: ButtonState): boolean
	local panel = openPanel
	return panel ~= nil and state.keyword ~= nil and findKeyword(panel.Name, { state.keyword }) ~= nil
end

local function applyLook(state: ButtonState, seconds: number)
	local button = state.button
	local hovered = state.hovered
	local selected = isSelected(state)
	local lit = hovered or selected
	local scale = if state.pressed then MENU.PressScale elseif hovered then MENU.HoverScale else 1
	LobbyUi.tween(state.scale, seconds, { Scale = scale })
	if state.isCloser then
		LobbyUi.tween(button, seconds, { BackgroundTransparency = if hovered then CLOSER_HOVER_TRANSPARENCY else state.baseBackgroundTransparency })
	else
		LobbyUi.tween(button, seconds, {
			BackgroundColor3 = if selected then state.baseBackgroundColor:Lerp(UI.TextColor, SELECTED_TINT) else state.baseBackgroundColor,
			BackgroundTransparency = if lit then math.max(state.baseBackgroundTransparency - 0.18, 0) else state.baseBackgroundTransparency,
		})
	end
	local border = state.stroke
	if border then
		LobbyUi.tween(border, seconds, {
			Transparency = if selected
				then UI.SelectedStrokeTransparency
				elseif hovered then math.min(UI.HoverStrokeTransparency, state.baseStrokeTransparency)
				else state.baseStrokeTransparency,
			Thickness = if selected then state.baseStrokeThickness + 0.5 else state.baseStrokeThickness,
		})
	end
	local title = state.title
	if title then
		LobbyUi.tween(title, seconds, { TextTransparency = if lit then 0 else state.baseTitleTransparency })
	end
	local icon = state.icon
	if icon then
		LobbyUi.tween(icon, seconds, {
			Rotation = if hovered then state.baseIconRotation + HOVER_ICON_TILT * state.tiltDirection else state.baseIconRotation,
		})
	end
end

local function refreshOpeners()
	for _, state in bound do
		if not state.isCloser then
			applyLook(state, UI.HoverSeconds)
		end
	end
end

local function notifyPanelChanged()
	for _, listener in panelListeners do
		task.spawn(listener, openPanel)
	end
end

local function setBackdrop(visible: boolean)
	local cover = backdrop
	if not cover then
		return
	end
	if visible then
		cover.Visible = true
		LobbyUi.tween(cover, UI.PanelSeconds, { BackgroundTransparency = MENU.BackdropTransparency })
	else
		local fade = LobbyUi.tween(cover, UI.HoverSeconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		fade.Completed:Once(function()
			if openPanel == nil then
				cover.Visible = false
			end
		end)
	end
end

local function setPanelVisible(panel: GuiObject, visible: boolean)
	local token = (panelTokens[panel] or 0) + 1
	panelTokens[panel] = token
	local scale = LobbyUi.fitScale(panel)
	local fit = LobbyUi.fitOf(panel)
	local rest = UDim2.fromScale(0.5, 0.5)
	if visible then
		panel.Visible = true
		scale.Scale = fit * 0.94
		panel.Position = rest + UDim2.fromOffset(0, MENU.OpenOffset)
		LobbyUi.tween(scale, UI.PanelSeconds, { Scale = fit })
		LobbyUi.tween(panel, UI.PanelSeconds, { Position = rest })
	else
		LobbyUi.tween(panel, UI.HoverSeconds, { Position = rest + UDim2.fromOffset(0, MENU.OpenOffset) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local shrink = LobbyUi.tween(scale, UI.HoverSeconds, { Scale = fit * 0.94 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		shrink.Completed:Once(function()
			if panelTokens[panel] == token then
				panel.Visible = false
				panel.Position = rest
				scale.Scale = fit
			end
		end)
	end
end

local function closePanel(panel: GuiObject)
	setPanelVisible(panel, false)
	if openPanel == panel then
		openPanel = nil
		setBackdrop(false)
		refreshOpeners()
		notifyPanelChanged()
	end
end

local function togglePanel(panel: GuiObject)
	if openPanel == panel then
		closePanel(panel)
		return
	end
	if openPanel then
		setPanelVisible(openPanel, false)
	end
	setPanelVisible(panel, true)
	openPanel = panel
	setBackdrop(true)
	refreshOpeners()
	notifyPanelChanged()
end

local function refit()
	local panel = openPanel
	if panel then
		panelTokens[panel] = (panelTokens[panel] or 0) + 1
		LobbyUi.fitScale(panel).Scale = LobbyUi.fitOf(panel)
		panel.Position = UDim2.fromScale(0.5, 0.5)
	end
end

local function popIn(state: ButtonState)
	local now = os.clock()
	if now - lastPopAt > POP_IN_BATCH_GAP then
		popIndex = 0
	end
	lastPopAt = now
	local delay = popIndex * MENU.PopInStagger
	popIndex += 1

	state.scale.Scale = 0
	state.button.Rotation = state.baseRotation - POP_IN_SPIN * state.tiltDirection
	state.idleResumeAt = now + delay + MENU.PopInSeconds
	task.delay(delay, function()
		if not bound[state.button] then
			return
		end
		LobbyUi.tween(state.scale, MENU.PopInSeconds, { Scale = 1 }, Enum.EasingStyle.Back)
		LobbyUi.tween(state.button, MENU.PopInSeconds, { Rotation = state.baseRotation })
	end)
end

local function startIdleWobble(state: ButtonState)
	wobbleIndex += 1
	local phase = wobbleIndex * 0.7
	task.spawn(function()
		local startTime = os.clock()
		while bound[state.button] do
			if not state.hovered and not state.pressed and os.clock() >= state.idleResumeAt then
				local wobble = math.sin((os.clock() - startTime) / MENU.IdleWobbleSeconds * math.pi * 2 + phase) * MENU.IdleWobbleDegrees
				state.button.Rotation = state.baseRotation + wobble
			end
			task.wait(0.03)
		end
	end)
end

local function unbind(button: GuiButton)
	local state = bound[button]
	if not state then
		return
	end
	bound[button] = nil
	for _, connection in state.connections do
		connection:Disconnect()
	end
end

local function onActivated(state: ButtonState)
	LobbyUi.playSound(LobbyUi.ClickSound)
	if state.isCloser then
		local panel = findContainingPanel(state.button)
		if panel then
			closePanel(panel)
		end
		return
	end
	local keyword = state.keyword
	if keyword then
		local panel = findPanel(state.button, keyword)
		if panel then
			togglePanel(panel)
		end
	end
end

local function bind(button: GuiButton, keyword: string?, isCloser: boolean)
	if bound[button] then
		return
	end

	local icon = if isCloser then nil else findIcon(button)
	local border = LobbyUi.findStroke(button)
	local title = button:FindFirstChild("Title")
	local titleLabel = if title and title:IsA("TextLabel") then title else nil
	local state: ButtonState = {
		button = button,
		scale = ensureScale(button),
		icon = icon,
		stroke = border,
		title = titleLabel,
		baseRotation = button.Rotation,
		baseIconRotation = if icon then icon.Rotation else 0,
		tiltDirection = if wobbleIndex % 2 == 0 then 1 else -1,
		baseBackgroundColor = button.BackgroundColor3,
		baseBackgroundTransparency = button.BackgroundTransparency,
		baseStrokeTransparency = if border then border.Transparency else 1,
		baseStrokeThickness = if border then border.Thickness else 1,
		baseTitleTransparency = if titleLabel then titleLabel.TextTransparency else 0,
		hovered = false,
		pressed = false,
		idleResumeAt = 0,
		keyword = keyword,
		isCloser = isCloser,
		connections = {},
	}
	bound[button] = state

	table.insert(state.connections, button.MouseEnter:Connect(function()
		state.hovered = true
		LobbyUi.playSound(LobbyUi.HoverSound)
		applyLook(state, UI.HoverSeconds)
	end))
	table.insert(state.connections, button.MouseLeave:Connect(function()
		state.hovered = false
		state.pressed = false
		state.idleResumeAt = os.clock() + 0.25
		applyLook(state, UI.HoverSeconds)
		if not isCloser then
			LobbyUi.tween(button, UI.HoverSeconds, { Rotation = state.baseRotation })
		end
	end))
	table.insert(state.connections, button.MouseButton1Down:Connect(function()
		state.pressed = true
		applyLook(state, UI.PressSeconds)
	end))
	table.insert(state.connections, button.MouseButton1Up:Connect(function()
		state.pressed = false
		applyLook(state, UI.HoverSeconds)
	end))
	table.insert(state.connections, button.Activated:Connect(function()
		onActivated(state)
	end))
	table.insert(state.connections, button.AncestryChanged:Connect(function()
		if not button:IsDescendantOf(game) then
			unbind(button)
		end
	end))

	if not isCloser then
		popIn(state)
		startIdleWobble(state)
	end
end

local function openerAt(position: Vector3): ButtonState?
	local inset = GuiService:GetGuiInset()
	local x = position.X - inset.X
	local y = position.Y - inset.Y
	for _, state in bound do
		if state.isCloser or not state.button.Visible then
			continue
		end
		local corner = state.button.AbsolutePosition
		local size = state.button.AbsoluteSize
		if x >= corner.X and x <= corner.X + size.X and y >= corner.Y and y <= corner.Y + size.Y then
			return state
		end
	end
	return nil
end

local function bindBackdrop(button: GuiButton)
	if backdrop == button then
		return
	end
	backdrop = button
	button.Visible = openPanel ~= nil
	button.BackgroundTransparency = if openPanel then MENU.BackdropTransparency else 1
	table.insert(watchConnections, button.Activated:Connect(function(input)
		local opener = openerAt(input.Position)
		if opener then
			onActivated(opener)
			return
		end
		local panel = openPanel
		if panel then
			LobbyUi.playSound(LobbyUi.ClickSound)
			closePanel(panel)
		end
	end))
end

local function consider(instance: Instance)
	if not instance:IsA("GuiButton") then
		return
	end
	local screenGui = getScreenGui(instance)
	if not screenGui or IGNORED_SCREEN_GUIS[screenGui.Name] then
		return
	end
	local inMenu = screenGui.Name == MENU.GuiName
	if inMenu and instance.Name == MENU.BackdropName and instance.Parent == screenGui then
		bindBackdrop(instance)
		return
	end
	if findKeyword(instance.Name, CLOSE_KEYWORDS) then
		bind(instance, nil, true)
		return
	end
	if inMenu then
		return
	end
	local keyword = findKeyword(instance.Name, MENU_KEYWORDS)
	if keyword then
		bind(instance, keyword, false)
	end
end

function MenuButtonsController.getOpenPanel(): GuiObject?
	return openPanel
end

function MenuButtonsController.close()
	local panel = openPanel
	if panel then
		closePanel(panel)
	end
end

function MenuButtonsController.onPanelChanged(listener: (GuiObject?) -> ()): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	panelListeners[id] = listener
	return function()
		panelListeners[id] = nil
	end
end

function MenuButtonsController.start()
	if isStarted then
		return
	end
	isStarted = true

	table.insert(disconnects, LobbyUi.onViewportChanged(refit))
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		for _, descendant in playerGui:GetDescendants() do
			consider(descendant)
		end
		table.insert(watchConnections, playerGui.DescendantAdded:Connect(function(descendant)
			task.defer(consider, descendant)
		end))
	end)
end

function MenuButtonsController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in watchConnections do
		connection:Disconnect()
	end
	table.clear(watchConnections)
	for _, disconnect in disconnects do
		disconnect()
	end
	table.clear(disconnects)
	for button in bound do
		unbind(button)
	end
	backdrop = nil
end

return MenuButtonsController
