local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))
local MatchSystem = require(script.Parent:WaitForChild("MatchSystem"))

local LivesSystem = {}

local isStarted = false
local connections: { RBXScriptConnection } = {}
local remaining: { [number]: number } = {}
local leaving: { [Player]: boolean } = {}
local sent: { [Player]: boolean } = {}

function LivesSystem.getLives(player: Player): number
	local value = remaining[player.UserId]
	return if value then value else Config.Lives.Start
end

function LivesSystem.canRespawn(player: Player): boolean
	return LivesSystem.getLives(player) > 0
end

local function setLives(player: Player, value: number)
	local clamped = math.max(math.floor(value), 0)
	remaining[player.UserId] = clamped
	player:SetAttribute(Config.Lives.Attribute, clamped)
end

local function everyoneOut(): boolean
	for _, player in Players:GetPlayers() do
		if LivesSystem.canRespawn(player) then
			return false
		end
	end
	return true
end

local function returnHome(player: Player)
	if not isStarted or player.Parent ~= Players or sent[player] then
		return
	end
	local group = { player }
	if everyoneOut() then
		group = {}
		for _, other in Players:GetPlayers() do
			if not sent[other] then
				table.insert(group, other)
			end
		end
	end
	for _, member in group do
		sent[member] = true
	end
	MatchSystem.returnToLobby(group)
end

local function eliminate(player: Player)
	if leaving[player] then
		return
	end
	leaving[player] = true
	task.delay(Config.Lives.ReturnSeconds, returnHome, player)
end

local function watchCharacter(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Once(function()
		if not isStarted or player.Parent ~= Players then
			return
		end
		local lives = LivesSystem.getLives(player) - 1
		setLives(player, lives)
		if lives <= 0 then
			eliminate(player)
		end
	end)
end

local function onPlayerAdded(player: Player)
	setLives(player, LivesSystem.getLives(player))
	table.insert(connections, player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end))
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
	if not LivesSystem.canRespawn(player) then
		eliminate(player)
	end
end

local function onPlayerRemoving(player: Player)
	leaving[player] = nil
	sent[player] = nil
end

function LivesSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function LivesSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(leaving)
	table.clear(sent)
end

return LivesSystem
