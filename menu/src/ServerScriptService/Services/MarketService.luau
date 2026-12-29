-- The market: players sell each other skins, for Seige Points or for Robux, in every server of the menu. Each player has
-- at most one listing, for Config.Market.Time seconds; then the skin comes back and they can list another.
--
-- A listed skin is out of the seller's skins and kept in their saved data (profile.market.listing) until the listing is
-- settled: sold (they get the points; Robux has already reached them), or not (they get it back). That happens while they
-- are in a menu server, or when they next are. The listing itself is in MarketBoard.
--
-- Robux goes by Roblox's transfers (a game can't sell another player's game pass): the buyer needs Roblox Plus, the
-- seller gets 90% and the game 10%, and the skin is given when the transfer's receipt arrives.
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)
local Skins = require(ReplicatedStorage.Shared.Skins)
local DataService = require(script.Parent.DataService)
local MarketBoard = require(script.Parent.MarketBoard)
local Policies = require(script.Parent.Policies)

local REFRESH = 15 -- seconds between looks at what other servers have listed
local CHECK = 30 -- seconds between looks at whether a player's listing has sold
local GRACE = 15 -- seconds after a listing ends before the skin goes back, so a last-moment sale is in by then
local MOST_PENDING = 20 -- Robux purchases waiting for a receipt that are remembered
local MAX_RECEIPTS = 100 -- the same list, and length, as CrateService's

local MarketService = {}

local listings: { MarketBoard.Shown } = {}
local busy: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local checked: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function notice(self, player: Player, text: string)
	self.networker:fire(player, "notice", text)
end

-- One thing at a time for each player, as all of them wait on Roblox. Returns nothing if they are in the middle of one.
local function alone(player: Player, action: () -> ...any): ...any
	if busy[player] then
		return false, "ONE MOMENT"
	end
	busy[player] = true
	local results = table.pack(pcall(action))
	busy[player] = nil
	if not results[1] then
		warn(`Market: {results[2]}`)
		return false, "SOMETHING WENT WRONG, TRY AGAIN"
	end
	return table.unpack(results, 2, results.n)
end

local function sendMine(self, player: Player)
	local market = DataService:market(player)
	if market then
		self.networker:fire(player, "mine", market.listing)
	end
end

-- Changes this server's list at once; other servers see it when they next look.
local function relist(self, seller: number, listing: MarketBoard.Shown?)
	for i = #listings, 1, -1 do
		if listings[i].seller == seller then
			table.remove(listings, i)
		end
	end
	if listing then
		table.insert(listings, 1, listing)
	end
	self.networker:fireAll("listings", listings)
end

local function shownOf(player: Player, listing: any): MarketBoard.Shown
	return {
		seller = player.UserId,
		id = listing.id,
		skin = listing.skin,
		currency = listing.currency,
		price = listing.price,
		name = player.DisplayName,
		expires = listing.expires,
	}
end

-- Whether the player may trade that skin: what comes out of crates can't be traded in some regions.
local function mayTrade(player: Player): boolean
	Policies.load(player)
	return Policies.trading(player)
end

---------------------------------------------------------------------
-- Settling

-- Ends the player's listing: the skin back to them, or (`sold`) the points to them.
local function finish(self, player: Player, sold: boolean)
	local market = DataService:market(player)
	local listing = market and market.listing
	if not market or not listing then
		return
	end
	market.listing = nil
	local name = Skins.All[listing.skin].Name
	if not sold then
		DataService:give(player, listing.skin)
		notice(self, player, `YOUR {string.upper(name)} IS BACK: IT DIDN'T SELL`)
	elseif listing.currency == "Points" then
		DataService:add(player, "SeigePoints", listing.price)
		notice(self, player, `YOUR {string.upper(name)} SOLD FOR {listing.price} SP`)
	else
		notice(self, player, `YOUR {string.upper(name)} SOLD FOR {listing.price} ROBUX`)
	end
	DataService:saveNow(player)
	sendMine(self, player)
end

local function settleListing(self, player: Player)
	local market = DataService:market(player)
	local listing = market and market.listing
	if not market or not listing then
		return
	end
	local ok, record = MarketBoard.read(player.UserId)
	if not ok or DataService:market(player) ~= market then
		return
	end
	local mine = if record and record.id == listing.id then record else nil
	if mine and mine.buyer then
		finish(self, player, true)
	elseif mine and not mine.closed and os.time() < mine.expires + GRACE then
		if os.time() < mine.expires then
			MarketBoard.show(shownOf(player, listing)) -- in case the list lost it
		end
		return
	elseif mine and mine.hold and os.time() < mine.hold.ends then
		return -- someone is paying for it
	else
		finish(self, player, false)
	end
	MarketBoard.hide(player.UserId)
	relist(self, player.UserId, nil)
