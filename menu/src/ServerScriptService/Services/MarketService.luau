-- The market: players in this server sell each other skins for Seige Points. A listed skin is held
-- here until somebody buys it, and goes back to its seller if they take it down or leave.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)
local DataService = require(script.Parent.DataService)
local Policies = require(script.Parent.Policies)

local MarketService = {}

type Listing = { id: number, seller: Player, skin: number }

local listings: { Listing } = {}
local nextId = 0

local function shown(): { any }
	local result = {}
	for _, listing in listings do
		table.insert(result, {
			id = listing.id,
			sellerId = listing.seller.UserId,
			seller = listing.seller.DisplayName,
			skin = Config.Skins[listing.skin],
			price = Config.MarketPrice,
		})
	end
	return result
end

-- Whether the player may trade that skin: what comes out of crates can't be traded in some regions.
local function mayTrade(self, player: Player, skin: number): boolean
	if table.find(Config.StarterSkins, skin) or Policies.trading(player) then
		return true
	end
	task.spawn(Policies.load, player) -- in case it just isn't known yet
	self.networker:fire(player, "notice", "You can't trade crate skins in your region")
	return false
end

local function update(self)
	self.networker:fireAll("listings", shown())
end

function MarketService.ready(self, player: Player)
	self.networker:fire(player, "listings", shown())
end

-- Lists the first skin the player owns.
function MarketService.post(self, player: Player)
	local skins = DataService:skins(player)
	if not skins or #skins == 0 then
		self.networker:fire(player, "notice", "You have no skins to sell")
		return
	end
	if not mayTrade(self, player, skins[1]) then
		return
	end
	nextId += 1
	table.insert(listings, { id = nextId, seller = player, skin = table.remove(skins, 1) :: number })
	update(self)
end

-- Buys a listing, or takes it down if it is the player's own.
function MarketService.buy(self, player: Player, id: unknown)
	local skins = DataService:skins(player)
	if not skins then
		return
	end
	for i, listing in listings do
		if listing.id == id then
			if listing.seller ~= player then
				if not mayTrade(self, player, listing.skin) then
					return
				end
				if DataService:get(player, "SeigePoints") < Config.MarketPrice then
					self.networker:fire(player, "notice", "Not enough Seige Points")
					return
				end
				DataService:add(player, "SeigePoints", -Config.MarketPrice)
				DataService:add(listing.seller, "SeigePoints", Config.MarketPrice)
			end
			table.remove(listings, i)
			table.insert(skins, listing.skin)
			update(self)
			return
		end
	end
end

function MarketService.init(self)
	self.networker = Networker.server.new("MarketService", self, { self.ready, self.post, self.buy })
	table.insert(DataService.held, function(player)
		local held = {}
		for _, listing in listings do
			if listing.seller == player then
				table.insert(held, listing.skin)
			end
		end
		return held
	end)
	table.insert(DataService.beforeSave, function(player)
		local skins = DataService:skins(player)
		for i = #listings, 1, -1 do
			if listings[i].seller == player and skins then
				table.insert(skins, (table.remove(listings, i) :: Listing).skin)
			end
		end
		update(self)
	end)
end

return MarketService
