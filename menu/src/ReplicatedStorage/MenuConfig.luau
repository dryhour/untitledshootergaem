-- Tuning for the main menu place.
return {
	GamePlaceId = 105595112353407, -- the place the matches are played in

	MinPlayers = 2, -- a match starts when this many are queued
	MaxPlayers = 10,
	Countdown = 5, -- seconds after that for others to join

	MarketPrice = 1000, -- what every listing costs, in Seige Points
	TestPoints = 100, -- what the + button gives, in Studio only

	-- skins there are, by id
	Skins = { [0] = "Developer Pistol" },
	StarterSkins = { 0 }, -- what a new player owns
}
