local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Config"))

local PlayerCollisionSystem = {}

local DEFAULT_GROUP = "Default"

local isStarted = false
local connections: { RBXScriptConnection } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

function PlayerCollisionSystem.register(): string
	local name = Config.Collision.PlayerGroup
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
	PhysicsService:CollisionGroupSetCollidable(name, name, Config.Collision.PlayersCollide)
	return name
end

local function claim(instance: Instance, group: string)
	if instance:IsA("BasePart") and instance.CollisionGroup == DEFAULT_GROUP then
		instance.CollisionGroup = group
	end
end

local function onCharacter(player: Player, character: Model)
	local group = PlayerCollisionSystem.register()
	local previous = characterConnections[player]
	if previous then
		previous:Disconnect()
	end
	for _, descendant in character:GetDescendants() do
		claim(descendant, group)
	end
	characterConnections[player] = character.DescendantAdded:Connect(function(descendant)
		claim(descendant, group)
	end)
end

local function onPlayer(player: Player)
	table.insert(connections, player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end))
	if player.Character then
		onCharacter(player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
end

function PlayerCollisionSystem.start()
	if isStarted then
		return
	end
	isStarted = true
	PlayerCollisionSystem.register()
	table.insert(connections, Players.PlayerAdded:Connect(onPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

function PlayerCollisionSystem.stop()
	if not isStarted then
		return
	end
	isStarted = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
end

return PlayerCollisionSystem
