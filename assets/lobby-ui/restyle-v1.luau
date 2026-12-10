local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local BUILD_VERSION = 1
local FONT = "rbxasset://fonts/families/Oswald.json"
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)
local GLASS = Color3.fromRGB(12, 12, 14)
local DANGER = Color3.fromRGB(226, 64, 58)
local SUCCESS = Color3.fromRGB(160, 225, 160)
local GEM = "rbxassetid://11393821965"
local MEDAL = "rbxassetid://16170504068"
local PANEL_SIZE = Vector2.new(900, 600)
local PARTY_SIZE = Vector2.new(600, 474)
local PORTAL_FOLDER = "Portal"
local TELEPORT_NAME = "TELEPORT"
local BILLBOARD_NAME = "billboardGui"
local MAX_PARTY = 5

local PANELS = {
	{ Name = "ShopFrame", Title = "SHOP", Status = "0 COINS", Build = "Shop" },
	{ Name = "IndexFrame", Title = "INDEX", Status = "0 / 0 DISCOVERED", Build = "Index" },
	{ Name = "BadgesFrame", Title = "BADGES", Status = "0 / 0 EARNED", Build = "Badges" },
	{ Name = "SettingsFrame", Title = "SETTINGS", Status = "SAVED AUTOMATICALLY", Build = "Settings" },
}

local function font(weight: Enum.FontWeight): Font
	return Font.new(FONT, weight)
end

local function make(className: string, properties: { [string]: any }, children: { Instance }?): Instance
	local instance = Instance.new(className)
	local parent = properties.Parent
	for key, value in properties do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function corner(pixels: number): UICorner
	return make("UICorner", { Name = "Corner", CornerRadius = UDim.new(0, pixels) }) :: UICorner
end

local function round(): UICorner
	return make("UICorner", { Name = "Corner", CornerRadius = UDim.new(1, 0) }) :: UICorner
end

local function stroke(transparency: number, thickness: number?, color: Color3?, name: string?): UIStroke
	return make("UIStroke", {
		Name = name or "Stroke",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color or WHITE,
		Thickness = thickness or 1,
		Transparency = transparency,
	}) :: UIStroke
end

local function padding(left: number, right: number, top: number?, bottom: number?): UIPadding
	return make("UIPadding", {
		Name = "Padding",
		PaddingLeft = UDim.new(0, left),
		PaddingRight = UDim.new(0, right),
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
	}) :: UIPadding
end

local function text(name: string, properties: { [string]: any }): TextLabel
	local label = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = font(Enum.FontWeight.Medium),
		TextColor3 = WHITE,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	}) :: TextLabel
	for key, value in properties do
		(label :: any)[key] = value
	end
	return label
end

local function frame(name: string, properties: { [string]: any }, children: { Instance }?): Frame
	local created = make("Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0 }, children) :: Frame
	for key, value in properties do
		(created :: any)[key] = value
	end
	return created
end

local function button(name: string, properties: { [string]: any }, children: { Instance }?): TextButton
	local created = make("TextButton", {
		Name = name,
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = font(Enum.FontWeight.SemiBold),
		TextColor3 = WHITE,
		TextSize = 15,
		Text = "",
	}, children) :: TextButton
	for key, value in properties do
		(created :: any)[key] = value
	end
	return created
end

local function diamond(name: string, size: number, properties: { [string]: any }?): Frame
	local created = frame(name, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Rotation = 45,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0,
	})
	if properties then
		for key, value in properties do
			(created :: any)[key] = value
		end
	end
	return created
end

local function fadeRule(name: string, properties: { [string]: any }): Frame
	local rule = frame(name, { BackgroundColor3 = WHITE, BackgroundTransparency = 0.25 }, {
		make("UIGradient", { Name = "Fade", Transparency = NumberSequence.new(0, 1) }),
	})
	for key, value in properties do
		(rule :: any)[key] = value
	end
	return rule
end

local function glassGradient(): UIGradient
	return make("UIGradient", {
		Name = "Shade",
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 160)),
	}) :: UIGradient
