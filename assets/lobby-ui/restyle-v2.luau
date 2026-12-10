local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local BUILD_VERSION = 2
local FONT = "rbxasset://fonts/families/Oswald.json"
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)
local PANEL = Color3.fromRGB(16, 16, 18)
local TILE = Color3.fromRGB(40, 40, 44)
local TRACK = Color3.fromRGB(70, 70, 76)
local WELL = Color3.fromRGB(24, 24, 27)
local DANGER = Color3.fromRGB(226, 64, 58)
local MEDAL = "rbxassetid://16170504068"
local MENU_SIZE = Vector2.new(1100, 720)
local PARTY_SIZE = Vector2.new(760, 656)
local SOFT = 0.4
local PORTAL_FOLDER = "Portal"
local TELEPORT_NAME = "TELEPORT"
local BILLBOARD_NAME = "billboardGui"
local MAX_PARTY = 5
local SIDE_BUTTON_SIZE = UDim2.fromScale(0.273, 0.0897)
local SIDE_BUTTON_X = 0.1185
local SIDE_BUTTON_ROWS = { SideButtons_1 = 0.435, SideButtons_2 = 0.585 }

local PANELS = {
	{ Name = "ShopFrame", Title = "SHOP", Status = "0 COINS", Build = "Shop" },
	{ Name = "IndexFrame", Title = "INDEX", Status = "0 / 0 DISCOVERED", Build = "Index" },
	{ Name = "BadgesFrame", Title = "BADGES", Status = "0 / 0 EARNED", Build = "Badges" },
	{ Name = "SettingsFrame", Title = "SETTINGS", Status = "", Build = "Settings" },
}

local function font(weight: Enum.FontWeight): Font
	return Font.new(FONT, weight)
end

local function apply(instance: Instance, properties: { [string]: any }?)
	if not properties then
		return
	end
	local parent = properties.Parent
	for key, value in properties do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if parent then
		instance.Parent = parent
	end
end

local function make(className: string, properties: { [string]: any }, children: { Instance }?): Instance
	local instance = Instance.new(className)
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	apply(instance, properties)
	return instance
end

local function corner(pixels: number): UICorner
	return make("UICorner", { Name = "Corner", CornerRadius = UDim.new(0, pixels) }) :: UICorner
end

local function round(): UICorner
	return make("UICorner", { Name = "Corner", CornerRadius = UDim.new(1, 0) }) :: UICorner
end

local function outline(thickness: number, transparency: number?): UIStroke
	return make("UIStroke", {
		Name = "Outline",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = BLACK,
		LineJoinMode = Enum.LineJoinMode.Round,
		Thickness = thickness,
		Transparency = transparency or 0,
	}) :: UIStroke
end

local function padding(horizontal: number, vertical: number?): UIPadding
	return make("UIPadding", {
		Name = "Padding",
		PaddingLeft = UDim.new(0, horizontal),
		PaddingRight = UDim.new(0, horizontal),
		PaddingTop = UDim.new(0, vertical or 0),
		PaddingBottom = UDim.new(0, vertical or 0),
	}) :: UIPadding
end

local function text(name: string, properties: { [string]: any }?, children: { Instance }?): TextLabel
	local label = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = font(Enum.FontWeight.SemiBold),
		TextColor3 = WHITE,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	}, children) :: TextLabel
	apply(label, properties)
	return label
end

local function frame(name: string, properties: { [string]: any }?, children: { Instance }?): Frame
	local created = make("Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0 }, children) :: Frame
	apply(created, properties)
	return created
end

local function tile(name: string, properties: { [string]: any }?, children: { Instance }?): Frame
	local created = frame(name, { BackgroundColor3 = TILE, BackgroundTransparency = 0 }, children)
	corner(12).Parent = created
	apply(created, properties)
	return created
end

local function button(name: string, properties: { [string]: any }?, children: { Instance }?): TextButton
	local created = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutoButtonColor = false,
		BackgroundColor3 = TILE,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		FontFace = font(Enum.FontWeight.Bold),
		TextColor3 = WHITE,
		TextSize = 28,
		Text = "",
	}, children) :: TextButton
	corner(10).Parent = created
	apply(created, properties)
	return created
