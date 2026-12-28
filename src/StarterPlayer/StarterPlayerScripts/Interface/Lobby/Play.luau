-- PLAY: the modes on the left, your party beside them, and under it the maps of the mode that is picked, or how the queue is
-- going. Queue asks the server; who is in the party comes from Social.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CareerStats = require(Shared:WaitForChild("CareerStats"))
local Config = require(Shared:WaitForChild("MenuConfig")) :: any
local MapPools = require(Shared:WaitForChild("MapPools")) :: any
local MapViews = require(Shared:WaitForChild("MapViews")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local menu = components:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit")) :: any
local PartyCard = require(menu:WaitForChild("PartyCard")) :: any
local Pictures = require(menu:WaitForChild("Pictures")) :: any
local Tile = require(menu:WaitForChild("Tile")) :: any
local Careers = require(script.Parent.Careers)
local Queue = require(script.Parent.Queue)
local Social = require(script.Parent.Social)
local Stage = require(script.Parent.Stage)

local MODES = {
	{ id = "match", name = "MATCH", line = "5v5. Plant the spike or stop it.", picture = MapViews.image("Oilrig") },
	{ id = "practice", name = "DEATHMATCH", line = "Everyone for themselves. Most kills wins.", picture = MapViews.image("La Vida") },
	{ id = "duel", name = "1V1", line = "You, one enemy, one small map.", picture = Pictures.DuelWide },
	{ id = "gungame", name = "GUN GAME", line = "Every kill hands you the next gun.", picture = Pictures.GunGameWide },
}
local ORDER = { 3, 2, 4, 1, 5 } -- which of the five places each of the party gets: you in the middle
local UNKNOWN = "Fragger2" -- the agent shown for someone who hasn't played a match yet
local PIPS = 10

local Play = {}

local page: Frame? = nil
local tiles: { [string]: any } = {}
local cards: { any } = {}
local idle: Frame, search: Frame, maps: Frame, mapsTitle: TextLabel
local find: any, cancel: any
local clock: TextLabel, people: TextLabel, pips: { Frame } = nil :: any, nil :: any, {}
local chosen = "match"
local shownMaps = ""

-- What the window says over it, when it is open: a title and a note.
function Play.title(): (string, string, nil, any)
	return if Queue.mode then "Searching" else "Choose a mode",
		if Queue.mode then `{Queue.count} OF {Queue.most} PLAYERS` else `PARTY {#Social.now.members} OF {Config.MaxPlayers}`,
		nil,
		{ crumb = "HOME / PLAY" }
end

local function drawMaps()
	local pool = MapPools[chosen] or {}
	local at = Stage.inside
	local look = `{chosen} {math.floor(at.width)} {math.floor(at.height)}`
	if look == shownMaps then
		return
	end
	shownMaps = look
	for _, item in maps:GetChildren() do
		item:Destroy()
	end
	local small = Stage.small
	local high = maps.AbsoluteSize.Y / Stage.scale
	local size = Vector2.new(math.min(168, (maps.AbsoluteSize.X / Stage.scale - 24) / 3), high)
	for index, name in pool do
		local foot = Kit.foot(if small then 18 else 24)
		Kit.text(if small then 10 else 12, { Name = "MapName", Text = string.upper(name), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(if small then 6 else 12, 0), Size = UDim2.new(1, if small then -8 else -16, 1, 0), Parent = foot })
		New "Frame" {
			Name = name,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.45,
			Position = UDim2.fromOffset((index - 1) * (size.X + 12), 0),
			Size = UDim2.fromOffset(size.X, size.Y),
			Parent = maps,
			New "ImageLabel" { Name = "Picture", Image = MapViews.image(name) or "", ScaleType = Enum.ScaleType.Crop, Size = UDim2.fromScale(1, 1), ZIndex = 2 },
			foot,
		}
	end
end

local function draw()
	if not page then
		return
	end
	local queued = Queue.mode
	if queued then
		chosen = queued
	end
	for id, tile in tiles do
		tile.pick(id == chosen)
		tile.shade.Visible = queued ~= nil and id ~= chosen
	end
	idle.Visible, search.Visible = queued == nil, queued ~= nil
	clock.Text = Queue.time() or ""
	people.Text = `{Queue.count} OF {Queue.most} PLAYERS`
	for index, pip in pips do
		pip.Visible = index <= math.max(Queue.most, 2)
		pip.Size = UDim2.new(1 / math.max(math.min(Queue.most, PIPS), 2), -8, 0, 12)
		pip.BackgroundTransparency = if index <= Queue.count then 0 else 0.84
	end
	local mine = Social.now.leader == nil or Social.now.leader == Players.LocalPlayer.UserId
	find.label.Text = if not mine then "LEADER STARTS IT" elseif chosen == "practice" then "PLAY" else "FIND MATCH"
	find.label.TextSize = if Stage.small then 17 elseif mine then 28 else 20
	find.button.BackgroundTransparency = if mine then 0 else 0.35
	drawMaps()
end

local function drawParty()
	if not page then
		return
	end
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId
	local list = {}
	for _, member in Social.now.members do
		table.insert(list, if member.id == me then 1 else #list + 1, member)
	end
	for index, place in ORDER do
		local card, member = cards[place], list[index]
		card.member = nil
		if not member then
			card.set(nil)
			card.pressed = Social.open
			continue
		end
		local function show(career: any)
			local most = career and (career.most or CareerStats.most(career.modes))
			card.set({
				id = member.id,
				display = member.display,
				level = career and career.level,
				agent = if most then most.agent else UNKNOWN,
				leader = Social.now.leader == member.id,
				you = member.id == me,
			})
		end
		card.member = member.id
		show(Careers.known(member.id))
		Careers.get(member.id, function(career)
			if career and card.member == member.id then
				show(career)
			end
		end)
		card.pressed = function()
			Social.career(member.id, member.display)
		end
	end
end

function Play.choose(mode: string)
	if tiles[mode] and not Queue.mode then
		chosen = mode
		draw()
	end
end

function Play.build(): Frame
	if page then
		return page
	end
	local frame = Kit.holder("PlayPage", { Size = UDim2.fromScale(1, 1), Visible = false })
	for _, mode in MODES do
		local pool = MapPools[mode.id] or {}
		local tile = Tile.new({
			id = mode.id,
			name = mode.name,
			line = mode.line,
			picture = mode.picture,
			note = if #pool == 1 then string.upper(pool[1]) else `{#pool} MAPS`,
		})
		tile.shade = New "Frame" { Name = "Shade", BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 6, Parent = tile.button }
		tile.button.Activated:Connect(function()
			Play.choose(mode.id)
		end)
		tile.frame.Parent = frame
		tiles[mode.id] = tile
	end
	for place = 1, 5 do
		cards[place] = PartyCard.new()
		cards[place].frame.Parent = frame
	end

	mapsTitle = Kit.text(16, { Name = "Title", Text = "MAPS IN THIS MODE", TextColor3 = Kit.Soft, Size = UDim2.fromOffset(300, 20) })
	maps = Kit.holder("Maps", {})
	find = Kit.button("FIND MATCH", true, 38)
	idle = Kit.panel({ Name = "Idle", Parent = frame, New "UIPadding" {}, mapsTitle, maps, find })
	find.button.Activated:Connect(function()
		Queue.press(chosen)
	end)

	clock = Kit.text(64, { Name = "Clock", Position = UDim2.fromOffset(0, 24), Size = UDim2.new(0, 240, 0, 70) })
	people = Kit.text(16, { Name = "People", Size = UDim2.new(0.5, 0, 0, 20) })
	local row = Kit.holder("Pips", {
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 12),
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder },
	})
	for index = 1, PIPS do
		pips[index] = New "Frame" { Name = "Pip", LayoutOrder = index, Parent = row }
	end
	local middle = Kit.holder("Middle", { Parent = nil, people, row })
	local rule = Kit.text(16, { Name = "Rule", Text = `STARTS WITH {Config.MinPlayers} OR MORE`, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, 0, 0, 20), Parent = middle })
	cancel = Kit.button("CANCEL", false, 26)
	search = Kit.panel({
		Name = "Search",
		Visible = false,
		Parent = frame,
		New "UIPadding" {},
		Kit.text(16, { Name = "Title", Text = "SEARCHING FOR A MATCH", TextColor3 = Kit.Good, Size = UDim2.fromOffset(300, 20) }),
		clock,
		middle,
		cancel,
	})
	cancel.button.Activated:Connect(function()
		if Queue.mode then
			Queue.press(Queue.mode)
		end
	end)
	page = frame

	Stage.arranged(function()
		local at, small = Stage.inside, Stage.small
		local gap = if small then 8 else 14
		local wide = math.floor(math.clamp(at.width * 0.29, 230, 540))
		local all = if small then at.height else math.min(at.height, 790)
		local rest = all - gap * 3
		local first, other = rest * 0.334, rest * 0.222
		local y = at.y
		for index, mode in MODES do
			local high = if index == 1 then first else other
			tiles[mode.id].frame.Position = UDim2.fromOffset(at.x, math.floor(y))
			tiles[mode.id].fit(Vector2.new(wide, high), if small then 15 elseif index == 1 then 40 else 27, small)
			y += high + gap
		end

		local x = at.x + wide + (if small then 14 else 46)
		local room = at.x + at.width - x
		local under = if small then 80 else 138
		local tall = all - under - gap
		-- five places, or three where five would be too thin; yours is wider and higher
		local many = if (room - gap * 4) / 5.18 < 118 then 3 else 5
		local each = math.min((room - gap * (many - 1)) / (many + 0.18), if small then 200 else 260)
		local across = x + (room - each * (many + 0.18) - gap * (many - 1)) / 2
		for place, card in cards do
			card.frame.Visible = many == 5 or place >= 2 and place <= 4
			if not card.frame.Visible then
				continue
			end
			local mine = place == 3
			local size = Vector2.new(if mine then each * 1.18 else each, if mine then tall else tall * 0.9)
			card.fit(size, small)
			card.frame.Position = UDim2.fromOffset(math.floor(across), math.floor(at.y + tall - size.Y))
			across += size.X + gap
		end

		local from, pad = at.y + all - under, if small then 8 else 22
		for _, bottom in { idle, search } do
			bottom.Position, bottom.Size = UDim2.fromOffset(x, math.floor(from)), UDim2.fromOffset(room, under)
			local padding = bottom:FindFirstChildOfClass("UIPadding") :: UIPadding
			padding.PaddingLeft, padding.PaddingRight = UDim.new(0, pad), UDim.new(0, pad)
			padding.PaddingTop, padding.PaddingBottom = UDim.new(0, pad - (if small then 2 else 5)), UDim.new(0, pad - (if small then 2 else 3))
		end
		room -= pad * 2
		local high = under - pad * 2 + (if small then 4 else 8)
		local button = math.floor(math.min(360, room * 0.36))
		mapsTitle.TextSize = if small then 11 else 14
		mapsTitle.Size = UDim2.fromOffset(300, if small then 12 else 18)
		maps.Position = UDim2.fromOffset(0, if small then 16 else 26)
		maps.Size = UDim2.new(1, -button - 40, 0, high - (if small then 16 else 26))
		find.frame.AnchorPoint, find.frame.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
		find.frame.Size = UDim2.fromOffset(button, if small then 44 else 78)
		cancel.frame.AnchorPoint, cancel.frame.Position = Vector2.new(1, 0.5), UDim2.new(1, 0, 0.5, 0)
		cancel.frame.Size = UDim2.fromOffset(if small then 120 else 220, if small then 44 else 64)
		cancel.label.TextSize = if small then 15 else 20
		clock.TextSize = if small then 34 else 48
		clock.Size = UDim2.fromOffset(240, if small then 46 else 70)
		local free = room - (if small then 270 else 580)
		middle.Visible = free > 150 -- (the window's header says how many there are too)
		rule.Visible = free > 340
		middle.AnchorPoint = Vector2.new(0, 0.5)
		middle.Position = UDim2.new(0, if small then 130 else 280, 0.5, if small then 8 else 0)
		local words = search:FindFirstChild("Title") :: TextLabel
		words.TextSize, people.TextSize = if small then 11 else 16, if small then 12 else 16
		words.Size = UDim2.fromOffset(300, if small then 12 else 20)
		middle.Size = UDim2.fromOffset(free, 46)
		draw()
	end)
	drawParty()
	return frame
end

function Play.start(_self)
	Queue.changed(draw)
	Social.changed(function()
		drawParty()
		draw()
	end)
end

return Play