end

-- A Seige Points purchase that was cut off: they get the skin if it went through, and the points back if it didn't.
local function settlePurchases(self, player: Player)
	local market = DataService:market(player)
	if not market then
		return
	end
	for id, purchase in table.clone(market.buying) do
		if purchase.currency ~= "Points" then
			continue -- Robux ones wait for their receipt
		end
		local ok, record = MarketBoard.read(purchase.seller)
		if not ok or DataService:market(player) ~= market then
			return
		end
		market.buying[id] = nil
		if record and record.id == id and record.buyer == player.UserId then
			DataService:give(player, purchase.skin)
			notice(self, player, `{string.upper(Skins.All[purchase.skin].Name)} IS YOURS`)
		else
			DataService:add(player, "SeigePoints", purchase.price)
			notice(self, player, `A PURCHASE DIDN'T GO THROUGH, YOU GOT BACK {purchase.price} SP`)
		end
		DataService:saveNow(player)
	end
end

---------------------------------------------------------------------
-- What the menu asks for

function MarketService.ready(self, player: Player)
	self.networker:fire(player, "listings", listings)
	sendMine(self, player)
end

-- Lists one of their skins. Returns whether it worked, and what to tell them.
function MarketService.post(self, player: Player, skin: unknown, currency: unknown, price: unknown): (boolean, string)
	return alone(player, function()
		local limits = if type(currency) == "string" then Config.Market.Prices[currency] else nil
		if type(skin) ~= "number" or not Skins.slot(skin) or not limits then
			return false, "YOU CAN'T SELL THAT"
		end
		local lowest = limits.Floors and limits.Floors[Skins.All[skin].Rarity] or limits.Min
		if type(price) ~= "number" or price % 1 ~= 0 or price < lowest or price > limits.Max then
			return false, `THE PRICE HAS TO BE FROM {lowest} TO {limits.Max}`
		elseif not mayTrade(player) then
			return false, "YOU CAN'T TRADE CASE SKINS IN YOUR REGION"
		end
		local market = DataService:market(player)
		if not market then
			return false, "TRY AGAIN IN A MOMENT"
		elseif market.listing then
			return false, "YOU ALREADY HAVE A LISTING"
		elseif not DataService:take(player, skin) then
			return false, "YOU DON'T HAVE THAT SKIN"
		end
		local listing = {
			id = HttpService:GenerateGUID(false),
			skin = skin,
			currency = currency :: string,
			price = price,
			expires = os.time() + Config.Market.Time,
		}
		market.listing = listing
		-- saved as theirs-but-listed before anyone can see it, so it can't be both sold and still in their skins
		local saved = DataService:saveNow(player)
		local record = table.clone(listing) :: any
		record.name = player.DisplayName
		if not saved or not MarketBoard.create(player.UserId, record) then
			if DataService:market(player) == market then
				market.listing = nil
				DataService:give(player, skin)
				DataService:saveNow(player)
			end
			return false, "THE MARKET CAN'T BE REACHED, TRY AGAIN"
		end
		MarketBoard.show(shownOf(player, listing))
		relist(self, player.UserId, shownOf(player, listing))
		sendMine(self, player)
		return true, "LISTED FOR 1 HOUR"
	end)
end

function MarketService.cancel(self, player: Player): (boolean, string)
	return alone(player, function()
		local market = DataService:market(player)
		local listing = market and market.listing
		if not market or not listing then
			return false, "YOU HAVE NOTHING LISTED"
		end
		local _, closed = MarketBoard.change(player.UserId, listing.id, function(record)
			if not MarketBoard.open(record) then
				return false
			end
			record.closed = true
			return true
		end)
		if DataService:market(player) ~= market then
			return false, ""
		elseif not closed then
			settleListing(self, player) -- sold, or over, unless someone is just paying
			return false, if market.listing then "SOMEONE IS BUYING IT, TRY AGAIN SOON" else "IT WAS ALREADY OVER"
		end
		finish(self, player, false)
		MarketBoard.hide(player.UserId)
		relist(self, player.UserId, nil)
		return true, "TAKEN DOWN"
	end)