end

local function image(name: string, properties: { [string]: any }?): ImageLabel
	local created = make("ImageLabel", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Fit,
		ImageColor3 = WHITE,
	}) :: ImageLabel
	apply(created, properties)
	return created
end

local function switch(name: string, properties: { [string]: any }?): TextButton
	local created = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(96, 48),
		AutoButtonColor = false,
		BackgroundColor3 = TRACK,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Text = "",
	}, {
		round(),
		frame("Knob", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 6, 0.5, 0),
			Size = UDim2.fromOffset(36, 36),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0,
		}, { round() }),
	}) :: TextButton
	apply(created, properties)
	return created
end

local function listLayout(gap: number, direction: Enum.FillDirection?): UIListLayout
	return make("UIListLayout", {
		Name = "Layout",
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if direction == Enum.FillDirection.Horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
	}) :: UIListLayout
end

local function gridLayout(cell: UDim2, gap: number): UIGridLayout
	return make("UIGridLayout", {
		Name = "Layout",
		CellSize = cell,
		CellPadding = UDim2.fromOffset(gap, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Horizontal,
	}) :: UIGridLayout
end

local function settingRow(name: string): Frame
	return frame(name, { Size = UDim2.new(1, -12, 0, 88) }, {
		text("Label", {
			Size = UDim2.new(0, 400, 1, 0),
			TextSize = 30,
			Text = "SETTING",
		}),
	})
end

local function sliderTemplate(): Frame
	local row = settingRow("Slider")
	text("Value", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(120, 44),
		FontFace = font(Enum.FontWeight.Bold),
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "100%",
		Parent = row,
	})
	frame("Track", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -150, 0.5, 0),
		Size = UDim2.fromOffset(440, 14),
		BackgroundColor3 = TRACK,
		BackgroundTransparency = 0,
		Parent = row,
	}, {
		round(),
		frame("Fill", { Size = UDim2.fromScale(0.6, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0 }, { round() }),
		frame("Knob", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.6, 0.5),
			Size = UDim2.fromOffset(34, 34),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0,
			ZIndex = 2,
		}, {
			round(),
			make("UIStroke", { Name = "Ring", Color = PANEL, Thickness = 4 }),
		}),
	})
	make("TextButton", {
		Name = "Hit",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -132, 0.5, 0),
		Size = UDim2.fromOffset(476, 68),
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 3,
		Parent = row,
	})
	return row
end

local function toggleTemplate(): Frame
	local row = settingRow("Toggle")
	switch("Switch", { Parent = row })
	return row
end

local function resetTemplate(): Frame
	return frame("Reset", { Size = UDim2.new(1, -12, 0, 72) }, {
		button("ResetButton", {
			Position = UDim2.new(1, -120, 0.5, 4),
			Size = UDim2.fromOffset(240, 60),
			TextSize = 26,
			Text = "RESET",
		}),
	})
end

local function sectionTemplate(): Frame
	return frame("Section", { Size = UDim2.new(1, -12, 0, 48) }, {
		text("Label", {
			Size = UDim2.fromScale(1, 1),
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 30,
			TextTransparency = SOFT,
			Text = "SECTION",
		}),
	})
end

local function indexCard(): Frame
	return tile("Card", { Size = UDim2.new(1, 0, 0, 176) }, {
		text("Name", {
			Position = UDim2.fromOffset(28, 18),
			Size = UDim2.new(1, -56, 0, 48),
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 38,
			Text = "ENTRY NAME",
		}),
		frame("Meta", { Position = UDim2.fromOffset(28, 70), Size = UDim2.new(1, -56, 0, 32) }, {
			listLayout(18, Enum.FillDirection.Horizontal),
			text("Rarity", {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.new(0, 0, 1, 0),
				LayoutOrder = 1,
				FontFace = font(Enum.FontWeight.Bold),
				TextSize = 24,
				TextTruncate = Enum.TextTruncate.None,
				Text = "RARITY",
			}),
			text("Stat", {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.new(0, 0, 1, 0),
				LayoutOrder = 2,
				FontFace = font(Enum.FontWeight.Bold),
				RichText = true,
				TextSize = 24,
				TextTruncate = Enum.TextTruncate.None,
				Text = "DEATH RATE 80-85%",
			}),
		}),
		text("Description", {
			Position = UDim2.fromOffset(28, 108),
			Size = UDim2.new(1, -56, 0, 56),
			FontFace = font(Enum.FontWeight.Medium),
			TextSize = 22,
			TextTransparency = SOFT,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = "A short description of this entry.",
		}),
		image("Image", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -20, 0.5, 0),
			Size = UDim2.fromOffset(136, 136),
			ScaleType = Enum.ScaleType.Crop,
			Visible = false,
		}),
	})
