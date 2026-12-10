local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local LevelCardController = {}

local FALLBACK_FONT = "rbxasset://fonts/families/Oswald.json"

type Faded = {
	instance: Instance,
	property: string,
	shown: number,
}

type Stats = {
	frame: Frame,
	divider: Frame,
	dividerSize: UDim2,
	deathColumn: Frame,
	deathCaption: TextLabel,
	deathValue: TextLabel,
	deathBase: UDim2,
	deathStroke: UIStroke,
	deathScale: UIScale,
	meter: Frame,
	meterRange: Frame,
	meterFill: Frame,
	rarityColumn: Frame,
	rarityCaption: TextLabel,
	badge: Frame,
	badgeStroke: UIStroke,
	badgeScale: UIScale,
	badgeLabel: TextLabel,
	shine: Frame,
	shineGradient: UIGradient,
}

type StatsPlan = {
	low: number?,
	high: number?,
	rarity: boolean,
}

type ThemeView = {
	settings: any,
	nodes: { Instance },
	backdrop: CanvasGroup?,
	flash: Frame?,
	static: ImageLabel?,
	drips: { Frame },
	heartbeat: Sound?,
}

type View = {
	gui: ScreenGui,
	root: Instance,
	theme: ThemeView?,
	titleGradient: UIGradient?,
	titleGradientColor: ColorSequence,
	titleStroke: UIStroke?,
	titleStrokeColor: Color3,
	icon: ImageLabel?,
	caption: TextLabel?,
	title: TextLabel?,
	rule: GuiObject?,
	subtitle: TextLabel?,
	stats: Stats?,
	captionBase: UDim2,
	ruleSize: UDim2,
	faded: { Faded },
	pulses: { Tween },
}

local VIGNETTE_EDGES = {
	{ anchor = Vector2.new(0.5, 0), vertical = true, near = true },
	{ anchor = Vector2.new(0.5, 1), vertical = true, near = false },
	{ anchor = Vector2.new(0, 0.5), vertical = false, near = true },
	{ anchor = Vector2.new(1, 0.5), vertical = false, near = false },
}

local isStarted = false
local view: View? = nil
local token = 0
local warned = false
local random = Random.new()

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local info = TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end

local function later(delay: number, current: number, callback: () -> ())
	task.delay(delay, function()
		if token == current then
			callback()
		end
	end)
end

local function child(parent: Instance, name: string, className: string): any
	local found = parent:FindFirstChild(name, true)
	return if found and found:IsA(className) then found else nil
end

local function track(faded: { Faded }, instance: Instance?, property: string)
	if not instance then
		return
	end
	table.insert(faded, { instance = instance, property = property, shown = (instance :: any)[property] })
	for _, descendant in instance:GetChildren() do
		if descendant:IsA("UIStroke") then
			table.insert(faded, { instance = descendant, property = "Transparency", shown = descendant.Transparency })
		end
	end
end

local function shownValue(current: View, instance: Instance): number
	for _, entry in current.faded do
		if entry.instance == instance then
			return entry.shown
		end
	end
	return 0
end

local function strokesOf(instance: Instance): { UIStroke }
	local strokes = {}
	for _, descendant in instance:GetChildren() do
		if descendant:IsA("UIStroke") then
			table.insert(strokes, descendant)
		end
	end
	return strokes
end

local function fadeIn(current: View, instance: Instance?, seconds: number)
	if not instance then
		return
	end
	local property = if instance:IsA("ImageLabel") then "ImageTransparency" elseif instance:IsA("TextLabel") then "TextTransparency" else "BackgroundTransparency"
	tween(instance, seconds, { [property] = shownValue(current, instance) }, Enum.EasingStyle.Quad)
	for _, stroke in strokesOf(instance) do
		tween(stroke, seconds, { Transparency = shownValue(current, stroke) }, Enum.EasingStyle.Quad)
	end
end

