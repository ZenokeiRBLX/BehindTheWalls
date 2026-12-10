local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local LivesController = {}

local SHAKE_STEP = 0.045
local SPLIT_SECONDS = 0.1
local DOT_SECONDS = 0.4
local GHOST_DELAY = 0.35
local GHOST_SECONDS = 0.6
local BREAK_STAGGER = 0.25

type Screen = {
	gui: ScreenGui,
	root: CanvasGroup,
	title: TextLabel,
	titleScale: UIScale,
	hearts: Frame,
	caption: TextLabel,
	footer: TextLabel,
}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local screen: Screen? = nil
local token = 0
local aliveLives: number? = nil
local currentHumanoid: Humanoid? = nil

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local info = TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end

local function later(delay: number, played: number, callback: () -> ())
	task.delay(delay, function()
		if token == played then
			callback()
		end
	end)
end

local function readLives(): number?
	local value = Players.LocalPlayer:GetAttribute(Config.Lives.Attribute)
	return if typeof(value) == "number" then math.max(math.floor(value), 0) else nil
end

local function playSound(name: string, volumeScale: number)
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

local function newLabel(name: string, parent: Instance, weight: Enum.FontWeight, color: Color3, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.7, height)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new(Config.Lives.Screen.Font, weight)
	label.TextScaled = true
	label.TextColor3 = color
	label.TextTransparency = 1
	label.Text = ""
	label.Parent = parent
	return label
end

local function build(): Screen?
	local current = screen
	if current and current.gui.Parent then
		return current
	end
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local settings = Config.Lives.Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = settings.GuiName
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = settings.DisplayOrder
	gui.Enabled = false

	local root = Instance.new("CanvasGroup")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BorderSizePixel = 0
	root.BackgroundColor3 = settings.BackdropColor
	root.BackgroundTransparency = settings.BackdropTransparency
	root.GroupTransparency = 1
	root.Parent = gui

	local vignette = Instance.new("Frame")
	vignette.Name = "Vignette"
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BorderSizePixel = 0
	vignette.BackgroundColor3 = Color3.new(0, 0, 0)
	local vignetteFade = Instance.new("UIGradient")
	vignetteFade.Rotation = 90
	vignetteFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.35, 1),
		NumberSequenceKeypoint.new(0.65, 1),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	vignetteFade.Parent = vignette
	vignette.Parent = root

	local title = newLabel("Title", root, Enum.FontWeight.Bold, settings.TitleColor, 0.4, 0.15)
	local titleShade = Instance.new("UIGradient")
	titleShade.Rotation = 90
	titleShade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 120))
	titleShade.Parent = title
	local titleScale = Instance.new("UIScale")
	titleScale.Parent = title

	local hearts = Instance.new("Frame")
	hearts.Name = "Hearts"
	hearts.AnchorPoint = Vector2.new(0.5, 0.5)
	hearts.Position = UDim2.fromScale(0.5, 0.535)
	hearts.Size = UDim2.fromScale(0.6, 0.075)
	hearts.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.012, 0)
	layout.Parent = hearts
	hearts.Parent = root

	local caption = newLabel("Caption", root, Enum.FontWeight.SemiBold, settings.CaptionColor, 0.62, 0.045)
	local footer = newLabel("Footer", root, Enum.FontWeight.Regular, settings.CaptionColor, 0.675, 0.03)

	gui.Parent = playerGui
	local created: Screen = {
		gui = gui,
		root = root,
		title = title,
		titleScale = titleScale,
		hearts = hearts,
		caption = caption,
		footer = footer,
	}
	screen = created
	return created
end

local function reset(current: Screen)
	current.root.GroupTransparency = 1
	current.title.TextTransparency = 1
	current.titleScale.Scale = 1
	current.caption.TextTransparency = 1
	current.footer.TextTransparency = 1
	current.footer.Text = ""
	for _, slot in current.hearts:GetChildren() do
		if slot:IsA("GuiObject") then
			slot:Destroy()
		end
	end
end