end

local function shopCard(): Frame
	return tile("Card", { Size = UDim2.fromOffset(326, 264) }, {
		frame("Thumb", {
			Position = UDim2.fromOffset(16, 16),
			Size = UDim2.new(1, -32, 0, 132),
			BackgroundColor3 = WELL,
			BackgroundTransparency = 0,
			ClipsDescendants = true,
		}, {
			corner(8),
			image("Image", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Visible = false }),
		}),
		text("Name", {
			Position = UDim2.fromOffset(20, 154),
			Size = UDim2.new(1, -40, 0, 40),
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 28,
			Text = "ITEM NAME",
		}),
		button("Buy", {
			Position = UDim2.new(0.5, 0, 1, -40),
			Size = UDim2.new(1, -32, 0, 48),
			BackgroundColor3 = TRACK,
			TextSize = 22,
			TextTransparency = SOFT,
			Text = "COMING SOON",
		}),
	})
end

local function badgeCard(): Frame
	return tile("Card", { Size = UDim2.fromOffset(498, 128) }, {
		frame("Icon", {
			Position = UDim2.fromOffset(16, 16),
			Size = UDim2.fromOffset(96, 96),
			BackgroundColor3 = WELL,
			BackgroundTransparency = 0,
			ClipsDescendants = true,
		}, {
			corner(10),
			image("Medal", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(64, 64),
				Image = MEDAL,
				ImageTransparency = 0.6,
			}),
			image("Image", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Visible = false, ZIndex = 2 }),
		}),
		text("Name", {
			Position = UDim2.fromOffset(132, 18),
			Size = UDim2.new(1, -280, 0, 40),
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 30,
			Text = "BADGE NAME",
		}),
		text("Description", {
			Position = UDim2.fromOffset(132, 60),
			Size = UDim2.new(1, -152, 0, 54),
			FontFace = font(Enum.FontWeight.Medium),
			TextSize = 22,
			TextTransparency = SOFT,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = "How this badge is earned.",
		}),
		text("State", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, 22),
			Size = UDim2.fromOffset(120, 32),
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 22,
			TextTransparency = SOFT,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "LOCKED",
		}),
	})
end

local CONTENT_BUILDERS: { [string]: (content: ScrollingFrame, templates: Frame) -> () } = {}

function CONTENT_BUILDERS.Settings(content, templates)
	listLayout(6).Parent = content
	sliderTemplate().Parent = templates
	toggleTemplate().Parent = templates
	resetTemplate().Parent = templates
end

