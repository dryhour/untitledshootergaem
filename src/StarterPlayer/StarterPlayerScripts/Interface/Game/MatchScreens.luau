-- The match's full-screen pieces, told what to show by MatchController: waiting for players, who won, what
-- the last round paid (the receipt), and the short message near the bottom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MatchConfig"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))

local MatchScreens = {}

local lobby: Frame, lobbyCount: TextLabel
local ending: Frame, endTitle: TextLabel, endScore: TextLabel
local toast: TextLabel
local toastId = 0
local receipt: TextLabel
local receiptId = 0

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

	toast = UI.text(gui, "", 15, {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(520, 34),
		BackgroundTransparency = 0,
		BackgroundColor3 = UI.White,
		TextColor3 = UI.Theirs,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	UI.corner(toast, 6)
	UI.stroke(toast)

	receipt = UI.text(gui, "", 15, {
		Name = "Receipt",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = UI.White,
		TextColor3 = UI.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	UI.corner(receipt, 6)
	UI.stroke(receipt)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = receipt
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
		receipt.Visible = false
		return
	end
	receipt.Text = text
	if seconds then
		receiptId += 1
		local id = receiptId
		receipt.Visible = true
		task.delay(seconds, function()
			if receiptId == id then
				receipt.Visible = false
			end
		end)
	end
end

-- A short message near the bottom of the screen.
function MatchScreens.say(message: string)
	build()
	toastId += 1
	local id = toastId
	toast.Text = message
	toast.Visible = true
	task.delay(2.5, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

function MatchScreens.init(_self)
	build()
end

return MatchScreens
