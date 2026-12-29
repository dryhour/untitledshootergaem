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

local HEAVY = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)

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

-- A 1v1 is a gun game: those played while that was a mode of its own are put with the 1v1s.
local function together(modes: any)
	local old = modes.gungame
	if not old then
		return
	end
	local duel = modes.duel or {}
	local totals, matches = {}, table.clone(duel.matches or {})
	for _, own in { duel, old } do
		for name, count in own.totals or {} do
			totals[name] = (totals[name] or 0) + count
		end
	end
	table.move(old.matches or {}, 1, #(old.matches or {}), #matches + 1, matches)
	table.sort(matches, function(a, b)
		return a.at > b.at
	end)
	modes.duel, modes.gungame = { totals = totals, matches = matches }, nil
end

local function matchRow(match: any, order: number, small: boolean): Frame
	local won = match.result == "win" -- (old ones may say "left")
	local color = if won then Kit.Good else Kit.Bad
	local high, big, little = if small then 38 else 64, if small then 13 else 18, if small then 9 else 13
	local agent = CareerStats.agent(match.agent)
	local face = if small then 34 else 64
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
		ClipsDescendants = true,
		Kit.black(),
		Kit.line(0.82),
		New "Frame" { Name = "Tint", BackgroundColor3 = color, Size = scale(1, 1), New "UIGradient" { Transparency = Parts.fade(0, 0.72, 0.5, 0.95, 1, 1) } },
		New "ImageLabel" {
			Name = "Map",
			Image = MapViews.image(tostring(match.map)) or "",
			ScaleType = Enum.ScaleType.Crop,
			Size = scale(0.4, 1),
			ZIndex = 0,
			New "UIGradient" { Transparency = Parts.fade(0, 0.45, 0.55, 0.7, 1, 1) },
		},
		New "Frame" { Name = "Side", BackgroundColor3 = color, Size = UDim2.new(0, if small then 3 else 6, 1, 0) },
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
		text(if small then 12 else 16, 0.36, 0, (high - (if small then 16 else 20)) / 2, if won then "VICTORY" else "DEFEAT", color),
		text(if small then 16 else 22, 0.395, 0, (high - (if small then 20 else 26)) / 2, `{match.mine} : {match.theirs}`, nil, Enum.TextXAlignment.Center),
		text(big, 0.626, 0, first, `{match.kills} / {match.deaths}`),
		text(little - (if small then 1 else 2), 0.626, 0, second, "KILLS / DEATHS", Kit.Soft),
		text(if small then 10 else 13, 0.76, if small then -10 else -20, (high - (if small then 14 else 17)) / 2, ago(match.at), Kit.Soft, Enum.TextXAlignment.Right),
	}
end

function CareerView.new()
	local small = false
	local career: any = nil
	local mode = GameModes[1].Id

	local function box(name: string): Frame
		return Kit.card({ Name = name })
	end
	local profile = Kit.card({ Name = "Player" })
	local head: Frame? = nil
	local userId = 1
	local name = Kit.text(25, { Name = "PlayerName", TextTruncate = Enum.TextTruncate.AtEnd, Parent = profile })
	name.FontFace = HEAVY
	local level = Kit.text(17, { Name = "Level", TextColor3 = Kit.Soft, Parent = profile })
	local xpText = Kit.text(17, { Name = "XP" })
	local nextText = Kit.text(17, { Name = "Next", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
	local bar = Kit.bar({})
	New "UIGradient" { Color = ColorSequence.new(Color3.fromRGB(150, 154, 162), Parts.White), Parent = bar.fill }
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
		number.FontFace = HEAVY
		number.Parent, small.Parent, each.Parent = each, each, row
		Kit.wash(Parts.White, 0.12).Parent = each
		New "Frame" { Name = "Bar", AnchorPoint = Vector2.new(0.5, 1), Position = scale(0.5, 1), Size = UDim2.new(0.34, 0, 0, 3), Parent = each }
		totals[index] = { frame = each, number = number, words = small }
	end

	local heading = Kit.rule("LAST MATCHES", 19)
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
	for _, each in GameModes do
		if each.Id ~= "gungame" then
			table.insert(modes, { each.Id, each.Name })
		end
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
		local size = if small then 26 else 58
		local new = Kit.head(userId, size)
		new.Position = offset(if small then 10 else 16, if small then 8 else 15)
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
		if new then
			together(new.modes)
		end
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
		local gap = if small then 6 else 14
		local high = if small then 42 else 88
		profile.Size = offset(width, high)
		local x = if small then 48 else 94
		name.Position, name.Size, name.TextSize = offset(x, if small then 6 else 17), offset(width * 0.32 - x + 40, if small then 17 else 28), if small then 14 else 24
		level.Position, level.Size, level.TextSize = offset(x, if small then 22 else 49), offset(200, if small then 13 else 18), if small then 10 else 14
		progress.Position, progress.Size = offset(width * 0.38, 0), offset(width * 0.62 - (if small then 12 else 24), high)
		for _, label in { xpText, nextText } do
			label.Position, label.Size, label.TextSize = scale(0, 0.26), scale(1, 0.24), if small then 11 else 14
		end
		bar.frame.Position, bar.frame.Size = scale(0, 0.6), UDim2.new(1, 0, 0, if small then 3 else 4)
		act.frame.Size = if small then offset(90, 26) else offset(150, 40)
		act.frame.Position = offset(width - act.frame.Size.X.Offset - (if small then 8 else 22), (high - act.frame.Size.Y.Offset) / 2)
		act.label.TextSize = if small then 11 else 14
		putHead()
		local y = high + gap
		high = if small then 40 else 84
		row.Position, row.Size = offset(0, y), offset(width, high)
		local each = (width - gap * 3) / 4
		for index, item in totals do
			item.frame.Position, item.frame.Size = offset(math.floor((index - 1) * (each + gap)), 0), offset(math.floor(each), high)
			item.number.Position, item.number.Size, item.number.TextSize = scale(0, 0.14), scale(1, 0.46), if small then 18 else 32
			item.words.Position, item.words.Size, item.words.TextSize = scale(0, 0.62), scale(1, 0.24), if small then 9 else 12
		end
		y += high + (if small then 7 else 24)
		local words = heading:FindFirstChild("Words") :: TextLabel
		words.TextSize = if small then 12 else 18
		heading.Position, heading.Size = offset(0, y), offset(width - 12, if small then 15 else 26)
		y += if small then 23 else 32
		list.Position, list.Size = offset(0, y), offset(width, height - y);
		(list:FindFirstChildOfClass("UIListLayout") :: UIListLayout).Padding = UDim.new(0, if small then 4 else 8)
		message.Position, message.Size, message.TextSize = offset(0, y), offset(width, math.min(height - y, if small then 60 else 160)), if small then 12 else 18
		draw()
	end
	return view
end

return CareerView
