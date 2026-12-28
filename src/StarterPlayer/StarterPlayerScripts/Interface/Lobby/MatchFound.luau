-- When a match is found (Queue hears it from QueueService), the loading screen of its map fades in over the menu. Roblox
-- keeps a copy of it up while the game loads, and the game takes it from there (ReplicatedFirst/Arrive, Interface/Game/
-- LoadingScreen), so the map is on the screen all the way.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local MapViews = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapViews"))

local components = script.Parent.Parent:WaitForChild("Components")
local MapScreen = require(components:WaitForChild("MapScreen"))
local Found = require(components:WaitForChild("Menu"):WaitForChild("Found"))
local Careers = require(script.Parent.Careers)
local Social = require(script.Parent.Social)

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

-- The teams, the party and how it is going, over the map: only here, not on the copy that goes along.
local function addFound(screen: ScreenGui, mode: string)
	local party = {}
	for _, member in Social.now.members do
		local career = Careers.known(member.id)
		table.insert(party, { id = member.id, display = member.display, level = career and career.level })
	end
	local layer = Found.new(mode, party)
	layer.GroupTransparency = 1
	layer.Parent = screen
	TweenService:Create(layer, TweenInfo.new(FADE_IN), { GroupTransparency = 0 }):Play()
end

function MatchFound.show(map: string, mode: string?)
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
	addFound(screen, mode or "match")
end

function MatchFound.hide()
	local screen = gui
	if screen then
		gui = nil
		local layer = screen:FindFirstChild("Found")
		if layer then
			TweenService:Create(layer, TweenInfo.new(FADE_OUT), { GroupTransparency = 1 }):Play()
		end
		MapScreen.fade(screen, false, FADE_OUT)
		task.delay(FADE_OUT, screen.Destroy, screen)
	end
end

return MatchFound
