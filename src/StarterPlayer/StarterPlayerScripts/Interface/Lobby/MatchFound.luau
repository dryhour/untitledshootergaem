-- When a match is found (Queue hears it from QueueService), the loading screen of its map fades in over the menu. Roblox
-- keeps a copy of it up while the game loads, and the game takes it from there (ReplicatedFirst/Arrive, Interface/Game/
-- LoadingScreen), so the map is on the screen all the way.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local MapViews = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapViews"))

local components = script.Parent.Parent:WaitForChild("Components")
local MapScreen = require(components:WaitForChild("MapScreen"))

local FADE_IN = 0.8 -- seconds; QueueService waits a little longer than this before it teleports anyone
local FADE_OUT = 0.4 -- when the teleport didn't work

local MatchFound = {}

local gui: ScreenGui? = nil

-- The pictures are fetched ahead, so the map is there the moment a match is found.
task.spawn(function()
	local images = {}
	for _, views in { MapViews.All, MapViews.Unlisted } do
		for _, view in views do
			if view.image then
				table.insert(images, view.image)
			end
		end
	end
	ContentProvider:PreloadAsync(images)
end)

function MatchFound.show(map: string)
	if gui then
		gui:Destroy()
	end
	local screen = MapScreen.new(map, true)
	gui = screen
	-- what goes along is there in full from the start
	local carried = screen:Clone()
	carried.Name = MapScreen.Carried
	carried.DisplayOrder += 5 -- over the game's own, which it fades out to
	TeleportService:SetTeleportGui(carried)

	MapScreen.fade(screen, false, 0)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	MapScreen.fade(screen, true, FADE_IN)
end

function MatchFound.hide()
	local screen = gui
	if screen then
		gui = nil
		MapScreen.fade(screen, false, FADE_OUT)
		task.delay(FADE_OUT, screen.Destroy, screen)
	end
end

return MatchFound