end

local function buyWithPoints(self, player: Player, seller: number, record: MarketBoard.Record): (boolean, string)
	local market = DataService:market(player) :: any
	local price, skin = record.price, record.skin
	if DataService:get(player, "SeigePoints") < price then
		return false, "NOT ENOUGH SEIGE POINTS"
	end
	-- paid and remembered first: settlePurchases sorts it out if the rest is cut off
	DataService:add(player, "SeigePoints", -price)
	market.buying[record.id] = { seller = seller, skin = skin, price = price, currency = "Points", at = os.time() }
	local function refund()
		market.buying[record.id] = nil
		DataService:add(player, "SeigePoints", price)
		DataService:saveNow(player)
	end
	if not DataService:saveNow(player) then
		if DataService:market(player) == market then
			refund()
		end
		return false, "THE MARKET CAN'T BE REACHED, TRY AGAIN"
	end
	local answered, bought = MarketBoard.change(seller, record.id, function(current)
		if not MarketBoard.open(current, player.UserId) then
			return false
		end
		current.buyer = player.UserId
		return true
	end)
	if DataService:market(player) ~= market then
		return false, "" -- they left: settlePurchases does it next time
	elseif not answered then
		task.delay(CHECK, function()
			alone(player, function()
				settlePurchases(self, player)
			end)
		end)
		return false, "CHECKING WHETHER THAT WENT THROUGH"
	elseif not bought then
		refund()
		return false, "SOMEBODY ELSE GOT THERE FIRST"
	end
	market.buying[record.id] = nil
	DataService:give(player, skin)
	DataService:saveNow(player)
	MarketBoard.hide(seller)
	relist(self, seller, nil)
	local there = Players:GetPlayerByUserId(seller)
	if there then
		task.spawn(alone, there, function()
			settleListing(self, there)
		end)
	end
	return true, `{string.upper(Skins.All[skin].Name)} IS YOURS`
end

-- Opens Roblox's prompt to send the seller the Robux. The skin is given by `paid`, when the receipt comes.
local function buyWithRobux(self, player: Player, seller: number, record: MarketBoard.Record): (boolean, string)
	local market = DataService:market(player) :: any
	if not player.HasRobloxSubscription then
		return false, "SENDING ROBUX NEEDS ROBLOX PLUS"
	elseif not DataService:saveNow(player) then
		return false, "THE MARKET CAN'T BE REACHED, TRY AGAIN"
	end
	-- nobody else is offered it while they decide
	local _, held = MarketBoard.change(seller, record.id, function(current)
		if not MarketBoard.open(current, player.UserId) then
			return false
		end
		current.hold = { buyer = player.UserId, ends = os.time() + Config.Market.Hold }
		return true
	end)
	if not held then
		return false, "SOMEBODY ELSE IS BUYING IT"
	end
	local ok, request = pcall(MarketplaceService.PromptRobuxTransferAsync, MarketplaceService, player, seller, record.price)
	if not ok or DataService:market(player) ~= market then
		if not ok then
			warn(`Market: couldn't prompt {player.Name}'s transfer: {request}`)
		end
		MarketBoard.change(seller, record.id, function(current)
			current.hold = nil
			return true
		end)
		return false, "ROBLOX WOULDN'T START THAT TRANSFER"
	end
	-- Roblox doesn't say when a prompt is cancelled, so old ones are dropped by number
	local oldest, count = nil, 0
	for key, purchase in market.buying do
		if purchase.currency == "Robux" then
			count += 1
			if not oldest or purchase.at < market.buying[oldest].at then
				oldest = key
			end
		end
	end
	if oldest and count >= MOST_PENDING then
		market.buying[oldest] = nil
	end
	market.buying[request] = {
		seller = seller,
		listing = record.id,
		skin = record.skin,
		price = record.price,
		currency = "Robux",
		at = os.time(),
	}
	DataService:saveNow(player)
	return true, ""
end

