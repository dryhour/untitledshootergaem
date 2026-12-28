-- The agents' page: all of them by role, with the one picked standing beside the window; and one agent's own page, in a
-- picture of what they do. The ones with a Price (Shared/Agents) are bought here: OperatorService decides, this asks it.
-- Pages shows and hides it. Roster.title() is what the window says (Stage.window), Roster.open(id) shows an agent, or all
-- of them without an id.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local CareerStats = require(Shared:WaitForChild("CareerStats")) :: any
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local components = script.Parent.Parent:WaitForChild("Components")
local ItemIcon = require(components:WaitForChild("ItemIcon")) :: any
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local menu = components:WaitForChild("Menu")
local AgentCard = require(menu:WaitForChild("AgentCard")) :: any
local AgentPanel = require(menu:WaitForChild("AgentPanel")) :: any
local Kit = require(menu:WaitForChild("Kit")) :: any
local Pictures = require(menu:WaitForChild("Pictures")) :: any
local Standing = require(menu:WaitForChild("Standing")) :: any
local Tabs = require(menu:WaitForChild("Tabs")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local ROLES = { { "all", "ALL" }, { "Fragger", "FRAGGER" }, { "Scanner", "SCANNER" }, { "Anchor", "ANCHOR" }, { "Smokes", "SMOKES" } }
local SMALL_GRID, SMALL_ONE = 0.6, 0.53 -- the page's share of its width on a phone, with all of them and with one
local ONE = 700 -- and how wide it is with one on a big screen
local COLUMNS = 5
local GRID = 0.52 -- the cards' share of the width, on a big screen
local STAND = 0.9 -- how much of the screen's height the one picked takes up
local FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SURE = 4 -- seconds the button waits for the second press
local TRIES, AGAIN = 6, 3 -- asking what they have bought, while their data loads

local player = Players.LocalPlayer

local Roster = {
	onTitle = nil :: (() -> ())?, -- called when what title() says changes
}

local page: Frame? = nil
local grid: Frame, side: Frame
local panel: any, tabs: any
local cards: { [string]: any } = {}
local soon: Frame
local rows: { any } = {} -- what they carry: { frame, icon, key, name }
local nameText: TextLabel, roleText: TextLabel
local view: any, buy: any
local standing: any, scene: ImageLabel -- behind the window

local networker: any = nil
local bought: { string }? = nil -- nil until we know
local buying = false
local sure: string? = nil -- the one whose button was pressed once
local played: { [string]: any } = {} -- by id, as CareerStats.agents
local role = "all"
local chosen: string = Agents.Order[1]
local opened: string? = nil
local tab = "info"

local function has(id: string): boolean
	return not Agents.All[id].Price or bought ~= nil and table.find(bought, id) ~= nil
end

local function retitle()
	if Roster.onTitle then
		Roster.onTitle()
	end
end

-- What is behind the window: the one picked, or the picture of the one that is open.
local function backdrop(new: boolean)
	local on = page ~= nil and page.Visible
	standing.show(on and not opened)
	scene.Visible = on and opened ~= nil
	if not opened then
		standing.set(chosen)
		return
	end
	scene.Image = Pictures.Scenes[opened] or ""
	if on and new then
		scene.ImageTransparency = 1
		TweenService:Create(scene, FADE, { ImageTransparency = 0 }):Play()
	end
end

local function drawBuy(button: any, id: string)
	local price = Agents.All[id].Price
	button.label.Text = if has(id) then "YOURS" elseif bought == nil then "LOADING..." elseif buying then "BUYING..." elseif sure == id then "PRESS AGAIN TO BUY" else `BUY FOR {Kit.comma(price)} SP`
end

local function layout()
	if not page then
		return
	end
	local small, inside = Stage.small, Stage.inside
	local full = inside.width
	local gap = if small then 6 else 14
	local wide = if small then math.floor(full * SMALL_GRID) else math.floor(full * GRID)
	local top = Stage.row -- the roles are there

	-- all of them
	local shown = {}
	for _, id in Agents.Order do
		local card = cards[id]
		local on = role == "all" or Agents.All[id].Role == role
		card.frame.Visible = on
		if on then
			table.insert(shown, card.frame)
		end
	end
	soon.Visible = role == "all" and #shown % COLUMNS ~= 0
	if soon.Visible then
		table.insert(shown, soon)
	end
	local lines = math.max(math.ceil(#Agents.Order / COLUMNS), 1)
	local size = Vector2.new(math.floor((wide - gap * (COLUMNS - 1)) / COLUMNS), math.floor(math.min((inside.height - top - gap * (lines - 1)) / lines, if small then math.huge else 380)))
	for index, place in shown do
		place.Position = offset((index - 1) % COLUMNS * (size.X + gap), top + (index - 1) // COLUMNS * (size.Y + gap))
	end
	for _, card in cards do
		card.fit(size, small)
	end
	soon.Size = offset(size.X, size.Y);
	(soon:FindFirstChild("Words") :: TextLabel).TextSize = if small then 9 else 14

	-- the one picked
	local room = if small then inside.width - wide - 12 else math.min(inside.width - wide - 90, 620)
	local from = inside.width - room
	local buys = not has(chosen)
	local press, big, icon = if small then 32 else 58, if small then 24 else 76, if small then 30 else 56
	local high = (if small then 18 + 24 + 8 else 28 + 80 + 22) + icon + (if small then 8 else 24) + press
	side.Size = offset(room, high)
	side.Position = offset(from, inside.height - high)
	roleText.TextSize, nameText.TextSize = if small then 10 else 14, if #nameText.Text > 8 then math.floor(big * 0.8) else big
	roleText.Position, roleText.Size = offset(0, 0), offset(0, if small then 16 else 28)
	nameText.Position, nameText.Size = offset(if small then 0 else -3, if small then 18 else 30), offset(room, if small then 24 else 78)
	local y = high - press - (if small then 8 else 24) - icon
	for index, row in rows do
		row.frame.Position, row.frame.Size = offset(math.floor((index - 1) * room / #rows), y), offset(math.floor(room / #rows) - 6, icon)
		row.box.Size = offset(icon, icon)
		local x = icon + (if small then 6 else 12)
		row.key.Position, row.key.Size, row.key.TextSize = offset(x, if small then 0 else 4), offset(if small then 14 else 22, if small then 14 else 22), if small then 9 else 13
		row.name.Position, row.name.Size, row.name.TextSize = offset(x, if small then 16 else 32), UDim2.new(1, -x, 0, if small then 12 else 18), if small then 9 else 14
	end
	local half = if buys then math.floor((room - 10) * 0.38) else room
	view.frame.Position, view.frame.Size = offset(0, high - press), offset(half, press)
	buy.frame.Position, buy.frame.Size = offset(half + 10, high - press), offset(room - half - 10, press)
	view.label.TextSize, buy.label.TextSize = if small then 12 else 19, if small then 12 else 19

	-- the one that is open
	panel.fit(if small then math.floor(full * SMALL_ONE) else ONE, inside.height, small)

	-- behind the window
	local screen = (scene.Parent :: ScreenGui).AbsoluteSize
	standing.fit((inside.x + from + room / 2) * Stage.scale + (screen.X - Stage.width * Stage.scale) / 2, (room + 60) * Stage.scale, screen.Y * STAND)
	scene.Size = offset(screen.Y * Pictures.SceneShape, screen.Y)
end

local function draw()
	if not page then
		return
	end
	for id, card in cards do
		card.pick(id == chosen)
		card.price(if has(id) then nil else `{Kit.comma(Agents.All[id].Price)} SP`)
	end
	local agent = Agents.All[chosen]
	nameText.Text, roleText.Text, roleText.BackgroundColor3 = string.upper(agent.Name), string.upper(agent.Role), agent.Color
	roleText.TextColor3 = Kit.on(agent.Color)
	for index, slot in AgentPanel.Slots do
		local item = agent[slot[1]]
		rows[index].icon.set(item.Item, item.Name)
		rows[index].key.Text, rows[index].name.Text = AgentPanel.key(slot), string.upper(item.Name)
	end
	local mine = has(chosen)
	view.label.Text = if mine then `VIEW {string.upper(agent.Name)}` else "VIEW"
	view.look(mine)
	buy.frame.Visible = not mine
	drawBuy(buy, chosen)
	grid.Visible, side.Visible, panel.frame.Visible = opened == nil, opened == nil, opened ~= nil
	if opened then
		panel.set(opened, played[opened])
		panel.pick(tab)
		panel.owned(has(opened))
		drawBuy(panel.buy, opened)
	end
	layout()
end

local function press(id: string)
	if buying or has(id) or not bought then
		return
	end
	if sure ~= id then
		sure = id
		draw()
		task.delay(SURE, function()
			if sure == id and not buying then
				sure = nil
				draw()
			end
		end)
		return
	end
	buying = true
	draw()
	local ok, now, why = pcall(function()
		return networker:fetch("buy", id)
	end)
	buying, sure = false, nil
	if ok and type(now) == "table" then
		bought = now
		Stage.news(`{string.upper(Agents.All[id].Name)} IS YOURS`, 4)
	else
		Stage.news(if ok and type(why) == "string" then why else "TRY AGAIN IN A MOMENT", 4)
	end
	draw()
end

function Roster.build(): Frame
	if page then
		return page
	end
	-- all of them
	grid = Kit.holder("Grid", { Size = scale(1, 1) })
	for _, id in Agents.Order do
		local card = AgentCard.new(id)
		card.frame.Parent = grid
		card.button.Activated:Connect(function()
			if chosen == id then
				Roster.open(id) -- (a second press looks closer)
				return
			end
			chosen, sure = id, nil
			draw()
			backdrop(true)
		end)
		cards[id] = card
	end
	soon = New "Frame" {
		Name = "Soon",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.6,
		Parent = grid,
		Kit.line(0.84),
		Kit.text(14, { Name = "Words", Text = "COMING SOON", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center }),
	}

	-- the one picked
	nameText = Kit.text(76, { Name = "AgentName" })
	nameText.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	roleText = AgentPanel.tag()
	view, buy = Kit.button("VIEW", true, 19), Kit.button("", true, 19)
	side = Kit.holder("Picked", { nameText, roleText, view.frame, buy.frame })
	for index = 1, #AgentPanel.Slots do
		local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.74)
		local box = Kit.holder("Box", { icon.frame, Kit.line(0.7) })
		box.BackgroundTransparency = 0.9
		local key = Kit.text(13, { Name = "Key", TextXAlignment = Enum.TextXAlignment.Center, Kit.line(0.5) })
		local name = Kit.text(14, { Name = "ItemName", TextTruncate = Enum.TextTruncate.AtEnd })
		rows[index] = { icon = icon, box = box, key = key, name = name, frame = Kit.holder("Item", { Parent = side, box, key, name }) }
	end
	for _, button in { view, buy } do
		Button.animate(button.button)
	end
	view.button.Activated:Connect(function()
		Roster.open(chosen)
	end)
	buy.button.Activated:Connect(function()
		press(chosen)
	end)

	-- the one that is open
	panel = AgentPanel.new()
	panel.onTab = function(id: string)
		tab = id
		panel.pick(id)
	end
	panel.buy.button.Activated:Connect(function()
		if opened then
			press(opened)
		end
	end)

	tabs = Tabs.new(ROLES, function(id: string)
		role = id
		tabs.select(id)
		if id ~= "all" and Agents.All[chosen].Role ~= id then
			for _, other in Agents.Order do
				if Agents.All[other].Role == id then
					chosen, sure = other, nil
					break
				end
			end
			backdrop(true)
		end
		draw()
	end)
	tabs.select(role)

	-- behind the window, and on its header
	standing = Standing.new(Stage.shades)
	scene = New "ImageLabel" {
		Name = "Scene",
		AnchorPoint = Vector2.new(1, 0),
		Position = scale(1, 0),
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 2,
		Visible = false,
		Parent = Stage.shades,
		New "UIGradient" { Transparency = Parts.fade(0, 1, 0.24, 0, 1, 0) },
	}

	local zoom = New "UIScale" {}
	local root = Kit.holder("Root", { zoom, grid, side, panel.frame })
	local frame = Kit.holder("RosterPage", { Visible = false, root })
	page = frame
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		backdrop(false)
	end)
	Stage.arranged(function()
		zoom.Scale = Stage.scale
		root.Size = offset(Stage.inside.width, Stage.inside.height)
		layout()
	end)
	draw()
	-- all their pictures now, so that each is there as soon as it is picked
	task.spawn(function()
		local pictures = {}
		for _, list in { Pictures.Agents, Pictures.Scenes } do
			for _, image in list do
				table.insert(pictures, New "ImageLabel" { Image = image })
			end
		end
		ContentProvider:PreloadAsync(pictures)
	end)
	New "ScreenGui" {
		Name = "Roster",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		frame,
	}
	return frame
end

-- What a controller's X goes through on one agent's page (Pages.tabs).
function Roster.tabs(): any
	return if opened then panel else nil
end

function Roster.title(): (string, string?, any, any)
	if opened then
		local agent = Agents.All[opened]
		local small = Stage.small -- (on a big screen the panel has their name, larger)
		return if small then agent.Name else "", if small then string.upper(agent.Role) else nil, function()
			Roster.open()
		end, { share = if small then SMALL_ONE else ONE / Stage.inside.width, dark = true, crumb = `HOME / OPERATORS / {string.upper(agent.Name)}` }
	end
	-- (a phone has no room for the words beside the roles)
	return if Stage.small then "" else "Operators", nil, nil, { tabs = tabs, share = if Stage.small then SMALL_GRID else 1, dark = true }
end

function Roster.open(id: string?)
	if id and not Agents.All[id] then
		return
	end
	opened, tab, sure = id, "info", nil
	chosen = id or chosen
	draw()
	backdrop(true)
	retitle()
	Careers.get(player.UserId, function(career: any)
		if not career then
			return
		end
		for _, own in CareerStats.agents(career.modes) do
			played[own.agent] = own
		end
		if opened then
			draw()
		end
	end)
end

function Roster.start(_self)
	if not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	networker = Networker.client.new("OperatorService", {})
	for _ = 1, TRIES do
		local ok, now = pcall(function()
			return networker:fetch("ready")
		end)
		if ok and type(now) == "table" then
			bought = now
			draw()
			return
		end
		task.wait(AGAIN)
	end
end

return Roster
