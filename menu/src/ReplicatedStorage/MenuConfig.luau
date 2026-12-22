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

	MarketPrice = 1000, -- what every listing costs, in Seige Points
	TestPoints = 100, -- what the + button gives, in Studio only

	Skins = names, -- the skins' names, by id (from Skins)
	StarterSkins = { 0 }, -- what a new player owns
}