function CONTENT_BUILDERS.Index(content, templates)
	listLayout(6).Parent = content
	sectionTemplate().Parent = templates
	frame("Grid", { Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, {
		gridLayout(UDim2.new(0.5, -8, 0, 176), 16),
	}).Parent = templates
	indexCard().Parent = templates
end

function CONTENT_BUILDERS.Shop(content, templates)
	gridLayout(UDim2.new(1 / 3, -15, 0, 264), 16).Parent = content
	shopCard().Parent = templates
end

function CONTENT_BUILDERS.Badges(content, templates)
	gridLayout(UDim2.new(0.5, -14, 0, 128), 16).Parent = content
	badgeCard().Parent = templates
end

local function styleShell(panel: GuiObject, size: Vector2)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(size.X, size.Y)
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = 0.04
	panel.BorderSizePixel = 0
	panel.ClipsDescendants = false
	panel.Visible = false
	panel.Active = true
	panel:SetAttribute("LobbyUiVersion", BUILD_VERSION)
	corner(16).Parent = panel
	make("UIStroke", { Name = "Stroke", Color = WHITE, Thickness = 3, Parent = panel })
	make("UIScale", { Name = "Fit", Scale = 1, Parent = panel })
end

local function title(parent: Instance, label: string)
	text("Title", {
		Position = UDim2.fromOffset(44, 26),
		Size = UDim2.fromOffset(460, 68),
		FontFace = font(Enum.FontWeight.Bold),
		TextSize = 52,
		Text = label,
		Parent = parent,
	})
end

local function buildMenuPanel(gui: ScreenGui, spec)
	local panel = gui:FindFirstChild(spec.Name)
	if not panel or not panel:IsA("Frame") then
		panel = frame(spec.Name)
		panel.Parent = gui
	end
	panel:ClearAllChildren()
	panel.ZIndex = 5
	styleShell(panel, MENU_SIZE)
	title(panel, spec.Title)
	text("Status", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -124, 0, 40),
		Size = UDim2.fromOffset(440, 40),
		TextSize = 26,
		TextTransparency = SOFT,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = spec.Status,
		Parent = panel,
	})
	button("ExitButton", {
		Position = UDim2.new(1, -70, 0, 60),
		Size = UDim2.fromOffset(60, 60),
		TextSize = 34,
		Text = "X",
		Parent = panel,
	})
	local content = make("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(44, 124),
		Size = UDim2.new(1, -76, 1, -160),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = WHITE,
		ScrollBarImageTransparency = 0.5,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		Parent = panel,
	}) :: ScrollingFrame
	local templates = frame("Templates", { Size = UDim2.fromOffset(MENU_SIZE.X - 88, 0), Visible = false, Parent = panel })
	CONTENT_BUILDERS[spec.Build](content, templates)
end

local function buildMenuPanels(): string
	local gui = StarterGui:FindFirstChild("MenuPanels")
	if not gui or not gui:IsA("ScreenGui") then
		return "MenuPanels missing"
	end
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local backdrop = gui:FindFirstChild("Backdrop")
	if backdrop then
		backdrop:Destroy()
	end
	make("TextButton", {
		Name = "Backdrop",
		Position = UDim2.new(0, 0, 0, -200),
		Size = UDim2.new(1, 0, 1, 400),
		AutoButtonColor = false,
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		Visible = false,
		ZIndex = 1,
		Parent = gui,
	})
	for _, spec in PANELS do
		buildMenuPanel(gui, spec)
	end
	return "MenuPanels rebuilt"
end

local function styleSideButtons(): string
	local gui = StarterGui:FindFirstChild("ScreenGui")
	if not gui then
		return "ScreenGui missing"
	end
	local count = 0
	for holderName, y in SIDE_BUTTON_ROWS do
		local holder = gui:FindFirstChild(holderName)
		if not holder or not holder:IsA("GuiObject") then
			continue
		end
		holder.Size = SIDE_BUTTON_SIZE
		holder.Position = UDim2.fromScale(SIDE_BUTTON_X, y)
		for _, child in holder:GetChildren() do
			if not child:IsA("ImageButton") then
				continue
			end
			count += 1
			child.BackgroundColor3 = PANEL
			child.BackgroundTransparency = 0.1
			child.AutoButtonColor = false
			local border = child:FindFirstChildOfClass("UIStroke")
			if border then
				border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				border.Color = WHITE
				border.Thickness = 3
				border.Transparency = 0
			end
			local rounding = child:FindFirstChildOfClass("UICorner")
			if rounding then
				rounding.CornerRadius = UDim.new(0, 12)
			end
			local label = child:FindFirstChild("Title")
			if label and label:IsA("TextLabel") then
				label.FontFace = font(Enum.FontWeight.Bold)
				label.TextColor3 = WHITE
				label.TextTransparency = 0
				for _, existing in label:GetChildren() do
					if existing:IsA("UIStroke") then
						existing:Destroy()
					end
				end
				outline(2.5).Parent = label
			end
			local icon = child:FindFirstChild("Shop_Image")
			if icon and icon:IsA("ImageLabel") then
				icon.ImageColor3 = WHITE
			end
		end
	end
	local leave = gui:FindFirstChild("LeaveQueue")
	if leave and leave:IsA("GuiButton") then
		leave.Size = UDim2.fromScale(0.2, 0.085)
		leave.BackgroundColor3 = DANGER
		leave.BackgroundTransparency = 0
		leave.AutoButtonColor = false
		for _, existing in leave:GetChildren() do
			if existing:IsA("UIStroke") then
				existing:Destroy()
			end
		end
		local rounding = leave:FindFirstChildOfClass("UICorner")
		if rounding then
			rounding.CornerRadius = UDim.new(0, 12)
		end
		local sizer = leave:FindFirstChildOfClass("UISizeConstraint")
		if sizer then
			sizer.MinSize = Vector2.new(220, 56)
			sizer.MaxSize = Vector2.new(380, 88)
		end
		local label = leave:FindFirstChildOfClass("TextLabel")
		if label then
			label.FontFace = font(Enum.FontWeight.Bold)
			label.TextColor3 = WHITE
			local textSizer = label:FindFirstChildOfClass("UITextSizeConstraint")
			if textSizer then
				textSizer.MinTextSize = 18
				textSizer.MaxTextSize = 40
			end
		end
	end
	return ("%d side buttons restyled"):format(count)
