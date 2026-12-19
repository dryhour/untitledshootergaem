-- A door in Roblox's top bar (TopbarPlus) that takes you back to the lobby, the main menu place. The mouse has to
-- be free to press it (V). LobbyService does the teleport.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Networker = require(Packages:WaitForChild("Networker"))
local Icon = require(Packages:WaitForChild("TopbarPlus")) :: any

local DOOR = "🚪"

local LobbyController = { networker = nil :: any }

local icon: any = nil
local leaving = false

local function label(text: string)
	icon:setLabel(text)
	icon:modifyTheme({ "IconLabel", "TextSize", if text == DOOR then 26 else 16 }) -- an emoji is small at the normal size
end

-- Called by LobbyService: the teleport didn't work.
function LobbyController.failed(_self)
	label("Couldn't leave, try again")
	task.wait(2)
	label(DOOR)
	leaving = false
end

function LobbyController.init(self)
	self.networker = Networker.client.new("LobbyService", self)
	icon = Icon.new():setName("Lobby"):setCaption("Back to lobby"):oneClick()
	label(DOOR)
	icon.selected:Connect(function()
		if leaving then
			return
		end
		leaving = true
		label("Leaving...")
		self.networker:fire("leave")
	end)
end

return LobbyController
