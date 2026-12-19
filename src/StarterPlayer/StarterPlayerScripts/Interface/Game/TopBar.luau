-- The bar at the top of the screen during a match: both teams' agents (faded when dead, with their health),
-- the score, and the phase it is in with its timer. Your team is blue and on the left. It fills in the parts of MainHud.TopBar (see Hud), and
-- the credits you have.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Bots = require(Shared:WaitForChild("Bots"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Volume = require(Shared:WaitForChild("Volume"))
local BombHud = require(script.Parent.BombHud)
local RollingText = require(script.Parent.RollingText)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)

local WHITE = Color3.new(1, 1, 1)
local DEAD = Color3.fromRGB(55, 58, 64)
local MUTED = Color3.fromRGB(150, 154, 162)

local TopBar = {}

local shownReceipt = 0 -- the last round whose pay has been shown
local gain: TextLabel? -- "+1,900" under the credits, for a few seconds after a round
local gainId = 0
local showGain: (number) -> ()

local FINAL_SECONDS = 5 -- the last of these seconds of any timer have the sharper tick
local lastSecond = 0 -- the whole second the timer last showed, for ticking as it changes

-- A sound of the interface (UITick, FinalTicksUI), as the player's own.
local function playUi(name: string)
	local source = ReplicatedStorage:FindFirstChild("Assets")
	source = source and source:FindFirstChild("Sounds")
	source = source and source:FindFirstChild(name)
	if not source or not source:IsA("Sound") then
		return
	end
	local sound = source:Clone()
	sound.SoundGroup = Volume.group()
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- Called as a timer counts down: a tick each time the second changes, and the final one's for the last few.
local function tickDown(left: number)
	local second = math.ceil(left)
	if second == lastSecond then
		return
	end
	lastSecond = second
	if second >= 1 and second <= FINAL_SECONDS then
		playUi("FinalTicksUI")
	elseif second > FINAL_SECONDS then
		playUi("UITick")
	end
end

local bar: Frame
local ours: Frame, theirs: Frame
local ourScore: TextLabel, theirScore: TextLabel, roundLabel: TextLabel, timer: TextLabel
local planted: GuiObject? -- the banner under the clock
local credits: TextLabel?
local template: ImageLabel -- one agent's icon; each player's is a copy
local fullSize = UDim2.new() -- the bar's size when open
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
	return if other:IsA("Player") then other.Character else Bots.characterOf(other)
end

-- `health`: whether the cards show how hurt each one is (their own squad's only; the enemy's is not to be seen)
local function fillAgents(frame: Frame, squad: number, health: boolean)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") and child.Name ~= template.Name then
			child:Destroy()
		end
	end
	for index, other in squadPlayers(squad) do
		local id = other:GetAttribute("Agent")
		local agent = id and Agents.All[id]
		local alive = other:GetAttribute("Alive") == true
		local chip = template:Clone()
		chip.Name = "Player"
		chip.LayoutOrder = index
		chip.Visible = true
		chip.BackgroundTransparency = 0
		chip.BackgroundColor3 = if agent and alive then agent.Color else DEAD
		local short = Hud.child(chip, "AgentShort") :: TextLabel?
		local name: TextLabel = short
			or UI.text(chip, "", 13, {
				Name = "AgentShort",
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				Font = Enum.Font.GothamBlack,
				TextScaled = true,
			})
		name.Text = if agent then agent.Short else "?"
		name.TextColor3 = if alive then WHITE else MUTED
		local body = characterOf(other)
		local humanoid = body and body:FindFirstChildOfClass("Humanoid")
		local back = chip:FindFirstChild("HealthBar")
		local fill = back and back:FindFirstChild("HealthFill") :: Frame?
		if back and back:IsA("GuiObject") then
			back.Visible = health
		end
		if fill and health then
			local fraction = if alive and humanoid then math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1) else 0
			fill.Size = UDim2.fromScale(fraction, 1)
		end
		chip.Parent = frame
	end
end