end

local function heading(name: string, label: string, y: number): TextLabel
	return text(name, {
		Position = UDim2.fromOffset(40, y),
		Size = UDim2.new(1, -80, 0, 34),
		TextSize = 26,
		TextTransparency = SOFT,
		Text = label,
	})
end

local function choiceRow(name: string, y: number, labels: { string }, names: { string }, gap: number, textSize: number): Frame
	local row = frame(name, { Position = UDim2.fromOffset(40, y), Size = UDim2.new(1, -80, 0, 68) })
	local count = #labels
	local trim = gap * (count - 1) / count
	for index, label in labels do
		button(names[index], {
			Position = UDim2.new((index - 0.5) / count, (index - 1) * gap / count - trim / 2, 0.5, 0),
			Size = UDim2.new(1 / count, -trim, 1, 0),
			LayoutOrder = index,
			TextSize = textSize,
			Text = label,
			Parent = row,
		})
	end
	return row
end

local function buildParty(): string
	local gui = StarterGui:FindFirstChild("PartyGui")
	if not gui or not gui:IsA("ScreenGui") then
		return "PartyGui missing"
	end
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local panel = gui:FindFirstChild("Panel")
	if not panel or not panel:IsA("Frame") then
		panel = frame("Panel")
		panel.Parent = gui
	end
	panel:ClearAllChildren()
	panel.ZIndex = 2
	styleShell(panel, PARTY_SIZE)
	title(panel, "PARTY")

	heading("SizeLabel", "PLAYERS", 108).Parent = panel
	local sizeLabels = {}
	local sizeNames = {}
	for index = 1, MAX_PARTY do
		sizeLabels[index] = tostring(index)
		sizeNames[index] = "Size_" .. index
	end
	choiceRow("SizeRow", 146, sizeLabels, sizeNames, 12, 34).Parent = panel

	heading("DifficultyLabel", "DIFFICULTY", 232).Parent = panel
	choiceRow("DifficultyRow", 270, { "EASY", "NORMAL", "HARD" }, { "Easy", "Normal", "Hard" }, 12, 30).Parent = panel

	frame("FriendsRow", { Position = UDim2.fromOffset(40, 356), Size = UDim2.new(1, -80, 0, 68), Parent = panel }, {
		text("Label", {
			Size = UDim2.new(1, -120, 1, 0),
			TextSize = 30,
			Text = "FRIENDS ONLY",
		}),
		switch("FriendsToggle"),
	})

	heading("MembersLabel", "IN PARTY  0 / 5", 440).Parent = panel
	frame("MemberList", { Position = UDim2.fromOffset(40, 478), Size = UDim2.new(1, -80, 0, 48), Parent = panel }, {
		listLayout(10, Enum.FillDirection.Horizontal),
		text("Template", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = TILE,
			BackgroundTransparency = 0,
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 24,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.None,
			Text = "PLAYER",
			Visible = false,
		}, { corner(8), padding(18) }),
	})

	button("StartButton", {
		Position = UDim2.new(0, 272, 0, 587),
		Size = UDim2.fromOffset(464, 66),
		BackgroundColor3 = WHITE,
		TextColor3 = PANEL,
		TextSize = 32,
		Text = "CREATE PARTY",
		Parent = panel,
	})
	text("Waiting", {
		Position = UDim2.fromOffset(40, 554),
		Size = UDim2.fromOffset(464, 66),
		TextSize = 28,
		TextTransparency = SOFT,
		Text = "WAITING FOR THE HOST",
		Visible = false,
		Parent = panel,
	})
	button("LeaveButton", {
		Position = UDim2.new(1, -140, 0, 587),
		Size = UDim2.fromOffset(200, 66),
		BackgroundColor3 = DANGER,
		TextSize = 32,
		Text = "LEAVE",
		Parent = panel,
	})

	local toast = gui:FindFirstChild("Toast")
	if toast then
		toast:Destroy()
	end
	frame("Toast", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.06),
		Size = UDim2.fromOffset(0, 76),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = gui,
	}, {
		make("UIScale", { Name = "Fit", Scale = 1 }),
		corner(14),
		padding(40),
		text("Label", {
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 38,
			TextTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.None,
		}),
	})
	return "PartyGui rebuilt"
