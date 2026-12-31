-- The bar at the top of the screen during a match: both teams' agents (faded when dead, with their health),
-- the score, and the phase it is in with its timer. Your team is blue and on the left. It fills in the
-- TopBar component (see Hud).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))
local Config = require(Shared:WaitForChild("MatchConfig"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Audio = require(Shared:WaitForChild("Audio"))
local BombHud = require(script.Parent.BombHud)
local RollingText = require(script.Parent.RollingText)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local Hud = require(script.Parent.Hud)

local WHITE = Color3.new(1, 1, 1)

local TopBar = {}

local FINAL_SECONDS = 5 -- the last of these seconds of any timer have the sharper tick
local lastSecond = 0 -- the whole second the timer last showed, for ticking as it changes

-- Called as a timer counts down: a tick each time the second changes, and the final one's for the last few.
local function tickDown(left: number)
	local second = math.ceil(left)
	if second == lastSecond then
		return
	end
	lastSecond = second
	if second >= 1 and second <= FINAL_SECONDS then
		Audio.play("FinalTicksUI")
	elseif second > FINAL_SECONDS then
		Audio.play("UITick")
	end
end

local bar: Frame
local ourScore: TextLabel, theirScore: TextLabel, roundLabel: TextLabel, timer: TextLabel
local planted: Frame -- the banner under the clock
local opened = false -- whether it has opened out for this game
local OPEN_DELAY = 0 -- seconds before it opens (its glitch, Glitch, plays over it as it does)
local OPEN_TIME = 0.6

-- The players on a squad, then its bots (their folders carry the same attributes).
local function squadPlayers(squad: number): { Instance }
	local list: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Squad") == squad then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a: any, b: any)
		return a.UserId < b.UserId
	end)
	local bots = {}
	for _, folder in Bots.folders() do
		if folder:GetAttribute("Squad") == squad then
			table.insert(bots, folder)
		end
	end
	table.sort(bots, function(a, b)
		return a.Name < b.Name
	end)
	for _, folder in bots do
		table.insert(list, folder)
	end
	return list
end

local function characterOf(other: Instance): Model?
	return Bodies.of(other)
end

-- `health`: whether the icons show how hurt each one is (their own squad's only; the enemy's is not to be seen)
local function fillAgents(ours: boolean, squad: number, health: boolean)
	local states = {}
	for _, other in squadPlayers(squad) do
		local id = other:GetAttribute("Agent")
		local agent = id and Agents.All[id]
		local alive = other:GetAttribute("Alive") == true
		local body = characterOf(other)
		local humanoid = body and body:FindFirstChildOfClass("Humanoid")
		table.insert(states, {
			short = if agent then agent.Short else "?",
			icon = if agent then agent.Icon else nil,
			color = if agent then agent.Color else nil,
			alive = alive,
			health = if not health
				then nil
				elseif alive and humanoid then math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
				else 0,
		})
	end
	Hud.parts().topBar.setTeam(ours, states)
end

local function update()
	local state = MatchController.current
	local shown = state ~= nil and (state.phase == "playing" or state.phase == "ended") and Hud.picked()
		and not game:GetService("Players").LocalPlayer:GetAttribute("InTutorial")
	bar.Visible = shown
	if not shown then
		opened = false -- it opens again next game
	elseif not opened then
		opened = true
		-- the bar opens up along the X axis from its middle, at the start of the game
		local full = Hud.parts().topBar.size
		bar.Size = UDim2.new(0, 0, full.Y.Scale, full.Y.Offset)
		bar.ClipsDescendants = true -- only while it opens: the clock box hangs below the bar
		local opening = TweenService:Create(bar, TweenInfo.new(OPEN_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, OPEN_DELAY), { Size = full })
		opening.Completed:Once(function()
			bar.ClipsDescendants = false
			bar.Size = Hud.parts().topBar.size
		end)
		opening:Play()
	end
	if not shown or not state then
		return
	end
	local mine = MatchController:squad()
	ourScore.Text = tostring(state.scores[mine])
	theirScore.Text = tostring(state.scores[3 - mine])
	local now = workspace:GetServerTimeNow()
	timer.TextColor3 = WHITE
	planted.Visible = state.phase == "playing" and state.planted == true and not state.roundOver
	if state.phase == "ended" then
		roundLabel.Text = "MATCH OVER"
		timer.Text = if state.winner == 0 then "DRAW" elseif state.winner == mine then "WON" else "LOST"
		timer.TextColor3 = if state.winner == 0 then WHITE elseif state.winner == mine then UI.Ours else UI.Theirs
	elseif state.roundOver then
		roundLabel.Text = "ROUND OVER"
		if state.lastWinner == 0 then
			timer.Text = "REPLAY" -- nobody won it; it is played again
		else
			timer.Text = if state.lastWinner == mine then "WON" else "LOST"
			timer.TextColor3 = if state.lastWinner == mine then UI.Ours else UI.Theirs
		end
	elseif state.planted then
		roundLabel.Text = "" -- (the banner says it, in the same place)
		-- the clock is the bomb's time now, never a word
		local left = BombHud.left or math.max(state.roundEnds - now, 0)
		timer.Text = UI.clock(left)
		tickDown(left)
		timer.TextColor3 = if left <= 10 then UI.Theirs else WHITE
	elseif now < state.buyEnds then
		roundLabel.Text = "" -- (BuyCard says it, right under the clock)
		timer.Text = UI.clock(state.buyEnds - now)
		tickDown(state.buyEnds - now)
	else
		local left = state.roundEnds - now
		roundLabel.Text = if state.overtime then "OVERTIME"
			elseif state.quick then `ROUND {state.scores[1] + state.scores[2] + 1} OF {Config.QuickRounds}`
			else "ROUND LIVE"
		timer.Text = UI.clock(left)
		tickDown(left)
		timer.TextColor3 = if left <= 10 then UI.Theirs else WHITE
	end
end

local function build()
	local parts = Hud.parts()
	local top = parts.topBar
	bar, roundLabel, timer, planted = top.frame, top.status, top.timer, top.planted
	ourScore, theirScore = top.ourScore, top.theirScore
	ourScore.TextColor3, theirScore.TextColor3 = UI.Ours, UI.Theirs
	RollingText.attach(timer) -- its characters roll in from the top as they change
end

function TopBar.start(_self)
	if not MatchController.networker then
		return -- no matches
	end
	build()
	RunService.PreRender:Connect(update)
	task.spawn(function() -- who is alive changes without a new state
		while true do
			if bar.Visible then
				local mine = MatchController:squad()
				fillAgents(true, mine, true)
				fillAgents(false, 3 - mine, false)
			end
			task.wait(0.25)
		end
	end)
end

return TopBar
