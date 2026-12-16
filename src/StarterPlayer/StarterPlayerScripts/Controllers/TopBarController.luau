-- The bar at the top of the screen during a match: both teams' agents (faded when dead), the score, which
-- round it is with its timer, and a mark under it for every round played, in the colour of who won it.
-- Your team is blue and on the left.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local MatchController = require(script.Parent.MatchController)

local WIDTH = 660
local SIDE = 230 -- each team's agents

local TopBarController = {}

local gui: ScreenGui
local ours: Frame, theirs: Frame
local ourScore: TextLabel, theirScore: TextLabel, roundLabel: TextLabel, timer: TextLabel
local marks: Frame

local function squadPlayers(squad: number): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Squad") == squad then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local function fillAgents(frame: Frame, squad: number)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, other in squadPlayers(squad) do
		local id = other:GetAttribute("Agent")
		local agent = id and Agents.All[id]
		local alive = other:GetAttribute("Alive") == true
		local chip = UI.text(frame, if agent then agent.Short else "?", 13, {
			LayoutOrder = index,
			Size = UDim2.fromOffset(36, 36),
			BackgroundTransparency = 0,
			BackgroundColor3 = if agent and alive then agent.Color else UI.Soft,
			TextColor3 = if alive then UI.White else UI.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = Enum.Font.GothamBlack,
		})
		UI.corner(chip, 6)
	end
end

local function fillMarks(state: any, mine: number)
	for _, child in marks:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, round in state.history do
		local mark = Instance.new("Frame")
		mark.LayoutOrder = index
		mark.BorderSizePixel = 0
		mark.Size = UDim2.fromOffset(18, 6)
		mark.BackgroundColor3 = if round.squad == mine then UI.Ours else UI.Theirs
		mark.Parent = marks
		UI.corner(mark, 3)
	end
end

local function update()
	local state = MatchController.current
	gui.Enabled = state ~= nil and (state.phase == "playing" or state.phase == "ended")
	if not gui.Enabled then
		return
	end
	local mine = MatchController:squad()
	ourScore.Text = tostring(state.scores[mine])
	theirScore.Text = tostring(state.scores[3 - mine])
	local now = workspace:GetServerTimeNow()
	local played = #state.history
	local side = if state.attacking == mine then "ATTACK" else "DEFENSE"
	local prefix = if state.overtime then "OVERTIME" else `ROUND {played + (if state.roundOver then 0 else 1)}`
	timer.TextColor3 = UI.Text
	if state.phase == "ended" then
		roundLabel.Text = "MATCH OVER"
		timer.Text = if state.winner == mine then "WON" else "LOST"
		timer.TextColor3 = if state.winner == mine then UI.Ours else UI.Theirs
	elseif state.roundOver then
		roundLabel.Text = prefix
		if state.lastWinner == 0 then
			timer.Text = "REPLAY" -- nobody won it; it is played again
		else
			timer.Text = if state.lastWinner == mine then "WON" else "LOST"
			timer.TextColor3 = if state.lastWinner == mine then UI.Ours else UI.Theirs
		end
	elseif state.planted then
		roundLabel.Text = `{prefix}  ·  {side}`
		timer.Text = "PLANTED"
		timer.TextColor3 = UI.Theirs
	elseif now < state.buyEnds then
		roundLabel.Text = `{prefix}  ·  BUY  ·  {side}`
		timer.Text = UI.clock(state.buyEnds - now)
	else
		local left = state.roundEnds - now
		roundLabel.Text = `{prefix}  ·  {side}`
		timer.Text = UI.clock(left)
		timer.TextColor3 = if left <= 10 then UI.Theirs else UI.Text
	end
end

local function build()
	gui = UI.gui("TopBar", 5, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.Enabled = false
	local bar = UI.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(WIDTH, 52),
	})
	ours = Instance.new("Frame")
	ours.BackgroundTransparency = 1
	ours.Position = UDim2.fromOffset(8, 8)
	ours.Size = UDim2.fromOffset(SIDE - 16, 36)
	ours.Parent = bar
	UI.list(ours, true, 4, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
	theirs = ours:Clone()
	theirs.Position = UDim2.new(1, -(SIDE - 8), 0, 8)
	theirs.Parent = bar
	theirs:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = Enum.HorizontalAlignment.Left

	ourScore = UI.text(bar, "0", 30, {
		Position = UDim2.fromOffset(SIDE, 8),
		Size = UDim2.fromOffset(44, 36),
		TextColor3 = UI.Ours,
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	theirScore = UI.text(bar, "0", 30, {
		Position = UDim2.new(1, -SIDE - 44, 0, 8),
		Size = UDim2.fromOffset(44, 36),
		TextColor3 = UI.Theirs,
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	roundLabel = UI.text(bar, "", 11, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 5),
		Size = UDim2.fromOffset(WIDTH - 2 * SIDE - 100, 14),
		TextColor3 = UI.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	timer = UI.text(bar, "", 24, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 20),
		Size = UDim2.fromOffset(WIDTH - 2 * SIDE - 100, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	marks = Instance.new("Frame")
	marks.BackgroundTransparency = 1
	marks.AnchorPoint = Vector2.new(0.5, 0)
	marks.Position = UDim2.new(0.5, 0, 0, 63)
	marks.Size = UDim2.fromOffset(WIDTH, 6)
	marks.Parent = gui
	UI.list(marks, true, 4, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
end

function TopBarController.start(_self)
	if not MatchController.networker then
		return -- no matches
	end
	build()
	MatchController:onChanged(function(state)
		fillMarks(state, MatchController:squad())
	end)
	RunService.PreRender:Connect(update)
	task.spawn(function() -- who is alive changes without a new state
		while true do
			if gui.Enabled then
				local mine = MatchController:squad()
				fillAgents(ours, mine)
				fillAgents(theirs, 3 - mine)
			end
			task.wait(0.25)
		end
	end)
end

return TopBarController
