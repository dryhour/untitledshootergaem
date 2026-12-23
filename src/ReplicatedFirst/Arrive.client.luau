-- Coming from the menu with the map's loading screen up (Interface/Lobby/MatchFound): keeps it up while the game loads, in
-- place of Roblox's own. Interface/Game/LoadingScreen fades it out once the map is there.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TeleportService = game:GetService("TeleportService")

local LONGEST = 8 -- seconds after the game has loaded: gone by then, whatever goes wrong, so nobody is stuck behind it

local gui = TeleportService:GetArrivingTeleportGui()
if gui then
	local player = Players.LocalPlayer
	gui.Name = "CarriedMapScreen" -- MapScreen.Carried, which is how LoadingScreen finds it
	player:SetAttribute("Arriving", true) -- tells LoadingScreen there is one
	ReplicatedFirst:RemoveDefaultLoadingScreen()
	gui.Parent = player:WaitForChild("PlayerGui")
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	task.delay(LONGEST, gui.Destroy, gui)
end
