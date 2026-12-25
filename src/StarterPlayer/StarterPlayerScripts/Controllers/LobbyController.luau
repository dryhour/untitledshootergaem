-- A door in Roblox's top bar (TopbarPlus) that takes you back to the lobby, the main menu place. The mouse has to
-- be free to press it (V). It asks first, in the middle of the screen. LobbyService does the teleport.
-- In a party, the leader takes everyone along, and anyone else leaves it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Networker = require(Packages:WaitForChild("Networker"))
local Icon = require(Packages:WaitForChild("TopbarPlus")) :: any
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Components = script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components")
local Confirm = require(Components:WaitForChild("Confirm"))
local Pop = require(Components:WaitForChild("Pop"))
local MouseController = require(script.Parent:WaitForChild("MouseController"))

local DOOR = "🚪"

local LobbyController = { networker = nil :: any }

local icon: any = nil
local leaving = false
local screen: ScreenGui -- darkens the game behind the question; clicking it is a no
local box: Frame

local function label(text: string)
	icon:setLabel(text)
	icon:modifyTheme({ "IconLabel", "TextSize", if text == DOOR then 26 else 16 }) -- an emoji is small at the normal size
end

local function buildQuestion()
	screen = Instance.new("ScreenGui")
	screen.Name = "LeaveQuestion"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- or what is in the box is drawn behind it
	screen.DisplayOrder = 110 -- over the HUD, the settings and the open map
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.Enabled = false
	local dark = Instance.new("TextButton")
	dark.Name = "Background"
	dark.Text = ""
	dark.AutoButtonColor = false
	dark.Selectable = false
	dark.BackgroundColor3 = Color3.new(0, 0, 0)
	dark.BackgroundTransparency = 0.5
	dark.BorderSizePixel = 0
	dark.Size = UDim2.fromScale(1, 1)
	dark.Parent = screen
	box = Confirm.box()
	box.ZIndex = 2
	box.Active = true -- a click on it isn't one on what is behind
	box.Parent = screen
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function closeQuestion()
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(box) then
		GuiService.SelectedObject = nil
	end
	Pop.close(box)
	screen.Enabled = false
end

-- What the question says, by what leaving does to our party (the server's Modules/Parties).
local function warning(): string
	local player = Players.LocalPlayer
	local leader = player:GetAttribute("PartyLeader")
	if not leader then
		return "Are you sure you want to leave?"
	elseif leader == player.UserId then
		return "You lead your party, so everyone in it will go back to the lobby with you."
	end
	return "You will leave your party and go back to the lobby alone."
end

-- Called by LobbyService: we are on our way, whoever decided it.
function LobbyController.going(_self)
	leaving = true
	if screen.Enabled then
		closeQuestion()
	end
	label("Leaving...")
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
	buildQuestion()
	icon.selected:Connect(function()
		if leaving then
			return
		end
		if screen.Enabled then
			closeQuestion() -- the door again: a no
			return
		end
		screen.Enabled = true
		Confirm.show(box, {
			Title = "Leave the game?",
			Text = warning(),
			Yes = "LEAVE",
			Answered = function(yes)
				closeQuestion()
				if yes and not leaving then
					leaving = true
					label("Leaving...")
					self.networker:fire("leave")
				end
			end,
		})
		if Keybinds.device() == "Pad" then
			GuiService.SelectedObject = box:FindFirstChild("Cancel") :: GuiObject?
		end
	end)
	screen.Background.Activated:Connect(closeQuestion)
	MouseController:onChanged(function(free)
		if not free and screen.Enabled then
			closeQuestion() -- the mouse is locked again: there is no way to answer
		end
	end)
end

return LobbyController