end

local function chip(name: string, label: string, properties: { [string]: any }?): TextLabel
	local created = text(name, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.94,
		FontFace = font(Enum.FontWeight.SemiBold),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Text = label,
	})
	corner(4).Parent = created
	stroke(0.75).Parent = created
	padding(8, 8).Parent = created
	if properties then
		for key, value in properties do
			(created :: any)[key] = value
		end
	end
	return created
end

local function sectionTemplate(): Frame
	return frame("Section", { Size = UDim2.new(1, -10, 0, 28) }, {
		diamond("Bullet", 6, { Position = UDim2.new(0, 8, 0.5, 2), BackgroundTransparency = 0.35 }),
		text("Label", {
			Position = UDim2.fromOffset(24, 4),
			Size = UDim2.new(1, -24, 1, -4),
			FontFace = font(Enum.FontWeight.Regular),
			TextSize = 14,
			TextTransparency = 0.45,
			Text = "SECTION",
		}),
	})
end

local function rowBase(name: string, height: number): Frame
	return frame(name, {
		Size = UDim2.new(1, -10, 0, height),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.965,
	}, {
		corner(6),
		stroke(0.86),
		text("Label", {
			Position = UDim2.fromOffset(18, 10),
			Size = UDim2.fromOffset(340, 22),
			TextSize = 18,
			Text = "Setting",
		}),
		text("Hint", {
			Position = UDim2.fromOffset(18, 33),
			Size = UDim2.fromOffset(340, 16),
			FontFace = font(Enum.FontWeight.Regular),
			TextSize = 13,
			TextTransparency = 0.55,
			Text = "What this setting does",
		}),
	})
end

local function sliderTemplate(): Frame
	local row = rowBase("Slider", 60)
	local value = text("Value", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -18, 0.5, 0),
		Size = UDim2.fromOffset(64, 28),
		FontFace = font(Enum.FontWeight.SemiBold),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "100%",
	})
	corner(4).Parent = value
	stroke(0.7).Parent = value
	value.Parent = row
	local track = frame("Track", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -104, 0.5, 0),
		Size = UDim2.fromOffset(330, 4),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.82,
	}, {
		round(),
		frame("Fill", { Size = UDim2.fromScale(0.6, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0 }, { round() }),
		diamond("Knob", 13, { Position = UDim2.fromScale(0.6, 0.5), ZIndex = 2 }),
	})
	stroke(0, 2, GLASS).Parent = track:FindFirstChild("Knob")
	track.Parent = row
	button("Hit", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -92, 0.5, 0),
		Size = UDim2.fromOffset(354, 44),
		ZIndex = 3,
	}).Parent = row
	return row
end

local function switchButton(name: string): TextButton
	return button(name, {
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(54, 28),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
	}, {
		round(),
		stroke(0.55, 1.5),
		frame("Knob", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 5, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.4,
		}, { round() }),
	})
end

local function toggleTemplate(): Frame
	local row = rowBase("Toggle", 60)
	text("Value", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -86, 0.5, 0),
		Size = UDim2.fromOffset(44, 20),
		FontFace = font(Enum.FontWeight.SemiBold),
		TextSize = 13,
		TextTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "OFF",
	}).Parent = row
	local switch = switchButton("Switch")
	switch.Position = UDim2.new(1, -18, 0.5, 0)
	switch.Parent = row
	return row
end

local function resetTemplate(): Frame
	return frame("Reset", { Size = UDim2.new(1, -10, 0, 40) }, {
		button("ResetButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 2),
			Size = UDim2.fromOffset(176, 30),
			TextSize = 13,
			TextTransparency = 0.25,
			Text = "RESET TO DEFAULTS",
		}, { corner(5), stroke(0.7) }),
	})
end

local function thumb(name: string, properties: { [string]: any }, children: { Instance }?): Frame
	local created = frame(name, {
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.5,
		ClipsDescendants = true,
	}, children)
	corner(4).Parent = created
	stroke(0.86).Parent = created
	for key, value in properties do
		(created :: any)[key] = value
	end
	return created
