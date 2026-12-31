-- Quickplay: once a match is over and it has been shown who won (MatchScreens), everyone votes for the map of the next one, in
-- the time MatchService gives them. A card for each map: its picture, its name and who is for it, as marks and a number. One's
-- vote can be changed until the time is up; then the map that won lights up and the others go dark. If it is another map, its
-- loading screen fades in and goes along to the new server (as the menu's does: Interface/Lobby/MatchFound).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("MatchConfig"))
local MapPools = require(Shared:WaitForChild("MapPools"))
local MapViews = require(Shared:WaitForChild("MapViews"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local MapMotion = require(ReplicatedFirst:WaitForChild("MapMotion"))
local Controllers = script.Parent.Parent.Parent:WaitForChild("Controllers")
local MatchController = require(Controllers:WaitForChild("MatchController"))
local MouseController = require(Controllers:WaitForChild("MouseController"))
local Components = script.Parent.Parent:WaitForChild("Components")
local MapScreen = require(Components:WaitForChild("MapScreen"))
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local MatchScreens = require(script.Parent.MatchScreens)

-- in pixels: on a screen 1080 high, and on a phone's
local LARGE = { Card = Vector2.new(500, 330), Gap = 28, Title = 60, Name = 36, Count = 46, Small = 20, Mark = 14, Line = 520, Need = Vector2.new(1640, 1080) }
local SMALL = { Card = Vector2.new(360, 232), Gap = 18, Title = 44, Name = 32, Count = 38, Small = 18, Mark = 13, Line = 380, Need = Vector2.new(1180, 560) }
local FINAL_SECONDS, FINAL_TICK = 5, "FinalTicksUI" -- the last of these tick, as the round's clock does
local MOVE = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FADE_IN, FADE_OUT = 0.8, 0.4 -- of the next map's loading screen
local GOING = 40 -- seconds it stays up at most, if they never get away

local MapVote = {}

type Card = { button: TextButton, name: string, set: (any, number) -> (), fit: (any) -> (), look: (boolean) -> () }

local gui: ScreenGui, scale: UIScale, board: Frame
local title: TextLabel, result: TextLabel, clock: TextLabel, track: Frame, bar: Frame
local cards: { Card } = {}
local shown: any = nil -- the vote that is up
local freed = false -- the mouse was freed for it
local lastSecond = 0
local going: ScreenGui? = nil -- the next map's loading screen

local function sound(name: string)
	Audio.play("Button", nil, { Sound = "Interface/" .. name })
end

local function tween(what: Instance, goal: { [string]: any })
	TweenService:Create(what, MOVE, goal):Play()
end

local function text(size: number, spec: { [any]: any }): TextLabel
	return Parts.shopText(size, spec)
end

local function newCard(map: string, order: number): Card
	local grow: UIScale = New "UIScale" {}
	local picture: ImageLabel = New "ImageLabel" {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Image = MapViews.image(map) or "",
		Position = UDim2.fromScale(0.5, 0.5),
		ScaleType = Enum.ScaleType.Crop,
		Size = UDim2.fromScale(1, 1),
	}
	local shade: Frame = New "Frame" { Name = "Shade", BackgroundColor3 = Parts.Black, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }
	local called = text(36, { Name = "MapName", Text = string.upper(map), TextYAlignment = Enum.TextYAlignment.Bottom, ZIndex = 3 })
	local count = text(46, { Name = "Votes", Text = "0", TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Bottom, ZIndex = 3 })
	local marks: Frame = New "Frame" {
		Name = "Marks",
		BackgroundTransparency = 1,
		ZIndex = 3,
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder },
	}
	local tag = text(18, {
		Name = "Tag",
		Text = "",
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Parts.White,
		BackgroundTransparency = 0,
		TextColor3 = Parts.Black,
		Visible = false,
		ZIndex = 6,
		New "UIPadding" { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) },
	})
	local stroke: UIStroke = New "UIStroke" {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Outer,
		Color = Parts.White,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Thickness = 1.5,
		Transparency = 0.65,
	}
	local button: TextButton = New "TextButton" {
		Name = map,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutoButtonColor = false,
		BackgroundColor3 = Parts.Black,
		LayoutOrder = order,
		Modal = true, -- (the mouse moves while it is up)
		SelectionImageObject = New "Frame" { BackgroundTransparency = 1 }, -- (a pad's choice shows as the mouse's does)
		Parent = board,
		grow,
		stroke,
		tag,
		New "Frame" {
			Name = "Inside",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.fromScale(1, 1),
			picture,
			New "Frame" {
				Name = "Rise",
				BackgroundColor3 = Parts.Black,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0.85, 0.45, 0.8, 1, 0.08) },
			},
			called,
			count,
			marks,
			shade,
		},
	}

	local over, mine, won, lost = false, false, false, false
	local function draw()
		local lit = won or (mine and not lost)
		tween(stroke, { Thickness = if lit then 5 elseif over then 3 else 1.5, Transparency = if lit or over then 0 else 0.65 })
		tween(grow, { Scale = if won then 1.03 elseif over and not lost then 1.025 else 1 })
		tween(picture, { Size = if over or won then UDim2.fromScale(1.07, 1.07) else UDim2.fromScale(1, 1) })
		tween(shade, { BackgroundTransparency = if lost then 0.35 else 1 })
	end
	local card = { button = button, name = map } :: any
	function card.look(on: boolean)
		over = on
		draw()
	end
	-- `votes`: how many are for it
	function card.set(vote: any, votes: number)
		mine = vote.mine == map
		won, lost = vote.picked == map, vote.picked ~= nil and vote.picked ~= map
		count.Text = tostring(votes)
		local have = 0
		for _, mark in marks:GetChildren() do
			if mark:IsA("Frame") then
				have += 1
				if have > votes then
					mark:Destroy()
				end
			end
		end
		for index = have + 1, votes do
			New "Frame" { Name = "Mark", LayoutOrder = index, Size = UDim2.new(0, marks.AbsoluteSize.Y / scale.Scale, 1, 0), Parent = marks }
		end
		tag.Text = if won then "NEXT MAP" elseif mine then "YOUR VOTE" elseif vote.here == map then "PLAYED JUST NOW" else ""
		local plain = not won and not mine
		tag.BackgroundColor3 = if plain then Parts.Black else Parts.White
		tag.BackgroundTransparency = if plain then 0.35 else 0
		tag.TextColor3 = if plain then Parts.White else Parts.Black
		tag.Visible = tag.Text ~= "" and not lost
		draw()
	end
	function card.fit(look: any)
		local pad = math.round(look.Small * 0.9)
		button.Size = UDim2.fromOffset(look.Card.X, look.Card.Y)
		called.TextSize, count.TextSize, tag.TextSize = look.Name, look.Count, look.Small
		called.Position, called.Size = UDim2.new(0, pad, 0, 0), UDim2.new(1, -pad * 2 - look.Count, 1, -pad - look.Mark)
		count.Position, count.Size = UDim2.new(0, pad, 0, 0), UDim2.new(1, -pad * 2, 1, -pad * 0.6)
		marks.AnchorPoint, marks.Position, marks.Size = Vector2.new(0, 1), UDim2.new(0, pad, 1, -pad), UDim2.new(0.75, 0, 0, look.Mark * 0.5)
		tag.Size = UDim2.fromOffset(0, look.Small + 12)
	end
	button.MouseEnter:Connect(function()
		sound("UI - Hover 1")
		card.look(true)
	end)
	button.SelectionGained:Connect(function()
		card.look(true)
	end)
	button.MouseLeave:Connect(function()
		card.look(false)
	end)
	button.SelectionLost:Connect(function()
		card.look(false)
	end)
	button.Activated:Connect(function()
		if shown and not shown.picked and shown.mine ~= map then
			sound("minimal-pop-click-ui")
			MatchController:send("vote", map)
		end
	end)
	return card
