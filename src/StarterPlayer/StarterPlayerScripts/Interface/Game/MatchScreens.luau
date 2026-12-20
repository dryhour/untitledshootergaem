-- The match's full-screen pieces, told what to show by MatchController: waiting for players, who won, what
-- the last round paid (the receipt), and the short message near the bottom. Those two are HUD prompts (the dark
-- box with a bar down each side, as the pickup prompt) and grow out sideways (Pop).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MatchConfig"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local Pop = require(Components:WaitForChild("Pop"))
local Prompt = require(Components:WaitForChild("Hud"):WaitForChild("Prompt"))
local Parts = require(Components:WaitForChild("Parts"))

local MatchScreens = {}

local lobby: Frame, lobbyCount: TextLabel
local ending: Frame, endTitle: TextLabel, endScore: TextLabel
local toast: Frame, toastInside: Frame, toastText: TextLabel
local toastId = 0
local receipt: Frame, receiptInside: Frame, receiptText: TextLabel
local receiptId = 0

local HEIGHT = 34 -- pixels; the text is this less the prompt's padding (5 above and below)
local LINE = HEIGHT - 10
local SIDES = 0.1 -- of the width, the prompt's padding either side of its text

-- A HUD prompt for a line of text, hidden: the box grows (Pop), the text in it doesn't. `position` is of its top
-- middle.
local function popup(gui: ScreenGui, name: string, color: Color3, position: UDim2): (Frame, Frame, TextLabel)
	local prompt = Prompt.new(color, { Name = name, Position = position, Size = UDim2.fromOffset(0, HEIGHT) })
	prompt.frame.Parent = gui
	return prompt.frame, prompt.inside, prompt.label
end

-- A prompt is as wide as its line.
local function sizeFor(text: string): UDim2
	local bounds = TextService:GetTextSize(text, LINE, Enum.Font.GothamBold, Vector2.new(10000, LINE))
	return UDim2.fromOffset(math.ceil(bounds.X / (1 - SIDES * 2)), HEIGHT)
end

local built = false
local function build()
	if built then
		return
	end
	built = true
	local gui = UI.gui("MatchScreens", 30, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None

	lobby = Instance.new("Frame")
	lobby.Name = "Lobby"
	lobby.Size = UDim2.fromScale(1, 1)
	lobby.BackgroundColor3 = UI.Page
	lobby.BackgroundTransparency = 0.15
	lobby.BorderSizePixel = 0
	lobby.Visible = false
	lobby.Parent = gui
	local card = UI.panel(lobby, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 190),
	})
	UI.text(card, "WAITING FOR PLAYERS", 26, { Position = UDim2.fromOffset(0, 36), TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(card, `Type "{Config.StartWord}" in chat to start the match`, 17, {
		Position = UDim2.fromOffset(0, 84),
		Font = Enum.Font.Gotham,
		TextColor3 = UI.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	lobbyCount = UI.text(card, "", 14, { Position = UDim2.fromOffset(0, 130), TextColor3 = UI.Ours, TextXAlignment = Enum.TextXAlignment.Center })

	ending = UI.panel(gui, {
		Name = "Ending",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(420, 190),
		Visible = false,
	})
	endTitle = UI.text(ending, "", 48, { Position = UDim2.fromOffset(0, 26), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center })
	endScore = UI.text(ending, "", 30, { Position = UDim2.fromOffset(0, 96), TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(ending, "BACK TO THE LOBBY SOON", 13, { Position = UDim2.fromOffset(0, 146), TextColor3 = UI.Muted, TextXAlignment = Enum.TextXAlignment.Center })

	toast, toastInside, toastText = popup(gui, "Toast", UI.Theirs, UDim2.new(0.5, 0, 1, -150 - HEIGHT))
	receipt, receiptInside, receiptText = popup(gui, "Receipt", Parts.White, UDim2.new(0.5, 0, 0, 96))
end

-- The waiting screen; `players` nil hides it.
function MatchScreens.lobby(players: number?)
	build()
	lobby.Visible = players ~= nil
	if players then
		lobbyCount.Text = if players == 1 then "1 PLAYER HERE" else `{players} PLAYERS HERE`
	end
end

-- The end of a match; `title` nil hides it.
function MatchScreens.ending(title: string?, won: boolean?, score: string?)
	build()
	ending.Visible = title ~= nil
	endTitle.Text = title or ""
	endTitle.TextColor3 = if won then UI.Ours else UI.Theirs
	endScore.Text = score or ""
end

-- What the last round paid, at the top of the screen. With `seconds`, it is put up for that long; without, the
-- text changes only if it is still up. `text` nil takes it down.
function MatchScreens.receipt(text: string?, seconds: number?)
	build()
	if not text then
		receiptId += 1
		Pop.close(receipt)
		return
	end
	if seconds or Pop.isOpen(receipt) then
		receiptText.Text = text
		Pop.open(receipt, sizeFor(text), receiptInside)
	end
	if seconds then
		receiptId += 1
		local id = receiptId
		task.delay(seconds, function()
			if receiptId == id then
				Pop.close(receipt)
			end
		end)
	end
end

-- A short message near the bottom of the screen.
function MatchScreens.say(message: string)
	build()
	toastId += 1
	local id = toastId
	toastText.Text = message
	Pop.open(toast, sizeFor(message), toastInside)
	task.delay(2.5, function()
		if toastId == id then
			Pop.close(toast)
		end
	end)
end

function MatchScreens.init(_self)
	build()
end

return MatchScreens