end

local function image(name: string, properties: { [string]: any }): ImageLabel
	local created = make("ImageLabel", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Fit,
		ImageColor3 = WHITE,
	}) :: ImageLabel
	for key, value in properties do
		(created :: any)[key] = value
	end
	return created
end

local function indexCard(): Frame
	local card = frame("Card", {
		Size = UDim2.new(1, 0, 0, 128),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.965,
	}, { corner(6), stroke(0.86) })
	thumb("Thumb", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(104, 104) }, {
		text("Number", {
			Size = UDim2.fromScale(1, 1),
			FontFace = font(Enum.FontWeight.Bold),
			TextSize = 46,
			TextTransparency = 0.78,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = "01",
		}),
		image("Image", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Visible = false, ZIndex = 2 }),
	}).Parent = card
	text("Kind", {
		Position = UDim2.fromOffset(130, 11),
		Size = UDim2.new(1, -250, 0, 16),
		FontFace = font(Enum.FontWeight.Regular),
		TextSize = 12,
		TextTransparency = 0.5,
		Text = "LEVEL 01",
	}).Parent = card
	text("Name", {
		Position = UDim2.fromOffset(130, 27),
		Size = UDim2.new(1, -142, 0, 30),
		FontFace = font(Enum.FontWeight.Bold),
		TextSize = 24,
		Text = "ENTRY NAME",
	}).Parent = card
	frame("Chips", { Position = UDim2.fromOffset(130, 62), Size = UDim2.new(1, -142, 0, 22) }, {
		make("UIListLayout", {
			Name = "Layout",
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		chip("Rarity", "RARITY", { LayoutOrder = 1 }),
		chip("Stat", "DEATH RATE  80-85%", {
			LayoutOrder = 2,
			RichText = true,
			FontFace = font(Enum.FontWeight.Medium),
			BackgroundTransparency = 1,
		}),
	}).Parent = card
	text("Description", {
		Position = UDim2.fromOffset(130, 90),
		Size = UDim2.new(1, -142, 0, 32),
		FontFace = font(Enum.FontWeight.Regular),
		TextSize = 13,
		TextTransparency = 0.5,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "A short description of this entry.",
	}).Parent = card
	chip("Lock", "UNDISCOVERED", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 9),
		Size = UDim2.fromOffset(0, 20),
		TextSize = 11,
		TextTransparency = 0.4,
		BackgroundTransparency = 1,
		Visible = false,
	}).Parent = card
	return card
end

local function shopCard(): Frame
	local card = frame("Card", {
		Size = UDim2.fromOffset(268, 196),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.965,
	}, { corner(6), stroke(0.86) })
	thumb("Thumb", { Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 96) }, {
		image("Gem", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(40, 40),
			Image = GEM,
			ImageTransparency = 0.8,
		}),
		image("Image", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Visible = false, ZIndex = 2 }),
		chip("Tag", "TEMPLATE", {
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(0, 20),
			TextSize = 11,
			TextTransparency = 0.3,
			BackgroundColor3 = GLASS,
			BackgroundTransparency = 0.3,
			ZIndex = 3,
		}),
	}).Parent = card
	text("Name", {
		Position = UDim2.fromOffset(12, 114),
		Size = UDim2.new(1, -24, 0, 22),
		FontFace = font(Enum.FontWeight.SemiBold),
		TextSize = 17,
		Text = "ITEM NAME",
	}).Parent = card
	text("Description", {
		Position = UDim2.fromOffset(12, 136),
		Size = UDim2.new(1, -24, 0, 16),
		FontFace = font(Enum.FontWeight.Regular),
		TextSize = 12,
		TextTransparency = 0.5,
		Text = "Short item description.",
	}).Parent = card
	frame("Price", { Position = UDim2.fromOffset(12, 160), Size = UDim2.fromOffset(84, 26) }, {
		diamond("Bullet", 8, { Position = UDim2.new(0, 8, 0.5, 0), BackgroundTransparency = 0.2 }),
		text("Amount", {
			Position = UDim2.fromOffset(22, 0),
			Size = UDim2.new(1, -22, 1, 0),
			FontFace = font(Enum.FontWeight.SemiBold),
			TextSize = 16,
			Text = "--",
		}),
	}).Parent = card
	button("Buy", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 160),
		Size = UDim2.fromOffset(116, 26),
		TextSize = 12,
		TextTransparency = 0.5,
		Text = "COMING SOON",
	}, { corner(4), stroke(0.8) }).Parent = card
	return card