end

local function fit()
	local look = if Parts.compact() then SMALL else LARGE
	local screen = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.min(screen.X / look.Need.X, screen.Y / look.Need.Y)
	local wide = look.Card.X * #cards + look.Gap * (#cards - 1)
	for index, card in cards do -- (each in its place, not in a list: the others stay where they are as one grows)
		card.fit(look)
		card.button.Position = UDim2.fromOffset((look.Card.X + look.Gap) * (index - 1) + look.Card.X / 2 - wide / 2, 0)
	end
	-- over the cards, from the bottom up: the time, the words, how the match went
	local up = look.Card.Y / 2 + look.Gap * 1.6
	track.Size = UDim2.fromOffset(look.Line, 4)
	track.Position = UDim2.new(0.5, 0, 0.5, -up)
	clock.TextSize = look.Small * 1.5
	clock.Size = UDim2.fromOffset(120, look.Small * 1.6)
	clock.Position = UDim2.new(0.5, 0, 0.5, -up - 10)
	title.TextSize = look.Title
	title.Size = UDim2.fromOffset(look.Need.X, look.Title)
	title.Position = UDim2.new(0.5, 0, 0.5, -up - 12 - look.Small * 1.8)
	result.TextSize = look.Small * 1.3
	result.Size = UDim2.fromOffset(look.Need.X, look.Small * 1.5)
	result.Position = UDim2.new(0.5, 0, 0.5, -up - 16 - look.Small * 1.8 - look.Title)
end

local function build()
	if gui then
		return
	end
	gui = UI.gui("MapVote", 33, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	New "Frame" { Name = "Page", Active = true, BackgroundColor3 = Color3.fromRGB(8, 9, 12), BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Parent = gui }
	scale = New "UIScale" {}
	local function line(name: string, size: number, spec: { [any]: any }): TextLabel
		spec.Name = name
		spec.AnchorPoint = Vector2.new(0.5, 1)
		spec.TextXAlignment = Enum.TextXAlignment.Center
		return text(size, spec)
	end
	title = line("Title", 60, { Text = "VOTE FOR THE NEXT MAP" })
	result = line("Result", 26, { Text = "" })
	clock = line("Clock", 30, { Text = "" })
	bar = New "Frame" { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(1, 1) }
	track = New "Frame" { Name = "Time", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 0.8, bar }
	board = New "Frame" {
		Name = "Maps",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
	}
	New "Frame" {
		Name = "Inside",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.56), -- (what is over the cards is higher than what is under them)
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
		scale,
		result,
		title,
		clock,
		track,
		board,
	}
	Parts.onScreen(gui, fit)
