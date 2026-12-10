local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Client"))
local LobbyUi = require(script.Parent.Parent:WaitForChild("Modules"):WaitForChild("LobbyUi"))
local MenuButtonsController = require(script.Parent:WaitForChild("MenuButtonsController"))

local PartyController = {}

local UI = Config.Lobby.Ui
local PARTY = Config.Lobby.Party
local GUI_NAME = "PartyGui"
local HUD_GUI_NAME = "ScreenGui"
local HUD_LEAVE_BUTTON_NAME = "LeaveQueue"
local DIFFICULTIES = { "Easy", "Normal", "Hard" }
local GENERATED_ATTRIBUTE = "Generated"
local DISABLED_TEXT_TRANSPARENCY = 0.55
local TOAST_BACKGROUND = 0.12
local TOAST_STROKE = 0.7
local OPEN_SLOT_STROKE = 0.9
local TOAST_REFERENCE = Vector2.new(900, 600)

type PartyState = Blink.PartyStateData

local isStarted = false
local connections: { RBXScriptConnection } = {}
local disconnects: { () -> () } = {}
local currentState: PartyState?
local pendingSettings: { maxSize: number, difficulty: string, friendsOnly: boolean }?
local toastToken = 0
local panelToken = 0
local panelWanted = false

local panel: GuiObject?
local toast: GuiObject?
local toastLabel: TextLabel?
local toastBase = UDim2.new()
local sizeButtons: { [number]: TextButton } = {}
local difficultyButtons: { [string]: TextButton } = {}
local friendsToggle: GuiButton?
local friendsValue: TextLabel?
local roleLabel: TextLabel?
local membersLabel: TextLabel?
local memberList: GuiObject?
local memberTemplate: TextLabel?
local startButton: TextButton?
local waitingLabel: TextLabel?
local hudLeaveButton: GuiButton?

local function showToast(text: string)
	local holder = toast
	local label = toastLabel
	if not holder or not label then
		return
	end
	toastToken += 1
	local token = toastToken
	local border = LobbyUi.findStroke(holder)
	local bullet = holder:FindFirstChild("Bullet", true)
	local seconds = PARTY.ToastSeconds
	LobbyUi.fitScale(holder).Scale = LobbyUi.fit(TOAST_REFERENCE)
	label.Text = string.upper(text)
	holder.Position = toastBase - UDim2.fromOffset(0, PARTY.ToastSlide)
	LobbyUi.tween(holder, seconds, { Position = toastBase, BackgroundTransparency = TOAST_BACKGROUND })
	LobbyUi.tween(label, seconds, { TextTransparency = 0 })
	if border then
		LobbyUi.tween(border, seconds, { Transparency = TOAST_STROKE })
	end
	if bullet and bullet:IsA("GuiObject") then
		LobbyUi.tween(bullet, seconds, { BackgroundTransparency = 0 })
	end
	task.delay(PARTY.ToastHoldSeconds, function()
		if token ~= toastToken or not holder.Parent then
			return
		end
		local style = Enum.EasingStyle.Quad
		local direction = Enum.EasingDirection.In
		LobbyUi.tween(holder, seconds, { Position = toastBase - UDim2.fromOffset(0, PARTY.ToastSlide), BackgroundTransparency = 1 }, style, direction)
		LobbyUi.tween(label, seconds, { TextTransparency = 1 }, style, direction)
		if border then
			LobbyUi.tween(border, seconds, { Transparency = 1 }, style, direction)
		end
		if bullet and bullet:IsA("GuiObject") then
			LobbyUi.tween(bullet, seconds, { BackgroundTransparency = 1 }, style, direction)
		end
	end)
end

local function setSelected(button: TextButton?, selected: boolean)
	if not button then
		return
	end
	local selectedStroke = button:FindFirstChild("Selected")
	if selectedStroke and selectedStroke:IsA("UIStroke") then
		LobbyUi.tween(selectedStroke, UI.HoverSeconds, { Transparency = if selected then UI.SelectedStrokeTransparency else 1 })
	end
	LobbyUi.tween(button, UI.HoverSeconds, {
		BackgroundTransparency = if selected then 0 else 1,
		TextColor3 = if selected then UI.GlassColor else UI.TextColor,
	})
end

local function setEnabledLook(button: TextButton?, enabled: boolean)
	if not button then
		return
	end
	LobbyUi.tween(button, UI.HoverSeconds, { TextTransparency = if enabled then 0 else DISABLED_TEXT_TRANSPARENCY })
end

local function wire(button: GuiButton, onActivated: () -> (), options: LobbyUi.ButtonOptions?)
	for _, connection in LobbyUi.bindButton(button, onActivated, options) do
		table.insert(connections, connection)
	end
end

local function isHost(): boolean
	return currentState ~= nil and currentState.active and currentState.isHost
end

local function sendSettings()
	local state = currentState
	if not state or not pendingSettings then
		return
	end
	Blink.PartySetSettings.Fire({
		maxSize = pendingSettings.maxSize,
		difficulty = pendingSettings.difficulty :: any,
		friendsOnly = pendingSettings.friendsOnly,
	})
