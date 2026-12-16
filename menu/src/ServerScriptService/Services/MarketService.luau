-- The market: players in this server sell each other skins for Seige Points. A listed skin is held
-- here until somebody buys it, and goes back to its seller if they take it down or leave.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)
local DataService = require(script.Parent.DataService)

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