local function update()
	local state = MatchController.current
	local shown = state ~= nil and (state.phase == "playing" or state.phase == "ended") and Hud.picked()
	bar.Visible = shown
	if not shown then
		opened = false -- it opens again next game
	elseif not opened then
		opened = true
		-- the bar opens up along the X axis from its middle, at the start of the game
		bar.Size = UDim2.new(0, 0, fullSize.Y.Scale, fullSize.Y.Offset)
		bar.ClipsDescendants = true -- only while it opens: the clock box hangs below the bar
		local opening = TweenService:Create(bar, TweenInfo.new(OPEN_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, OPEN_DELAY), { Size = fullSize })
		opening.Completed:Once(function()
			bar.ClipsDescendants = false
		end)
		opening:Play()
	end
	if credits then
		credits.Visible = shown
	end
	if not shown or not state then
		return
	end
	local mine = MatchController:squad()
	ourScore.Text = tostring(state.scores[mine])
	theirScore.Text = tostring(state.scores[3 - mine])
	if credits then
		credits.Text = UI.credits(if state.me then state.me.credits else 0)
		local receipt = state.me and state.me.receipt
		if receipt and state.phase == "playing" then
			if receipt.id ~= shownReceipt then
				shownReceipt = receipt.id
				showGain(receipt.gained or receipt.amount)
			end
		elseif state.phase ~= "playing" then
			shownReceipt = 0
		end
	end
	local now = workspace:GetServerTimeNow()
	timer.TextColor3 = WHITE
	if planted then
		planted.Visible = state.phase == "playing" and state.planted == true and not state.roundOver
	end
	if state.phase == "ended" then
		roundLabel.Text = "MATCH OVER"
		timer.Text = if state.winner == mine then "WON" else "LOST"
		timer.TextColor3 = if state.winner == mine then UI.Ours else UI.Theirs
	elseif state.roundOver then
		roundLabel.Text = "ROUND OVER"
		if state.lastWinner == 0 then
			timer.Text = "REPLAY" -- nobody won it; it is played again
		else
			timer.Text = if state.lastWinner == mine then "WON" else "LOST"
			timer.TextColor3 = if state.lastWinner == mine then UI.Ours else UI.Theirs
		end
	elseif state.planted then
		roundLabel.Text = "PLANTED"
		-- the clock is the bomb's time now, never a word
		local left = BombHud.left or math.max(state.roundEnds - now, 0)
		timer.Text = UI.clock(left)
		tickDown(left)
		timer.TextColor3 = if left <= 10 then UI.Theirs else WHITE
	elseif now < state.buyEnds then
		roundLabel.Text = "BUY PHASE"
		timer.Text = UI.clock(state.buyEnds - now)
		tickDown(state.buyEnds - now)
	else
		local left = state.roundEnds - now
		roundLabel.Text = if state.overtime then "OVERTIME" else "ROUND LIVE"
		timer.Text = UI.clock(left)
		tickDown(left)
		timer.TextColor3 = if left <= 10 then UI.Theirs else WHITE
	end
end

local function build()
	bar = Hud.need("TopBar") :: Frame
	ours = bar:FindFirstChild("LeftTeam") :: Frame
	theirs = bar:FindFirstChild("RightTeam") :: Frame
	ourScore = Hud.need("TopBar.ScoreLeft") :: TextLabel
	theirScore = Hud.need("TopBar.ScoreRight") :: TextLabel
	roundLabel = Hud.need("TopBar.RoundStatus") :: TextLabel
	timer = Hud.need("TopBar.Clock.TimerText") :: TextLabel
	RollingText.attach(timer) -- its characters roll in from the top as they change
	planted = Hud.find("TopBar.Clock.BombBanner") :: GuiObject?
	ourScore.TextColor3, theirScore.TextColor3 = UI.Ours, UI.Theirs
	ourScore.TextTransparency, theirScore.TextTransparency = 0, 0
	ourScore.TextStrokeTransparency, theirScore.TextStrokeTransparency = 0, 0
	local clock = timer.Parent :: GuiObject
	for _, part: GuiObject in { ours, theirs, ourScore, theirScore, roundLabel, clock, timer } do
		part.Visible = true
	end
	if planted then
		planted.Visible = false
	end
	template = ours:FindFirstChild("PlayerIconTemplate") :: ImageLabel
	template.Visible = false
	local theirTemplate = theirs:FindFirstChild("PlayerIconTemplate") :: GuiObject
	theirTemplate.Visible = false
	-- open from the middle: the anchor goes to the middle of the bar without it moving
	local over = 0.5 - bar.AnchorPoint.X
	bar.Position += UDim2.new(bar.Size.X.Scale * over, bar.Size.X.Offset * over, 0, 0)
	bar.AnchorPoint = Vector2.new(0.5, bar.AnchorPoint.Y)
	fullSize = bar.Size
	bar.Visible = false -- until a match is on

	credits = Hud.find("Credits") :: TextLabel?
	if credits then
		credits.Visible = false
		HudSway.add(credits, 0.6)
	end
end

-- Puts "+amount" under the credits for a few seconds.
showGain = function(amount: number)
	if not credits or amount <= 0 then
		return
	end
	if not gain then
		local label = Instance.new("TextLabel")
		label.Name = "Gain"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.AnchorPoint = Vector2.new(0, 1)
		label.Position = UDim2.new(0, 0, 0, -2) -- above the credits
		label.Font = credits.Font
		label.TextSize = credits.TextSize
		label.TextScaled = credits.TextScaled
		label.TextXAlignment = credits.TextXAlignment
		label.TextColor3 = UI.Good
		label.Parent = credits
		gain = label
	end
	local label = gain :: TextLabel
	gainId += 1
	local id = gainId
	label.Text = `+{UI.credits(amount)}`
	label.Visible = true
	task.delay(5, function()
		if gainId == id then
			label.Visible = false
		end
	end)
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
				fillAgents(ours, mine, true)
				fillAgents(theirs, 3 - mine, false)
			end
			task.wait(0.25)
		end
	end)
end

return TopBar
