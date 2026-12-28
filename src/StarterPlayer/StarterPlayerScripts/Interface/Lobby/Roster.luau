-- The agents' page: all of them by role, with the one picked standing beside the window; and one agent's own page, in a
-- picture of what they do. The ones with a Price (Shared/Agents) are bought here: OperatorService decides, this asks it.
-- Pages shows and hides it. Roster.title() is what the window says (Stage.window), Roster.open(id) shows an agent, or all
-- of them without an id.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local CareerStats = require(Shared:WaitForChild("CareerStats")) :: any
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local menu = components:WaitForChild("Menu")
local AgentCard = require(menu:WaitForChild("AgentCard")) :: any
local AgentPanel = require(menu:WaitForChild("AgentPanel")) :: any
local Kit = require(menu:WaitForChild("Kit")) :: any
local KitRow = require(menu:WaitForChild("KitRow")) :: any
local Pictures = require(menu:WaitForChild("Pictures")) :: any
local Tabs = require(menu:WaitForChild("Tabs")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local ROLES = { { "all", "ALL" }, { "Duelist", "DUELIST" }, { "Initiator", "INITIATOR" }, { "Sentinel", "SENTINEL" }, { "Controller", "CONTROLLER" } }
local GRID, ONE, SMALL_GRID, SMALL_ONE = 0.564, 0.426, 0.6, 0.53 -- the window's share of its width, with all of them and with one
local COLUMNS = 5
local STAND = 0.82 -- how much of the screen's height the one picked takes up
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
local rows: { any } = {}
local nameText: TextLabel, roleText: TextLabel, line: Frame, kitText: TextLabel
local view: any, buy: any
local standing: ImageLabel, scene: ImageLabel -- behind the window
local under: Frame -- the agent's colour, under the window's header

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
	standing.Visible, scene.Visible = on and not opened, on and opened ~= nil
	under.Visible = scene.Visible
	local shown = if opened then scene else standing
	shown.Image = if opened then Pictures.Scenes[opened] or "" else Pictures.Agents[chosen] or ""
	if on and new then
		shown.ImageTransparency = 1
		TweenService:Create(shown, FADE, { ImageTransparency = 0 }):Play()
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
	local pad = if small then 10 else 24 -- between the window's edge and its inside
	local full = inside.width + pad * 2
	local wide = math.floor(full * (if small then SMALL_GRID else GRID)) - pad * 2

	-- all of them
	local gap = if small then 6 else 14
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
	local size = Vector2.new(math.floor((wide - gap * (COLUMNS - 1)) / COLUMNS), math.floor((inside.height - gap * (lines - 1)) / lines))
	for index, place in shown do
		place.Position = offset((index - 1) % COLUMNS * (size.X + gap), (index - 1) // COLUMNS * (size.Y + gap))
	end
	for _, card in cards do
		card.fit(size, small)
	end
	soon.Size = offset(size.X, size.Y);
	(soon:FindFirstChild("Words") :: TextLabel).TextSize = if small then 9 else 16

	-- the one picked
	local from = wide + pad + (if small then 12 else 64)
	local room = inside.width + pad - from - (if small then 0 else 20)
	local edge = if small then 10 else 24
	local buys = not has(chosen)
	local press = if small then 32 else 66
	local each = if small then 34 else 62
	local top = if small then 60 else 150
	local box = top + 3 * (each + (if small then 3 else 6)) + (if small then 6 else 18)
	local high = box + (if small then 6 else 12) + press
	side.Size = offset(room, high)
	side.Position = offset(from, inside.height + pad - high)
	local back = side:FindFirstChild("Back") :: Frame
	back.Size = offset(room, box)
	nameText.TextSize, roleText.TextSize, kitText.TextSize = if small then 23 else 42, if small then 11 else 17, 15
	nameText.Position, nameText.Size = offset(edge, if small then 6 else 20), offset(room - edge * 2, if small then 26 else 46)
	roleText.Position, roleText.Size = offset(edge, if small then 32 else 72), offset(room - edge * 2, if small then 14 else 20)
	line.Position, line.Size = offset(edge, if small then 51 else 103), offset(if small then 60 else 128, if small then 2 else 4)
	kitText.Position, kitText.Size, kitText.Visible = offset(edge, 122), offset(200, 20), not small
	for index, row in rows do
		row.frame.Position = offset(edge, top + (index - 1) * (each + (if small then 3 else 6)))
		row.fit(room - edge * 2, each, small)
	end
	local half = if buys then math.floor((room - 10) * 0.38) else room
	view.frame.Position, view.frame.Size = offset(0, high - press), offset(half, press)
	buy.frame.Position, buy.frame.Size = offset(half + 10, high - press), offset(room - half - 10, press)
	view.label.TextSize, buy.label.TextSize = if small then 12 else 22, if small then 12 else 22

	-- the one that is open
	panel.fit(math.floor(full * (if small then SMALL_ONE else ONE)) - pad * 2, inside.height, small)
	under.Size = offset(if small then 70 else 128, if small then 3 else 5)

	-- behind the window
	local screen = (standing.Parent :: ScreenGui).AbsoluteSize
	local tall = screen.Y * STAND
	standing.Size = offset(tall * 0.75, tall)
	standing.Position = UDim2.new(0, (inside.x + from + room / 2) * Stage.scale + (screen.X - Stage.width * Stage.scale) / 2, 1, 0)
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
	nameText.Text, roleText.Text, line.BackgroundColor3 = string.upper(agent.Name), string.upper(agent.Role), agent.Color
	for index, slot in AgentPanel.Slots do
		local item = agent[slot[1]]
		rows[index].set({ small = `{slot[2]}  ·  {AgentPanel.key(slot)}`, name = item.Name, price = item.Price, item = item.Item })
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
		under.BackgroundColor3 = Agents.All[opened].Color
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
		Kit.text(16, { Name = "Words", Text = "COMING SOON", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center }),
		(Kit.rim(2)),
	}

	-- the one picked
	nameText, roleText, kitText = Kit.text(42, { Name = "AgentName" }), Kit.text(17, { Name = "Role", TextColor3 = Kit.Soft }), Kit.text(15, { Name = "KitWords", Text = "KIT", TextColor3 = Kit.Soft })
	line = New "Frame" { Name = "Line" }
	view, buy = Kit.button("VIEW", true, 22), Kit.button("", true, 22)
	side = Kit.holder("Picked", {
		New "Frame" { Name = "Back", BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.28, New "Frame" { Name = "Top", BackgroundTransparency = 0.4, Size = UDim2.new(1, 0, 0, 2) } },
		nameText,
		roleText,
		line,
		kitText,
		view.frame,
		buy.frame,
	})
	for index = 1, #AgentPanel.Slots do
		rows[index] = KitRow.new()
		rows[index].frame.Parent = side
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
	standing = New "ImageLabel" { Name = "Standing", AnchorPoint = Vector2.new(0.5, 1), ScaleType = Enum.ScaleType.Fit, ZIndex = 2, Visible = false, Parent = Stage.shades }
	scene = New "ImageLabel" {
		Name = "Scene",
		AnchorPoint = Vector2.new(1, 0),
		Position = scale(1, 0),
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 2,
		Visible = false,
		Parent = Stage.shades,
		New "UIGradient" { Transparency = Parts.fade(0, 1, 0.24, 0, 1, 0) },
		New "Frame" { -- behind the friends at the edge
			Name = "Edge",
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Parts.Black,
			Position = scale(1, 0),
			Size = scale(0.2, 1),
			New "UIGradient" { Transparency = Parts.fade(0, 1, 0.5, 0.45, 1, 0.25) },
		},
	}
	under = New "Frame" { Name = "Agent", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), ZIndex = 3, Visible = false, Parent = Stage.header.frame }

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
	New "ScreenGui" {
		Name = "Roster",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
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
		return agent.Name, agent.Role, function()
			Roster.open()
		end, { share = if Stage.small then SMALL_ONE else ONE, dark = true }
	end
	-- (a phone has no room for the words beside the roles)
	return if Stage.small then "" else "Agents", nil, nil, { tabs = tabs, right = true, share = if Stage.small then SMALL_GRID else GRID, dark = true }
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
