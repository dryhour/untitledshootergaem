-- Bots (FLAGS.AI_ENABLED, see BotService) as the server and every client can see them. Each bot has a folder
-- in ReplicatedStorage.Bots with the attributes a player has (Squad, Agent, Alive, Credits...) and an
-- ObjectValue "Character" pointing at its body. Its body is tagged CharacterTag and has a Team attribute
-- (the team's name), since a bot is no Player for Players:GetPlayerFromCharacter to find.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bots = {
	CharacterTag = "BotCharacter",
	FolderName = "Bots",
}

-- The bodies of every bot that has one in the world.
function Bots.characters(): { Model }
	local list = {}
	for _, character in CollectionService:GetTagged(Bots.CharacterTag) do
		if character:IsA("Model") and character:IsDescendantOf(workspace) then
			table.insert(list, character)
		end
	end
	return list
end

-- Every player's body and every bot's.
function Bots.allCharacters(): { Model }
	local list = Bots.characters()
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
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

-- A bot folder's body, or nil.
function Bots.characterOf(folder: Instance): Model?
	local value = folder:FindFirstChild("Character")
	return if value and value:IsA("ObjectValue") then value.Value :: Model? else nil
end

return Bots
