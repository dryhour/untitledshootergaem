-- With FLAGS.MATCHES_ENABLED: hears the match's state from MatchService and passes it to the other match
-- screens (AgentSelectController, TopBarController and ShopController). Shows the lobby, who
-- won at the end, and anything the server refuses. Typing the start word in chat in the lobby starts a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MatchConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local player = Players.LocalPlayer

local MatchController = {
	current = nil :: any, -- the last state from MatchService (see its snapshot)
	networker = nil :: any,
}

local listeners: { (any) -> () } = {}
local lobby: Frame, lobbyCount: TextLabel
local ending: Frame, endTitle: TextLabel, endScore: TextLabel
local toast: TextLabel
local toastId = 0

local function enabled(): boolean
	return FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED
end

-- Calls `listener(state)` with every new state, and right away with the one we have.
function MatchController.onChanged(self, listener: (any) -> ())
	table.insert(listeners, listener)
	if self.current then
		task.spawn(listener, self.current)
	end
end

-- Asks MatchService for something: "hover", "lock" or "buy".
function MatchController.send(self, method: string, ...: any)
	if self.networker then
		self.networker:fire(method, ...)
	end
end

-- Our team: 1 or 2.
function MatchController.squad(self): number
	local me = self.current and self.current.me
	return if me then me.squad else (player:GetAttribute("Squad") or 1)
end

-- Shows a short message near the bottom of the screen.
function MatchController.say(_self, text: string)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(2.5, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

-- Called by MatchService.
function MatchController.refused(self, text: string)
	self:say(text)
end

-- Called by MatchService whenever something changes.
function MatchController.changed(self, state: any)
	self.current = state
	lobby.Visible = state.phase == "lobby"
	lobbyCount.Text = if state.players == 1 then "1 PLAYER HERE" else `{state.players} PLAYERS HERE`
	ending.Visible = state.phase == "ended"
	if state.phase == "ended" then
		local mine = self:squad()
		local won = state.winner == mine
		endTitle.Text = if not state.me then "MATCH OVER" elseif won then "VICTORY" else "DEFEAT"
		endTitle.TextColor3 = if won then UI.Ours else UI.Theirs
		endScore.Text = `{state.scores[mine]}  –  {state.scores[3 - mine]}`
	end
	for _, listener in listeners do
		task.spawn(listener, state)
	end
end

local function build()
	local gui = UI.gui("MatchScreens", 30, player:WaitForChild("PlayerGui"))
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
end

function MatchController.init(self)
	if not enabled() then
		return
	end
	build()
	self.networker = Networker.client.new("MatchService", self)
end

function MatchController.start(self)
	if not enabled() then
		return
	end
	TextChatService.MessageReceived:Connect(function(message: TextChatMessage)
		local source = message.TextSource
		local said = string.lower(string.match(message.Text, "^%s*(.-)%s*$") or "")
		if source and source.UserId == player.UserId and said == Config.StartWord then
			self:send("start")
		end
	end)
	self.networker:fire("ready")
end

return MatchController