end

local function requireHost(): boolean
	if isHost() then
		return true
	end
	showToast("Only the party host can change settings")
	return false
end

local function renderMembers(state: PartyState)
	local list = memberList
	local template = memberTemplate
	if not list or not template then
		return
	end
	for _, existing in list:GetChildren() do
		if existing:GetAttribute(GENERATED_ATTRIBUTE) then
			existing:Destroy()
		end
	end
	local slots = math.max(state.maxSize, #state.members)
	for index = 1, slots do
		local name = state.members[index]
		local chip = template:Clone()
		chip.Name = "Member_" .. index
		chip.LayoutOrder = index
		chip.Visible = true
		chip:SetAttribute(GENERATED_ATTRIBUTE, true)
		local border = LobbyUi.findStroke(chip)
		if name then
			local host = index == 1
			chip.Text = string.upper(name)
			chip.TextColor3 = if host then UI.GlassColor else UI.TextColor
			chip.TextTransparency = 0
			chip.BackgroundColor3 = UI.TextColor
			chip.BackgroundTransparency = if host then 0 else 0.9
			if border then
				border.Transparency = if host then UI.SelectedStrokeTransparency else UI.StrokeTransparency
			end
		else
			chip.Text = PARTY.OpenSlotText
			chip.TextColor3 = UI.TextColor
			chip.TextTransparency = UI.TertiaryTransparency
			chip.BackgroundTransparency = 1
			if border then
				border.Transparency = OPEN_SLOT_STROKE
			end
		end
		chip.Parent = list
	end
end

local function applyState(state: PartyState)
	currentState = state
	pendingSettings = {
		maxSize = state.maxSize,
		difficulty = state.difficulty,
		friendsOnly = state.friendsOnly,
	}

	for index, button in sizeButtons do
		setSelected(button, state.active and index == state.maxSize)
		setEnabledLook(button, state.isHost)
	end
	for name, button in difficultyButtons do
		setSelected(button, state.active and name == state.difficulty)
		setEnabledLook(button, state.isHost)
	end
	if friendsToggle then
		LobbyUi.setSwitch(friendsToggle, state.active and state.friendsOnly)
	end
	if friendsValue then
		friendsValue.Text = if state.friendsOnly then "ON" else "OFF"
		friendsValue.TextTransparency = if state.friendsOnly then 0 else UI.TertiaryTransparency
	end
	if roleLabel then
		roleLabel.Text = if state.isHost then PARTY.HostText else PARTY.GuestText
	end
	if membersLabel then
		membersLabel.Text = PARTY.MembersFormat:format(#state.members, state.maxSize)
	end
	renderMembers(state)
	if startButton then
		startButton.Visible = state.isHost
	end
	if waitingLabel then
		waitingLabel.Visible = not state.isHost
	end
	if hudLeaveButton then
		hudLeaveButton.Visible = state.active and (state.countdown > 0 or panel == nil)
	end
end

local function setPanelVisible(visible: boolean)
	local frame = panel
	if not frame then
		return
	end
	panelWanted = visible
	panelToken += 1
	local token = panelToken
	local scale = LobbyUi.fitScale(frame)
	local fit = LobbyUi.fitOf(frame)
	if visible then
		local screenGui = frame:FindFirstAncestorOfClass("ScreenGui")
		if screenGui then
			screenGui.Enabled = true
		end
		if not frame.Visible then
			frame.Visible = true
			scale.Scale = fit * 0.94
		end
		LobbyUi.tween(scale, UI.PanelSeconds, { Scale = fit })
	elseif frame.Visible then
		local shrink = LobbyUi.tween(scale, UI.HoverSeconds, { Scale = fit * 0.94 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		shrink.Completed:Once(function()
			if panelToken == token and not panelWanted then
				frame.Visible = false
				scale.Scale = fit
			end
		end)
	end
end

local function refit()
	local frame = panel
	if frame and frame.Visible and panelWanted then
		panelToken += 1
		LobbyUi.fitScale(frame).Scale = LobbyUi.fitOf(frame)
	end
end

local function refreshPanel()
	local state = currentState
	setPanelVisible(state ~= nil and state.active and state.countdown == 0 and MenuButtonsController.getOpenPanel() == nil)
end

local function onPartyState(state: PartyState)
	local previous = currentState
	applyState(state)
	if state.active and not (previous and previous.active) then
		MenuButtonsController.close()
	end
	refreshPanel()
	local wasOpen = previous ~= nil and previous.active and previous.countdown > 0
	if state.active and state.countdown > 0 and not wasOpen then
		if state.isHost then
			showToast(("Party created - starting in %d seconds"):format(state.countdown))
		else
			showToast(("Joined the party - starting in %d seconds"):format(state.countdown))
		end
	end
end

local function hostOnly(): boolean
	return currentState ~= nil and currentState.isHost
end

local function bindToast(gui: ScreenGui)
	local holder = gui:FindFirstChild("Toast")
	if not holder or not holder:IsA("GuiObject") then
		return
	end
	local label = if holder:IsA("TextLabel") then holder else holder:FindFirstChild("Label")
	if not label or not label:IsA("TextLabel") then
		return
	end
	toast = holder
	toastLabel = label
	toastBase = holder.Position
end

local function bindGui(gui: ScreenGui)
	gui.Enabled = true
	local found = gui:WaitForChild("Panel", 10)
	bindToast(gui)
	if not found or not found:IsA("GuiObject") then
		warn("PartyController: PartyGui.Panel missing")
		return
	end
	panel = found

	local sizeRow = found:FindFirstChild("SizeRow")
	for index = Config.Party.MinSize, Config.Party.MaxSize do
		local button = sizeRow and sizeRow:FindFirstChild("Size_" .. index)
		if button and button:IsA("TextButton") then
			sizeButtons[index] = button
			wire(button, function()
				if not requireHost() or not pendingSettings then
					return
				end
				pendingSettings.maxSize = index
				sendSettings()
			end, { stroke = LobbyUi.findStroke(button, "Stroke") })
		end
	end

	local difficultyRow = found:FindFirstChild("DifficultyRow")
	for _, name in DIFFICULTIES do
		local button = difficultyRow and difficultyRow:FindFirstChild(name)
		if button and button:IsA("TextButton") then
			difficultyButtons[name] = button
			wire(button, function()
				if not requireHost() or not pendingSettings then
					return
				end
				pendingSettings.difficulty = name
				sendSettings()
			end, { stroke = LobbyUi.findStroke(button, "Stroke") })
		end
	end

	local friendsRow = found:FindFirstChild("FriendsRow")
	local toggle = friendsRow and friendsRow:FindFirstChild("FriendsToggle")
	if toggle and toggle:IsA("GuiButton") then
		friendsToggle = toggle
		wire(toggle, function()
			if not requireHost() or not pendingSettings then
				return
			end
			pendingSettings.friendsOnly = not pendingSettings.friendsOnly
			sendSettings()
		end, { scale = false })
	end
	local value = friendsRow and friendsRow:FindFirstChild("Value")
	friendsValue = if value and value:IsA("TextLabel") then value else nil

	local role = found:FindFirstChild("Role")
	roleLabel = if role and role:IsA("TextLabel") then role else nil
	local members = found:FindFirstChild("MembersLabel")
	membersLabel = if members and members:IsA("TextLabel") then members else nil
	local list = found:FindFirstChild("MemberList")
	if list and list:IsA("GuiObject") then
		memberList = list
		local template = list:FindFirstChild("Template")
		memberTemplate = if template and template:IsA("TextLabel") then template else nil
	end
	local waiting = found:FindFirstChild("Waiting")
	waitingLabel = if waiting and waiting:IsA("TextLabel") then waiting else nil

	local start = found:FindFirstChild("StartButton")
	if start and start:IsA("TextButton") then
		startButton = start
		wire(start, function()
			if not requireHost() then
				return
			end
			Blink.PartyStart.Fire()
		end, { enabled = hostOnly })
	end

	local leave = found:FindFirstChild("LeaveButton")
	if leave and leave:IsA("TextButton") then
		wire(leave, function()
			Blink.PartyLeave.Fire()
		end)
	end

	local exit = found:FindFirstChild("ExitButton")
	if exit and exit:IsA("GuiButton") then
		wire(exit, function()
			Blink.PartyLeave.Fire()
		end)
	end
end

local function bindHudLeaveButton(playerGui: PlayerGui)
	local hud = playerGui:FindFirstChild(HUD_GUI_NAME)
	local button = hud and hud:FindFirstChild(HUD_LEAVE_BUTTON_NAME)
	if not button or not button:IsA("GuiButton") or button == hudLeaveButton then
		return
	end
	hudLeaveButton = button
	button.Visible = currentState ~= nil and currentState.active and (currentState.countdown > 0 or panel == nil)
	wire(button, function()
		Blink.PartyLeave.Fire()
	end)
end

function PartyController.start()
	if isStarted then
		return
	end
	isStarted = true

	table.insert(disconnects, Blink.PartyState.On(onPartyState))
	table.insert(disconnects, Blink.PartyMessage.On(showToast))
	table.insert(disconnects, LobbyUi.onViewportChanged(refit))
	table.insert(disconnects, MenuButtonsController.onPanelChanged(refreshPanel))

	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local gui = playerGui:FindFirstChild(GUI_NAME)
		while not gui and isStarted do
			gui = playerGui:WaitForChild(GUI_NAME, 30)
		end
		if not gui or not gui:IsA("ScreenGui") then
			return
		end
		bindGui(gui)
		bindHudLeaveButton(playerGui)
		table.insert(connections, playerGui.ChildAdded:Connect(function(child)
			if child.Name == HUD_GUI_NAME then
				task.defer(bindHudLeaveButton, playerGui)
			end
		end))
	end)
end

function PartyController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, disconnect in disconnects do
		disconnect()
	end
	table.clear(disconnects)
	table.clear(sizeButtons)
	table.clear(difficultyButtons)
	currentState = nil
	pendingSettings = nil
	hudLeaveButton = nil
end

return PartyController