end

-- Every frame: how long is left, with ticks as it runs out.
local function countDown()
	if not shown then
		return
	end
	local left = if shown.picked then 0 else math.max(shown.ends - workspace:GetServerTimeNow(), 0)
	bar.Size = UDim2.fromScale(math.clamp(left / Config.VoteTime, 0, 1), 1)
	local second = math.ceil(left)
	clock.Visible, track.Visible = not shown.picked, not shown.picked
	clock.Text = tostring(second)
	local final = second <= FINAL_SECONDS
	clock.TextColor3 = if final then UI.Theirs:Lerp(Parts.White, 0.25) else Parts.White
	bar.BackgroundColor3 = clock.TextColor3
	if second ~= lastSecond then
		lastSecond = second
		if final and second >= 1 and not shown.picked then
			Audio.play(FINAL_TICK)
		end
	end
end

-- The loading screen of the map they are going to, which comes along with them.
local function leave(map: string)
	if going then
		return
	end
	local screen = MapScreen.new(map, true)
	screen.Name = "NextMap"
	screen.DisplayOrder += 4 -- over our own loading screen, which is of the map we are on
	going = screen
	MapMotion.begin(screen)
	local carried = screen:Clone()
	carried.Name = MapScreen.Carried
	carried.DisplayOrder += 5
	TeleportService:SetTeleportGui(carried)
	MapScreen.fade(screen, false, 0)
	MapMotion.run(screen)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	MapScreen.fade(screen, true, FADE_IN)
	task.delay(GOING, function()
		if going == screen then
			going = nil
			screen:Destroy()
		end
	end)
end

-- They couldn't go: the next match is played here.
local function stay()
	local screen = going
	if screen then
		going = nil
		TeleportService:SetTeleportGui(Instance.new("ScreenGui")) -- (not when they go somewhere else later)
		MapScreen.fade(screen, false, FADE_OUT)
		task.delay(FADE_OUT, screen.Destroy, screen)
	end
end

-- `state`: MatchService's; its `vote` is the vote that is on.
function MapVote.set(state: any)
	local vote = state.vote
	if vote then
		build()
		if not shown then
			for _, card in cards do
				card.button:Destroy()
			end
			table.clear(cards)
			for index, map in vote.maps do
				cards[index] = newCard(map, index)
			end
			fit()
			lastSecond = 0
			local mine = MatchController:squad()
			local ours, theirs = state.scores[mine], state.scores[3 - mine]
			result.Text = `{if state.winner == 0 then "DRAW" elseif not state.me then "MATCH OVER" elseif state.winner == mine then "VICTORY" else "DEFEAT"}   {ours} – {theirs}`
			result.TextColor3 = (if state.winner == 0 or not state.me then Parts.White elseif state.winner == mine then UI.Ours else UI.Theirs):Lerp(Parts.White, 0.3)
			MatchScreens.stepAside()
			gui.Enabled = true
			freed = not MouseController.free
			MouseController:setFree(true)
		end
		local before = shown
		shown = vote
		title.Text = if vote.picked then `NEXT MAP: {string.upper(vote.picked)}` else "VOTE FOR THE NEXT MAP"
		for index, card in cards do
			card.set(vote, vote.counts[index] or 0)
		end
		if vote.picked and not (before and before.picked) then
			sound("minimal-pop-click-ui")
			if vote.picked ~= vote.here then
				task.delay(math.max(Config.VoteShown - FADE_IN - 0.2, 0), function()
					if shown and shown.picked then
						leave(vote.picked)
					end
				end)
			end
		end
	elseif shown then
		shown = nil
		gui.Enabled = false
		if freed then
			freed = false
			MouseController:setFree(false)
		end
	end
	if state.phase == "playing" then
		stay()
	end
end

function MapVote.start(_self)
	if not MatchController.networker then
		return -- no matches
	end
	local fetched = false
	MatchController:onChanged(function(state)
		if not state.quick then
			return
		end
		if not fetched then -- the pictures, so that they are there when it comes up
			fetched = true
			task.spawn(function()
				local pictures = {}
				for _, map in MapPools.quickplay do
					table.insert(pictures, MapViews.image(map))
				end
				ContentProvider:PreloadAsync(pictures :: any)
			end)
		end
		MapVote.set(state)
	end)
	MouseController:onChanged(function(free)
		if not free and shown and freed then -- (V would lock it again)
			task.defer(MouseController.setFree, MouseController, true)
		end
	end)
	RunService.PreRender:Connect(countDown)
end

return MapVote
