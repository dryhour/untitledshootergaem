-- Tuning for the main menu place.
local names: { [number]: string } = {}
for id, skin in require(script.Parent.Skins).All do
	names[id] = skin.Name
end

return {
	GamePlaceId = 105595112353407, -- the place the matches are played in

	MinPlayers = 2, -- a match starts when this many are queued
	MaxPlayers = 10,
	Countdown = 5, -- seconds after that for others to join
	QuickplaySoon = true, -- QUICKPLAY says "coming soon", until the game place that can play it is published

	Market = {
		Time = 3600, -- seconds a listing lasts
		Hold = 90, -- seconds a listing is kept for someone who has the Robux prompt open
		Prices = { -- what a seller can ask. Roblox only transfers 10 to 500 Robux at a time
			Points = { Min = 10, Max = 100000, Default = 1000 },
			Robux = {
				Min = 10,
				Max = 500,
				Default = 50,
				-- the least a skin of each rarity (Rarities) can be asked for, so rare ones can't go for next to nothing
				Floors = { Common = 10, Rare = 25, Epic = 75, Legendary = 150, Mythic = 500 },
			},
		},
	},

	-- Seige Points sold for Robux (the + button), smallest first: bigger ones give more for each Robux.
	-- ProductId: its developer product, made in the Creator Dashboard; 0 = not on sale yet. Robux: the price to give that
	-- product (the shop shows whatever price the product really has).
	Bundles = {
		{ Points = 500, Robux = 49, ProductId = 3750140706 },
		{ Points = 2400, Robux = 199, ProductId = 3750140710 },
		{ Points = 6500, Robux = 499, ProductId = 3750140712 },
		{ Points = 14000, Robux = 999, ProductId = 3750140720 },
	},

	Skins = names, -- the skins' names, by id (from Skins)
	StarterSkins = { 0 }, -- what a new player owns
}