function MarketService.buy(self, player: Player, seller: unknown, id: unknown): (boolean, string)
	return alone(player, function()
		if type(seller) ~= "number" or type(id) ~= "string" or seller == player.UserId then
			return false, "YOU CAN'T BUY THAT"
		end
		local answered, record = MarketBoard.read(seller)
		if not answered then
			return false, "THE MARKET CAN'T BE REACHED, TRY AGAIN"
		elseif not record or record.id ~= id or not MarketBoard.open(record, player.UserId) then
			if not record or record.id ~= id or record.buyer or record.closed then
				relist(self, seller, nil)
			end
			return false, "THAT ONE ISN'T AVAILABLE"
		elseif not mayTrade(player) then
			return false, "YOU CAN'T TRADE CASE SKINS IN YOUR REGION"
		elseif not DataService:market(player) then
			return false, "TRY AGAIN IN A MOMENT"
		end
		if record.currency == "Robux" then
			return buyWithRobux(self, player, seller, record)
		end
		return buyWithPoints(self, player, seller, record)
	end)
end

---------------------------------------------------------------------
-- Robux receipts

-- The buyer's receipt: the Robux has been sent, so the skin is theirs. Roblox asks again, in any server, until this says
-- it is done, and it only says so once that is saved.
local function paid(self, info: any): Enum.ReceiptDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local market = player and DataService:market(player)
	local receipts = player and DataService:receipts(player)
	if not player or not market or not receipts then
		return Enum.ReceiptDecision.NotProcessedYet
	end
	if not table.find(receipts, info.PurchaseId) then
		local purchase = market.buying[info.TransferRequestId]
		if not purchase then
			return Enum.ReceiptDecision.NotProcessedYet
		end
		-- marked sold before the skin is given. If the listing is over by now (Roblox can hold a transfer for a
		-- parent's approval), they still get what they paid for.
		local answered, sold = MarketBoard.change(purchase.seller, purchase.listing, function(record)
			if record.buyer or record.closed then
				return false
			end
			record.buyer, record.hold = player.UserId, nil
			return true
		end)
		if not answered or DataService:market(player) ~= market then
			return Enum.ReceiptDecision.NotProcessedYet
		end
		if not table.find(receipts, info.PurchaseId) then
			table.insert(receipts, info.PurchaseId)
			if #receipts > MAX_RECEIPTS then
				table.remove(receipts, 1)
			end
			market.buying[info.TransferRequestId] = nil
			DataService:give(player, purchase.skin)
			notice(self, player, `{string.upper(Skins.All[purchase.skin].Name)} IS YOURS`)
		end
		if sold then
			MarketBoard.hide(purchase.seller)
			relist(self, purchase.seller, nil)
		end
	end
	return if DataService:saveNow(player)
		then Enum.ReceiptDecision.Processed
		else Enum.ReceiptDecision.NotProcessedYet
end

-- The seller's: Roblox has already given them the Robux, so their listing only needs settling.
local function received(self, info: any): Enum.ReceiptDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ReceiptDecision.NotProcessedYet
	end
	notice(self, player, `YOU RECEIVED {info.CurrencySpent} ROBUX`)
	task.delay(5, alone, player, function() -- once the buyer's server has marked it sold
		settleListing(self, player)
	end)
	return Enum.ReceiptDecision.Processed
end

---------------------------------------------------------------------

-- Keeps the list fresh, and settles the listings of the players here.
local function run(self)
	task.spawn(function()
		while true do
			if #Players:GetPlayers() > 0 then
				local found = MarketBoard.list()
				if found then
					listings = found
					self.networker:fireAll("listings", listings)
				end
			end
			task.wait(REFRESH)
		end
	end)
	while true do
		for _, player in Players:GetPlayers() do
			local market = DataService:market(player)
			if not market then
				continue
			end
			local listing = market.listing
			local first = checked[player] == nil
			local due = first or os.clock() - checked[player] >= CHECK
			if listing and os.time() >= listing.expires + GRACE then
				due = due or os.clock() - checked[player] >= 5
			end
			if due then
				checked[player] = os.clock()
				task.spawn(alone, player, function()
					if first then
						settlePurchases(self, player)
						sendMine(self, player)
					end
					settleListing(self, player)
				end)
			end
		end
		task.wait(1)
	end
end

function MarketService.init(self)
	self.networker = Networker.server.new("MarketService", self, { self.ready, self.post, self.cancel, self.buy })
	local ok, err = pcall(function()
		MarketplaceService:BindReceiptHandler(Enum.ReceiptType.RobuxTransferSender, function(info)
			return paid(self, info)
		end)
		MarketplaceService:BindReceiptHandler(Enum.ReceiptType.RobuxTransferReceiver, function(info)
			return received(self, info)
		end)
	end)
	if not ok then
		warn(`Market: no Robux transfers: {err}`)
	end
	task.spawn(run, self)
end

return MarketService
