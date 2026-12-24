-- Bots (FLAGS.AI_ENABLED, see BotService) as the server and every client can see them. Each bot has a folder
-- in ReplicatedStorage.Bots with the attributes a player has (Squad, Agent, Alive, Credits...) and an
-- ObjectValue "Character" pointing at its body. Its body is tagged CharacterTag and has a Team attribute
-- (the team's name), since a bot is no Player for Players:GetPlayerFromCharacter to find.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bodies = require(script.Parent:WaitForChild("Bodies"))

local isClient = RunService:IsClient()

local Bots = {
	CharacterTag = "BotCharacter",
	FolderName = "Bots",
}

-- The bodies of every bot that has one in the world (on a client, their puppets: Shared/Bodies).
function Bots.characters(): { Model }
	local list = {}
	for _, character in CollectionService:GetTagged(Bots.CharacterTag) do
		if character:IsA("Model") and character:IsDescendantOf(workspace) and (not isClient or Bodies.isPuppet(character)) then
			table.insert(list, character)
		end
	end
	return list
end

-- Every player's body and every bot's. Several things ask for it every frame, so on the server the list is kept until the
-- next one: don't change what you are given.
local everyone: { Model }? = nil
if not isClient then
	RunService.Heartbeat:Connect(function()
		everyone = nil
	end)
end
function Bots.allCharacters(): { Model }
	if isClient then
		return Bodies.all()
	end
	if everyone then
		return everyone
	end
	local list = Bots.characters()
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	everyone = list
	return list
end

-- Whether this body is a bot's.
function Bots.isBot(character: Instance?): boolean
	return character ~= nil and CollectionService:HasTag(character, Bots.CharacterTag)
end

-- The name of the team a body is on: a player's or a bot's. Nil without one.
function Bots.teamOf(character: Model?): string?
	if not character then
		return nil
	end
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		return if player.Team then player.Team.Name else nil
	end
	return character:GetAttribute("Team") :: string?
end

-- The folders of the bots there are now, which carry the same attributes a player does.
function Bots.folders(): { Instance }
	local folder = ReplicatedStorage:FindFirstChild(Bots.FolderName)
	return if folder then folder:GetChildren() else {}
end

-- Everyone on a match squad (1 or 2), for the screens: the players, then the bots' folders. Read either one's attributes.
function Bots.squad(squad: number): { Instance }
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Squad") == squad then
			table.insert(list, player)
		end
	end
	table.sort(list, function(a, b)
		return (a :: Player).UserId < (b :: Player).UserId
	end)
	local bots = {}
	for _, folder in Bots.folders() do
		if folder:GetAttribute("Squad") == squad then
			table.insert(bots, folder)
		end
	end
	table.sort(bots, function(a, b)
		return a.Name < b.Name
	end)
	return table.move(bots, 1, #bots, #list + 1, list)
end

-- What to call someone from Bots.squad.
function Bots.nameOf(who: Instance): string
	return if who:IsA("Player") then who.DisplayName else (who:GetAttribute("DisplayName") or who.Name) :: string
end

-- A bot folder's body, or nil.
function Bots.characterOf(folder: Instance): Model?
	if isClient then
		return Bodies.of(folder)
	end
	local value = folder:FindFirstChild("Character")
	return if value and value:IsA("ObjectValue") then value.Value :: Model? else nil
end

return Bots
