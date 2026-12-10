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

export type ButtonOptions = {
	stroke: UIStroke?,
	hoverStroke: number?,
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

function LobbyUi.fit(reference: Vector2): number
	local viewport = LobbyUi.viewport()
	local limit = math.min(viewport.X * UI.FitWidthShare / math.max(reference.X, 1), viewport.Y * UI.FitHeightShare / math.max(reference.Y, 1))
	return math.min(limit, math.max(viewport.Y / UI.FitHeight, UI.FitMinimum))
end

function LobbyUi.reference(gui: GuiObject): Vector2
	local size = gui.Size
	return Vector2.new(math.max(size.X.Offset, 1), math.max(size.Y.Offset, 1))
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
	local border = settings.stroke or LobbyUi.findStroke(button)
	local baseTransparency = if border then border.Transparency else 1
	local hoverTransparency = settings.hoverStroke or UI.HoverStrokeTransparency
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
	local function isEnabled(): boolean
		return settings.enabled == nil or settings.enabled()
	end
	local connections: { RBXScriptConnection } = {}
	table.insert(connections, button.MouseEnter:Connect(function()
		if not isEnabled() then
			return
		end
		if not settings.silent then
			LobbyUi.playSound(HOVER_SOUND)
		end
		if border then
			LobbyUi.tween(border, UI.HoverSeconds, { Transparency = math.min(hoverTransparency, border.Transparency) })
		end
	end))
	table.insert(connections, button.MouseLeave:Connect(function()
		if border then
			LobbyUi.tween(border, UI.HoverSeconds, { Transparency = baseTransparency })
		end
		if scale then
			LobbyUi.tween(scale, UI.HoverSeconds, { Scale = 1 })
		end
	end))
	table.insert(connections, button.MouseButton1Down:Connect(function()
		if scale and isEnabled() then
			LobbyUi.tween(scale, UI.PressSeconds, { Scale = 0.96 }, Enum.EasingStyle.Quad)
		end
	end))
	table.insert(connections, button.MouseButton1Up:Connect(function()
		if scale then
			LobbyUi.tween(scale, UI.HoverSeconds, { Scale = 1 })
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
	local knob = switch:FindFirstChild("Knob")
	LobbyUi.tween(switch, duration, { BackgroundTransparency = if on then 0 else 1 })
	local border = LobbyUi.findStroke(switch)
	if border then
		LobbyUi.tween(border, duration, { Transparency = if on then 0 else 0.55 })
	end
	if knob and knob:IsA("GuiObject") then
		LobbyUi.tween(knob, duration, {
			Position = if on then UDim2.new(1, -knob.Size.X.Offset - 5, 0.5, 0) else UDim2.new(0, 5, 0.5, 0),
			BackgroundColor3 = if on then UI.GlassColor else UI.TextColor,
			BackgroundTransparency = if on then 0 else 0.4,
		})
	end
end

return LobbyUi
