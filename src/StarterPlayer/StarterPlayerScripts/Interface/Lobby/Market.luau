-- The market page: skins other players have for sale, and putting up one of your own, for Seige Points or for Robux.
-- The server (MarketService) decides everything; this asks it and shows what it answered. Pages shows and hides
-- `Market.build()`'s frame.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local player = Players.LocalPlayer

local Market = {
	networker = nil :: any,
}

local TOP = 70 -- pixels taken by the bar along the top of the menu
local DESIGN = Vector2.new(1040, 620) -- the room the page is drawn for; it is scaled to what there is
local MIN_SCALE, MAX_SCALE = 0.6, 4
local TILE = Vector2.new(244, 158)
local TEXT, BUTTON, GAP = 44, 36, 14 -- the two lines under a card's picture, its button, and between cards
local SELL_BAR = 110 -- the price and the button under the skins to sell

-- These need modules only the menu place has, so they are fetched when the page is first made.
local Config: any, New: any, Parts: any, Style: any, RewardTile: any, Skins: any, Rarities: any

type Card = { frame: Frame, tile: any, top: TextLabel, bottom: TextLabel, button: TextButton, outline: UIStroke }

local page: Frame? = nil
local tabs: { [string]: { button: TextButton, view: Frame, line: Frame } } = {}
local browse: ScrollingFrame, nothing: TextLabel
local mineView: Frame, sellView: Frame, choose: ScrollingFrame, noSkins: TextLabel
local priceBox: TextBox, listButton: TextButton, chosenText: TextLabel, hint: TextLabel, toast: TextLabel
local currencyButtons: { [string]: TextButton } = {}

local listings: { any } = {} -- as the server last said
local mine: any = nil -- the player's own listing
local skins: { [string]: number } = {}
local cards: { [string]: Card } = {} -- for sale, by listing id
local choices: { [number]: Card } = {} -- their own skins, by skin id
local mineCard: Card? = nil
local chosen: number? = nil
local currency = "Points"
local confirming: string? = nil -- the listing whose button has been pressed once
local busy = false

local function comma(number: number): string
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

local function priceText(listing: any): string
	return if listing.currency == "Robux" then `{comma(listing.price)} ROBUX` else `{comma(listing.price)} SP`
end

-- The least that can be asked for the chosen skin (the server checks it too).
local function lowestPrice(): number
	local limits = Config.Market.Prices[currency]
	return limits.Floors and chosen and limits.Floors[Skins.All[chosen].Rarity] or limits.Min
end

-- Puts the usual price in the box, or the least allowed if that is more.
local function suggestPrice()
	priceBox.Text = tostring(math.max(Config.Market.Prices[currency].Default, lowestPrice()))
end

