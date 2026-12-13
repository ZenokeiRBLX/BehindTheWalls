local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local CutscenePhone = {}

local GUI_NAME = "CutscenePhone"
local LIGHT_NAME = "CutscenePhoneGlow"
local THEM = "Them"
local SPRING_STIFFNESS = 340
local SPRING_DAMPING = 19
local SPRING_STEP = 1 / 120
local MAX_SPRING_STEPS = 12
local MIN_SCALE = 0.001
local TEXT_SLACK = 4
local LINE_HEIGHT = 1.25
local FALLBACK_CHAR_WIDTH = 0.52
local SOUND_LIFETIME = 5
local RNG = Random.new()

type Fade = {
	instance: Instance,
	property: string,
	base: number,
}

type Item = {
	frame: Frame,
	scale: UIScale,
	height: number,
	incoming: boolean,
	y: number,
	targetY: number,
	pop: number,
	popVelocity: number,
	fades: { Fade },
	dots: { Frame }?,
	dotX: { number }?,
}

type Chat = {
	rig: Model,
	screens: { BasePart },
	originalColor: Color3,
	originalMaterial: Enum.Material,
	light: PointLight,
	gui: BillboardGui,
	canvas: Frame,
	canvasScale: UIScale,
	header: Frame,
	headerFades: { Fade },
	headerHeight: number,
	headerY: number,
	headerTarget: number,
	items: { Item },
	typing: Item?,
	bounds: { [number]: Vector2 },
	ready: boolean,
	showAt: number,
	appear: number,
	appearVelocity: number,
	entry: number,
	phase: string,
	phaseEndsAt: number,
	flash: number,
	dropAt: number?,
	connection: RBXScriptConnection?,
}

local chat: Chat? = nil
local warned = false

local function settings()
	return Config.Cutscene.Phone
end

local function fontFace(weight: Enum.FontWeight): Font
	return Font.new(settings().Font, weight)
end

local function canvasHeight(): number
	local look = settings()
	return look.Design.Width * look.Size[2] / look.Size[1]
end

local function maxTextWidth(): number
	local look = settings()
	return look.Design.Width * look.BubbleMaxWidth - look.BubblePadding[1] * 2
end

local function findScreen(rig: Model): BasePart?
	local look = settings()
	local phone: Instance? = rig:FindFirstChild(look.ModelName, true)
	if not phone then
		for _, descendant in rig:GetDescendants() do
			if descendant:IsA("Model") and descendant.Name:lower():find("phone") then
				phone = descendant
				break
			end
		end
	end
	if not phone then
		return nil
	end
	local screen = phone:FindFirstChild(look.ScreenName, true)
	if screen and screen:IsA("BasePart") then
		return screen
	end
	if phone:IsA("BasePart") then
		return phone
	end
	return phone:FindFirstChildWhichIsA("BasePart", true)
end

local function ensureLight(screen: BasePart): PointLight
	local existing = screen:FindFirstChild(LIGHT_NAME)
	if existing and existing:IsA("PointLight") then
		return existing
	end
	local light = settings().Light
	local glow = Instance.new("PointLight")
	glow.Name = LIGHT_NAME
	glow.Color = light.Color
	glow.Range = light.Range
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = screen
	return glow
end

local function lightScreen(state: Chat, screen: BasePart)
	local look = settings().Screen
	if not table.find(state.screens, screen) then
		table.insert(state.screens, screen)
	end
	screen.Color = look.Color
	screen.Material = look.Material
	state.light = ensureLight(screen)
end

local function measure(text: string): Vector2
	local look = settings()
	local width = maxTextWidth()
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = fontFace(Enum.FontWeight.Bold)
	params.Size = look.TextSize
	params.Width = width
	local ok, bounds = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	if ok and typeof(bounds) == "Vector2" and bounds.X > 0 then
		return bounds
	end
	local estimate = #text * look.TextSize * FALLBACK_CHAR_WIDTH
	local lines = math.max(math.ceil(estimate / width), 1)
	return Vector2.new(math.min(estimate, width), lines * look.TextSize * LINE_HEIGHT)
end

local function playSound(name: string?, volumeScale: number)
	local template = if name then SoundService:FindFirstChild(name) else nil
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
	Debris:AddItem(sound, SOUND_LIFETIME)
end

local function applyFades(fades: { Fade }, alpha: number)
	for _, fade in fades do
		(fade.instance :: any)[fade.property] = 1 - (1 - fade.base) * alpha
	end
end

