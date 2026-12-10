local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Modules"):WaitForChild("Config"))
local SettingsSchema = require(Shared:WaitForChild("Modules"):WaitForChild("SettingsSchema"))
local Modules = script.Parent.Parent:WaitForChild("Modules")
local LobbyUi = require(Modules:WaitForChild("LobbyUi"))
local PlayerSettings = require(Modules:WaitForChild("PlayerSettings"))
local PlayerDataController = require(script.Parent:WaitForChild("PlayerDataController"))

local MenuPanelsController = {}

local UI = Config.Lobby.Ui
local GENERATED_ATTRIBUTE = "Generated"
local CARD_STROKE = 0.86
local CARD_HOVER_STROKE = 0.55
local LOCKED_STROKE = 0.92

type IndexEntry = {
	key: string?,
	name: string,
	rarity: string?,
	statLabel: string?,
	statValue: string?,
	statColor: Color3?,
	description: string,
	image: string?,
	order: number,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local disconnects: { () -> () } = {}
local earnedBadges: { [number]: boolean } = {}
local indexPanel: GuiObject? = nil
local shopPanel: GuiObject? = nil

local function child(parent: Instance?, name: string, className: string): any
	local found = if parent then parent:FindFirstChild(name) else nil
	return if found and found:IsA(className) then found else nil
end

local function clone(templates: Instance?, name: string, parent: Instance, order: number): GuiObject?
	local template = child(templates, name, "GuiObject")
	if not template then
		return nil
	end
	local created = template:Clone()
	created.LayoutOrder = order
	created.Visible = true
	created:SetAttribute(GENERATED_ATTRIBUTE, true)
	created.Parent = parent
	return created
end

local function clearGenerated(parent: Instance)
	for _, existing in parent:GetChildren() do
		if existing:GetAttribute(GENERATED_ATTRIBUTE) then
			existing:Destroy()
		end
	end
end

local function setText(parent: Instance?, name: string, value: string)
	local label = child(parent, name, "TextLabel")
	if label then
		label.Text = value
	end
end

local function setImage(card: Instance?, holderName: string, image: string?, fallbackName: string?)
	local holder = child(card, holderName, "GuiObject")
	local picture = child(holder, "Image", "ImageLabel")
	local shown = image ~= nil and image ~= ""
	if picture then
		picture.Image = if shown then image :: string else ""
		picture.Visible = shown
	end
	if fallbackName then
		local fallback = child(holder, fallbackName, "GuiObject")
		if fallback then
			fallback.Visible = not shown
		end
	end
end

local function hex(color: Color3): string
	return string.format("#%02x%02x%02x", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

local function hoverCard(card: GuiObject, rest: number)
	local border = LobbyUi.findStroke(card)
	if not border then
		return
	end
	border.Transparency = rest
	table.insert(connections, card.MouseEnter:Connect(function()
		LobbyUi.tween(border, UI.HoverSeconds, { Transparency = math.min(CARD_HOVER_STROKE, rest) })
	end))
	table.insert(connections, card.MouseLeave:Connect(function()
		LobbyUi.tween(border, UI.HoverSeconds, { Transparency = rest })
	end))
end

local function buildSlider(row: GuiObject, key: string, definition: SettingsSchema.Definition, content: ScrollingFrame)
	setText(row, "Label", string.upper(definition.Label))
	setText(row, "Hint", definition.Hint or "")
	local value = child(row, "Value", "TextLabel")
	local track = child(row, "Track", "GuiObject")
	local fill = child(track, "Fill", "GuiObject")
	local knob = child(track, "Knob", "GuiObject")
	local hit = child(row, "Hit", "GuiButton")
	if not track or not fill or not knob or not hit then
		return
	end
	local knobSize = knob.Size
	table.insert(disconnects, PlayerSettings.observe(key, function(current)
		local fraction = SettingsSchema.fraction(key, current)
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		if value then
			value.Text = SettingsSchema.format(key, current)
		end
	end))
	local dragInput: InputObject? = nil
	local dragging = false
	local function setFromX(x: number)
		local fraction = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
		PlayerSettings.set(key, SettingsSchema.fromFraction(key, fraction))
	end
	local function stop()
		if not dragging then
			return
		end
		dragging = false
		dragInput = nil
		content.ScrollingEnabled = true
		LobbyUi.tween(knob, UI.HoverSeconds, { Size = knobSize })
		LobbyUi.playSound(LobbyUi.ClickSound)
	end
	table.insert(connections, hit.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and not touch then
			return
		end
		dragging = true
		dragInput = if touch then input else nil
		content.ScrollingEnabled = false
		LobbyUi.tween(knob, UI.PressSeconds, { Size = UDim2.fromOffset(knobSize.X.Offset + 4, knobSize.Y.Offset + 4) })
		setFromX(input.Position.X)
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input == dragInput or (not dragInput and input.UserInputType == Enum.UserInputType.MouseMovement) then
			setFromX(input.Position.X)
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input == dragInput or (not dragInput and input.UserInputType == Enum.UserInputType.MouseButton1) then
			stop()
		end
	end))
	table.insert(connections, hit.MouseEnter:Connect(function()
		LobbyUi.tween(track, UI.HoverSeconds, { BackgroundTransparency = 0.7 })
	end))
	table.insert(connections, hit.MouseLeave:Connect(function()
		LobbyUi.tween(track, UI.HoverSeconds, { BackgroundTransparency = 0.82 })
	end))
end

local function buildToggle(row: GuiObject, key: string, definition: SettingsSchema.Definition)
	setText(row, "Label", string.upper(definition.Label))
	setText(row, "Hint", definition.Hint or "")
	local value = child(row, "Value", "TextLabel")
	local switch = child(row, "Switch", "GuiButton")
	if not switch then
		return
	end
	local first = true
	table.insert(disconnects, PlayerSettings.observe(key, function(current)
		local on = current >= 0.5
		LobbyUi.setSwitch(switch, on, if first then 0 else nil)
		first = false
		if value then
			value.Text = SettingsSchema.format(key, current)
			value.TextTransparency = if on then 0 else UI.TertiaryTransparency
		end
	end))
	for _, connection in LobbyUi.bindButton(switch, function()
		PlayerSettings.set(key, if PlayerSettings.isOn(key) then 0 else 1)
	end, { scale = false }) do
		table.insert(connections, connection)
	end
end

local function bindSettings(panel: GuiObject)
	local content = child(panel, "Content", "ScrollingFrame")
	local templates = child(panel, "Templates", "GuiObject")
	if not content or not templates then
		warn("MenuPanelsController: SettingsFrame is missing Content or Templates")
		return
	end
	clearGenerated(content)
	local order = 0
	for _, section in SettingsSchema.sections() do
		order += 1
		local header = clone(templates, "Section", content, order)
		setText(header, "Label", string.upper(section.Title))
		for _, key in section.Keys do
			local definition = SettingsSchema.definition(key)
			if not definition then
				continue
			end
			order += 1
			if definition.Kind == "Toggle" then
				local row = clone(templates, "Toggle", content, order)
				if row then
					row.Name = key
					buildToggle(row, key, definition)
				end
			else
				local row = clone(templates, "Slider", content, order)
				if row then
					row.Name = key
					buildSlider(row, key, definition, content)
				end
			end
		end
	end
	local reset = clone(templates, "Reset", content, order + 1)
	local resetButton = child(reset, "ResetButton", "GuiButton")
	if resetButton then
		for _, connection in LobbyUi.bindButton(resetButton, PlayerSettings.reset) do
			table.insert(connections, connection)
		end
	end
end

local function isDiscovered(key: string): boolean
	if Config.Index.RevealAllInStudio and RunService:IsStudio() then
		return true
	end
	local data = PlayerDataController.getData()
	local discovered = if data then data.Discovered else nil
	return type(discovered) == "table" and discovered[key] == true
end

local function deathRateText(rate: any): string?
	if type(rate) == "table" and type(rate[1]) == "number" and type(rate[2]) == "number" then
		return ("%d-%d%%"):format(rate[1], rate[2])
	elseif type(rate) == "number" then
		return ("%d%%"):format(rate)
	end
	return nil
end

local function levelEntries(): ({ IndexEntry }, number)
	local settings = Config.Index
	local entries: { IndexEntry } = {}
	local found = 0
	for key, level in Config.Maps.Levels :: { [string]: any } do
		local meta = (settings.Levels :: any)[key] or {}
		local discovered = isDiscovered(settings.LevelPrefix .. key)
		if discovered then
			found += 1
		end
		table.insert(entries, {
			key = if discovered then key else nil,
			name = level.DisplayName or key,
			rarity = level.Rarity or Config.Maps.DefaultRarity,
			statLabel = settings.DeathRateLabel,
			statValue = deathRateText(level.DeathRate),
			statColor = UI.DangerColor,
			description = meta.Description or "",
			image = meta.Image,
			order = meta.Order or 100,
		})
	end
	return entries, found
end

local function entityEntries(): ({ IndexEntry }, number)
	local settings = Config.Index
	local entries: { IndexEntry } = {}
	local found = 0
	for key in Config.Monsters.Types :: { [string]: any } do
		local meta = (settings.Entities :: any)[key] or {}
		local discovered = isDiscovered(settings.EntityPrefix .. key)
		if discovered then
			found += 1
		end
		local home = if type(meta.Level) == "string" then (Config.Maps.Levels :: any)[meta.Level] else nil
		local homeKnown = home ~= nil and isDiscovered(settings.LevelPrefix .. meta.Level)
		table.insert(entries, {
			key = if discovered then key else nil,
			name = meta.DisplayName or key,
			rarity = meta.Rarity,
			statLabel = if home then settings.HomeLabel else nil,
			statValue = if home then (if homeKnown then string.upper(home.DisplayName or meta.Level) else settings.LockedName) else nil,
			statColor = UI.TextColor,
			description = meta.Description or "",
			image = meta.Image,
			order = meta.Order or 100,
		})
	end
	return entries, found
end

local function fillIndexCard(card: GuiObject, entry: IndexEntry?, kind: string, number: number)
	local settings = Config.Index
	local unlocked = entry ~= nil and entry.key ~= nil
	local label = child(card, "Name", "TextLabel")
	if label then
		label.Text = if unlocked and entry then string.upper(entry.name) else settings.LockedName
		label.TextTransparency = if unlocked then 0 else UI.TertiaryTransparency
	end
	setText(card, "Kind", ("%s %02d"):format(string.upper(kind), number))
	local thumb = child(card, "Thumb", "GuiObject")
	setText(thumb, "Number", if unlocked then ("%02d"):format(number) else "?")
	setImage(card, "Thumb", if unlocked and entry then entry.image else nil, nil)
	local description = child(card, "Description", "TextLabel")
	if description then
		description.Text = if unlocked and entry then entry.description else settings.LockedDescription
	end
	local lock = child(card, "Lock", "GuiObject")
	if lock then
		lock.Visible = not unlocked
	end
	local chips = child(card, "Chips", "GuiObject")
	local rarity = child(chips, "Rarity", "TextLabel")
	local rarityName = if entry then entry.rarity else nil
	local rarityInfo = if rarityName then (Config.Maps.Rarities :: any)[rarityName] else nil
	if rarity then
		rarity.Visible = rarityInfo ~= nil
		if rarityInfo and rarityName then
			local color: Color3 = rarityInfo.Color
			rarity.Text = string.upper(rarityName)
			rarity.TextColor3 = color
			rarity.BackgroundColor3 = color
			rarity.BackgroundTransparency = 0.86
			local border = LobbyUi.findStroke(rarity)
			if border then
				border.Color = color
				border.Transparency = 0.45
			end
		end
	end
	local stat = child(chips, "Stat", "TextLabel")
	if stat then
		local shown = unlocked and entry ~= nil and entry.statLabel ~= nil and entry.statValue ~= nil
		stat.Visible = shown
		if shown and entry then
			stat.RichText = true
			stat.Text = ('<font transparency="0.45">%s</font>  <font color="%s">%s</font>'):format(
				entry.statLabel :: string,
				hex(entry.statColor or UI.TextColor),
				entry.statValue :: string
			)
		end
	end
	hoverCard(card, if unlocked then CARD_STROKE else LOCKED_STROKE)
end

local function renderIndexSection(
	content: Instance,
	templates: Instance,
	title: string,
	kind: string,
	entries: { IndexEntry },
	teasers: number,
	order: number
): number
	table.sort(entries, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.name < b.name
	end)
	local header = clone(templates, "Section", content, order)
	setText(header, "Label", string.upper(title))
	local grid = clone(templates, "Grid", content, order + 1)
	if not grid then
		return 0
	end
	local count = 0
	for _, entry in entries do
		count += 1
		local card = clone(templates, "Card", grid, count)
		if card then
			fillIndexCard(card, entry, kind, count)
		end
	end
	for _ = 1, teasers do
		count += 1
		local card = clone(templates, "Card", grid, count)
		if card then
			fillIndexCard(card, nil, kind, count)
		end
	end
	return count
end

local function renderIndex()
	local panel = indexPanel
	local content = child(panel, "Content", "ScrollingFrame")
	local templates = child(panel, "Templates", "GuiObject")
	if not panel or not content or not templates then
		return
	end
	local settings = Config.Index
	clearGenerated(content)
	local levels, levelsFound = levelEntries()
	local entities, entitiesFound = entityEntries()
	local total = renderIndexSection(content, templates, settings.LevelsTitle, settings.LevelKind, levels, settings.Teasers.Levels, 1)
	total += renderIndexSection(content, templates, settings.EntitiesTitle, settings.EntityKind, entities, settings.Teasers.Entities, 3)
	setText(panel, "Status", settings.StatusFormat:format(levelsFound + entitiesFound, total))
end

local function renderBalance()
	local panel = shopPanel
	if not panel then
		return
	end
	local data = PlayerDataController.getData()
	local coins = if data and type(data.Coins) == "number" then data.Coins else 0
	setText(panel, "Status", Config.Shop.BalanceFormat:format(coins))
end

local function bindShop(panel: GuiObject)
	local content = child(panel, "Content", "ScrollingFrame")
	local templates = child(panel, "Templates", "GuiObject")
	if not content or not templates then
		warn("MenuPanelsController: ShopFrame is missing Content or Templates")
		return
	end
	local settings = Config.Shop
	shopPanel = panel
	clearGenerated(content)
	for index, item in settings.Items do
		local card = clone(templates, "Card", content, index)
		if not card then
			continue
		end
		card.Name = item.Key
		local priced = item.Price > 0
		setText(card, "Name", string.upper(item.Name))
		setText(card, "Description", item.Description)
		setText(child(card, "Price", "GuiObject"), "Amount", if priced then settings.PriceFormat:format(item.Price) else settings.NoPriceText)
		setImage(card, "Thumb", item.Image, "Gem")
		local thumb = child(card, "Thumb", "GuiObject")
		local tag = child(thumb, "Tag", "TextLabel")
		if tag then
			tag.Text = settings.TemplateTag
			tag.Visible = not priced
		end
		local buy = child(card, "Buy", "TextButton")
		if buy then
			buy.Text = settings.UnavailableText
			buy.Active = false
		end
		hoverCard(card, CARD_STROKE)
	end
	renderBalance()
end

local function renderBadgeState(card: GuiObject, badgeId: number)
	local settings = Config.Badges
	local state = child(card, "State", "TextLabel")
	local icon = child(card, "Icon", "GuiObject")
	local medal = child(icon, "Medal", "ImageLabel")
	local earned = earnedBadges[badgeId] == true
	if state then
		state.Text = if badgeId <= 0 then settings.TemplateText elseif earned then settings.EarnedText else settings.LockedText
		state.TextColor3 = if earned then UI.SuccessColor else UI.TextColor
		state.TextTransparency = if earned then 0 else 0.4
		local border = LobbyUi.findStroke(state)
		if border then
			border.Color = if earned then UI.SuccessColor else UI.TextColor
			border.Transparency = if earned then 0.35 else UI.StrokeTransparency
		end
	end
	if medal then
		medal.ImageTransparency = if earned then 0 else 0.55
	end
	local label = child(card, "Name", "TextLabel")
	if label then
		label.TextTransparency = if earned or badgeId <= 0 then 0 else UI.SecondaryTransparency
	end
end

local function bindBadges(panel: GuiObject)
	local content = child(panel, "Content", "ScrollingFrame")
	local templates = child(panel, "Templates", "GuiObject")
	if not content or not templates then
		warn("MenuPanelsController: BadgesFrame is missing Content or Templates")
		return
	end
	local settings = Config.Badges
	clearGenerated(content)
	local cards: { [number]: { GuiObject } } = {}
	local function renderStatus()
		local earned = 0
		for _, badge in settings.List do
			if earnedBadges[badge.BadgeId] then
				earned += 1
			end
		end
		setText(panel, "Status", settings.StatusFormat:format(earned, #settings.List))
	end
	for index, badge in settings.List do
		local card = clone(templates, "Card", content, index)
		if not card then
			continue
		end
		card.Name = badge.Key
		setText(card, "Name", string.upper(badge.Name))
		setText(card, "Description", badge.Description)
		setImage(card, "Icon", badge.Image, "Medal")
		renderBadgeState(card, badge.BadgeId)
		hoverCard(card, CARD_STROKE)
		if badge.BadgeId > 0 then
			local list = cards[badge.BadgeId] or {}
			table.insert(list, card)
			cards[badge.BadgeId] = list
		end
	end
	renderStatus()
	local userId = Players.LocalPlayer.UserId
	for badgeId, list in cards do
		task.spawn(function()
			local ok, has = pcall(function()
				return BadgeService:UserHasBadgeAsync(userId, badgeId)
			end)
			if ok and has and isStarted then
				earnedBadges[badgeId] = true
				for _, card in list do
					if card.Parent then
						renderBadgeState(card, badgeId)
					end
				end
				renderStatus()
			end
		end)
	end
end

local function bindPanels(gui: ScreenGui)
	local builders: { [string]: (GuiObject) -> () } = {
		SettingsFrame = bindSettings,
		IndexFrame = function(panel)
			indexPanel = panel
			renderIndex()
		end,
		ShopFrame = bindShop,
		BadgesFrame = bindBadges,
	}
	for name, build in builders do
		local panel = child(gui, name, "GuiObject")
		if panel then
			build(panel)
			LobbyUi.fitScale(panel).Scale = LobbyUi.fitOf(panel)
		else
			warn("MenuPanelsController: " .. name .. " not found")
		end
	end
end

function MenuPanelsController.start()
	if isStarted then
		return
	end
	isStarted = true
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local gui = playerGui:FindFirstChild(Config.Lobby.Menu.GuiName)
		while not gui and isStarted do
			gui = playerGui:WaitForChild(Config.Lobby.Menu.GuiName, 30)
		end
		if not isStarted or not gui or not gui:IsA("ScreenGui") then
			return
		end
		bindPanels(gui)
		PlayerDataController.onReplicaReady(function(replica)
			if not isStarted then
				return
			end
			renderIndex()
			renderBalance()
			local changed = replica:OnChange(function(_action, path)
				if path[1] == "Discovered" then
					renderIndex()
				elseif path[1] == "Coins" then
					renderBalance()
				end
			end)
			table.insert(disconnects, function()
				changed:Disconnect()
			end)
		end)
	end)
end

function MenuPanelsController.stop()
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
	indexPanel = nil
	shopPanel = nil
end

return MenuPanelsController