local function newHeart(parent: Frame, index: number): ImageLabel
	local settings = Config.Lives.Screen
	local slot = Instance.new("Frame")
	slot.Name = "Heart" .. index
	slot.LayoutOrder = index
	slot.BackgroundTransparency = 1
	slot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	slot.Size = UDim2.fromScale(1, 1)
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = settings.HeartImage
	image.ImageColor3 = settings.HeartColor
	image.ImageTransparency = 1
	image.Parent = slot
	slot.Parent = parent
	return image
end

local function shatter(image: ImageLabel, slot: Instance, side: number)
	local settings = Config.Lives.Screen
	local half = Instance.new("CanvasGroup")
	half.Name = if side < 0 then "LeftHalf" else "RightHalf"
	half.BackgroundTransparency = 1
	half.Size = UDim2.fromScale(0.5, 1)
	half.Position = UDim2.fromScale(if side < 0 then 0 else 0.5, 0)
	local piece = image:Clone()
	piece.AnchorPoint = Vector2.zero
	piece.Rotation = 0
	piece.Size = UDim2.fromScale(2, 1)
	piece.Position = UDim2.fromScale(if side < 0 then 0 else -1, 0)
	piece.ImageColor3 = settings.HeartColor
	piece.ImageTransparency = 0
	piece.Parent = half
	half.Parent = slot
	local start = half.Position
	tween(half, SPLIT_SECONDS, {
		Position = start + UDim2.fromScale(side * settings.BreakSplit, 0),
		Rotation = side * settings.BreakDegrees * 0.2,
	}, Enum.EasingStyle.Quad)
	task.delay(SPLIT_SECONDS, function()
		if not half.Parent then
			return
		end
		tween(half, settings.BreakSeconds, {
			Position = start + UDim2.fromScale(side * settings.BreakSpread, settings.BreakDrop),
			Rotation = side * settings.BreakDegrees,
			GroupTransparency = 1,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(piece, settings.BreakSeconds, { ImageColor3 = settings.LostColor }, Enum.EasingStyle.Quad)
	end)
	task.delay(SPLIT_SECONDS + settings.BreakSeconds, function()
		half:Destroy()
	end)
end

local function breakHeart(image: ImageLabel, played: number)
	local settings = Config.Lives.Screen
	local slot = image.Parent
	if not slot then
		return
	end
	task.spawn(function()
		image.ImageColor3 = Color3.new(1, 1, 1)
		for _, degrees in settings.BreakShakeDegrees do
			if token ~= played then
				return
			end
			image.Rotation = degrees
			task.wait(SHAKE_STEP)
		end
		if token ~= played or not image.Parent then
			return
		end
		playSound(settings.Audio.CrackName, settings.Audio.CrackVolumeScale)
		shatter(image, slot, -1)
		shatter(image, slot, 1)
		image.Rotation = 0
		image.ImageColor3 = settings.LostColor
		image.ImageTransparency = 1
		later(GHOST_DELAY, played, function()
			tween(image, GHOST_SECONDS, { ImageTransparency = settings.LostTransparency }, Enum.EasingStyle.Quad)
		end)
	end)
end

local function revealHearts(current: Screen, before: number, remaining: number, played: number)
	local settings = Config.Lives.Screen
	for index = 1, math.max(Config.Lives.Start, before) do
		local image = newHeart(current.hearts, index)
		local lostEarlier = index > before
		image.ImageColor3 = if lostEarlier then settings.LostColor else settings.HeartColor
		later(settings.HeartsDelay + (index - 1) * settings.HeartStagger, played, function()
			image.Size = UDim2.fromScale(0.3, 0.3)
			tween(image, settings.HeartPopSeconds, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
			tween(image, settings.HeartPopSeconds * 0.6, { ImageTransparency = if lostEarlier then settings.LostTransparency else 0 }, Enum.EasingStyle.Quad)
		end)
		if index > remaining and index <= before then
			later(settings.BreakDelay + (index - remaining - 1) * BREAK_STAGGER, played, function()
				breakHeart(image, played)
			end)
		end
	end
end

local function flickerTitle(current: Screen, played: number)
	task.spawn(function()
		for _, frame in Config.Lives.Screen.TitleFlicker do
			if token ~= played then
				return
			end
			current.title.TextTransparency = frame[1]
			task.wait(frame[2])
		end
		if token == played then
			current.title.TextTransparency = 0
		end
	end)
end

local function animateFooter(current: Screen, played: number)
	local settings = Config.Lives.Screen
	tween(current.footer, 0.5, { TextTransparency = 0.25 }, Enum.EasingStyle.Quad)
	task.spawn(function()
		local dots = 0
		while token == played do
			current.footer.Text = settings.ReturnText .. string.rep(".", dots)
			dots = (dots + 1) % 4
			task.wait(DOT_SECONDS)
		end
	end)
end

local function captionFor(remaining: number): string
	local settings = Config.Lives.Screen
	if remaining <= 0 then
		return settings.OutText
	end
	if remaining == 1 then
		return settings.LastLifeText
	end
	return settings.RemainingFormat:format(remaining)
end

local function show(before: number, remaining: number)
	local current = build()
	if not current then
		return
	end
	local settings = Config.Lives.Screen
	token += 1
	local played = token
	reset(current)
	current.gui.Enabled = true
	tween(current.root, settings.FadeInSeconds, { GroupTransparency = 0 }, Enum.EasingStyle.Quad)
	current.title.Text = if remaining <= 0 then settings.GameOverTitle else settings.Title
	current.caption.Text = captionFor(remaining)
	later(settings.TitleDelay, played, function()
		current.titleScale.Scale = settings.TitleZoom
		tween(current.titleScale, settings.TitleSeconds, { Scale = 1 })
		playSound(settings.Audio.HitName, settings.Audio.HitVolumeScale)
		flickerTitle(current, played)
	end)
	revealHearts(current, before, remaining, played)
	later(settings.CaptionDelay, played, function()
		tween(current.caption, settings.CaptionSeconds, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
	end)
	if remaining <= 0 then
		later(settings.ReturnDelay, played, function()
			animateFooter(current, played)
		end)
	end
end

local function hide(seconds: number)
	local current = screen
	if not current or not current.gui.Enabled then
		return
	end
	token += 1
	local played = token
	tween(current.root, seconds, { GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	later(seconds, played, function()
		current.gui.Enabled = false
		reset(current)
	end)
end

local function onDied()
	if not isStarted then
		return
	end
	local settings = Config.Lives.Screen
	local diedAt = os.clock()
	local before = aliveLives or readLives() or Config.Lives.Start
	task.spawn(function()
		local value = readLives()
		while (value == nil or value >= before) and os.clock() - diedAt < settings.AttributeWait do
			task.wait()
			value = readLives()
		end
		local remaining = if value ~= nil and value < before then value else math.max(before - 1, 0)
		task.wait(math.max(settings.Delay - (os.clock() - diedAt), 0))
		if isStarted then
			show(before, remaining)
		end
	end)
end

local function onLivesChanged()
	local humanoid = currentHumanoid
	if humanoid and humanoid.Parent and humanoid.Health > 0 then
		aliveLives = readLives()
	end
end

local function watchCharacter(character: Model)
	hide(Config.Lives.Screen.FadeOutSeconds)
	aliveLives = readLives()
	currentHumanoid = nil
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	currentHumanoid = humanoid
	humanoid.Died:Once(onDied)
end

function LivesController.start()
	if isStarted then
		return
	end
	isStarted = true
	local player = Players.LocalPlayer
	table.insert(connections, player.CharacterAdded:Connect(watchCharacter))
	table.insert(connections, player:GetAttributeChangedSignal(Config.Lives.Attribute):Connect(onLivesChanged))
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

function LivesController.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	token += 1
	local current = screen
	if current then
		current.gui:Destroy()
		screen = nil
	end
	aliveLives = nil
	currentHumanoid = nil
end

return LivesController