local function addCorner(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function makeLabel(parent: Instance, text: string, size: number, weight: Enum.FontWeight, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextSize = size
	label.FontFace = fontFace(weight)
	label.TextColor3 = color
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = parent
	return label
end

local function newItem(state: Chat, incoming: boolean, width: number, height: number, color: Color3): Item
	local look = settings()
	local design = look.Design
	local anchor = if incoming then Vector2.new(0, 1) else Vector2.new(1, 1)
	local frame = Instance.new("Frame")
	frame.Name = if incoming then "Incoming" else "Outgoing"
	frame.AnchorPoint = anchor
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	addCorner(frame, UDim.new(0, look.CornerRadius))
	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = anchor
	tail.Position = UDim2.fromScale(anchor.X, 1)
	tail.Size = UDim2.fromOffset(look.CornerRadius, look.CornerRadius)
	tail.BackgroundColor3 = color
	tail.BorderSizePixel = 0
	tail.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Scale = MIN_SCALE
	scale.Parent = frame
	local startY = canvasHeight() - design.Padding
	frame.Position = UDim2.fromOffset(if incoming then design.Padding else design.Width - design.Padding, startY)
	frame.Parent = state.canvas
	return {
		frame = frame,
		scale = scale,
		height = height,
		incoming = incoming,
		y = startY,
		targetY = startY,
		pop = 0,
		popVelocity = 0,
		fades = {
			{ instance = frame, property = "BackgroundTransparency", base = 0 },
			{ instance = tail, property = "BackgroundTransparency", base = 0 },
		},
		dots = nil,
		dotX = nil,
	}
end

local function messageItem(state: Chat, incoming: boolean, text: string, bounds: Vector2): Item
	local look = settings()
	local padding = look.BubblePadding
	local textWidth = math.ceil(bounds.X) + TEXT_SLACK
	local textHeight = math.ceil(bounds.Y)
	local color = if incoming then look.TheirColor else look.MyColor
	local item = newItem(state, incoming, textWidth + padding[1] * 2, textHeight + padding[2] * 2, color)
	local label = makeLabel(item.frame, text, look.TextSize, Enum.FontWeight.Bold, look.TextColor)
	label.Position = UDim2.fromOffset(padding[1], padding[2])
	label.Size = UDim2.fromOffset(textWidth, textHeight)
	label.ZIndex = 2
	table.insert(item.fades, { instance = label, property = "TextTransparency", base = 0 })
	return item
end

local function typingItem(state: Chat): Item
	local look = settings()
	local typing = look.Typing
	local padding = look.BubblePadding
	local width = typing.DotSize * 3 + typing.DotGap * 2 + padding[1] * 2
	local height = math.ceil(look.TextSize * LINE_HEIGHT) + padding[2] * 2
	local item = newItem(state, true, width, height, look.TypingColor)
	local dots: { Frame } = {}
	local dotX: { number } = {}
	for index = 1, 3 do
		local x = padding[1] + (index - 1) * (typing.DotSize + typing.DotGap)
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.new(0, x, 0.5, 0)
		dot.Size = UDim2.fromOffset(typing.DotSize, typing.DotSize)
		dot.BackgroundColor3 = look.TextColor
		dot.BorderSizePixel = 0
		dot.ZIndex = 2
		addCorner(dot, UDim.new(0.5, 0))
		dot.Parent = item.frame
		table.insert(dots, dot)
		table.insert(dotX, x)
	end
	item.dots = dots
	item.dotX = dotX
	return item
end

local function layout(state: Chat)
	local design = settings().Design
	local y = canvasHeight() - design.Padding
	for index = #state.items, 1, -1 do
		local item = state.items[index]
		item.targetY = y
		y -= item.height + design.Gap
	end
	state.headerTarget = math.max(y + design.Gap - design.HeaderGap - state.headerHeight, design.Padding)
end

local function setTyping(state: Chat, visible: boolean)
	local current = state.typing
	if visible and not current then
		local item = typingItem(state)
		table.insert(state.items, item)
		state.typing = item
		layout(state)
	elseif not visible and current then
		local index = table.find(state.items, current)
		if index then
			table.remove(state.items, index)
		end
		current.frame:Destroy()
		state.typing = nil
		layout(state)
	end
end

local function post(state: Chat, index: number, text: string, incoming: boolean)
	local look = settings()
	local item = messageItem(state, incoming, text, state.bounds[index] or measure(text))
	table.insert(state.items, item)
	layout(state)
	if incoming then
		state.flash = 1
		playSound(look.Audio.ReceiveName, look.Audio.VolumeScale)
	else
		playSound(look.Audio.SendName, look.Audio.VolumeScale)
	end
end

local function advance(state: Chat, now: number)
	if not state.ready then
		return
	end
	local entries = settings().Messages
	while state.phase ~= "done" and now >= state.phaseEndsAt do
		local entry = entries[state.entry]
		if not entry then
			state.phase = "done"
			break
		end
		local incoming = entry.from == THEM
		if state.phase == "wait" then
			local typing = if incoming then entry.typing or 0 else 0
			if typing > 0 then
				setTyping(state, true)
				state.phase = "typing"
				state.phaseEndsAt = now + typing
				continue
			end
		end
		setTyping(state, false)
		if entry.text then
			post(state, state.entry, entry.text, incoming)
		end
		state.entry += 1
		local nextEntry = entries[state.entry]
		if not nextEntry then
			state.phase = "done"
			break
		end
		state.phase = "wait"
		state.phaseEndsAt = now + math.max(nextEntry.delay or 0, 0)
	end
end

local function spring(value: number, velocity: number, target: number, dt: number): (number, number)
	velocity += (SPRING_STIFFNESS * (target - value) - SPRING_DAMPING * velocity) * dt
	return value + velocity * dt, velocity
end

local function screenScale(state: Chat): number
	local look = settings()
	local design = look.Design
	local natural = state.gui.AbsoluteSize.X / design.Width
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize.Y else 0
	if viewport <= 0 then
		return natural
	end
	local height = canvasHeight()
	return math.clamp(natural, viewport * look.MinScreenHeight / height, viewport * look.MaxScreenHeight / height)
end

local function update(state: Chat, dt: number)
	local look = settings()
	local design = look.Design
	local now = os.clock()
	local started = now >= state.showAt
	if started then
		advance(state, now)
	end

	local glitchAlpha = 1
	local jitter = 0
	local shown = true
	local dropAt = state.dropAt
	if dropAt then
		local glitch = look.Glitch
		local elapsed = now - dropAt
		local progress = math.clamp((elapsed - glitch.HoldSeconds) / math.max(glitch.Seconds, 0.01), 0, 1)
		if progress >= 1 then
			CutscenePhone.stop()
			return
		end
		local strength = 0.35 + 0.65 * progress
		glitchAlpha = 1 - progress * progress
		jitter = RNG:NextNumber(-1, 1) * glitch.Jitter * strength
		shown = RNG:NextNumber() > glitch.FlickerChance * strength
	end

	local steps = math.clamp(math.ceil(dt / SPRING_STEP), 1, MAX_SPRING_STEPS)
	local step = dt / steps
	for _ = 1, steps do
		state.appear, state.appearVelocity = spring(state.appear, state.appearVelocity, if started then 1 else 0, step)
		for _, item in state.items do
			item.pop, item.popVelocity = spring(item.pop, item.popVelocity, 1, step)
		end
	end

	local appear = math.max(state.appear, 0)
	local visibility = math.clamp(appear * 1.5, 0, 1) * glitchAlpha
	state.canvasScale.Scale = math.max(screenScale(state) * appear, MIN_SCALE)
	state.canvas.Position = UDim2.new(0, jitter, 1, 0)
	state.canvas.Visible = shown and appear > 0.01
	local float = math.sin(now * look.FloatSpeed) * look.FloatAmount
	local reach = math.clamp(appear, 0, 1.2)
	state.gui.StudsOffset = Vector3.new(look.Offset[1] * reach, look.Offset[2] * reach + float, 0)

	local blend = 1 - math.exp(-design.Smoothing * dt)
	state.headerY += (state.headerTarget - state.headerY) * blend
	state.header.Position = UDim2.fromOffset(design.Padding, state.headerY)
	applyFades(state.headerFades, visibility)
	local headerBottom = state.headerY + state.headerHeight

	local typing = look.Typing
	for _, item in state.items do
		item.y += (item.targetY - item.y) * blend
		item.frame.Position = UDim2.fromOffset(if item.incoming then design.Padding else design.Width - design.Padding, item.y)
		item.scale.Scale = math.max(item.pop, MIN_SCALE)
		local top = item.y - item.height
		local layoutAlpha = math.clamp((top - headerBottom + design.FadeRange) / design.FadeRange, 0, 1)
		local alpha = layoutAlpha * math.clamp(item.pop * 1.5, 0, 1) * visibility
		item.frame.Visible = alpha > 0.01
		applyFades(item.fades, alpha)
		local dots = item.dots
		local dotX = item.dotX
		if dots and dotX then
			for index, dot in dots do
				local wave = math.max(math.sin(now * typing.Speed - index * typing.Stagger), 0)
				dot.Position = UDim2.new(0, dotX[index], 0.5, -wave * typing.Lift)
				dot.BackgroundTransparency = 1 - (0.45 + 0.55 * wave) * alpha
			end
		end
	end

	local light = look.Light
	state.flash = math.max(state.flash - dt / math.max(light.FlashSeconds, 0.05), 0)
	local brightness = light.Brightness + (light.FlashBrightness - light.Brightness) * state.flash * state.flash
	state.light.Brightness = brightness * glitchAlpha * (if shown then 1 else 0.2)
end

function CutscenePhone.isActive(): boolean
	return chat ~= nil
end

function CutscenePhone.start(rig: Model)
	CutscenePhone.stop()
	local look = settings()
	local design = look.Design
	local screen = findScreen(rig)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not screen or not playerGui then
		if not warned then
			warned = true
			warn(("CutscenePhone: no %s found on %s"):format(look.ModelName, rig:GetFullName()))
		end
		return
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = GUI_NAME
	gui.Adornee = screen
	gui.Size = UDim2.fromScale(look.Size[1], look.Size[2])
	gui.SizeOffset = Vector2.new(0.5, 0.5)
	gui.AlwaysOnTop = look.AlwaysOnTop
	gui.LightInfluence = 0
	gui.MaxDistance = look.MaxDistance
	gui.ClipsDescendants = false
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.AnchorPoint = Vector2.new(0, 1)
	canvas.Position = UDim2.fromScale(0, 1)
	canvas.Size = UDim2.fromOffset(design.Width, canvasHeight())
	canvas.BackgroundTransparency = 1
	canvas.Visible = false
	canvas.Parent = gui
	local canvasScale = Instance.new("UIScale")
	canvasScale.Scale = MIN_SCALE
	canvasScale.Parent = canvas

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	local headerHeight = look.TitleSize + look.HeaderSpacing + look.ContactSize
	header.Size = UDim2.fromOffset(design.Width - design.Padding * 2, headerHeight)
	header.Parent = canvas
	local headerFades: { Fade } = {}
	for _, line in {
		{ text = look.Title, size = look.TitleSize, weight = Enum.FontWeight.Heavy, y = 0 },
		{ text = look.Contact, size = look.ContactSize, weight = Enum.FontWeight.Bold, y = look.TitleSize + look.HeaderSpacing },
	} do
		local label = makeLabel(header, line.text, line.size, line.weight, look.HeaderColor)
		label.TextWrapped = false
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Size = UDim2.new(1, 0, 0, line.size)
		label.Position = UDim2.fromOffset(0, line.y)
		local stroke = Instance.new("UIStroke")
		stroke.Color = look.StrokeColor
		stroke.Thickness = look.StrokeThickness
		stroke.Parent = label
		table.insert(headerFades, { instance = label, property = "TextTransparency", base = 0 })
		table.insert(headerFades, { instance = stroke, property = "Transparency", base = 0 })
	end

	local now = os.clock()
	local showAt = now + math.max(look.StartDelay, 0)
	local first = look.Messages[1]
	local state: Chat = {
		rig = rig,
		screens = {},
		originalColor = screen.Color,
		originalMaterial = screen.Material,
		light = ensureLight(screen),
		gui = gui,
		canvas = canvas,
		canvasScale = canvasScale,
		header = header,
		headerFades = headerFades,
		headerHeight = headerHeight,
		headerY = 0,
		headerTarget = 0,
		items = {},
		typing = nil,
		bounds = {},
		ready = false,
		showAt = showAt,
		appear = 0,
		appearVelocity = 0,
		entry = 1,
		phase = if first then "wait" else "done",
		phaseEndsAt = showAt + (if first then math.max(first.delay or 0, 0) else 0),
		flash = 0,
		dropAt = nil,
		connection = nil,
	}
	lightScreen(state, screen)
	layout(state)
	state.headerY = state.headerTarget
	header.Position = UDim2.fromOffset(design.Padding, state.headerY)
	gui.Parent = playerGui
	chat = state

	task.spawn(function()
		for index, entry in look.Messages do
			if entry.text then
				local bounds = measure(entry.text)
				if chat ~= state then
					return
				end
				state.bounds[index] = bounds
			end
		end
		state.ready = true
	end)

	state.connection = RunService.RenderStepped:Connect(function(dt)
		if chat == state then
			update(state, dt)
		end
	end)
end

function CutscenePhone.swap(previous: Model, replacement: Model)
	local state = chat
	if not state or state.rig ~= previous then
		return
	end
	state.rig = replacement
	local screen = findScreen(replacement)
	if not screen then
		return
	end
	lightScreen(state, screen)
	state.gui.Adornee = screen
end

function CutscenePhone.drop(rig: Model)
	local state = chat
	if not state or state.rig ~= rig or state.dropAt then
		return
	end
	local look = settings()
	state.dropAt = os.clock()
	state.phase = "done"
	setTyping(state, false)
	playSound(look.Audio.DropName, look.Audio.DropVolumeScale)
end

function CutscenePhone.stop()
	local state = chat
	if not state then
		return
	end
	chat = nil
	if state.connection then
		state.connection:Disconnect()
		state.connection = nil
	end
	state.gui:Destroy()
	for _, screen in state.screens do
		screen.Color = state.originalColor
		screen.Material = state.originalMaterial
		local glow = screen:FindFirstChild(LIGHT_NAME)
		if glow then
			glow:Destroy()
		end
	end
end

return CutscenePhone
