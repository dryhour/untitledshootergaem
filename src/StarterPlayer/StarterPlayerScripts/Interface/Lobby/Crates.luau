-- The crates page: the shop, the crates the player owns and opening them, and putting on the skins that came out of
-- them. The server (CrateService, EquipService) decides everything; this asks it and shows what it answered. Pages shows and hides `Crates.build()`'s frame.
local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Networker = require(ReplicatedStorage.Packages.Networker)

local player = Players.LocalPlayer

local Crates = {
	networker = nil :: any,
	equips = nil :: any, -- the same for EquipService
	onTab = nil :: ((string) -> ())?, -- called with the tab that is shown now
	onSkins = nil :: ((number) -> ())?, -- and with how many skins they have
}

local TOP = 70 -- pixels taken by the bar along the top of the menu
local CARD_WIDTH, CARD_HEIGHT, GAP = 290, 300, 14
local DESIGN = Vector2.new(1040, 620) -- the room the page is drawn for; it is scaled to what there is
local MIN_SCALE, MAX_SCALE = 0.6, 4

local page: Frame? = nil
local root: Frame, toast: TextLabel, empty: Frame
local layer: Frame -- over the whole menu, its top bar too: the odds and the opening
local tabs: { [string]: { button: TextButton, list: ScrollingFrame, line: Frame, top: number } } = {}
local shopCards: { [string]: any } = {}
local ownCards: { [string]: any } = {}
local owned: { [string]: number } = {}
local skinList: any
local skins: { [string]: number }, equipped: { [string]: number } = {}, {} -- as the server last said
local busy = false -- waiting for the server, or opening

-- These need modules only the menu place has, so they are fetched when the page is first made.
local Config: any, New: any, Style: any, CrateCard: any, OddsPanel: any, Opening: any, SkinList: any, SkinFilters: any, InspectPanel: any
local Skins: any, Rarities: any, WeaponView: any

local toastId = 0
local function say(text: string, color: Color3)
	toastId += 1
	local mine = toastId
	toast.Text = text
	toast.TextColor3 = color
	toast.Visible = true
	toast.Position = UDim2.new(0.5, 0, 1, 10)
	TweenService:Create(toast, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = UDim2.new(0.5, 0, 1, -14) }):Play()
	task.delay(3, function()
		if toastId == mine then
			toast.Visible = false
		end
	end)
end

local function drawSkins()
	skinList.set(skins, equipped)
	local count = 0
	for id, copies in skins do
		count += if Skins.slot(tonumber(id)) then copies else 0
	end
	tabs.skins.button.Text = `MY SKINS ({count})`
	if Crates.onSkins then
		Crates.onSkins(count)
	end
end

-- Asks for their skins again: opening a crate, or the market, can have changed them.
local function loadSkins()
	local equips = Crates.equips
	if not equips then
		return
	end
	local ok, mine, on = pcall(equips.fetch, equips, "ready")
	if ok and mine then
		skins, equipped = mine, on or {}
		drawSkins()
	end
end

local toggling = false
local function toggleSkin(id: number)
	local equips = Crates.equips
	if toggling or not equips then
		return
	end
	toggling = true
	local ok, on = pcall(equips.fetch, equips, "toggle", id)
	toggling = false
	if ok and on then
		equipped = on
		drawSkins()
	else
		say("COULDN'T DO THAT, TRY AGAIN", Style.Bad)
		loadSkins()
	end
end

local function isOn(id: number): boolean
	return equipped[Skins.slot(id)] == id
end

-- Puts a skin on, if it isn't already. Returns whether it is on now.
local function equip(id: number): boolean
	if not isOn(id) then
		toggleSkin(id)
	end
	return isOn(id)
end

