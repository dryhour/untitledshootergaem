-- Where the market's listings are, for every server of the menu. The DataStore has the truth, a record for each seller
-- (one listing at a time), and every change to it is made with UpdateAsync, so two buyers can't both get one. The
-- MemoryStore has the list to browse, which forgets each listing by itself when its time is up.
local DataStoreService = game:GetService("DataStoreService")
local MemoryStoreService = game:GetService("MemoryStoreService")

local MOST = 100 -- listings shown

export type Record = {
	id: string,
	skin: number,
	currency: string, -- "Points" or "Robux"
	price: number,
	name: string, -- the seller's
	expires: number, -- os.time()
	hold: { buyer: number, ends: number }?, -- someone has Roblox's Robux prompt open for it
	buyer: number?, -- sold to
	closed: boolean?, -- taken down by the seller
}
export type Shown = { seller: number, id: string, skin: number, currency: string, price: number, name: string, expires: number }

local MarketBoard = {}

local store: DataStore? = nil
local index = MemoryStoreService:GetSortedMap("MarketListings")

do
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, "Market")
	if ok then
		store = result
	else
		warn(`No data store, so there is no market: {result}`)
	end
end

local function keyOf(seller: number): string
	return `User_{seller}`
end

-- Whether it can still be bought, or taken down, by that player.
function MarketBoard.open(record: Record, buyer: number?): boolean
	local hold = record.hold
	return not record.buyer
		and not record.closed
		and os.time() < record.expires
		and (not hold or hold.ends <= os.time() or hold.buyer == buyer)
end

-- The seller's record. Returns whether it could be read, and what is there. Yields.
function MarketBoard.read(seller: number): (boolean, Record?)
	if not store then
		return false, nil
	end
	local options = Instance.new("DataStoreGetOptions")
	options.UseCache = false
	local ok, record = pcall(store.GetAsync, store, keyOf(seller), options)
	if not ok then
		warn(`Market: couldn't read {seller}'s listing: {record}`)
		return false, nil
	end
	return true, record
end

-- Puts a new record in place of the seller's old one. Returns whether it worked. Yields.
function MarketBoard.create(seller: number, record: Record): boolean
	if not store then
		return false
	end
	local ok, err = pcall(store.SetAsync, store, keyOf(seller), record, { seller })
	if not ok then
		warn(`Market: couldn't list for {seller}: {err}`)
	end
	return ok
end

-- Changes the seller's record, if it is still that listing and `change` says yes to it. Returns whether Roblox answered
-- (if not, it can't be known whether it was changed) and whether it was changed. Yields.
function MarketBoard.change(seller: number, id: string, change: (Record) -> boolean): (boolean, boolean)
	if not store then
		return false, false
	end
	local changed = false
	local ok, err = pcall(store.UpdateAsync, store, keyOf(seller), function(record: Record?)
		changed = record ~= nil and record.id == id and change(record)
		if not changed then
			return nil
		end
		return record, { seller }
	end)
	if not ok then
		warn(`Market: couldn't change {seller}'s listing: {err}`)
		return false, false
	end
	return true, changed
end

function MarketBoard.show(listing: Shown)
	local left = listing.expires - os.time()
	if left > 0 then
		local ok, err = pcall(index.SetAsync, index, tostring(listing.seller), listing, left, listing.expires)
		if not ok then
			warn(`Market: couldn't show a listing: {err}`)
		end
	end
end

function MarketBoard.hide(seller: number)
	local ok, err = pcall(index.RemoveAsync, index, tostring(seller))
	if not ok then
		warn(`Market: couldn't take a listing off the list: {err}`)
	end
end

-- Everything for sale, the newest first, or nil if it can't be had just now. Yields.
function MarketBoard.list(): { Shown }?
	local ok, items = pcall(index.GetRangeAsync, index, Enum.SortDirection.Descending, MOST)
	if not ok then
		warn(`Market: couldn't get the listings: {items}`)
		return nil
	end
	local listings = {}
	for _, item in items do
		table.insert(listings, item.value)
	end
	return listings
end

return MarketBoard
