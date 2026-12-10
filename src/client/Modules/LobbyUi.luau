local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local LobbyUi = {}

local UI = Config.Lobby.Ui
local FIT_NAME = "Fit"
local HOVER_SOUND = "UI_HIGHLIGHT"
local CLICK_SOUND = "UI_CLICK"

local authoredSizes: { [GuiObject]: Vector2 } = setmetatable({}, { __mode = "k" }) :: any

export type ButtonOptions = {
	scale: boolean?,
	silent: boolean?,
	enabled: (() -> boolean)?,
}

LobbyUi.HoverSound = HOVER_SOUND
LobbyUi.ClickSound = CLICK_SOUND

function LobbyUi.font(weight: Enum.FontWeight): Font
	return Font.new(UI.Font, weight)
end

function LobbyUi.tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local info = TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end

function LobbyUi.playSound(name: string)
	local sound = SoundService:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

function LobbyUi.viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1920, 1080)
end

function LobbyUi.usable(): Vector2
	local viewport = LobbyUi.viewport()
	local topLeft, bottomRight = GuiService:GetGuiInset()
	return Vector2.new(math.max(viewport.X - topLeft.X - bottomRight.X, 1), math.max(viewport.Y - topLeft.Y - bottomRight.Y, 1))
end

local function ceiling(): number
	return math.max(LobbyUi.viewport().Y / UI.FitHeight, UI.FitMinimum)
end

function LobbyUi.fit(reference: Vector2): number
	local usable = LobbyUi.usable()
	local limit = math.min(usable.X * UI.FitWidthShare / math.max(reference.X, 1), usable.Y * UI.FitHeightShare / math.max(reference.Y, 1))
	return math.min(limit, ceiling())
end

function LobbyUi.reference(gui: GuiObject): Vector2
	local known = authoredSizes[gui]
	if known then
		return known
	end
	local size = gui.Size
	local reference = Vector2.new(math.max(size.X.Offset, 1), math.max(size.Y.Offset, 1))
	authoredSizes[gui] = reference
	return reference
end

function LobbyUi.fitScale(gui: GuiObject): UIScale
	local existing = gui:FindFirstChild(FIT_NAME)
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = FIT_NAME
	scale.Parent = gui
	return scale
end

function LobbyUi.fitOf(gui: GuiObject): number
	return LobbyUi.fit(LobbyUi.reference(gui))
end

function LobbyUi.fitScrolling(gui: GuiObject): number
	local reference = LobbyUi.reference(gui)
	local usable = LobbyUi.usable()
	local scale = math.min(usable.X * UI.FitWidthShare / reference.X, ceiling())
	local height = math.min(reference.Y, usable.Y * UI.FitHeightShare / scale)
	if height < UI.FitShortHeight then
		height = math.min(reference.Y, UI.FitShortHeight)
		scale = usable.Y * UI.FitHeightShare / height
	end
	gui.Size = UDim2.new(gui.Size.X.Scale, reference.X, 0, height)
	return scale
end

function LobbyUi.onViewportChanged(callback: () -> ()): () -> ()
	local sizeConnection: RBXScriptConnection? = nil
	local function watch()
		if sizeConnection then
			sizeConnection:Disconnect()
			sizeConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			sizeConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(callback)
		end
		callback()
	end
	local cameraConnection = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
	return function()
		cameraConnection:Disconnect()
		if sizeConnection then
			sizeConnection:Disconnect()
		end
	end
end

function LobbyUi.findStroke(gui: Instance, name: string?): UIStroke?
	local named = gui:FindFirstChild(name or "Stroke")
	if named and named:IsA("UIStroke") then
		return named
	end
	return gui:FindFirstChildOfClass("UIStroke")
end

function LobbyUi.bindButton(button: GuiButton, onActivated: (() -> ())?, options: ButtonOptions?): { RBXScriptConnection }
	local settings: ButtonOptions = options or {}
	local scale: UIScale? = nil
	if settings.scale ~= false then
		local existing = button:FindFirstChild("Press")
		if existing and existing:IsA("UIScale") then
			scale = existing
		else
			local created = Instance.new("UIScale")
			created.Name = "Press"
			created.Parent = button
			scale = created
		end
	end
	local hovered = false
	local function isEnabled(): boolean
		return settings.enabled == nil or settings.enabled()
	end
	local function rest(): number
		return if hovered and isEnabled() then UI.HoverScale else 1
	end
	local connections: { RBXScriptConnection } = {}
	table.insert(connections, button.MouseEnter:Connect(function()
		hovered = true
		if not isEnabled() then
			return
		end
		if not settings.silent then
			LobbyUi.playSound(HOVER_SOUND)
		end
		if scale then
			LobbyUi.tween(scale, UI.HoverSeconds, { Scale = UI.HoverScale })
		end
	end))
	table.insert(connections, button.MouseLeave:Connect(function()
		hovered = false
		if scale then
			LobbyUi.tween(scale, UI.HoverSeconds, { Scale = 1 })
		end
	end))
	table.insert(connections, button.MouseButton1Down:Connect(function()
		if scale and isEnabled() then
			LobbyUi.tween(scale, UI.PressSeconds, { Scale = UI.PressScale }, Enum.EasingStyle.Quad)
		end
	end))
	table.insert(connections, button.MouseButton1Up:Connect(function()
		if scale then
			LobbyUi.tween(scale, UI.HoverSeconds, { Scale = rest() })
		end
	end))
	table.insert(connections, button.Activated:Connect(function()
		if not isEnabled() then
			return
		end
		if not settings.silent then
			LobbyUi.playSound(CLICK_SOUND)
		end
		if onActivated then
			onActivated()
		end
	end))
	return connections
end

function LobbyUi.setSwitch(switch: GuiButton, on: boolean, seconds: number?)
	local duration = seconds or UI.HoverSeconds
	LobbyUi.tween(switch, duration, { BackgroundColor3 = if on then UI.TextColor else UI.TrackColor })
	local knob = switch:FindFirstChild("Knob")
	if knob and knob:IsA("GuiObject") then
		local inset = (switch.Size.Y.Offset - knob.Size.Y.Offset) / 2
		LobbyUi.tween(knob, duration, {
			Position = if on then UDim2.new(1, -knob.Size.X.Offset - inset, 0.5, 0) else UDim2.new(0, inset, 0.5, 0),
			BackgroundColor3 = if on then UI.PanelColor else UI.TextColor,
		})
	end
end

return LobbyUi