local function newLabel(name: string, parent: Instance, font: Font, color: Color3, transparency: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextScaled = true
	label.TextColor3 = color
	label.TextTransparency = transparency
	label.Text = ""
	label.Parent = parent
	return label
end

local function newFrame(name: string, parent: Instance, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.Parent = parent
	return frame
end

local function newStroke(parent: Instance, thickness: number, transparency: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Color = color or Color3.new(0, 0, 0)
	stroke.Parent = parent
	return stroke
end

local function newCorner(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function fadeSequence(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

local function buildStats(root: Instance, caption: TextLabel?, title: TextLabel?): Stats
	local settings = Config.LevelCard.Stats
	local existing = root:FindFirstChild(settings.Name)
	if existing then
		existing:Destroy()
	end
	local accent = Config.Hud.AccentColor
	local captionFont = if caption then caption.FontFace else Font.new(FALLBACK_FONT, Enum.FontWeight.SemiBold)
	local valueFont = Font.new(if title then title.FontFace.Family else FALLBACK_FONT, Enum.FontWeight.Bold)

	local frame = Instance.new("Frame")
	frame.Name = settings.Name
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, settings.Y)
	frame.Size = UDim2.fromScale(settings.Width, settings.Height)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = root

	local divider = newFrame("Divider", frame, accent, settings.DividerTransparency)
	divider.AnchorPoint = Vector2.new(0.5, 0.5)
	divider.Position = UDim2.fromScale(0.5, 0.5)
	divider.Size = UDim2.new(0, 1, 0.92, 0)
	local dividerFade = Instance.new("UIGradient")
	dividerFade.Rotation = 90
	dividerFade.Transparency = fadeSequence({ { 0, 1 }, { 0.5, 0 }, { 1, 1 } })
	dividerFade.Parent = divider

	local function column(name: string): Frame
		local created = Instance.new("Frame")
		created.Name = name
		created.BackgroundTransparency = 1
		created.Size = UDim2.fromScale(0.5, 1)
		created.Parent = frame
		return created
	end

	local function heading(parent: Frame, text: string): TextLabel
		local created = newLabel("Caption", parent, captionFont, accent, settings.CaptionTransparency)
		created.Text = text
		created.AnchorPoint = Vector2.new(0.5, 0)
		created.Position = UDim2.fromScale(0.5, 0)
		created.Size = UDim2.fromScale(0.9, settings.CaptionHeight)
		newStroke(created, 1, 0.85)
		return created
	end

	local valueTop = settings.CaptionHeight + 0.06

	local deathColumn = column("DeathRate")
	local deathCaption = heading(deathColumn, settings.DeathRateLabel)
	local deathValue = newLabel("Value", deathColumn, valueFont, settings.DeathColor, 0)
	deathValue.AnchorPoint = Vector2.new(0.5, 0)
	deathValue.Position = UDim2.fromScale(0.5, valueTop)
	deathValue.Size = UDim2.fromScale(0.95, 0.5)
	local deathStroke = newStroke(deathValue, 2, 0.2)
	local deathShade = Instance.new("UIGradient")
	deathShade.Rotation = 90
	deathShade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
	deathShade.Parent = deathValue
	local deathScale = Instance.new("UIScale")
	deathScale.Parent = deathValue

	local meter = newFrame("Meter", deathColumn, Color3.new(1, 1, 1), settings.MeterTrackTransparency)
	meter.AnchorPoint = Vector2.new(0.5, 1)
	meter.Position = UDim2.fromScale(0.5, 1)
	meter.Size = UDim2.new(settings.MeterWidth, 0, 0, settings.MeterHeight)
	local meterRange = newFrame("Range", meter, settings.DeathColor, settings.MeterRangeTransparency)
	meterRange.Size = UDim2.fromScale(0, 1)
	local meterFill = newFrame("Fill", meter, settings.DeathColor, 0)
	meterFill.Size = UDim2.fromScale(0, 1)

	local rarityColumn = column("Rarity")
	rarityColumn.Position = UDim2.fromScale(0.5, 0)
	local rarityCaption = heading(rarityColumn, settings.RarityLabel)
	local badge = newFrame("Badge", rarityColumn, accent, settings.BadgeFillTransparency)
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.fromScale(0.5, valueTop + 0.02)
	badge.Size = UDim2.fromScale(settings.BadgeWidth, 0.5)
	badge.ClipsDescendants = true
	newCorner(badge, UDim.new(0.18, 0))
	local badgeStroke = newStroke(badge, 1.5, 0.05, accent)
	local badgeScale = Instance.new("UIScale")
	badgeScale.Parent = badge
	local badgeLabel = newLabel("Label", badge, valueFont, accent, 0)
	badgeLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	badgeLabel.Position = UDim2.fromScale(0.5, 0.52)
	badgeLabel.Size = UDim2.fromScale(0.84, 0.74)
	badgeLabel.ZIndex = 2
	newStroke(badgeLabel, 1, 0.45)
	local shine = newFrame("Shine", badge, Color3.new(1, 1, 1), 0)
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = 3
	newCorner(shine, UDim.new(0.18, 0))
	local shineGradient = Instance.new("UIGradient")
	shineGradient.Rotation = 20
	shineGradient.Transparency = fadeSequence({ { 0, 1 }, { 0.4, 1 }, { 0.5, settings.ShineTransparency }, { 0.6, 1 }, { 1, 1 } })
	shineGradient.Offset = Vector2.new(-1, 0)
	shineGradient.Parent = shine

	return {
		frame = frame,
		divider = divider,
		dividerSize = divider.Size,
		deathColumn = deathColumn,
		deathCaption = deathCaption,
		deathValue = deathValue,
		deathBase = deathValue.Position,
		deathStroke = deathStroke,
		deathScale = deathScale,
		meter = meter,
		meterRange = meterRange,
		meterFill = meterFill,
		rarityColumn = rarityColumn,
		rarityCaption = rarityCaption,
		badge = badge,
		badgeStroke = badgeStroke,
		badgeScale = badgeScale,
		badgeLabel = badgeLabel,
		shine = shine,
		shineGradient = shineGradient,
	}
end

local function themeFor(level: any): any
	local settings = Config.LevelCard
	local themes = settings.Themes :: any
	return themes[level.CardTheme or settings.DefaultTheme] or themes[settings.DefaultTheme]
end

local function clearTheme(current: View)
	local theme = current.theme
	if not theme then
		return
	end
	current.theme = nil
	for _, node in theme.nodes do
		node:Destroy()
	end
end

local function applyThemeColors(current: View, theme: any)
	local accent = theme.Accent or Config.Hud.AccentColor
	if current.caption then
		current.caption.TextColor3 = accent
	end
	if current.rule then
		current.rule.BackgroundColor3 = theme.RuleColor or accent
	end
	local gradient = current.titleGradient
	if gradient then
		local colors = theme.TitleColors
		gradient.Color = if colors then ColorSequence.new(colors[1], colors[2]) else current.titleGradientColor
	end
	local stroke = current.titleStroke
	if stroke then
		stroke.Color = theme.TitleStroke or current.titleStrokeColor
	end
	local stats = current.stats
	if stats then
		stats.divider.BackgroundColor3 = accent
		stats.deathCaption.TextColor3 = accent
		stats.rarityCaption.TextColor3 = accent
	end
end

local function buildBackdrop(current: View, created: ThemeView, settings: any, played: number)
	local group = Instance.new("CanvasGroup")
	group.Name = "ThemeBackdrop"
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.GroupTransparency = 1
	group.ZIndex = -3
	local image = Instance.new("ImageLabel")
	image.Name = "Texture"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(settings.Scale[1], settings.Scale[1])
	image.BackgroundTransparency = 1
	image.Image = settings.Image
	image.ImageColor3 = settings.Color
	image.ImageTransparency = settings.Transparency
	image.ScaleType = Enum.ScaleType.Crop
	image.Parent = group
	for _, edge in VIGNETTE_EDGES do
		local depth = settings.VignetteDepth[if edge.vertical then 2 else 1]
		local shade = newFrame("Vignette", group, settings.VignetteColor, 0)
		shade.AnchorPoint = edge.anchor
		shade.Position = UDim2.fromScale(edge.anchor.X, edge.anchor.Y)
		shade.Size = if edge.vertical then UDim2.fromScale(1, depth) else UDim2.fromScale(depth, 1)
		shade.ZIndex = 2
		local fade = Instance.new("UIGradient")
		fade.Rotation = if edge.vertical then 90 else 0
		fade.Transparency = fadeSequence(
			if edge.near then { { 0, 0 }, { 0.5, 0.45 }, { 1, 1 } } else { { 0, 1 }, { 0.5, 0.45 }, { 1, 0 } }
		)
		fade.Parent = shade
	end
	group.Parent = current.root
	created.backdrop = group
	table.insert(created.nodes, group)
	local card = Config.LevelCard
	tween(group, settings.FadeSeconds, { GroupTransparency = 0 }, Enum.EasingStyle.Quad)
	tween(image, card.HoldSeconds + card.FadeSeconds, {
		Size = UDim2.fromScale(settings.Scale[2], settings.Scale[2]),
	}, Enum.EasingStyle.Linear)
	task.spawn(function()
		local beat = settings.PulseSeconds
		local strong = settings.Transparency - settings.PulseAmount
		local soft = settings.Transparency - settings.PulseAmount * 0.55
		while token == played and image.Parent do
			tween(image, beat * 0.1, { ImageTransparency = strong }, Enum.EasingStyle.Quad)
			task.wait(beat * 0.1)
			tween(image, beat * 0.2, { ImageTransparency = settings.Transparency }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(beat * 0.2)
			tween(image, beat * 0.1, { ImageTransparency = soft }, Enum.EasingStyle.Quad)
			task.wait(beat * 0.1)
			tween(image, beat * 0.4, { ImageTransparency = settings.Transparency }, Enum.EasingStyle.Sine)
			task.wait(beat * 0.6)
		end
	end)
end

local function buildTheme(current: View, theme: any, played: number)
	local created: ThemeView = { settings = theme, nodes = {}, drips = {} }
	current.theme = created
	if theme.Backdrop then
		buildBackdrop(current, created, theme.Backdrop, played)
	end
	local static = theme.Static
	if static then
		local image = Instance.new("ImageLabel")
		image.Name = "ThemeStatic"
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.Image = static.Image
		image.ImageRectSize = Vector2.new(static.Frame, static.Frame)
		image.ImageTransparency = 1
		image.ScaleType = Enum.ScaleType.Stretch
		image.ZIndex = -2
		image.Parent = current.root
		created.static = image
		table.insert(created.nodes, image)
	end
	local flash = theme.Flash
	if flash then
		local frame = newFrame("ThemeFlash", current.root, flash.Color, 1)
		frame.Size = UDim2.fromScale(1, 1)
		frame.ZIndex = -1
		created.flash = frame
		table.insert(created.nodes, frame)
	end
	local audio = theme.Audio
	local template = if audio and audio.HeartbeatName then SoundService:FindFirstChild(audio.HeartbeatName) else nil
	if template and template:IsA("Sound") then
		local sound = template:Clone()
		sound.Name = "LevelCardHeartbeat"
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = SoundService
		sound:Play()
		tween(sound, 0.8, { Volume = audio.HeartbeatVolume }, Enum.EasingStyle.Quad)
		created.heartbeat = sound
		table.insert(created.nodes, sound)
	end
end

local function startDrips(current: View, created: ThemeView, settings: any)
	local rule = current.rule
	if not rule or not rule.Parent then
		return
	end
	local height = current.gui.AbsoluteSize.Y
	for index = 1, settings.Count do
		local along = (index - 0.5 + random:NextNumber(-0.35, 0.35)) / settings.Count
		local width = random:NextInteger(settings.Width[1], settings.Width[2])
		local length = math.floor(random:NextNumber(settings.Length[1], settings.Length[2]) * height)
		local seconds = random:NextNumber(settings.Seconds[1], settings.Seconds[2])
		local drip = newFrame("Drip", rule, settings.Color, 0)
		drip.AnchorPoint = Vector2.new(0.5, 0)
		drip.Position = UDim2.fromScale(settings.Inset + (1 - 2 * settings.Inset) * along, 1)
		drip.Size = UDim2.fromOffset(width, 0)
		drip.ZIndex = rule.ZIndex
		newCorner(drip, UDim.new(1, 0))
		local bead = newFrame("Bead", drip, settings.Color, 0)
		bead.AnchorPoint = Vector2.new(0.5, 1)
		bead.Position = UDim2.new(0.5, 0, 1, 1)
		bead.Size = UDim2.fromOffset(width + 2, 0)
		bead.ZIndex = rule.ZIndex
		newCorner(bead, UDim.new(1, 0))
		table.insert(created.drips, drip)
		table.insert(created.drips, bead)
		table.insert(created.nodes, drip)
		local delay = (index - 1) * settings.Stagger * random:NextNumber(0.4, 1)
		task.delay(delay, function()
			if drip.Parent then
				tween(drip, seconds, { Size = UDim2.fromOffset(width, length) }, Enum.EasingStyle.Quad)
				tween(bead, seconds * 0.5, { Size = UDim2.fromOffset(width + 2, width + 4) }, Enum.EasingStyle.Quad)
			end
		end)
	end
end

local function hitTheme(current: View, played: number)
	local created = current.theme
	if not created then
		return
	end
	local theme = created.settings
	local flash = created.flash
	if flash and theme.Flash then
		flash.BackgroundTransparency = theme.Flash.Transparency
		tween(flash, theme.Flash.Seconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end
	local static = created.static
	local burst = theme.Static
	if static and burst then
		task.spawn(function()
			local started = os.clock()
			while token == played and static.Parent do
				local alpha = (os.clock() - started) / math.max(burst.Seconds, 0.01)
				if alpha >= 1 then
					break
				end
				local frame = random:NextInteger(0, burst.Grid * burst.Grid - 1)
				static.ImageRectOffset = Vector2.new(frame % burst.Grid, frame // burst.Grid) * burst.Frame
				static.ImageTransparency = burst.Transparency + (1 - burst.Transparency) * alpha
				task.wait(1 / burst.Fps)
			end
			if static.Parent then
				static.ImageTransparency = 1
			end
		end)
	end
	local drips = theme.Drips
	if drips then
		later(drips.Delay, played, function()
			if current.theme == created then
				startDrips(current, created, drips)
			end
		end)
	end
end

local function fadeTheme(current: View, seconds: number)
	local created = current.theme
	if not created then
		return
	end
	if created.backdrop then
		tween(created.backdrop, seconds, { GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	for _, drip in created.drips do
		tween(drip, seconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	if created.heartbeat then
		tween(created.heartbeat, seconds, { Volume = 0 }, Enum.EasingStyle.Quad)
	end
end

local function trackStats(faded: { Faded }, stats: Stats)
	track(faded, stats.divider, "BackgroundTransparency")
	track(faded, stats.deathCaption, "TextTransparency")
	track(faded, stats.deathValue, "TextTransparency")
	track(faded, stats.meter, "BackgroundTransparency")
	track(faded, stats.meterRange, "BackgroundTransparency")
	track(faded, stats.meterFill, "BackgroundTransparency")
	track(faded, stats.rarityCaption, "TextTransparency")
	track(faded, stats.badge, "BackgroundTransparency")
	track(faded, stats.badgeLabel, "TextTransparency")
	track(faded, stats.shine, "BackgroundTransparency")
end

local function concealStats(current: View)
	for _, pulse in current.pulses do
		pulse:Cancel()
	end
	table.clear(current.pulses)
	local stats = current.stats
	if not stats then
		return
	end
	stats.divider.Size = UDim2.fromOffset(1, 0)
	stats.deathValue.Position = stats.deathBase
	stats.deathScale.Scale = 1
	stats.deathStroke.Color = Color3.new(0, 0, 0)
	stats.meterFill.Size = UDim2.fromScale(0, 1)
	stats.badgeScale.Scale = 1
	stats.shineGradient.Offset = Vector2.new(-1, 0)
end

local function conceal(current: View)
	clearTheme(current)
	for _, entry in current.faded do
		(entry.instance :: any)[entry.property] = 1
	end
	if current.title then
		current.title.MaxVisibleGraphemes = 0
	end
	if current.caption then
		current.caption.Position = current.captionBase + UDim2.fromScale(0, Config.LevelCard.CaptionLift)
	end
	if current.rule then
		current.rule.Size = UDim2.new(0, 0, current.ruleSize.Y.Scale, current.ruleSize.Y.Offset)
	end
	concealStats(current)
end

local function bind(): View?
	local current = view
	if current and current.gui.Parent then
		return current
	end
	view = nil
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local settings = Config.LevelCard
	local gui = if playerGui then playerGui:FindFirstChild(settings.GuiName) else nil
	if not gui or not gui:IsA("ScreenGui") then
		if not warned then
			warned = true
			warn("LevelCardController: PlayerGui." .. settings.GuiName .. " not found")
		end
		return nil
	end
	local root = gui:FindFirstChild(settings.CardName) or gui
	local caption = child(root, settings.CaptionName, "TextLabel")
	local title = child(root, settings.TitleName, "TextLabel")
	local rule = child(root, settings.RuleName, "GuiObject")
	local titleGradient = if title then title:FindFirstChildOfClass("UIGradient") else nil
	local titleStroke = if title then title:FindFirstChildOfClass("UIStroke") else nil
	local created: View = {
		gui = gui,
		root = root,
		titleGradient = titleGradient,
		titleGradientColor = if titleGradient then titleGradient.Color else ColorSequence.new(Color3.new(1, 1, 1)),
		titleStroke = titleStroke,
		titleStrokeColor = if titleStroke then titleStroke.Color else Color3.new(0, 0, 0),
		icon = child(root, settings.IconName, "ImageLabel"),
		caption = caption,
		title = title,
		rule = rule,
		subtitle = child(root, settings.SubtitleName, "TextLabel"),
		stats = buildStats(root, caption, title),
		captionBase = if caption then caption.Position else UDim2.new(),
		ruleSize = if rule then rule.Size else UDim2.new(),
		faded = {},
		pulses = {},
	}
	track(created.faded, created.icon, "ImageTransparency")
	track(created.faded, created.caption, "TextTransparency")
	track(created.faded, created.title, "TextTransparency")
	track(created.faded, created.subtitle, "TextTransparency")
	track(created.faded, created.rule, "BackgroundTransparency")
	if created.stats then
		trackStats(created.faded, created.stats)
	end
	conceal(created)
	gui.Enabled = false
	view = created
	return created
end

local function playNamed(name: string, volumeScale: number)
	local template = SoundService:FindFirstChild(name)
	if not template or not template:IsA("Sound") then
		return
	end
	local sound = template:Clone()
	sound.Volume = template.Volume * volumeScale
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

local function playHit(volumeScale: number)
	playNamed(Config.LevelCard.HitName, volumeScale)
end

local function flickerTitle(current: View, played: number)
	local title = current.title
	if not title then
		return
	end
	local shown = shownValue(current, title)
	task.spawn(function()
		for _, frame in Config.LevelCard.TitleFlicker do
			if token ~= played or not title.Parent then
				return
			end
			title.TextTransparency = math.max(shown, frame[1])
			task.wait(frame[2])
		end
		if token == played then
			title.TextTransparency = shown
		end
	end)
end

local function typeTitle(current: View, played: number)
	local title = current.title
	if not title then
		return
	end
	local settings = Config.LevelCard
	local count = utf8.len(title.ContentText) or #title.ContentText
	local seconds = count / math.max(settings.TitleCharactersPerSecond, 1)
	title.TextTransparency = shownValue(current, title)
	for _, stroke in strokesOf(title) do
		stroke.Transparency = shownValue(current, stroke)
	end
	local driver = Instance.new("NumberValue")
	local connection = driver.Changed:Connect(function(alpha)
		if token == played then
			title.MaxVisibleGraphemes = if alpha >= 1 then -1 else math.floor(alpha * count + 0.5)
		end
	end)
	local created = tween(driver, math.max(seconds, 0.05), { Value = 1 }, Enum.EasingStyle.Linear)
	created.Completed:Once(function()
		connection:Disconnect()
		driver:Destroy()
	end)
	playHit(settings.HitVolumeScale)
	flickerTitle(current, played)
	hitTheme(current, played)
	local theme = current.theme
	local audio = if theme then theme.settings.Audio else nil
	if audio and audio.SquelchName then
		playNamed(audio.SquelchName, audio.SquelchVolumeScale)
	end
end

local function deathRange(level: any): (number?, number?)
	local rate = level.DeathRate
	if type(rate) == "number" then
		local value = math.clamp(rate, 0, 100)
		return value, value
	end
	if type(rate) == "table" and type(rate[1]) == "number" then
		local low = math.clamp(rate[1], 0, 100)
		local high = math.clamp(if type(rate[2]) == "number" then rate[2] else rate[1], 0, 100)
		return math.min(low, high), math.max(low, high)
	end
	return nil, nil
end

local function formatRate(low: number, high: number): string
	local from, to = math.round(low), math.round(high)
	return if from == to then ("%d%%"):format(from) else ("%d-%d%%"):format(from, to)
end

local function prepareStats(current: View, level: any): StatsPlan?
	local stats = current.stats
	if not stats then
		return nil
	end
	local settings = Config.LevelCard.Stats
	local low, high = deathRange(level)
	local rarityName = level.Rarity or Config.Maps.DefaultRarity
	local rarity = (Config.Maps.Rarities :: any)[rarityName]
	local hasDeath = low ~= nil and high ~= nil
	local hasRarity = rarity ~= nil
	stats.frame.Visible = hasDeath or hasRarity
	if not stats.frame.Visible then
		return nil
	end
	local subtitle = current.subtitle
	local subtitleShown = subtitle ~= nil and subtitle.Visible
	stats.frame.Position = UDim2.fromScale(0.5, if subtitleShown then settings.SubtitleY else settings.Y)
	local both = hasDeath and hasRarity
	stats.divider.Visible = both
	stats.deathColumn.Visible = hasDeath
	stats.rarityColumn.Visible = hasRarity
	stats.deathColumn.Position = UDim2.fromScale(if both then 0 else 0.25, 0)
	stats.rarityColumn.Position = UDim2.fromScale(if both then 0.5 else 0.25, 0)
	if low and high then
		stats.deathValue.Text = formatRate(0, 0)
		stats.deathValue.TextColor3 = settings.DeathStartColor
		stats.meterRange.Position = UDim2.fromScale(low / 100, 0)
		stats.meterRange.Size = UDim2.fromScale((high - low) / 100, 1)
	end
	if rarity then
		stats.badgeLabel.Text = string.upper(rarityName)
		stats.badgeLabel.TextColor3 = rarity.Color
		stats.badgeStroke.Color = rarity.Color
		stats.badge.BackgroundColor3 = rarity.Color
	end
	return { low = low, high = high, rarity = hasRarity }
end

local function pulseDeathRate(current: View, stats: Stats)
	local settings = Config.LevelCard.Stats
	local info = TweenInfo.new(settings.PulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	for _, pulse in {
		TweenService:Create(stats.deathScale, info, { Scale = settings.PulseScale }),
		TweenService:Create(stats.deathStroke, info, { Color = Color3.new(0, 0, 0) }),
	} do
		pulse:Play()
		table.insert(current.pulses, pulse)
	end
end

local function landDeathRate(current: View, stats: Stats, played: number)
	local settings = Config.LevelCard.Stats
	stats.deathValue.Position = stats.deathBase
	stats.deathValue.TextColor3 = settings.DeathColor
	stats.deathScale.Scale = settings.PopScale
	tween(stats.deathScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	stats.deathStroke.Color = settings.DeathColor
	tween(stats.deathStroke, 0.5, { Color = settings.DeathGlowColor }, Enum.EasingStyle.Quad)
	playHit(settings.HitVolumeScale)
	later(0.5, played, function()
		pulseDeathRate(current, stats)
	end)
end

local function countDeathRate(current: View, stats: Stats, played: number, low: number, high: number)
	local settings = Config.LevelCard.Stats
	fadeIn(current, stats.deathCaption, 0.35)
	fadeIn(current, stats.deathValue, 0.15)
	fadeIn(current, stats.meter, 0.35)
	fadeIn(current, stats.meterRange, 0.35)
	fadeIn(current, stats.meterFill, 0.15)
	task.spawn(function()
		local started = os.clock()
		while token == played do
			local alpha = math.clamp((os.clock() - started) / math.max(settings.CountSeconds, 0.05), 0, 1)
			local eased = 1 - (1 - alpha) ^ 4
			local jitter = settings.CountJitter * (1 - alpha)
			stats.deathValue.Text = formatRate(low * eased, high * eased)
			stats.deathValue.TextColor3 = settings.DeathStartColor:Lerp(settings.DeathColor, eased)
			stats.deathValue.Position = stats.deathBase + UDim2.fromOffset(random:NextNumber(-jitter, jitter), random:NextNumber(-jitter, jitter))
			stats.meterFill.Size = UDim2.fromScale(low / 100 * eased, 1)
			if alpha >= 1 then
				landDeathRate(current, stats, played)
				return
			end
			task.wait()
		end
	end)
end

local function revealRarity(current: View, stats: Stats, played: number)
	local settings = Config.LevelCard.Stats
	fadeIn(current, stats.rarityCaption, 0.35)
	stats.badge.BackgroundTransparency = settings.BadgeFlashTransparency
	tween(stats.badge, settings.BadgePopSeconds + 0.3, { BackgroundTransparency = shownValue(current, stats.badge) }, Enum.EasingStyle.Quad)
	tween(stats.badgeStroke, 0.2, { Transparency = shownValue(current, stats.badgeStroke) }, Enum.EasingStyle.Quad)
	fadeIn(current, stats.badgeLabel, 0.2)
	fadeIn(current, stats.shine, 0)
	stats.badgeScale.Scale = settings.BadgePopScale
	tween(stats.badgeScale, settings.BadgePopSeconds, { Scale = 1 }, Enum.EasingStyle.Back)
	task.spawn(function()
		task.wait(settings.BadgePopSeconds * 0.5)
		while token == played do
			stats.shineGradient.Offset = Vector2.new(-1, 0)
			tween(stats.shineGradient, settings.ShineSeconds, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			task.wait(settings.ShineInterval)
		end
	end)
end

local function revealStats(current: View, plan: StatsPlan, played: number)
	local stats = current.stats
	if not stats then
		return
	end
	local settings = Config.LevelCard.Stats
	if stats.divider.Visible then
		fadeIn(current, stats.divider, settings.DividerSeconds)
		tween(stats.divider, settings.DividerSeconds, { Size = stats.dividerSize })
	end
	local low, high = plan.low, plan.high
	if low and high then
		countDeathRate(current, stats, played, low, high)
	end
	if plan.rarity then
		later(if low then settings.RarityDelay else 0, played, function()
			revealRarity(current, stats, played)
		end)
	end
end

local function fadeOut(current: View, seconds: number, played: number)
	fadeTheme(current, seconds)
	for _, entry in current.faded do
		tween(entry.instance, seconds, { [entry.property] = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	if current.caption then
		tween(current.caption, seconds, { Position = current.captionBase - UDim2.fromScale(0, Config.LevelCard.CaptionLift) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	later(seconds, played, function()
		current.gui.Enabled = false
		conceal(current)
	end)
end

function LevelCardController.play(mapKey: string): number
	local level = (Config.Maps.Levels :: any)[mapKey]
	local current = bind()
	if not level or not current then
		return 0
	end
	local settings = Config.LevelCard
	token += 1
	local played = token
	if current.title then
		current.title.Text = level.DisplayName
	end
	if current.caption then
		current.caption.Text = string.upper(level.Caption or "")
		current.caption.Visible = (level.Caption or "") ~= ""
	end
	if current.subtitle then
		current.subtitle.Text = level.Subtitle or ""
		current.subtitle.Visible = (level.Subtitle or "") ~= ""
	end
	local plan = prepareStats(current, level)
	local theme = themeFor(level)
	applyThemeColors(current, theme)
	conceal(current)
	current.gui.Enabled = true
	buildTheme(current, theme, played)

	fadeIn(current, current.icon, settings.IconSeconds)
	later(settings.CaptionDelay, played, function()
		local caption = current.caption
		if caption then
			fadeIn(current, caption, settings.CaptionSeconds)
			tween(caption, settings.CaptionSeconds, { Position = current.captionBase })
		end
	end)
	later(settings.RuleDelay, played, function()
		local rule = current.rule
		if rule then
			fadeIn(current, rule, settings.RuleSeconds * 0.5)
			tween(rule, settings.RuleSeconds, { Size = current.ruleSize })
		end
	end)
	later(settings.TitleDelay, played, function()
		typeTitle(current, played)
	end)
	later(settings.SubtitleDelay, played, function()
		fadeIn(current, current.subtitle, settings.SubtitleSeconds)
	end)
	if plan then
		later(settings.Stats.Delay, played, function()
			revealStats(current, plan, played)
		end)
	end
	later(settings.HoldSeconds, played, function()
		fadeOut(current, settings.FadeSeconds, played)
	end)
	return settings.HoldSeconds + settings.FadeSeconds
end

function LevelCardController.hide(seconds: number?)
	local current = view
	if not current then
		return
	end
	token += 1
	fadeOut(current, seconds or 0, token)
	if not seconds or seconds <= 0 then
		current.gui.Enabled = false
		conceal(current)
	end
end

function LevelCardController.start()
	if isStarted then
		return
	end
	isStarted = true
end

function LevelCardController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	LevelCardController.hide(0)
	view = nil
end

return LevelCardController