local function timeLeft(expires: number): string
	local left = math.max(expires - math.floor(workspace:GetServerTimeNow()), 0)
	return if left == 0 then "ENDING" else string.format("%d:%02d LEFT", left // 60, left % 60)
end

local toastId = 0
local function say(text: string, color: Color3)
	if not page or text == "" then
		return
	end
	toastId += 1
	local id = toastId
	toast.Text, toast.TextColor3, toast.Visible = text, color, true
	task.delay(3.5, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

-- Asks the server to do something, one at a time, and says what it answered.
local function ask(method: string, ...: any)
	if busy or not Market.networker then
		return
	end
	busy = true
	local ok, worked, text = pcall(Market.networker.fetch, Market.networker, method, ...)
	busy = false
	if not ok then
		warn(`Market: {method} failed: {worked}`)
		say("SOMETHING WENT WRONG, TRY AGAIN", Style.Bad)
	else
		say(text or "", if worked then Style.Good else Style.Bad)
	end
	return ok and worked
end

local function makeCard(skinId: number, parent: Instance, pressed: () -> ()): Card
	local skin = Skins.All[skinId]
	local tile = RewardTile.new({
		Name = skin.Wrap.Name,
		Weapon = skin.Weapon.Name,
		Model = skin.Weapon.Model,
		Wrap = skin.Wrap,
		Rarity = Rarities[skin.Rarity],
		Condition = skin.Condition,
	}, TILE, {})
	local outline = New "UIStroke" { Color = Style.Good, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter, Enabled = false, Parent = tile.frame }
	local function line(y: number, color: Color3)
		return Style.text(13, {
			TextColor3 = color,
			Position = UDim2.fromOffset(2, TILE.Y + y),
			Size = UDim2.new(1, -4, 0, 18),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local top, bottom = line(5, Color3.new(1, 1, 1)), line(24, Style.Soft)
	local frame = New "Frame" {
		Name = tostring(skinId),
		Size = UDim2.fromOffset(TILE.X, TILE.Y + TEXT + BUTTON),
		BackgroundTransparency = 1,
		tile.frame,
		top,
		bottom,
	}
	local button = Style.button("", true, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, BUTTON),
		Parent = frame,
	})
	button.Activated:Connect(pressed)
	frame.Parent = parent
	return { frame = frame, tile = tile, top = top, bottom = bottom, button = button, outline = outline }
end

-- Only the weapons that can be seen are drawn.
local queued = false
local function drawSoon()
	if queued then
		return
	end
	queued = true
	task.delay(0.05, function()
		queued = false
		local function draw(card: Card, list: ScrollingFrame?, view: Frame)
			local seen = page ~= nil and page.Visible and view.Visible
			if seen and list then
				local top, height = list.AbsolutePosition.Y, list.AbsoluteSize.Y
				local at, size = card.frame.AbsolutePosition.Y, card.frame.AbsoluteSize.Y
				seen = at + size > top and at < top + height
			end
			card.tile.draw(seen)
		end
		for _, card in cards do
			draw(card, browse, tabs.browse.view)
		end
		for _, card in choices do
			draw(card, choose, sellView)
		end
		if mineCard then
			draw(mineCard, nil, mineView)
		end
	end)
end

local function pressBuy(listing: any)
	if listing.seller == player.UserId then
		ask("cancel")
	elseif listing.currency == "Points" and confirming ~= listing.id then
		confirming = listing.id -- Robux has Roblox's own prompt to confirm; points are confirmed here
		local card = cards[listing.id]
		card.button.Text = `BUY FOR {priceText(listing)}?`
		card.button.BackgroundColor3 = Style.Good
		task.delay(3, function()
			if confirming == listing.id and cards[listing.id] then
				confirming = nil
				cards[listing.id].button.Text = `BUY · {priceText(listing)}`
				cards[listing.id].button.BackgroundColor3 = Color3.new(1, 1, 1)
			end
		end)
	else
		confirming = nil
		ask("buy", listing.seller, listing.id)
	end
end

local function drawListings()
	local wanted = {}
	for place, listing in listings do
		if not Skins.slot(listing.skin) then
			continue
		end
		wanted[listing.id] = true
		local card = cards[listing.id]
		if not card then
			card = makeCard(listing.skin, browse, function()
				pressBuy(listing)
			end)
			cards[listing.id] = card
			card.top.Text = if listing.seller == player.UserId then "YOUR LISTING" else listing.name
			card.button.Text = if listing.seller == player.UserId then "TAKE DOWN" else `BUY · {priceText(listing)}`
		end
		card.bottom.Text = `{priceText(listing)}  ·  {timeLeft(listing.expires)}`
		card.frame.LayoutOrder = place
	end
	for id, card in cards do
		if not wanted[id] then
			card.frame:Destroy()
			cards[id] = nil
		end
	end
	nothing.Visible = next(wanted) == nil
	drawSoon()
end

local function drawSell()
	mineView.Visible = mine ~= nil
	sellView.Visible = mine == nil
	if mine then
		if mineCard and mineCard.frame.Name ~= tostring(mine.skin) then
			mineCard.frame:Destroy()
			mineCard = nil
		end
		if not mineCard then
			local card = makeCard(mine.skin, mineView, function()
				ask("cancel")
			end)
			card.frame.AnchorPoint = Vector2.new(0.5, 0)
			card.frame.Position = UDim2.new(0.5, 0, 0, 40)
			card.button.Text = "TAKE DOWN"
			mineCard = card
		end
		local card = mineCard :: Card
		card.top.Text = `FOR SALE: {priceText(mine)}`
		card.bottom.Text = timeLeft(mine.expires)
	else
		local any = false
		for key, count in skins do
			local id = tonumber(key)
			if not id or not Skins.slot(id) then
				continue
			end
			any = true
			local card = choices[id]
			if not card then
				card = makeCard(id, choose, function()
					chosen = id
					suggestPrice()
					drawSell()
				end)
				choices[id] = card
				card.top.Text = string.upper(Skins.All[id].Wrap.Name)
				card.frame.LayoutOrder = -Rarities[Skins.All[id].Rarity].Order * 1000000 + id % 100000
			end
			card.bottom.Text = `YOU HAVE {count}`
			card.outline.Enabled = chosen == id
			card.button.Text = if chosen == id then "CHOSEN" else "CHOOSE"
			card.button.BackgroundColor3 = if chosen == id then Style.Good else Color3.new(1, 1, 1)
		end
		for id, card in choices do
			if not skins[tostring(id)] then
				card.frame:Destroy()
				choices[id] = nil
			end
		end
		if chosen and not skins[tostring(chosen)] then
			chosen = nil
		end
		noSkins.Visible = not any
		chosenText.Text = if chosen then string.upper(Skins.All[chosen].Name) else "CHOOSE A SKIN TO SELL"
		for name, button in currencyButtons do
			button.BackgroundColor3 = if name == currency then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			button.BackgroundTransparency = if name == currency then 0.05 else 0.5
			button.TextColor3 = if name == currency then Color3.new(0, 0, 0) else Color3.new(1, 1, 1)
		end
		local limits = Config.Market.Prices[currency]
		hint.Text = if currency == "Robux"
			then `{if lowestPrice() < limits.Max then `{lowestPrice()} TO ` else ""}{limits.Max} ROBUX. YOU GET 90%. BUYERS NEED ROBLOX PLUS.`
			else `{comma(limits.Min)} TO {comma(limits.Max)} SEIGE POINTS`
	end
	drawSoon()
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
	for other, tab in tabs do
		local on = other == name
		tab.view.Visible, tab.line.Visible = on, on
		tab.button.TextTransparency = if on then 0 else 0.45
	end
	if name == "sell" and Market.equips then
		drawSell()
		task.spawn(loadSkins)
	end
	drawSoon()
end

-- Opens SELL A SKIN with that one chosen (the locker's SELL button).
function Market.sell(id: number)
	show("sell")
	if not Market.equips then
		return
	end
	task.spawn(function()
		loadSkins()
		if not mine and skins[tostring(id)] then
			chosen = id
			suggestPrice()
			drawSell()
		end
	end)
end

local function addTab(name: string, text: string, place: number, root: Frame): Frame
	local button = New "TextButton" {
		Position = UDim2.fromOffset((place - 1) * 190, 0),
		Size = UDim2.fromOffset(180, 40),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = 20,
		FontFace = Parts.Bold,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = root,
	}
	local line = New "Frame" { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), Parent = button }
	local view = New "Frame" {
		Name = name,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 1, -54),
		BackgroundTransparency = 1,
		Parent = root,
	}
	button.Activated:Connect(function()
		show(name)
	end)
	tabs[name] = { button = button, view = view, line = line }
	return view
end

local function newGrid(parent: Instance, bottom: number): ScrollingFrame
	local list = New "ScrollingFrame" {
		Size = UDim2.new(1, 0, 1, -bottom),
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		New "UIGridLayout" {
			CellSize = UDim2.fromOffset(TILE.X, TILE.Y + TEXT + BUTTON),
			CellPadding = UDim2.fromOffset(GAP, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
		New "UIPadding" { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2) },
		Parent = parent,
	}
	for _, property in { "CanvasPosition", "AbsoluteSize", "AbsoluteCanvasSize" } do
		list:GetPropertyChangedSignal(property):Connect(drawSoon)
	end
	return list
end

local function empty(text: string, parent: Instance): TextLabel
	return Style.text(18, {
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0, 24),
		Visible = false,
		Parent = parent,
	})
end

function Market.build(): Frame
	if page then
		return page
	end
	local shared = ReplicatedStorage:WaitForChild("Shared")
	Config = require(shared:WaitForChild("MenuConfig")) :: any
	Skins = require(shared:WaitForChild("Skins")) :: any
	Rarities = require(shared:WaitForChild("Rarities")) :: any
	local components = script.Parent.Parent:WaitForChild("Components")
	New = require(components:WaitForChild("New")) :: any
	Style = require(components:WaitForChild("Crates"):WaitForChild("Style")) :: any
	Parts = require(components:WaitForChild("Parts")) :: any
	RewardTile = require(components:WaitForChild("Crates"):WaitForChild("RewardTile")) :: any

	local frame = New "Frame" {
		Name = "MarketPage",
		Position = UDim2.new(0, 20, 0, TOP),
		Size = UDim2.new(1, -40, 1, -TOP - 10),
		BackgroundTransparency = 1,
		Visible = false,
	}
	local scale = New "UIScale" {}
	local root = New "Frame" {
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		BackgroundTransparency = 1,
		Parent = frame,
		scale,
	}

	local forSale = addTab("browse", "FOR SALE", 1, root)
	browse = newGrid(forSale, 0)
	nothing = empty("NOTHING FOR SALE RIGHT NOW", forSale)

	local sell = addTab("sell", "SELL A SKIN", 2, root)
	mineView = New "Frame" { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = sell }
	sellView = New "Frame" { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = sell }
	choose = newGrid(sellView, SELL_BAR)
	noSkins = empty("NO SKINS TO SELL: THEY COME OUT OF CASES", sellView)

	local bar = Style.panel({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, SELL_BAR - 10),
		Parent = sellView,
	})
	chosenText = Style.text(16, {
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -32, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = bar,
	})
	for place, each in { { "Points", "SEIGE POINTS" }, { "Robux", "ROBUX" } } do
		local name = each[1]
		local button = Style.button(each[2], false, {
			Position = UDim2.fromOffset(16 + (place - 1) * 150, 42),
			Size = UDim2.fromOffset(140, 38),
			Parent = bar,
		})
		button.Activated:Connect(function()
			currency = name
			suggestPrice()
			drawSell()
		end)
		currencyButtons[name] = button
	end
	priceBox = New "TextBox" {
		Position = UDim2.fromOffset(326, 42),
		Size = UDim2.fromOffset(120, 38),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		Text = tostring(Config.Market.Prices.Points.Default),
		PlaceholderText = "PRICE",
		ClearTextOnFocus = false,
		FontFace = Parts.Bold,
		TextSize = 18,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = bar,
	}
	hint = Style.text(12, {
		TextColor3 = Style.Soft,
		Position = UDim2.fromOffset(460, 42),
		Size = UDim2.new(1, -660, 0, 38),
		TextWrapped = true,
		Parent = bar,
	})
	listButton = Style.button("LIST FOR 1 HOUR", true, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 42),
		Size = UDim2.fromOffset(170, 38),
		Parent = bar,
	})
	listButton.Activated:Connect(function()
		local price = tonumber((priceBox.Text:gsub("[,%s]", "")))
		if not chosen then
			say("CHOOSE A SKIN FIRST", Style.Bad)
		elseif not price then
			say("TYPE A PRICE", Style.Bad)
		elseif ask("post", chosen, currency, price) then
			chosen = nil
			loadSkins()
		end
	end)

	toast = Style.text(15, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.15,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 15,
		Parent = root,
		New "UIPadding" { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) },
	})

	-- the whole page is scaled to the screen
	local function fit()
		local room = frame.AbsoluteSize
		if room.X <= 0 or room.Y <= 0 then
			return
		end
		local size = math.clamp(math.min(room.X / DESIGN.X, room.Y / DESIGN.Y), MIN_SCALE, MAX_SCALE)
		scale.Scale = size
		root.Size = UDim2.fromScale(1 / size, 1 / size)
		drawSoon()
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible and sell.Visible and Market.equips then
			task.spawn(loadSkins)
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
	fit()
	show("browse")
	return frame
end

-- From the server: everything for sale.
function Market.listings(_self, all: { any })
	listings = all
	if page then
		drawListings()
	end
end

-- From the server: the player's own listing, or nothing.
function Market.mine(_self, listing: any)
	mine = listing
	if page then
		drawSell()
		if Market.equips then
			task.spawn(loadSkins)
		end
	end
end

function Market.notice(_self, text: string)
	say(text, Style.Good)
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
			drawListings()
			drawSell()
		end
	end
end

return Market
