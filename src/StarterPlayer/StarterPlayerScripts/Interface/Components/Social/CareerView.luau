-- A player's career, for its page (Lobby/Career) and for the window with someone else's (CareerPanel): who they are, their
-- totals in the game mode picked, and the matches they have played, newest first. The server only sends those to friends.
--   CareerView.new() -> { frame, tabs (one for each game mode, for a header), fit(width, height, small), who(id, display),
--   xp(xp, most) (how far they are to the next level; only known of yourself), action(words, run) (a button instead of
--   that), set(career, why) (what the server answered; nothing while it hasn't) }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local CareerStats = require(Shared:WaitForChild("CareerStats")) :: any
local GameModes = require(Shared:WaitForChild("GameModes")) :: any
local MapViews = require(Shared:WaitForChild("MapViews")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local menu = script.Parent.Parent:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit"))
local Pictures = require(menu:WaitForChild("Pictures"))
local Tabs = require(menu:WaitForChild("Tabs"))

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local CareerView = {}

local SHAPE = 640 / 480 -- of the agents' pictures
local NEAR = 1.6 -- times as wide as there is room for, so that the head can be seen

local function ago(at: number): string
	local minutes = math.max(os.time() - at, 0) // 60
	if minutes < 1 then
		return "JUST NOW"
	elseif minutes < 60 then
		return `{minutes} MIN AGO`
	elseif minutes < 60 * 24 then
		return `{minutes // 60} H AGO`
	end
	local days = minutes // (60 * 24)
	return if days == 1 then "YESTERDAY" else `{days} DAYS AGO`
end

local function matchRow(match: any, order: number, small: boolean): Frame
	local won = match.result == "win" -- (old ones may say "left")
	local color = if won then Kit.Good else Kit.Bad
	local high, big, little = if small then 38 else 84, if small then 13 else 21, if small then 9 else 15
	local agent = CareerStats.agent(match.agent)
	local face = if small then 34 else 84
	local first, second = math.floor(high * 0.18), math.floor(high * 0.56)
	local names = if agent then face + (if small then 16 else 34) else (if small then 14 else 30)
	local function text(size: number, x: number, more: number, y: number, words: string, tone: Color3?, align: Enum.TextXAlignment?): TextLabel
		return Kit.text(size, {
			Text = words,
			TextColor3 = tone or Parts.White,
			TextXAlignment = align or Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.new(x, more, 0, y),
			Size = UDim2.new(0.24, 0, 0, size + 4),
		})
	end
	return New "Frame" {
		Name = "Match",
		LayoutOrder = order,
		Size = UDim2.new(1, -12, 0, high),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		ClipsDescendants = true,
		New "ImageLabel" {
			Name = "Map",
			Image = MapViews.image(tostring(match.map)) or "",
			ScaleType = Enum.ScaleType.Crop,
			Size = scale(0.4, 1),
			ZIndex = 0,
			New "UIGradient" { Transparency = Parts.fade(0, 0.45, 0.55, 0.6, 1, 1) },
		},
		New "Frame" { Name = "Side", BackgroundColor3 = color, Size = UDim2.new(0, if small then 3 else 5, 1, 0) },
		Kit.holder("Agent", { -- their head and shoulders
			ClipsDescendants = true,
			Position = offset(if small then 8 else 17, 0),
			Size = UDim2.new(0, face, 1, 0),
			New "ImageLabel" {
				Name = "Picture",
				Image = agent and Pictures.Agents[agent] or "",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = scale(0.5, 0),
				Size = offset(face * NEAR, face * NEAR * SHAPE),
			},
		}),
		text(big, 0, names, first, string.upper(tostring(match.map))),
		text(little, 0, names, second, string.upper(match.agent or ""), Parts.Line),
		text(if small then 12 else 22, 0.36, 0, (high - (if small then 16 else 26)) / 2, if won then "VICTORY" else "DEFEAT", color),
		text(if small then 16 else 34, 0.395, 0, (high - (if small then 20 else 38)) / 2, `{match.mine} : {match.theirs}`, nil, Enum.TextXAlignment.Center),
		text(big, 0.626, 0, first, `{match.kills} / {match.deaths}`),
		text(little - (if small then 1 else 2), 0.626, 0, second, "KILLS / DEATHS", Kit.Soft),
		text(if small then 10 else 16, 0.76, if small then -10 else -20, (high - (if small then 14 else 20)) / 2, ago(match.at), Kit.Soft, Enum.TextXAlignment.Right),
	}
end

function CareerView.new()
	local small = false
	local career: any = nil
	local mode = GameModes[1].Id

	local function box(name: string): Frame
		return New "Frame" { Name = name, BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.5, Kit.checks(0.96) }
	end
	local profile = box("Player")
	local head: Frame? = nil
	local userId = 1
	local name = Kit.text(25, { Name = "PlayerName", TextTruncate = Enum.TextTruncate.AtEnd, Parent = profile })
	local level = Kit.text(17, { Name = "Level", TextColor3 = Kit.Soft, Parent = profile })
	local xpText = Kit.text(17, { Name = "XP" })
	local nextText = Kit.text(17, { Name = "Next", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
	local bar = Kit.bar({})
	local progress = Kit.holder("Progress", { Visible = false, Parent = profile, xpText, nextText, bar.frame })
	local act = Kit.button("", false, 18)
	act.frame.Visible = false
	act.frame.Parent = profile
	Button.animate(act.button)
	local run: (() -> ())? = nil
	act.button.Activated:Connect(function()
		if run then
			run()
		end
	end)

	local totals = {}
	local row = Kit.holder("Totals", {})
	for index, words in { "MATCHES", "WINS", "KILLS", "K/D" } do
		local number = Kit.text(42, { Name = "Number", Text = "-", TextXAlignment = Enum.TextXAlignment.Center })
		local small = Kit.text(16, { Name = "Words", Text = words, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center })
		local each = box(words)
		number.Parent, small.Parent, each.Parent = each, each, row
		totals[index] = { frame = each, number = number, words = small }
	end

	local heading = Kit.heading("LAST MATCHES", 19)
	local list = New "ScrollingFrame" {
		Name = "Matches",
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		New "UIListLayout" { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder },
	}
	local message = Kit.text(18, { Name = "Message", Text = "LOADING...", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true })
	local frame = Kit.holder("Career", { profile, row, heading, list, message })

	local view = { frame = frame, tabs = nil :: any }

	local function draw()
		local own = career and career.modes[mode] or {}
		local sum = own.totals or {}
		local matches, kills, deaths = sum.matches or 0, sum.kills or 0, sum.deaths or 0
		totals[1].number.Text = if career then Kit.comma(matches) else "-"
		totals[2].number.Text = if matches > 0 then `{math.round((sum.wins or 0) / matches * 100)}%` else "-"
		totals[3].number.Text = if career then Kit.comma(kills) else "-"
		totals[4].number.Text = if kills + deaths > 0 then string.format("%.2f", kills / math.max(deaths, 1)) else "-"
		for _, item in list:GetChildren() do
			if item:IsA("GuiObject") then
				item:Destroy()
			end
		end
		local played = if career and career.friend then own.matches or {} else {}
		for index, match in played do
			matchRow(match, index, small).Parent = list
		end
		message.Visible = #played == 0
		if career then
			level.Text = `LEVEL {career.level}`
			message.Text = if career.friend then "NO MATCHES PLAYED YET" else "ONLY FRIENDS CAN SEE THE MATCHES THEY PLAYED"
		end
	end

	local modes = {}
	for index, each in GameModes do
		modes[index] = { each.Id, each.Name }
	end
	local tabs
	tabs = Tabs.new(modes, function(id)
		mode = id
		tabs.select(id)
		list.CanvasPosition = Vector2.zero
		draw()
	end)
	tabs.select(mode)
	view.tabs = tabs

	local function putHead()
		if head then
			head:Destroy()
		end
		local size = if small then 26 else 60
		local new = Kit.head(userId, size, nil, if small then 9 else 16)
		new.Position = offset(if small then 10 else 24, if small then 8 else 18)
		new.Parent = profile
		head = new
	end

	function view.who(id: number, display: string)
		userId, name.Text = id, display
		putHead()
	end

	function view.xp(xp: number, most: number)
		progress.Visible = true
		xpText.Text = `{Kit.comma(xp)} / {Kit.comma(most)} XP`
		bar.set(xp / math.max(most, 1))
	end

	function view.action(words: string?, pressed: (() -> ())?)
		act.frame.Visible, act.label.Text, run = words ~= nil, words or "", pressed
	end

	-- Shows it, with the mode they played last picked the first time.
	function view.set(new: any, why: string?)
		if new and not career then
			local latest = 0
			for _, each in GameModes do
				local own = new.modes[each.Id]
				local newest = own and own.matches and own.matches[1]
				if newest and newest.at > latest then
					mode, latest = each.Id, newest.at
				end
			end
			tabs.select(mode)
		end
		if new then
			nextText.Text = `LEVEL {new.level + 1}`
		else
			message.Text = why or "LOADING..."
		end
		career = new or career
		draw()
	end

	function view.fit(width: number, height: number, compact: boolean)
		small = compact
		frame.Size = offset(width, height)
		local gap = if small then 6 else 12
		local high = if small then 42 else 96
		profile.Size = offset(width, high)
		local x = if small then 48 else 110
		name.Position, name.Size, name.TextSize = offset(x, if small then 6 else 22), offset(width * 0.32 - x + 20, if small then 17 else 28), if small then 14 else 25
		level.Position, level.Size, level.TextSize = offset(x, if small then 22 else 53), offset(200, if small then 13 else 20), if small then 10 else 17
		progress.Position, progress.Size = offset(width * 0.315, 0), offset(width * 0.685 - (if small then 12 else 24), high)
		for _, label in { xpText, nextText } do
			label.Position, label.Size, label.TextSize = scale(0, 0.26), scale(1, 0.24), if small then 11 else 17
		end
		bar.frame.Position, bar.frame.Size = scale(0, 0.6), UDim2.new(1, 0, 0, if small then 4 else 10)
		act.frame.Size = if small then offset(90, 26) else offset(180, 52)
		act.frame.Position = offset(width - act.frame.Size.X.Offset - (if small then 8 else 22), (high - act.frame.Size.Y.Offset) / 2)
		act.label.TextSize = if small then 11 else 17
		putHead()
		local y = high + gap
		high = if small then 40 else 102
		row.Position, row.Size = offset(0, y), offset(width, high)
		local each = (width - gap * 3) / 4
		for index, item in totals do
			item.frame.Position, item.frame.Size = offset(math.floor((index - 1) * (each + gap)), 0), offset(math.floor(each), high)
			item.number.Position, item.number.Size, item.number.TextSize = scale(0, 0.14), scale(1, 0.46), if small then 18 else 42
			item.words.Position, item.words.Size, item.words.TextSize = scale(0, 0.62), scale(1, 0.24), if small then 9 else 16
		end
		y += high + (if small then 7 else 24)
		local words = heading:FindFirstChild("Words") :: TextLabel
		words.TextSize = if small then 12 else 19
		heading.Position, heading.Size = offset(0, y), offset(0, if small then 15 else 26)
		y += if small then 23 else 42
		list.Position, list.Size = offset(0, y), offset(width, height - y);
		(list:FindFirstChildOfClass("UIListLayout") :: UIListLayout).Padding = UDim.new(0, if small then 4 else 8)
		message.Position, message.Size, message.TextSize = offset(0, y), offset(width, math.min(height - y, if small then 60 else 160)), if small then 12 else 18
		draw()
	end
	return view
end

return CareerView
