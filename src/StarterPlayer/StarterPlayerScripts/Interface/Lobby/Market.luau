-- The market page: skins other players have for sale, putting up one of your own, for Seige Points or for Robux, and the one
-- you have up. The server (MarketService) decides everything; this asks it and shows what it answered. Pages shows and hides
-- `Market.build()`'s frame, and Market.title() is what the window says over it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Config = require(Shared:WaitForChild("MenuConfig")) :: any
local Rarities = require(Shared:WaitForChild("Rarities")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local crates, menu = components:WaitForChild("Crates"), components:WaitForChild("Menu")
local ItemTile = require(crates:WaitForChild("ItemTile")) :: any
local SkinFilters = require(crates:WaitForChild("SkinFilters")) :: any
local WeaponView = require(crates:WaitForChild("WeaponView")) :: any
local Weapons = require(crates:WaitForChild("Weapons")) :: any
local Kit = require(menu:WaitForChild("Kit")) :: any
local Tabs = require(menu:WaitForChild("Tabs")) :: any
local Stage = require(script.Parent.Stage)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local player = Players.LocalPlayer

local Market = {
	networker = nil :: any,
	equips = nil :: any,
	onTitle = nil :: (() -> ())?, -- what title() gives is different
}

local SURE = 3 -- seconds in which a second press on a price buys

type Card = { frame: Frame, tile: any, listing: any, seller: TextLabel, left: TextLabel, buy: any, hovered: boolean }
type Named = { frame: Frame, set: (number?) -> (), fit: (number, boolean) -> () }

local page: Frame? = nil
local tabs: any
local tab = "browse"
local views: { [string]: Frame } = {}
-- browse
local filters: any, browse: ScrollingFrame, nothing: TextLabel
-- sell
local choose: ScrollingFrame, noSkins: TextLabel, sellNamed: Named, currencies: any
local priceBox: TextBox, unit: TextLabel, lowest: TextLabel, highest: TextLabel, listButton: any, small: TextLabel
-- your listing
local mineNamed: Named, minePrice: TextLabel, mineLeft: TextLabel, mineBox: Frame, mineNone: Frame

local listings: { any } = {} -- as the server last said
local mine: any = nil -- the player's own listing
local skins: { [string]: number } = {}
local cards: { [string]: Card } = {} -- for sale, by listing id
local choices: { [number]: any } = {} -- their own skins' tiles, by skin id
local chosen: number? = nil
local currency = "Points"
local confirming: string? = nil -- the listing whose button has been pressed once
local busy = false

local function priceText(price: number, of: string): string
	return `{Kit.comma(price)} {if of == "Robux" then "ROBUX" else "SP"}`
end

-- What can be asked for the chosen skin (the server checks it too).
local function limits(): (number, number)
	local prices = Config.Market.Prices[currency]
	return prices.Floors and chosen and prices.Floors[Skins.All[chosen].Rarity] or prices.Min, prices.Max
end

local function typed(): number?
	return tonumber((priceBox.Text:gsub("[,%s]", "")))
end

-- Puts the usual price in the box, or the least allowed if that is more.
local function suggestPrice()
	priceBox.Text = Kit.comma(math.max(Config.Market.Prices[currency].Default, (limits())))
end

local function timeLeft(expires: number): string
	local left = math.max(expires - math.floor(workspace:GetServerTimeNow()), 0)
	return if left == 0 then "ENDING" elseif left < 60 then `{left} S LEFT` else `{left // 60} MIN LEFT`
end

local function say(text: string)
	if page and text ~= "" then
		Stage.news(text, 4)
	end
end

local function titled()
	if Market.onTitle then
		Market.onTitle()
	end
end

-- Asks the server to do something, one at a time, and says what it answered.
local function ask(method: string, ...: any): boolean
	if busy or not Market.networker then
		return false
	end
	busy = true
	local ok, worked, text = pcall(Market.networker.fetch, Market.networker, method, ...)
	busy = false
	if not ok then
		warn(`Market: {method} failed: {worked}`)
		say("SOMETHING WENT WRONG, TRY AGAIN")
	else
		say(text or "")
	end
	return ok and worked == true
end

local function lineOf(skin: any): string
	return string.upper(`{Weapons.short(skin.Weapon.Name)}  ·  {skin.Condition.Name}`)
end

---------------------------------------------------------------------
-- Drawing

-- Only the weapons that can be seen are drawn.
local queued = false
local function drawSoon()
	if queued then
		return
	end
	queued = true
	task.delay(0.05, function()
		queued = false
		local function draw(tile: any, skin: number, frame: Frame, list: ScrollingFrame, on: boolean)
			local top, height = list.AbsolutePosition.Y, list.AbsoluteSize.Y
			local at, size = frame.AbsolutePosition.Y, frame.AbsoluteSize.Y
			tile.set(if on and frame.Visible and at + size > top and at < top + height then Weapons.reward(skin) else nil)
		end
		local seen = page ~= nil and page.Visible
		for _, card in cards do
			draw(card.tile, card.listing.skin, card.frame, browse, seen and tab == "browse")
		end
		for id, tile in choices do
			draw(tile, id, tile.frame, choose, seen and tab == "sell")
		end
	end)
end

local cell, lower = Vector2.new(333, 360), 118 -- a listing's card, and what is under its weapon
local pick = Vector2.new(260, 240) -- one of their own

local function fitCard(card: Card)
	local compact = Stage.small
	local pad = if compact then 7 else 14
	local high = cell.Y - lower
	card.tile.fit(cell.X, high, if compact then 30 else 60, if compact then 11 else 18)
	local y, line = high + (if compact then 3 else 10), if compact then 13 else 20
	card.seller.Position, card.seller.Size = offset(pad, y), offset(cell.X * 0.5 - pad, line)
	card.left.Position, card.left.Size = offset(cell.X * 0.5, y), offset(cell.X * 0.5 - pad, line)
	card.seller.TextSize, card.left.TextSize = if compact then 10 else 15, if compact then 10 else 15
	y += line + (if compact then 3 else 10)
	card.buy.frame.Position, card.buy.frame.Size = offset(pad, y), offset(cell.X - pad * 2, cell.Y - y - pad)
	card.buy.label.TextSize = if compact then 13 else 20
end

local function drawBuy(card: Card)
	local listing = card.listing
	local own, sure = listing.seller == player.UserId, confirming == listing.id
	local price = priceText(listing.price, listing.currency)
	card.buy.label.Text = if own then "TAKE DOWN" elseif sure then "PRESS AGAIN TO BUY" elseif card.hovered then `BUY FOR {price}` else price
	card.buy.look(sure or card.hovered)
end

local function pressBuy(listing: any)
	if listing.seller == player.UserId then
		ask("cancel")
	elseif listing.currency == "Points" and confirming ~= listing.id then
		local before = confirming and cards[confirming]
		confirming = listing.id -- Robux has Roblox's own prompt to confirm; points are confirmed here
		if before then
			drawBuy(before)
		end
		drawBuy(cards[listing.id])
		task.delay(SURE, function()
			if confirming == listing.id then
				confirming = nil
				if cards[listing.id] then
					drawBuy(cards[listing.id])
				end
			end
		end)
	else
		confirming = nil
		drawBuy(cards[listing.id])
		ask("buy", listing.seller, listing.id)
	end
end

local function makeCard(listing: any): Card
	local skin = Skins.All[listing.skin]
	local tile = ItemTile.new({ name = "Skin", title = string.upper(skin.Wrap.Name), line = lineOf(skin), still = true })
	tile.tone(Rarities[skin.Rarity].Color)
	local own = listing.seller == player.UserId
	local seller = Kit.text(15, { Name = "Seller", Text = if own then "YOU" else listing.name, TextColor3 = if own then Parts.White else Kit.Soft, TextTruncate = Enum.TextTruncate.AtEnd })
	local left = Kit.text(15, { Name = "Left", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
	local buy = Kit.button("", false, 20)
	Button.animate(buy.button)
	local card: Card = {
		frame = New "Frame" {
			Name = listing.id,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.45,
			New "UIStroke" { Color = Parts.Line, Transparency = 0.6, LineJoinMode = Enum.LineJoinMode.Miter },
			tile.frame,
			seller,
			left,
			buy.frame,
		},
		tile = tile,
		listing = listing,
		seller = seller,
		left = left,
		buy = buy,
		hovered = false,
	}
	for signal, on in { [buy.button.MouseEnter] = true, [buy.button.SelectionGained] = true, [buy.button.MouseLeave] = false, [buy.button.SelectionLost] = false } do
		signal:Connect(function()
			card.hovered = on
			drawBuy(card)
		end)
	end
	buy.button.Activated:Connect(function()
		pressBuy(listing)
	end)
	drawBuy(card)
	fitCard(card)
	card.frame.Parent = browse
	return card
end

local function drawListings()
	local wanted, order = {}, {}
	for place, listing in listings do
		if Skins.slot(listing.skin) then
			wanted[listing.id] = true
			table.insert(order, { listing = listing, place = place, key = 0 })
		end
	end
	local sort = filters.picked("SORT")
	if sort then
		for _, each in order do
			each.key = sort.key(each.listing)
		end
		table.sort(order, function(a, b)
			return if a.key ~= b.key then a.key < b.key else a.place < b.place
		end)
	end
	local some = 0
	for place, each in order do
		local listing = each.listing
		local card = cards[listing.id] or makeCard(listing)
		cards[listing.id] = card
		card.left.Text = timeLeft(listing.expires)
		card.frame.LayoutOrder = place
		card.frame.Visible = filters.matches(listing.skin, listing)
		some += if card.frame.Visible then 1 else 0
	end
	for id, card in cards do
		if not wanted[id] then
			card.frame:Destroy()
			cards[id] = nil
		end
	end
	nothing.Visible = some == 0
	nothing.Text = if #order == 0 then "NOTHING FOR SALE RIGHT NOW" else "NOTHING FOR SALE MATCHES"
	drawSoon()
end

local function drawPrice()
	local low, high = limits()
	local price = typed()
	lowest.Text, highest.Text = `LOWEST {Kit.comma(low)}`, `HIGHEST {Kit.comma(high)}`
	lowest.TextColor3 = if price and price < low then Kit.Bad else Kit.Soft
	highest.TextColor3 = if price and price > high then Kit.Bad else Kit.Soft
	unit.Text = if currency == "Robux" then "ROBUX" else "SP"
	local ready = mine ~= nil or chosen ~= nil
	listButton.look(ready)
	listButton.label.Text = if mine
		then "SEE YOUR LISTING"
		elseif not chosen then "PICK A SKIN FIRST"
		elseif not price then "TYPE A PRICE"
		else `LIST FOR {priceText(math.floor(price), currency)}`
	small.Text = if mine
		then "You have one up already.\nTake it down to sell another."
		elseif currency == "Robux" then "You get 90% of it. Buyers need Roblox Plus.\nStays up for one hour, one skin at a time."
		else "Stays up for one hour, then comes back to you.\nOne skin at a time."
end

local function choice(id: number?)
	chosen = id
	for other, tile in choices do
		tile.pick(other == id)
	end
	sellNamed.set(id)
	drawPrice()
end

local function drawSell()
	local any = false
	for key, count in skins do
		local id = tonumber(key)
		if not id or not Skins.slot(id) then
			continue
		end
		any = true
		local tile = choices[id]
		if not tile then
			local skin = Skins.All[id]
			tile = ItemTile.new({ name = key, title = string.upper(skin.Wrap.Name), line = lineOf(skin) })
			tile.tone(Rarities[skin.Rarity].Color)
			tile.pick(chosen == id)
			tile.fit(pick.X, pick.Y, if Stage.small then 30 else 56, if Stage.small then 11 else 16)
			tile.frame.LayoutOrder = -Rarities[skin.Rarity].Order * 1000000 + id % 100000
			tile.button.Activated:Connect(function()
				choice(id)
				suggestPrice()
			end)
			tile.frame.Parent = choose
			choices[id] = tile
		end
		tile.badge(if count > 1 then `x{count}` else nil)
	end
	for id, tile in choices do
		if not skins[tostring(id)] then
			tile.frame:Destroy()
			choices[id] = nil
		end
	end
	if chosen and not skins[tostring(chosen)] then
		choice(nil)
	end
	noSkins.Visible = not any
	drawPrice()
	drawSoon()
end

local shownMine: string? = nil
local function drawMine()
	mineBox.Visible, mineNone.Visible = mine ~= nil, mine == nil
	local id = mine and mine.id
	if id ~= shownMine or not mine then
		shownMine = id
		mineNamed.set(mine and mine.skin)
	end
	if mine then
		minePrice.Text, mineLeft.Text = priceText(mine.price, mine.currency), timeLeft(mine.expires)
	end
end

local function draw()
	if tab == "browse" then
		drawListings()
	elseif tab == "sell" then
		drawSell()
	else
		drawMine()
	end
end

-- Their skins change with every listing, sale and case opened.
local function loadSkins()
	local ok, owned = pcall(Market.equips.fetch, Market.equips, "ready")
	if ok and owned then
		skins = owned
		drawSell()
	end
end

local function show(name: string)
	tab = name
	tabs.select(name)
	for other, view in views do
		view.Visible = other == name
	end
	if name == "sell" and Market.equips then
		task.spawn(loadSkins)
	end
	draw()
	drawSoon()
	titled()
end

local function pressList()
	local price = typed()
	local low, high = limits()
	if mine then
		show("mine")
	elseif not chosen then
		say("PICK A SKIN FIRST")
	elseif not price or price % 1 ~= 0 or price < low or price > high then
		say(`THE PRICE HAS TO BE FROM {Kit.comma(low)} TO {Kit.comma(high)}`)
	elseif ask("post", chosen, currency, price) then
		choice(nil)
		show("mine")
		loadSkins()
	end
end

-- What the window says over the page (Stage.window).
function Market.title(): (string, string, any, any)
	local note = "One at a time"
	if tab == "browse" then
		note = `{#listings} for sale`
	elseif tab == "mine" then
		note = if mine then "For sale in every server" else ""
	end
	return "Market", note, nil, { tabs = tabs }
end

-- Opens SELL with that one picked (the locker's SELL button).
function Market.sell(id: number)
	show("sell")
	if not Market.equips then
		return
	end
	task.spawn(function()
		loadSkins()
		if not mine and skins[tostring(id)] then
			choice(id)
			suggestPrice()
		end
	end)
end

---------------------------------------------------------------------
-- Building

-- A skin's rarity, name and weapon, over the weapon itself.
local function named(parent: Frame): Named
	local rarity = Kit.text(16, { Name = "Rarity" })
	local title = Kit.text(40, { Name = "Title", TextTruncate = Enum.TextTruncate.AtEnd })
	local weapon = Kit.text(18, { Name = "Weapon", TextColor3 = Kit.Soft, TextTruncate = Enum.TextTruncate.AtEnd })
	local view = WeaponView.new(2, { AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Size = scale(1, 1) })
	Parts.aspect(2).Parent = view.frame
	local room = Kit.holder("Room", { view.frame })
	local frame = Kit.holder("Named", { Parent = parent, rarity, title, weapon, room })
	return {
		frame = frame,
		set = function(id: number?)
			local skin = id and Skins.All[id]
			view.set(if id then Weapons.reward(id) else nil)
			title.Text = if skin then string.upper(skin.Wrap.Name) else "PICK A SKIN"
			title.TextTransparency = if skin then 0 else 0.5
			rarity.Text = if skin then `{Rarities[skin.Rarity].Name}  ·  {string.upper(skin.Condition.Name)}` else ""
			rarity.TextColor3 = if skin then Rarities[skin.Rarity].Color else Kit.Soft
			weapon.Text = if skin then string.upper(Weapons.short(skin.Weapon.Name)) else ""
		end,
		fit = function(height: number, compact: boolean)
			rarity.Size, rarity.TextSize = UDim2.new(1, 0, 0, if compact then 13 else 20), if compact then 11 else 16
			title.Position, title.Size = offset(0, if compact then 13 else 24), UDim2.new(1, 0, 0, if compact then 20 else 48)
			title.TextSize = if compact then 18 else 40
			weapon.Position, weapon.Size = offset(0, if compact then 33 else 74), UDim2.new(1, 0, 0, if compact then 13 else 22)
			weapon.TextSize = if compact then 11 else 18
			local from = if compact then 48 else 104
			room.Position, room.Size = offset(0, from), UDim2.new(1, 0, 0, math.max(height - from, 0))
		end,
	}
end

local function newList(name: string, parent: Frame): (ScrollingFrame, UIGridLayout)
	local grid = New "UIGridLayout" { SortOrder = Enum.SortOrder.LayoutOrder }
	local list = New "ScrollingFrame" {
		Name = name,
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		grid,
		New "UIPadding" { PaddingLeft = UDim.new(0, 1), PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 1) },
		Parent = parent,
	}
	for _, property in { "CanvasPosition", "AbsoluteSize", "AbsoluteCanvasSize" } do
		list:GetPropertyChangedSignal(property):Connect(drawSoon)
	end
	return list, grid
end

local function box(name: string, parent: Frame): Frame
	return New "Frame" {
		Name = name,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.45,
		New "UIStroke" { Color = Parts.White, Transparency = 0.8, LineJoinMode = Enum.LineJoinMode.Miter },
		Kit.checks(0.95),
		Parent = parent,
	}
end

local function lists(): { any }
	local guns = {}
	for id, weapon in Skins.Weapons do
		if not weapon.Knife then
			local slot = tostring(id)
			table.insert(guns, {
				name = string.upper(Weapons.short(weapon.Name)),
				has = function(skin: number)
					return Skins.slot(skin) == slot
				end,
			})
		end
	end
	table.sort(guns, function(a, b)
		return a.name < b.name
	end)
	table.insert(guns, 1, {
		name = "KNIVES",
		has = function(skin: number)
			return Skins.slot(skin) == Skins.KNIFE_SLOT
		end,
	})
	local function of(name: string, wanted: string)
		return {
			name = name,
			has = function(_, listing: any)
				return listing.currency == wanted
			end,
		}
	end
	local function by(name: string, key: (any) -> number)
		return {
			name = name,
			key = key,
			has = function()
				return true
			end,
		}
	end
	return {
		{ title = "GUN", all = "ALL GUNS", list = guns },
		SkinFilters.rarities(),
		{ title = "PRICE", all = "SP AND ROBUX", list = { of("SEIGE POINTS", "Points"), of("ROBUX", "Robux") } },
		{
			title = "SORT",
			all = "NEWEST",
			list = {
				by("ENDING SOON", function(listing)
					return listing.expires
				end),
				by("LOWEST PRICE", function(listing) -- points first: the two can't be compared
					return listing.price + (if listing.currency == "Robux" then 10 ^ 9 else 0)
				end),
				by("BEST FIRST", function(listing)
					return -Rarities[Skins.All[listing.skin].Rarity].Order
				end),
			},
		},
	}
end

function Market.build(): Frame
	if page then
		return page
	end
	tabs = Tabs.new({ { "browse", "BROWSE" }, { "sell", "SELL" }, { "mine", "YOUR LISTING" } }, show)
	local zoom = New "UIScale" {}
	local root = Kit.holder("Root", { zoom })
	local frame = Kit.holder("MarketPage", { Visible = false, root })
	for _, name in { "browse", "sell", "mine" } do
		views[name] = Kit.holder(name, { Size = scale(1, 1), Visible = false, Parent = root })
	end

	filters = SkinFilters.new({}, root, function()
		if browse then
			drawListings()
		end
	end, lists())
	filters.frame.Parent = views.browse
	local browseGrid: UIGridLayout, chooseGrid: UIGridLayout
	browse, browseGrid = newList("Listings", views.browse)
	nothing = Kit.text(18, { Name = "Nothing", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = views.browse })

	local heading = Kit.heading("PICK A SKIN TO SELL", 19)
	heading.Parent = views.sell
	choose, chooseGrid = newList("Skins", views.sell)
	noSkins = Kit.text(17, { Name = "Nothing", Text = "NO SKINS TO SELL: THEY COME OUT OF CASES", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Visible = false, Parent = views.sell })
	local panel = box("Sell", views.sell)
	local pad = Kit.holder("Inside", { Parent = panel })
	sellNamed = named(pad)
	local sellFor = Kit.text(16, { Name = "SellFor", Text = "SELL FOR", TextColor3 = Kit.Soft, Parent = pad })
	currencies = Tabs.new({ { "Points", "SEIGE POINTS" }, { "Robux", "ROBUX" } }, function(name)
		currency = name
		currencies.select(name)
		suggestPrice()
		drawPrice()
	end)
	currencies.frame.Parent = pad
	currencies.select(currency)
	unit = Kit.text(20, { Name = "Unit", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
	priceBox = Kit.search("PRICE", { Parent = pad })
	priceBox.Name = "Price"
	local field = New "Frame" { Name = "PriceBox", BackgroundTransparency = 1, Parent = pad, unit }
	lowest = Kit.text(16, { Name = "Lowest", TextColor3 = Kit.Soft, Parent = pad })
	highest = Kit.text(16, { Name = "Highest", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Parent = pad })
	listButton = Kit.button("", true, 27)
	listButton.frame.Parent = pad
	Button.animate(listButton.button)
	listButton.button.Activated:Connect(pressList)
	small = Kit.text(16, { Name = "Small", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Parent = pad })
	priceBox:GetPropertyChangedSignal("Text"):Connect(drawPrice)
	priceBox.FocusLost:Connect(function()
		local price = typed()
		if price and price >= 0 and price < 10 ^ 9 then
			priceBox.Text = Kit.comma(math.floor(price))
		end
	end)

	mineBox = box("Listing", views.mine)
	local minePad = Kit.holder("Inside", { Parent = mineBox })
	mineNamed = named(minePad)
	minePrice = Kit.text(34, { Name = "Price", Parent = minePad })
	mineLeft = Kit.text(20, { Name = "Left", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Parent = minePad })
	local down = Kit.button("TAKE DOWN", true, 27)
	down.frame.Parent = minePad
	Button.animate(down.button)
	down.button.Activated:Connect(function()
		ask("cancel")
	end)
	local mineSmall = Kit.text(16, { Name = "Small", Text = "Everyone can see it, in every server.\nIf nobody buys it, it comes back to you.", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Parent = minePad })
	local noneText = Kit.text(24, { Name = "Words", Text = "YOU HAVE NOTHING UP FOR SALE", TextXAlignment = Enum.TextXAlignment.Center })
	local sellOne = Kit.button("SELL A SKIN", true, 22)
	Button.animate(sellOne.button)
	sellOne.button.Activated:Connect(function()
		show("sell")
	end)
	mineNone = Kit.holder("None", { Size = scale(1, 1), noneText, sellOne.frame, Parent = views.mine })

	-- everything is drawn in the stage's pixels, and scaled with it
	local function fit()
		local compact, width, height = Stage.small, Stage.inside.width, Stage.inside.height
		zoom.Scale = Stage.scale
		root.Size = offset(width, height)
		local gap = if compact then 6 else 16

		local bar = if compact then 27 else 44
		filters.fit(if compact then width else math.min(width, 1250), bar, compact)
		local from = bar + (if compact then 8 else 14)
		browse.Position, browse.Size = offset(0, from), offset(width, height - from)
		nothing.Position, nothing.Size, nothing.TextSize = offset(0, from + (if compact then 40 else 120)), offset(width, 30), if compact then 13 else 20
		local columns = if compact then 4 else 5
		lower = if compact then 52 else 118
		cell = Vector2.new(math.floor((width - 16 - gap * (columns - 1)) / columns), if compact then 142 else math.floor((height - from - gap - 4) / 2))
		browseGrid.CellSize, browseGrid.CellPadding = offset(cell.X, cell.Y), offset(gap, gap)
		for _, card in cards do
			fitCard(card)
		end

		gap = if compact then 6 else 14
		local left = math.floor(width * (if compact then 0.62 else 0.638))
		local words = heading:FindFirstChild("Words") :: TextLabel
		words.TextSize = if compact then 13 else 19
		heading.Size = offset(0, if compact then 17 else 26)
		from = if compact then 25 else 42
		choose.Position, choose.Size = offset(0, from), offset(left, height - from)
		noSkins.Position, noSkins.Size, noSkins.TextSize = offset(0, from + (if compact then 30 else 100)), offset(left - 16, 40), if compact then 12 else 17
		columns = if compact then 3 else 4
		pick = Vector2.new(math.floor((left - 16 - gap * (columns - 1)) / columns), if compact then 92 else math.floor((height - from - gap * 2 - 4) / 3))
		chooseGrid.CellSize, chooseGrid.CellPadding = offset(pick.X, pick.Y), offset(gap, gap)
		for _, tile in choices do
			tile.fit(pick.X, pick.Y, if compact then 30 else 56, if compact then 11 else 16)
		end

		local x = left + (if compact then 8 else 26)
		panel.Position, panel.Size = offset(x, 0), offset(width - x, height)
		local inset = if compact then 10 else 30
		local wide, high = width - x - inset * 2, height - inset * 2 + (if compact then 6 else 10)
		pad.Position, pad.Size = offset(inset, inset - (if compact then 3 else 5)), offset(wide, high)
		local y = high
		local function up(object: GuiObject, tall: number, before: number) -- from the foot
			y -= tall
			object.Position, object.Size = offset(0, y), offset(wide, tall)
			y -= before
		end
		small.Visible, sellFor.Visible = not compact, not compact
		if not compact then
			up(small, 46, 16)
		end
		up(listButton.frame, if compact then 34 else 74, if compact then 4 else 18)
		up(lowest, if compact then 13 else 20, if compact then 3 else 8)
		highest.Position, highest.Size = lowest.Position, lowest.Size
		up(priceBox, if compact then 30 else 84, if compact then 5 else 14)
		field.Position, field.Size = priceBox.Position, offset(wide - (if compact then 8 else 22), if compact then 30 else 84)
		up(currencies.frame, if compact then 24 else 48, if compact then 4 else 8)
		currencies.fit(if compact then 24 else 48, if compact then 11 else 17, wide)
		if not compact then
			up(sellFor, 20, 10)
		end
		sellNamed.frame.Size = offset(wide, y)
		sellNamed.fit(y, compact)
		listButton.label.TextSize = if compact then 15 else 27
		lowest.TextSize, highest.TextSize = if compact then 10 else 16, if compact then 10 else 16
		priceBox.TextSize, unit.TextSize = if compact then 18 else 38, if compact then 12 else 20

		local mineWide = math.min(width, if compact then 420 else 900)
		mineBox.AnchorPoint, mineBox.Position, mineBox.Size = Vector2.new(0.5, 0), scale(0.5, 0), offset(mineWide, height)
		wide = mineWide - inset * 2
		minePad.Position, minePad.Size = pad.Position, offset(wide, high)
		y = high
		mineSmall.Visible = not compact
		if not compact then
			up(mineSmall, 46, 16)
		end
		up(down.frame, if compact then 34 else 74, if compact then 6 else 18)
		up(minePrice, if compact then 22 else 44, if compact then 4 else 10)
		mineLeft.Position, mineLeft.Size = minePrice.Position, minePrice.Size
		mineNamed.frame.Size = offset(wide, y)
		mineNamed.fit(y, compact)
		down.label.TextSize, minePrice.TextSize, mineLeft.TextSize = if compact then 15 else 27, if compact then 18 else 36, if compact then 12 else 20
		noneText.TextSize, noneText.Position, noneText.Size = if compact then 15 else 26, scale(0, 0.36), scale(1, 0.08)
		sellOne.frame.Position, sellOne.frame.Size = UDim2.new(0.5, if compact then -70 else -130, 0.48, 0), if compact then offset(140, 34) else offset(260, 64)
		sellOne.label.TextSize = if compact then 14 else 22
		drawSoon()
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			if tab == "sell" and Market.equips then
				task.spawn(loadSkins)
			end
			draw()
		end
		drawSoon()
	end)

	page = frame
	New "ScreenGui" {
		Name = "Market",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1,
		Parent = player:WaitForChild("PlayerGui"),
		frame,
	}
	choice(nil)
	suggestPrice()
	Stage.arranged(fit)
	show("browse")
	return frame
end

---------------------------------------------------------------------
-- From the server

-- Everything for sale.
function Market.listings(_self, all: { any })
	listings = all
	if page then
		drawListings()
		titled()
	end
end

-- The player's own listing, or nothing.
function Market.mine(_self, listing: any)
	mine = listing
	if page then
		drawMine()
		drawPrice()
		titled()
		if Market.equips then
			task.spawn(loadSkins)
		end
	end
end

function Market.notice(_self, text: string)
	say(text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Market", Text = text })
	end)
end

function Market.start(self)
	if not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	Market.build()
	self.equips = Networker.client.new("EquipService", {})
	self.networker = Networker.client.new("MarketService", self)
	self.networker:fire("ready")
	while true do
		task.wait(1)
		if (page :: Frame).Visible then
			draw() -- the times
		end
	end
end

return Market