end

local function badgeCard(): Frame
	local card = frame("Card", {
		Size = UDim2.fromOffset(410, 88),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.965,
	}, { corner(6), stroke(0.86) })
	frame("Icon", {
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.fromOffset(60, 60),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.5,
	}, {
		round(),
		stroke(0.75),
		image("Medal", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(38, 38),
			Image = MEDAL,
			ImageTransparency = 0.55,
		}),
		image("Image", { Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 2 }),
	}).Parent = card
	text("Name", {
		Position = UDim2.fromOffset(90, 15),
		Size = UDim2.new(1, -200, 0, 24),
		FontFace = font(Enum.FontWeight.SemiBold),
		TextSize = 18,
		Text = "BADGE NAME",
	}).Parent = card
	text("Description", {
		Position = UDim2.fromOffset(90, 40),
		Size = UDim2.new(1, -104, 0, 34),
		FontFace = font(Enum.FontWeight.Regular),
		TextSize = 13,
		TextTransparency = 0.5,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "How this badge is earned.",
	}).Parent = card
	chip("State", "TEMPLATE", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 14),
		Size = UDim2.fromOffset(0, 20),
		TextSize = 11,
		TextTransparency = 0.4,
		BackgroundTransparency = 1,
	}).Parent = card
	return card
end

local function listLayout(gap: number): UIListLayout
	return make("UIListLayout", {
		Name = "Layout",
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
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

local CONTENT_BUILDERS: { [string]: (content: ScrollingFrame, templates: Frame) -> () } = {}

function CONTENT_BUILDERS.Settings(content, templates)
	listLayout(8).Parent = content
	sectionTemplate().Parent = templates
	sliderTemplate().Parent = templates
	toggleTemplate().Parent = templates
	resetTemplate().Parent = templates
end

function CONTENT_BUILDERS.Index(content, templates)
	listLayout(8).Parent = content
	sectionTemplate().Parent = templates
	frame("Grid", { Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, {
		gridLayout(UDim2.new(0.5, -5, 0, 128), 10),
	}).Parent = templates
	indexCard().Parent = templates
end

function CONTENT_BUILDERS.Shop(content, templates)
	gridLayout(UDim2.new(1 / 3, -10, 0, 196), 10).Parent = content
	shopCard().Parent = templates
end

function CONTENT_BUILDERS.Badges(content, templates)
	gridLayout(UDim2.new(0.5, -10, 0, 88), 10).Parent = content
	badgeCard().Parent = templates
end

local function clearChildren(instance: Instance, keep: { [string]: boolean }?)
	for _, child in instance:GetChildren() do
		if not (keep and keep[child.Name]) then
			child:Destroy()
		end
	end
end

local function header(parent: Instance, title: string, zIndex: number)
	image("Icon", {
		Position = UDim2.fromOffset(30, 27),
		Size = UDim2.fromOffset(28, 28),
		Image = GEM,
		ZIndex = zIndex,
		Parent = parent,
	})
	text("Title", {
		Position = UDim2.fromOffset(70, 18),
		Size = UDim2.new(0.5, -70, 0, 46),
		FontFace = font(Enum.FontWeight.Bold),
		TextSize = 34,
		Text = title,
		ZIndex = zIndex,
		Parent = parent,
	})
	fadeRule("Divider", {
		Position = UDim2.fromOffset(30, 74),
		Size = UDim2.new(1, -60, 0, 1),
		ZIndex = zIndex,
		Parent = parent,
	})
end

local function styleShell(panel: GuiObject, size: Vector2)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(size.X, size.Y)
	panel.BackgroundColor3 = GLASS
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.ClipsDescendants = false
	panel:SetAttribute("LobbyUiVersion", BUILD_VERSION)
	corner(8).Parent = panel
	stroke(0.72, 1.5).Parent = panel
	glassGradient().Parent = panel
	make("UIScale", { Name = "Fit", Scale = 1, Parent = panel })
end

local function buildMenuPanel(gui: ScreenGui, spec)
	local panel = gui:FindFirstChild(spec.Name)
	if not panel or not panel:IsA("Frame") then
		panel = frame(spec.Name, {})
		panel.Parent = gui
	end
	clearChildren(panel)
	panel.Visible = false
	panel.ZIndex = 5
	panel.Active = true
	styleShell(panel, PANEL_SIZE)
	header(panel, spec.Title, 6)
	text("Status", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -78, 0, 28),
		Size = UDim2.fromOffset(330, 26),
		FontFace = font(Enum.FontWeight.Medium),
		TextSize = 14,
		TextTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = spec.Status,
		ZIndex = 6,
		Parent = panel,
	})
	button("ExitButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -28, 0, 25),
		Size = UDim2.fromOffset(32, 32),
		FontFace = font(Enum.FontWeight.Medium),
		TextSize = 17,
		TextTransparency = 0.15,
		Text = "X",
		ZIndex = 7,
		Parent = panel,
	}, { corner(5), stroke(0.7) })
	local content = make("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(30, 92),
		Size = UDim2.new(1, -50, 1, -114),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = WHITE,
		ScrollBarImageTransparency = 0.55,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ZIndex = 6,
		Parent = panel,
	}) :: ScrollingFrame
	local templates = frame("Templates", { Size = UDim2.fromOffset(840, 0), Visible = false, Parent = panel })
	CONTENT_BUILDERS[spec.Build](content, templates)
	for _, descendant in templates:GetDescendants() do
		if descendant:IsA("GuiObject") then
			descendant.ZIndex += 6
		end
	end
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
	button("Backdrop", {
		Position = UDim2.new(0, 0, 0, -200),
		Size = UDim2.new(1, 0, 1, 400),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 1,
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
	for _, holderName in { "SideButtons_1", "SideButtons_2" } do
		local holder = gui:FindFirstChild(holderName)
		if not holder then
			continue
		end
		for _, child in holder:GetChildren() do
			if not child:IsA("ImageButton") then
				continue
			end
			count += 1
			child.BackgroundColor3 = GLASS
			child.BackgroundTransparency = 0.3
			child.AutoButtonColor = false
			local border = child:FindFirstChildOfClass("UIStroke")
			if border then
				border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				border.Color = WHITE
				border.Thickness = 1.5
				border.Transparency = 0.45
			end
			local title = child:FindFirstChild("Title")
			if title and title:IsA("TextLabel") then
				title.FontFace = font(Enum.FontWeight.SemiBold)
				title.TextColor3 = WHITE
				title.TextTransparency = 0.1
			end
			local icon = child:FindFirstChild("Shop_Image")
			if icon and icon:IsA("ImageLabel") then
				icon.ImageColor3 = WHITE
			end
		end
	end
	local leave = gui:FindFirstChild("LeaveQueue")
	if leave and leave:IsA("GuiButton") then
		leave.BackgroundColor3 = GLASS
		leave.BackgroundTransparency = 0.15
		leave.AutoButtonColor = false
		local border = leave:FindFirstChildOfClass("UIStroke")
		if border then
			border.Color = DANGER
			border.Thickness = 1.5
			border.Transparency = 0.3
		end
		local rounding = leave:FindFirstChildOfClass("UICorner")
		if rounding then
			rounding.CornerRadius = UDim.new(0, 6)
		end
		local label = leave:FindFirstChildOfClass("TextLabel")
		if label then
			label.FontFace = font(Enum.FontWeight.SemiBold)
			label.TextColor3 = DANGER
		end
	end
	return ("%d side buttons restyled"):format(count)
end

local function caption(name: string, label: string, y: number): TextLabel
	local created = text(name, {
		Position = UDim2.fromOffset(42, y),
		Size = UDim2.new(1, -66, 0, 18),
		FontFace = font(Enum.FontWeight.Regular),
		TextSize = 13,
		TextTransparency = 0.45,
		Text = label,
		ZIndex = 3,
	})
	return created
end

local function choice(name: string, label: string, order: number, width: UDim, pip: Color3?): TextButton
	local created = button(name, {
		Size = UDim2.new(width.Scale, width.Offset, 1, 0),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		TextSize = 19,
		Text = label,
		ZIndex = 3,
	}, {
		corner(5),
		stroke(0.75, 1, nil, "Stroke"),
		stroke(1, 1.5, nil, "Selected"),
	})
	if pip then
		diamond("Pip", 7, {
			Position = UDim2.new(0, 16, 0.5, 0),
			BackgroundColor3 = pip,
			ZIndex = 4,
			Parent = created,
		})
	end
	return created
end

local function row(name: string, y: number, height: number, children: { Instance }?): Frame
	return frame(name, {
		Position = UDim2.fromOffset(24, y),
		Size = UDim2.new(1, -48, 0, height),
		ZIndex = 2,
	}, children)
end

local function horizontal(gap: number): UIListLayout
	return make("UIListLayout", {
		Name = "Layout",
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}) :: UIListLayout
end

local function buildParty(): string
	local gui = StarterGui:FindFirstChild("PartyGui")
	if not gui or not gui:IsA("ScreenGui") then
		return "PartyGui missing"
	end
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local panel = gui:FindFirstChild("Panel")
	if not panel or not panel:IsA("Frame") then
		panel = frame("Panel", {})
		panel.Parent = gui
	end
	clearChildren(panel)
	panel.Visible = false
	panel.ZIndex = 2
	panel.Active = true
	styleShell(panel, PARTY_SIZE)
	image("Icon", {
		Position = UDim2.fromOffset(24, 23),
		Size = UDim2.fromOffset(26, 26),
		Image = GEM,
		ZIndex = 3,
		Parent = panel,
	})
	text("Title", {
		Position = UDim2.fromOffset(60, 14),
		Size = UDim2.fromOffset(240, 44),
		FontFace = font(Enum.FontWeight.Bold),
		TextSize = 32,
		Text = "PARTY",
		ZIndex = 3,
		Parent = panel,
	})
	text("Role", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 26),
		Size = UDim2.fromOffset(260, 22),
		FontFace = font(Enum.FontWeight.Medium),
		TextSize = 13,
		TextTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "YOU ARE THE HOST",
		ZIndex = 3,
		Parent = panel,
	})
	fadeRule("Divider", {
		Position = UDim2.fromOffset(24, 66),
		Size = UDim2.new(1, -48, 0, 1),
		ZIndex = 3,
		Parent = panel,
	})

	diamond("QueueBullet", 6, { Position = UDim2.fromOffset(31, 91), BackgroundTransparency = 0.35, ZIndex = 3, Parent = panel })
	caption("QueueHeader", "PARTY SIZE", 82).Parent = panel
	local sizeRow = row("SizeRow", 106, 46, { horizontal(8) })
	for index = 1, MAX_PARTY do
		choice("Size_" .. index, tostring(index), index, UDim.new(1 / MAX_PARTY, -8 * (MAX_PARTY - 1) / MAX_PARTY)).Parent = sizeRow
	end
	sizeRow.Parent = panel

	diamond("DifficultyBullet", 6, { Position = UDim2.fromOffset(31, 175), BackgroundTransparency = 0.35, ZIndex = 3, Parent = panel })
	caption("DifficultyHeader", "DIFFICULTY", 166).Parent = panel
	local difficultyRow = row("DifficultyRow", 190, 46, { horizontal(8) })
	local third = UDim.new(1 / 3, -16 / 3)
	choice("Easy", "EASY", 1, third, SUCCESS).Parent = difficultyRow
	choice("Normal", "NORMAL", 2, third, WHITE).Parent = difficultyRow
	choice("Hard", "HARD", 3, third, DANGER).Parent = difficultyRow
	difficultyRow.Parent = panel

	local friendsRow = row("FriendsRow", 250, 52, {
		corner(6),
		stroke(0.86),
		text("Label", {
			Position = UDim2.fromOffset(16, 7),
			Size = UDim2.fromOffset(300, 22),
			TextSize = 17,
			Text = "FRIENDS ONLY",
			ZIndex = 3,
		}),
		text("Hint", {
			Position = UDim2.fromOffset(16, 28),
			Size = UDim2.fromOffset(320, 16),
			FontFace = font(Enum.FontWeight.Regular),
			TextSize = 13,
			TextTransparency = 0.55,
			Text = "Only your friends can step into this party",
			ZIndex = 3,
		}),
		text("Value", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -82, 0.5, 0),
			Size = UDim2.fromOffset(44, 20),
			FontFace = font(Enum.FontWeight.SemiBold),
			TextSize = 13,
			TextTransparency = 0.45,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "OFF",
			ZIndex = 3,
		}),
	})
	friendsRow.BackgroundColor3 = WHITE
	friendsRow.BackgroundTransparency = 0.965
	local toggle = switchButton("FriendsToggle")
	toggle.Position = UDim2.new(1, -16, 0.5, 0)
	toggle.ZIndex = 3
	toggle:FindFirstChild("Knob").ZIndex = 4
	toggle.Parent = friendsRow
	friendsRow.Parent = panel

	diamond("MembersBullet", 6, { Position = UDim2.fromOffset(31, 325), BackgroundTransparency = 0.35, ZIndex = 3, Parent = panel })
	caption("MembersLabel", "MEMBERS  0 / 5", 316).Parent = panel
	local members = row("MemberList", 340, 32, { horizontal(6) })
	local template = chip("Template", "PLAYER", {
		Size = UDim2.fromOffset(0, 28),
		TextSize = 14,
		FontFace = font(Enum.FontWeight.Medium),
		Visible = false,
		ZIndex = 3,
	})
	template.Parent = members
	members.Parent = panel

	button("StartButton", {
		Position = UDim2.new(0, 24, 1, -70),
		Size = UDim2.new(1, -220, 0, 46),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0,
		TextColor3 = GLASS,
		TextSize = 20,
		FontFace = font(Enum.FontWeight.Bold),
		Text = "CREATE PARTY",
		ZIndex = 3,
		Parent = panel,
	}, { corner(6) })
	text("Waiting", {
		Position = UDim2.new(0, 24, 1, -70),
		Size = UDim2.new(1, -220, 0, 46),
		FontFace = font(Enum.FontWeight.Medium),
		TextSize = 15,
		TextTransparency = 0.45,
		Text = "WAITING FOR THE HOST TO START",
		Visible = false,
		ZIndex = 3,
		Parent = panel,
	})
	button("LeaveButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 1, -70),
		Size = UDim2.fromOffset(160, 46),
		BackgroundColor3 = DANGER,
		BackgroundTransparency = 0.9,
		TextColor3 = DANGER,
		TextSize = 18,
		Text = "LEAVE",
		ZIndex = 3,
		Parent = panel,
	}, { corner(6), stroke(0.35, 1.5, DANGER) })

	local toast = gui:FindFirstChild("Toast")
	if toast then
		toast:Destroy()
	end
	frame("Toast", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.1),
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = GLASS,
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = gui,
	}, {
		corner(6),
		stroke(1, 1),
		padding(18, 20),
		make("UIScale", { Name = "Fit", Scale = 1 }),
		make("UIListLayout", {
			Name = "Layout",
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 14),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		frame("BulletHolder", { Size = UDim2.fromOffset(8, 8), LayoutOrder = 1, ZIndex = 10 }, {
			diamond("Bullet", 7, { Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 11 }),
		}),
		text("Label", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			LayoutOrder = 2,
			TextSize = 18,
			TextTransparency = 1,
			TextTruncate = Enum.TextTruncate.None,
			Text = "",
			ZIndex = 11,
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
	label.FontFace = font(Enum.FontWeight.SemiBold)
	label.TextColor3 = WHITE
	return "Teleporting_HUD restyled"
end

local function scaledText(name: string, properties: { [string]: any }): TextLabel
	local created = text(name, {
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		AnchorPoint = Vector2.new(0.5, 0),
	})
	for key, value in properties do
		(created :: any)[key] = value
	end
	return created
end

local function billboardChip(name: string, label: string, order: number, width: number): Frame
	return frame(name, {
		Size = UDim2.fromScale(width, 1),
		LayoutOrder = order,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.92,
	}, {
		make("UICorner", { Name = "Corner", CornerRadius = UDim.new(0.22, 0) }),
		stroke(0.6, 1),
		scaledText("Label", {
			Position = UDim2.fromScale(0.5, 0.16),
			Size = UDim2.fromScale(0.86, 0.68),
			FontFace = font(Enum.FontWeight.SemiBold),
			Text = label,
		}),
	})
end

local function buildBillboard(billboard: BillboardGui, portalId: number)
	for _, child in billboard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	billboard.Size = UDim2.fromScale(13, 5.6)
	billboard.StudsOffset = Vector3.zero
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 9.4, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 260
	billboard.ClipsDescendants = false
	billboard:SetAttribute("LobbyUiVersion", BUILD_VERSION)
	local card = frame("Card", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = GLASS,
		BackgroundTransparency = 0.28,
		Parent = billboard,
	}, {
		make("UICorner", { Name = "Corner", CornerRadius = UDim.new(0.07, 0) }),
		stroke(0.55, 1.5),
		glassGradient(),
	})
	scaledText("Caption", {
		Position = UDim2.fromScale(0.5, 0.09),
		Size = UDim2.fromScale(0.8, 0.11),
		FontFace = font(Enum.FontWeight.Regular),
		TextTransparency = 0.45,
		Text = ("PARTY SPACE %02d"):format(portalId),
		Parent = card,
	})
	scaledText("Title", {
		Position = UDim2.fromScale(0.5, 0.21),
		Size = UDim2.fromScale(0.88, 0.3),
		FontFace = font(Enum.FontWeight.Bold),
		Text = "CREATE PARTY",
		Parent = card,
	})
	frame("Rule", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.555),
		Size = UDim2.new(0.62, 0, 0, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.3,
		Parent = card,
	}, {
		make("UIGradient", {
			Name = "Fade",
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	local pips = frame("Pips", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.61),
		Size = UDim2.fromScale(0.7, 0.085),
		Parent = card,
	}, {
		make("UIListLayout", {
			Name = "Layout",
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0.035, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for index = 1, MAX_PARTY do
		frame("Pip_" .. index, {
			Size = UDim2.fromScale(0.74, 0.74),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Rotation = 45,
			LayoutOrder = index,
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 1,
			Parent = pips,
		}, { stroke(0.35, 1) })
	end
	scaledText("Status", {
		Position = UDim2.fromScale(0.5, 0.765),
		Size = UDim2.fromScale(0.86, 0.13),
		FontFace = font(Enum.FontWeight.Medium),
		TextTransparency = 0.3,
		Text = "STEP INSIDE TO HOST",
		Parent = card,
	})
	local chips = frame("Chips", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.745),
		Size = UDim2.fromScale(0.9, 0.17),
		Visible = false,
		Parent = card,
	}, {
		make("UIListLayout", {
			Name = "Layout",
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0.025, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	billboardChip("Difficulty", "NORMAL", 1, 0.26).Parent = chips
	billboardChip("Count", "0 / 5", 2, 0.2).Parent = chips
	billboardChip("Access", "OPEN", 3, 0.36).Parent = chips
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
			buildBillboard(billboard, tonumber(string.match(model.Name, "%d+")) or count + 1)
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