local function show(name: string)
	for other, tab in tabs do
		local on = other == name
		tab.list.Visible = on
		tab.line.Visible = on
		tab.button.TextTransparency = if on then 0 else 0.45
		if on then -- slides up into place
			tab.list.Position = UDim2.fromOffset(0, tab.top + 20)
			TweenService:Create(tab.list, TweenInfo.new(0.25, Enum.EasingStyle.Quint), { Position = UDim2.fromOffset(0, tab.top) }):Play()
		end
	end
	if name == "skins" then
		skinList.home()
		drawSkins()
		task.spawn(loadSkins)
	end
	if Crates.onTab then
		Crates.onTab(name)
	end
end
Crates.tab = show -- ("shop", "own" or "skins", once it is built)

local function refresh()
	local total = 0
	for _, crate in Config.List do
		local count = owned[crate.Id] or 0
		total += count
		shopCards[crate.Id].count(count)
		ownCards[crate.Id].count(count)
		ownCards[crate.Id].frame.Visible = count > 0
	end
	tabs.own.button.Text = `MY CASES ({total})`
	empty.Visible = total == 0
end


local function namesOf(weapons: { number }): string
	local names = {}
	for _, id in weapons do
		table.insert(names, Skins.Weapons[id].Name)
	end
	return table.concat(names, ", ")
end

