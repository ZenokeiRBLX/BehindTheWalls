local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local Blink = require(ReplicatedStorage:WaitForChild("Blink"):WaitForChild("Server"))

local StanceSystem = {}

type Record = {
	tokens: number,
	updatedAt: number,
	slideAt: number,
	serial: number,
	connections: { RBXScriptConnection },
}

local STANCES: { [number]: string } = {
	[1] = "Crouch",
	[2] = "Slide",
}
local MAX_CODE = 2

local isStarted = false
local connections: { RBXScriptConnection } = {}
local disconnectChange: (() -> ())? = nil
local records: { [Player]: Record } = {}

local function recordFor(player: Player): Record
	local record = records[player]
	if not record then
		record = {
			tokens = Config.Stance.Server.Burst,
			updatedAt = os.clock(),
			slideAt = 0,
			serial = 0,
			connections = {},
		}
		records[player] = record
	end
	return record
end

local function takeToken(record: Record, now: number): boolean
	local settings = Config.Stance.Server
	record.tokens = math.min(settings.Burst, record.tokens + (now - record.updatedAt) * settings.RefillPerSecond)
	record.updatedAt = now
	if record.tokens < 1 then
		return false
	end
	record.tokens -= 1
	return true
end

local function isBlocked(character: Model): boolean
	for _, name in Config.Stance.BlockAttributes do
		if character:GetAttribute(name) then
			return true
		end
	end
	return false
end

local function setStance(player: Player, character: Model, stance: string?)
	local record = recordFor(player)
	record.serial += 1
	local attribute = Config.Stance.Attribute
	if character:GetAttribute(attribute) ~= stance then
		character:SetAttribute(attribute, stance)
	end
	if stance ~= "Slide" then
		return
	end
	local serial = record.serial
	task.delay(Config.Stance.Server.SlideSeconds, function()
		if records[player] ~= record or record.serial ~= serial then
			return
		end
		if character.Parent and character:GetAttribute(attribute) == "Slide" then
			character:SetAttribute(attribute, nil)
		end
	end)
end

local function onStanceChange(player: Player, code: number)
	if code > MAX_CODE then
		return
	end
	local now = os.clock()
	local record = recordFor(player)
	if not takeToken(record, now) then
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid then
		return
	end
	local stance = STANCES[code]
	if stance and (humanoid.Health <= 0 or isBlocked(character)) then
		stance = nil
	end
	if stance == "Slide" then
		if now - record.slideAt < Config.Stance.Server.SlideCooldown then
			return
		end
		record.slideAt = now
	end
	setStance(player, character, stance)
end

local function onCharacterAdded(player: Player, character: Model)
	local record = recordFor(player)
	for _, connection in record.connections do
		connection:Disconnect()
	end
	table.clear(record.connections)
	local function clear()
		if character:GetAttribute(Config.Stance.Attribute) ~= nil then
			setStance(player, character, nil)
		end
	end
	for _, name in Config.Stance.BlockAttributes do
		table.insert(record.connections, character:GetAttributeChangedSignal(name):Connect(function()
			if character:GetAttribute(name) then
				clear()
			end
		end))
	end
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") and records[player] == record and player.Character == character then
			table.insert(record.connections, humanoid.Died:Connect(clear))
		end
	end)
end

local function onPlayerAdded(player: Player)
	table.insert(connections, player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end))
	local character = player.Character
	if character then
		onCharacterAdded(player, character)
	end
end

local function onPlayerRemoving(player: Player)
	local record = records[player]
	if not record then
		return
	end
	records[player] = nil
	for _, connection in record.connections do
		connection:Disconnect()
	end
end

function StanceSystem.getStance(player: Player): string?
	local character = player.Character
	local value = if character then character:GetAttribute(Config.Stance.Attribute) else nil
	return if type(value) == "string" then value else nil
end

function StanceSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	disconnectChange = Blink.StanceChange.On(onStanceChange)
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function StanceSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	if disconnectChange then
		disconnectChange()
		disconnectChange = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in records do
		onPlayerRemoving(player)
	end
end

return StanceSystem