end

local function styleTeleportHud(): string
	local gui = StarterGui:FindFirstChild("Teleporting_HUD")
	local label = gui and gui:FindFirstChild("TextLabel")
	if not label or not label:IsA("TextLabel") then
		return "Teleporting_HUD label missing"
	end
	label.FontFace = font(Enum.FontWeight.Bold)
	label.TextColor3 = WHITE
	local textSizer = label:FindFirstChildOfClass("UITextSizeConstraint")
	if textSizer then
		textSizer.MinTextSize = 24
		textSizer.MaxTextSize = 56
	end
	return "Teleporting_HUD restyled"
end

local function billboardText(name: string, y: number, height: number, label: string, alignment: Enum.TextYAlignment): TextLabel
	local created = text(name, {
		TextYAlignment = alignment,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.fromScale(1, height),
		FontFace = font(Enum.FontWeight.Bold),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		LineHeight = 0.85,
		Text = label,
	})
	local border = outline(0.07)
	border.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	border.Parent = created
	return created
end

local function buildBillboard(billboard: BillboardGui)
	for _, child in billboard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	billboard.Size = UDim2.fromScale(14, 10)
	billboard.StudsOffset = Vector3.zero
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 10.5, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 320
	billboard.ClipsDescendants = false
	billboard:SetAttribute("LobbyUiVersion", BUILD_VERSION)
	billboardText("Title", 0, 1, "CREATE\nPARTY", Enum.TextYAlignment.Center).Parent = billboard
	local status = billboardText("Status", 0.62, 0.36, "NORMAL", Enum.TextYAlignment.Top)
	status.Visible = false
	status.Parent = billboard
end

local function buildBillboards(): string
	local folder = Workspace:FindFirstChild(PORTAL_FOLDER)
	if not folder then
		return "Workspace.Portal missing"
	end
	local count = 0
	for _, model in folder:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		local teleport = model:FindFirstChild(TELEPORT_NAME, true)
		local billboard = teleport and (teleport:FindFirstChild(BILLBOARD_NAME) or teleport:FindFirstChildWhichIsA("BillboardGui"))
		if billboard and billboard:IsA("BillboardGui") then
			buildBillboard(billboard)
			count += 1
		end
	end
	return ("%d portal billboards rebuilt"):format(count)
end

return function(mode: string?): string
	if mode ~= "apply" then
		return "Pass \"apply\" to rebuild the lobby UI (take a checkpoint first)."
	end
	local recording = ChangeHistoryService:TryBeginRecording("Lobby UI restyle v" .. BUILD_VERSION)
	local results = {
		styleSideButtons(),
		buildMenuPanels(),
		buildParty(),
		styleTeleportHud(),
		buildBillboards(),
	}
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	return table.concat(results, "; ")
end
