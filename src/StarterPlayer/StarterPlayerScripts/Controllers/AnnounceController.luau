-- Shows AnnounceService's announcements in the chat, in red.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Networker = require(ReplicatedStorage.Packages.Networker)

local COLOR = "#ff4054"
local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" } -- chat text is rich text

local AnnounceController = {}

function AnnounceController.announce(_self, text: string)
	local channel = TextChatService:WaitForChild("TextChannels"):WaitForChild("RBXGeneral") :: TextChannel
	local plain = string.gsub(text, "[&<>]", ESCAPES)
	channel:DisplaySystemMessage(`<font color="{COLOR}"><b>{plain}</b></font>`)
end

function AnnounceController.start(self)
	self.networker = Networker.client.new("AnnounceService", self)
end

return AnnounceController
