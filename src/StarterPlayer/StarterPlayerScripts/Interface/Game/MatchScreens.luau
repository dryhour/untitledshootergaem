-- The match's full-screen pieces, told what to show by MatchController: waiting for players, who won, what
-- the last round paid (the receipt), and the short message near the bottom. Those two are HUD prompts (the dark
-- box with a bar down each side, as the pickup prompt) and grow out sideways (Pop).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MatchConfig"))
local Audio = require(Shared:WaitForChild("Audio"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local Banner = require(Components:WaitForChild("Banner"))
local New = require(Components:WaitForChild("New"))
local Pop = require(Components:WaitForChild("Pop"))
local Prompt = require(Components:WaitForChild("Hud"):WaitForChild("Prompt"))
local Parts = require(Components:WaitForChild("Parts"))
local RoundResult = require(script.Parent:WaitForChild("RoundResult"))

local MatchScreens = {}

local lobby: Frame, lobbyCount: TextLabel
local ending: Frame, endBanner: any, endScore: TextLabel, endLine: TextLabel, endBlur: BlurEffect
local placeEnding: () -> ()
local ended = false -- the end is on the screen
local toast: Frame, toastInside: Frame, toastText: TextLabel
local toastId = 0
local receipt: Frame, receiptInside: Frame, receiptText: TextLabel
local receiptId = 0

local HEIGHT = 34 -- pixels; the text is this less the prompt's padding (5 above and below)
local LINE = HEIGHT - 10
local SIDES = 0.1 -- of the width, the prompt's padding either side of its text

-- How big they are: no wider than the screen, however long the line.
local function popupSize(): number
	return if Parts.compact() then 0.8 else Parts.pixels()
end

-- A HUD prompt for a line of text, hidden: the box grows (Pop), the text in it doesn't. `position` is of its top
-- middle.
local function popup(gui: ScreenGui, name: string, color: Color3, position: UDim2): (Frame, Frame, TextLabel)
	local prompt = Prompt.new(color, { Name = name, Position = position, Size = UDim2.fromOffset(0, HEIGHT) })
	Parts.fit(popupSize).Parent = prompt.frame
	prompt.frame.Parent = gui
	return prompt.frame, prompt.inside, prompt.label
end

-- A prompt is as wide as its line.
local function sizeFor(text: string): UDim2
	local bounds = TextService:GetTextSize(text, LINE, Enum.Font.GothamBold, Vector2.new(10000, LINE))
	local most = workspace.CurrentCamera.ViewportSize.X * 0.96 / popupSize()
	return UDim2.fromOffset(math.min(math.ceil(bounds.X / (1 - SIDES * 2)), most), HEIGHT)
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
	Parts.fit().Parent = card
	UI.text(card, "WAITING FOR PLAYERS", 26, { Position = UDim2.fromOffset(0, 36), TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(card, `Type "{Config.StartWord}" in chat to start the match`, 17, {
		Position = UDim2.fromOffset(0, 84),
		Font = Enum.Font.Gotham,
		TextColor3 = UI.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	lobbyCount = UI.text(card, "", 14, { Position = UDim2.fromOffset(0, 130), TextColor3 = UI.Ours, TextXAlignment = Enum.TextXAlignment.Center })

	-- the whole screen goes dark and out of focus behind it; it has a screen of its own, over the rest
	local endGui = UI.gui("MatchEnd", 31, Players.LocalPlayer:WaitForChild("PlayerGui"))
	endGui.ScreenInsets = Enum.ScreenInsets.None
	ending = New "Frame" {
		Name = "Ending",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = false,
		Parent = endGui,
	}
	local over = UI.gui("MatchEndBanner", 32, Players.LocalPlayer:WaitForChild("PlayerGui"))
	over.ScreenInsets = Enum.ScreenInsets.None
	endBanner = Banner.new(over, { Position = 0.4, Height = 210, Title = 112, Line = 20 })
	endScore = New "TextLabel" {
		Name = "Score",
		FontFace = Parts.Bold,
		RichText = true,
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.5, 0.085),
		TextTransparency = 1,
		ZIndex = 3,
		Parent = ending,
	}
	endLine = New "TextLabel" {
		Name = "Line",
		FontFace = Parts.Bold,
		Text = "BACK TO THE LOBBY SOON",
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.67),
		Size = UDim2.fromScale(0.5, 0.019 * Parts.boost()),
		TextTransparency = 1,
		ZIndex = 3,
		Parent = ending,
	}
	placeEnding = function() -- under the banner, which is a bigger part of a phone's screen
		local screen = math.max(over.AbsoluteSize.Y, 1)
		local under = math.max(0.56, 0.4 + 105 * Banner.size(screen) / screen + 0.02)
		endScore.Position = UDim2.fromScale(0.5, under)
		endLine.Position = UDim2.fromScale(0.5, under + 0.11)
		endLine.Size = UDim2.fromScale(0.5, 0.019 * Parts.boost())
	end
	over:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeEnding)
	endBlur = Instance.new("BlurEffect")
	endBlur.Name = "MatchEndBlur"
	endBlur.Size = 0
	endBlur.Enabled = false
	endBlur.Parent = Lighting

	toast, toastInside, toastText = popup(gui, "Toast", UI.Theirs, UDim2.new())
	Parts.onScreen(toast, function() -- over the ability bar and the prompts
		local up = if Parts.compact() then 190 else 150 * Parts.pixels()
		toast.Position = UDim2.new(0.5, 0, 1, -up - HEIGHT * popupSize())
	end)
	receipt, receiptInside, receiptText = popup(gui, "Receipt", Parts.White, UDim2.new())
	Parts.onScreen(receipt, function()
		receipt.Position = UDim2.new(0.5, 0, 0, if Parts.compact() then 84 else 96 * Parts.pixels())
	end)
end

-- The waiting screen; `players` nil hides it.
function MatchScreens.lobby(players: number?)
	build()
	lobby.Visible = players ~= nil
	if players then
		lobbyCount.Text = if players == 1 then "1 PLAYER HERE" else `{players} PLAYERS HERE`
	end
end

local rng = Random.new()

-- Bits that drift over the screen for as long as the end is up: confetti in our colours for a win, a few slow embers
-- for a loss.
local function drift(won: boolean)
	local colors = if won
		then { UI.Ours, Color3.fromRGB(120, 190, 255), Color3.fromRGB(255, 205, 90), Parts.White }
		else { UI.Theirs, Color3.fromRGB(150, 50, 45), Color3.fromRGB(110, 110, 116) }
	task.spawn(function()
		while ended do
			local size = if won then rng:NextInteger(6, 13) else rng:NextInteger(2, 5)
			local x = rng:NextNumber()
			local seconds = if won then rng:NextNumber(2.4, 4.2) else rng:NextNumber(4, 7)
			local from, to = if won then -0.03 else 1.03, if won then 1.03 else 0.2
			local bit = New "Frame" {
				Name = "Bit",
				Position = UDim2.fromScale(x, from),
				Size = UDim2.fromOffset(size, if won then math.ceil(size * 0.5) else size),
				Rotation = rng:NextNumber(0, 360),
				BackgroundColor3 = colors[rng:NextInteger(1, #colors)],
				BackgroundTransparency = 0.15,
				Parent = ending,
			}
			TweenService:Create(bit, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
				Position = UDim2.fromScale(x + rng:NextNumber(-0.08, 0.08), to),
				Rotation = bit.Rotation + rng:NextNumber(-540, 540),
				BackgroundTransparency = if won then 0.4 else 1,
			}):Play()
			task.delay(seconds, bit.Destroy, bit)
			task.wait(if won then 0.035 else 0.12)
		end
	end)
end

-- The end of a match, for us: `won` nil for someone who only watched. `title` nil takes it down. It may be told again
-- while it is up. `line`: what is under the title.
function MatchScreens.ending(title: string?, won: boolean?, mine: number?, theirs: number?, line: string?)
	build()
	if not title then
		if ended then
			ended = false
			ending.Visible = false
			endBlur.Enabled = false
			endBanner:hide()
		end
		return
	end
	endScore.Text = `<font color="#{UI.Ours:Lerp(Parts.White, 0.25):ToHex()}">{mine or 0}</font>  –  <font color="#{UI.Theirs:Lerp(Parts.White, 0.25):ToHex()}">{theirs or 0}</font>`
	if ended then
		return
	end
	ended = true
	placeEnding()
	RoundResult.hide(true)
	local slow = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	ending.BackgroundTransparency = 1
	ending.Visible = true
	TweenService:Create(ending, slow, { BackgroundTransparency = if won == false then 0.3 else 0.45 }):Play()
	endBlur.Size = 0
	endBlur.Enabled = true
	TweenService:Create(endBlur, slow, { Size = 16 }):Play()
	endBanner:show(title, line or "THE MATCH IS OVER", if won == false then UI.Theirs else UI.Ours)
	for wait, label in { [0.6] = endScore, [1] = endLine } do
		label.TextTransparency = 1
		TweenService:Create(label, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait), {
			TextTransparency = if label == endLine then 0.35 else 0,
		}):Play()
	end
	if won ~= nil then
		drift(won)
	end
	Audio.play(if won == false then "MatchLost" else "MatchWon")
end

-- The end of the match is up.
function MatchScreens.isOver(): boolean
	return ended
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