-- What can come out of a crate, for its odds: a row for each wrap on a gun, and one for the knives.
local function showOdds(crate: any)
	local groups = {}
	for _, drop in crate.Wraps do
		local wrap = Skins.Wraps[drop.Id]
		table.insert(groups, {
			name = wrap.Name,
			info = `{Config.percent(drop.Chance / #crate.Guns)} FOR EACH WEAPON`,
			chance = Config.percent(drop.Chance),
			rarity = Rarities[wrap.Rarity],
			image = wrap.Image,
		})
	end
	local conditions = {}
	for _, condition in Skins.Conditions do
		table.insert(conditions, `{condition.Name} {Config.percent(condition.Chance)}`)
	end
	local note = `Whatever comes out is in one of these conditions: {table.concat(conditions, ", ")}.`
	note ..= `\n\nWeapons, each as likely as the others: {namesOf(crate.Guns)}.`
	local knives = crate.Knives
	if knives then
		local last = Config.describe(crate.Rewards[#crate.Rewards])
		table.insert(groups, {
			name = "Any rare knife",
			info = "ANY OF THEM, IN ANY WRAP",
			chance = Config.percent(knives.Chance),
			rarity = last.Rarity,
			shown = Config.describe(crate.Rewards[#crate.Guns * #crate.Wraps + 1]),
		})
		note ..= `\n\nRare knives, each as likely as the others and in any of the wraps above or one that only knives get: {namesOf(knives.Ids)}.`
	end
	OddsPanel.show(layer, crate, groups, note)
end

-- Runs a request to the server, one at a time. Returns what it answered, or nothing if one is still going.
local function ask(self, method: string, id: string): (any, any, any, any)
	if busy or not self.networker then
		return nil, nil, nil, nil
	end
	busy = true
	local ok, first, second, third, fourth = pcall(self.networker.fetch, self.networker, method, id)
	busy = false
	if not ok then
		warn(`Crates: {method} failed: {first}`)
		return false, "SOMETHING WENT WRONG, TRY AGAIN", nil, nil
	end
	return first, second, third, fourth
end

local function buy(self, crate: any, method: string)
	local ok, why = ask(self, method, crate.Id)
	if ok and method == "buy" then
		say(`{crate.Name} BOUGHT: IT'S IN MY CASES`, Style.Good)
	elseif ok == false then
		say(why or "TRY AGAIN IN A MOMENT", Style.Bad)
		shopCards[crate.Id].refuse()
	end
end

local function open(self, crate: any)
	if busy then
		return
	end
	local index, condition, have, left = ask(self, "open", crate.Id)
	if not index then
		say("COULDN'T OPEN IT, TRY AGAIN", Style.Bad)
		return
	end
	busy = true
	local id = Skins.inCondition(crate.Rewards[index].Id, condition)
	local function done()
		busy = false
		task.spawn(loadSkins)
	end
	Opening.play(layer, {
		crate = crate,
		index = index,
		condition = condition,
		have = have,
		left = left,
		on = isOn(id),
		equip = function()
			return equip(id)
		end,
		done = done,
		again = function()
			done()
			open(self, crate)
		end,
	})
end

-- From the server: how many of each crate the player has.
function Crates.owned(_self, crates: { [string]: number })
	owned = crates
	if page then
		refresh()
	end
end

-- From the server: a Robux purchase arrived.
function Crates.bought(_self, id: string)
	if page then
		say(`{Config.ById[id].Name} BOUGHT: IT'S IN MY CASES`, Style.Good)
	end
end

-- `top`: pixels over its list, for the tabs themselves and what else is there.
local TABS = 54
local function addTab(name: string, text: string, order: number, parent: Frame, layout: any, top: number)
	local button = Style.button(text, false, { Size = UDim2.fromOffset(170, 40), Position = UDim2.fromOffset((order - 1) * 178, 0), TextSize = 16, Parent = parent })
	local line = New "Frame" { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3), Parent = button }
	local list = New "ScrollingFrame" {
		Name = name,
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = parent,
		layout,
		New "UIPadding" { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 60) },
	}
	button.Activated:Connect(function()
		show(name)
	end)
	tabs[name] = { button = button, list = list, line = line, top = top }
end

local function newGrid(): UIGridLayout
	return New "UIGridLayout" { CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder }
end

-- Makes the page, hidden, in a gui of its own, and returns it. The menu's own gui draws by ZIndex alone, which would
-- mix this page's layers up with its others.
function Crates.build(): Frame
	if page then
		return page
	end
	Config = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig")) :: any
	Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins")) :: any
	Rarities = require(ReplicatedStorage.Shared:WaitForChild("Rarities")) :: any
	local components = script.Parent.Parent:WaitForChild("Components")
	New = require(components:WaitForChild("New")) :: any
	local folder = components:WaitForChild("Crates")
	Style = require(folder:WaitForChild("Style")) :: any
	CrateCard = require(folder:WaitForChild("CrateCard")) :: any
	OddsPanel = require(folder:WaitForChild("OddsPanel")) :: any
	Opening = require(folder:WaitForChild("Opening")) :: any
	WeaponView = require(folder:WaitForChild("WeaponView")) :: any
	SkinList = require(folder:WaitForChild("SkinList")) :: any
	SkinFilters = require(folder:WaitForChild("SkinFilters")) :: any
	InspectPanel = require(folder:WaitForChild("InspectPanel")) :: any

	local frame = New "Frame" {
		Name = "CratesPage",
		Position = UDim2.new(0, 20, 0, TOP),
		Size = UDim2.new(1, -40, 1, -TOP - 10),
		BackgroundTransparency = 1,
		Visible = false,
	}
	local scale = New "UIScale" {}
	root = New "Frame" {
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		BackgroundTransparency = 1,
		Parent = frame,
		scale,
	}
	local layerScale = New "UIScale" {}
	layer = New "Frame" { Name = "Layer", BackgroundTransparency = 1, ZIndex = 2, layerScale }
	local grids = { newGrid(), newGrid() }
	addTab("shop", "CASE SHOP", 1, root, grids[1], TABS)
	addTab("own", "MY CASES (0)", 2, root, grids[2], TABS)
	addTab("skins", "MY SKINS (0)", 3, root, New "UIListLayout" { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }, TABS + SkinFilters.HEIGHT + 12)
	local filters = SkinFilters.new({ Position = UDim2.fromOffset(0, TABS), Visible = false, Parent = root }, layer, function()
		skinList.draw()
	end)
	tabs.skins.list:GetPropertyChangedSignal("Visible"):Connect(function()
		filters.frame.Visible = tabs.skins.list.Visible
	end)
	skinList = SkinList.new(tabs.skins.list, toggleSkin, function(reward)
		InspectPanel.show(layer, reward)
	end, filters.matches, filters.active)

	empty = New "Frame" {
		Name = "Empty",
		Size = UDim2.new(1, 0, 0, 200),
		BackgroundTransparency = 1,
		Style.text(18, {
			Text = "YOU DON'T HAVE ANY CASES",
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 60),
			Size = UDim2.new(1, 0, 0, 24),
		}),
	}
	local go = Style.button("GO TO THE SHOP", true, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.fromOffset(180, 38),
		Parent = empty,
	})
	go.Activated:Connect(function()
		show("shop")
	end)
	-- over the list rather than in it, where the grid would treat it as a card
	local holder = New "Frame" { Name = "EmptyHolder", Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = root, empty }
	local function holderShown()
		holder.Visible = tabs.own.list.Visible
	end
	tabs.own.list:GetPropertyChangedSignal("Visible"):Connect(holderShown)

	toast = Style.text(15, {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.15,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 15,
		Parent = root,
		New "UIPadding" { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) },
	})

	for order, crate in Config.List do
		local actions = {
			buy = function()
				buy(Crates, crate, "buy")
			end,
			buyRobux = function()
				buy(Crates, crate, "buyRobux")
			end,
			open = function()
				open(Crates, crate)
			end,
			odds = function()
				showOdds(crate)
			end,
		}
		local card = CrateCard.new(crate, actions)
		card.frame.LayoutOrder = order
		card.frame.Parent = tabs.shop.list
		shopCards[crate.Id] = card

		local own = CrateCard.new(crate, { owned = true, open = actions.open, odds = actions.odds })
		own.frame.LayoutOrder = order
		own.frame.Parent = tabs.own.list
		ownCards[crate.Id] = own
	end

	-- the whole page is scaled to the screen, and as many cards put in a row as then fit
	local function fit()
		local room = frame.AbsoluteSize
		if room.X <= 0 or room.Y <= 0 then
			return
		end
		local size = math.clamp(math.min(room.X / DESIGN.X, room.Y / DESIGN.Y), MIN_SCALE, MAX_SCALE)
		scale.Scale, layerScale.Scale = size, size
		root.Size = UDim2.fromScale(1 / size, 1 / size)
		layer.Size = root.Size
		local width = room.X / size - 14
		local columns = math.clamp(math.floor((width + GAP) / (CARD_WIDTH + GAP)), 1, #Config.List)
		local cell = math.floor((width - GAP * (columns - 1)) / columns)
		for _, grid in grids do
			grid.CellSize = UDim2.fromOffset(math.min(cell, CARD_WIDTH * 2), CARD_HEIGHT)
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	page = frame
	New "ScreenGui" {
		Name = "Crates",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1,
		Parent = player:WaitForChild("PlayerGui"),
		frame,
		layer,
	}
	fit()
	refresh()
	show("shop")
	return frame
end

-- Gets the weapons and the wraps now, so that they are there by the time a crate is opened.
local function preload()
	local models, pictures = {}, {}
	for _, weapon in Skins.Weapons do
		table.insert(models, weapon.Model)
	end
	for _, wrap in Skins.Wraps do
		table.insert(pictures, New "ImageLabel" { Image = wrap.Image })
	end
	task.spawn(WeaponView.load, models)
	ContentProvider:PreloadAsync(pictures)
end

function Crates.start(self)
	if not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	Crates.build()
	task.spawn(preload)
	self.networker = Networker.client.new("CrateService", self)
	local crates, allowed = self.networker:fetch("ready")
	Crates.owned(self, crates or {})
	self.equips = Networker.client.new("EquipService", {})
	task.spawn(loadSkins)
	for _, crate in Config.List do
		shopCards[crate.Id].allowed(allowed == true)
		if crate.ProductId ~= 0 then
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, crate.ProductId, Enum.InfoType.Product)
				if ok and info.PriceInRobux then
					shopCards[crate.Id].robux(info.PriceInRobux)
				end
			end)
		end
	end
end

return Crates
