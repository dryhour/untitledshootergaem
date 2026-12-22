-- Announcements in the chat of everyone playing, in every server of the menu and of the game (AnnounceController shows them).
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage.Packages.Networker)

local TOPIC = "Announcements"
local RETRY = 30 -- seconds

local AnnounceService = {}

-- The text comes out as it is: nothing a player typed may be in it.
function AnnounceService.tell(self, text: string)
	self.networker:fireAll("announce", text)
	if RunService:IsStudio() then
		return -- a test isn't for the real servers
	end
	local ok, problem = pcall(MessagingService.PublishAsync, MessagingService, TOPIC, { from = game.JobId, text = text })
	if not ok then
		warn(`AnnounceService: the other servers weren't told: {problem}`)
	end
end

function AnnounceService.init(self)
	self.networker = Networker.server.new("AnnounceService", self, {})
	if RunService:IsStudio() then
		return
	end
	task.spawn(function()
		while true do
			local ok = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message: any)
				local data = message.Data
				if type(data) == "table" and type(data.text) == "string" and data.from ~= game.JobId then
					self.networker:fireAll("announce", data.text)
				end
			end)
			if ok then
				return
			end
			task.wait(RETRY)
		end
	end)
end

return AnnounceService
