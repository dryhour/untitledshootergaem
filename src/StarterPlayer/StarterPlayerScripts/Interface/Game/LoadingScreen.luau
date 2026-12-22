-- The loading screen: while we load in, and in the lobby while the server waits for everyone to (MatchService
-- starts the match by itself once they have). The game is seen from somewhere in the map, with only the map's
-- name in the middle. The view is the map's LoadingCamera part if it has one, else of its A or B site (either, at
-- random), from wherever around it sees the most of it.
-- The map in the world streams in bit by bit, so while this shows, a copy of the map from Assets.Maps (which is all
-- there) stands in the same place, on this client only, and goes when it hides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Hud = require(script.Parent.Hud)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)

local CAMERA = "LoadingCamera" -- a part in a map, where the camera is (and which way it looks)
local SITES = { "ASite", "BSite" } -- the parts in a map's Floor that may be shown
-- where the camera may be: this far from the middle of the site, and this far above it
local AWAY = { 30, 38, 46, 54 }
local UP = { 10, 14, 18 }
local TURN = 15 -- degrees between the ways round the site that are tried
local LOOK_UP = 3 -- it looks this far above the middle of the site
local OPEN = 28 -- a wall nearer the camera than this is in the way of the view

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local LoadingScreen = {}

local gui: ScreenGui
local title: TextLabel
local showing = false
local view: CFrame? = nil -- of the current map
local source: Instance? = nil -- the current map's copy in Assets.Maps
local stand: Instance? = nil -- the copy of it that is up while this shows

-- The map's copy in Assets.Maps: in the same place, and all there.
local function sourceOf(map: Instance): Instance
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local maps = assets and assets:FindFirstChild("Maps")
	return (maps and maps:FindFirstChild(map.Name)) or map
end

-- The best view of `site` in `map` (which is in the world, to cast rays at): the most of the site in sight, with
-- little close in front of the camera, and from further away when it can be.
local function siteView(map: Instance, site: BasePart): CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local top = site.Position + Vector3.new(0, site.Size.Y / 2, 0)
	local target = top + Vector3.new(0, LOOK_UP, 0)
	local best, bestScore = CFrame.lookAt(top + Vector3.new(AWAY[1], UP[3], 0), target), -math.huge
	for turn = 0, 360 - TURN, TURN do
		local way = CFrame.Angles(0, math.rad(turn), 0).LookVector
		for _, away in AWAY do
			for _, up in UP do
				local at = top + way * away + Vector3.new(0, up, 0)
				local seen = 0 -- of 25 spots on the site
				for x = -2, 2 do
					for z = -2, 2 do
						local from = top + Vector3.new(x * 0.2 * site.Size.X, 1, z * 0.2 * site.Size.Z)
						local reach = at - from
						-- a little past the camera, so it is not right up against a wall
						if not workspace:Raycast(from, reach + reach.Unit * 4, params) then
							seen += 1
						end
					end
				end
				local look = CFrame.lookAt(at, target)
				local blocked = 0 -- of 9 ways across the picture
				for i = -4, 4 do
					local ahead = (look * CFrame.Angles(0, math.rad(i * 10), 0)).LookVector
					if workspace:Raycast(at, Vector3.new(ahead.X, 0, ahead.Z).Unit * OPEN, params) then
						blocked += 1
					end
				end
				local score = seen / 25 - blocked / 9 + away / 200
				if score > bestScore then
					best, bestScore = look, score
				end
			end
		end
	end
	return best
end

-- Where to look at `map` (which is in the world) from.
local function viewOf(map: Instance): CFrame?
	local mark = map:FindFirstChild(CAMERA, true)
	if mark and mark:IsA("BasePart") then
		return mark.CFrame
	end
	local floor = map:FindFirstChild("Floor")
	local sites = {}
	for _, name in SITES do
		local site = floor and floor:FindFirstChild(name)
		if site and site:IsA("BasePart") then
			table.insert(sites, site)
		end
	end
	return if #sites > 0 then siteView(map, sites[math.random(#sites)]) else nil
end

-- Puts up a copy of the whole map where it is, only to be seen (nothing hits it or stands on it), and works out the
-- view of it.
local function putUp()
	if stand or not source or not showing then
		return
	end
	local copy = (source :: Instance):Clone()
	copy.Name = "LoadingMap"
	local parts: { BasePart } = {}
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = item.Transparency < 0.9 -- for viewOf: what can be seen is in the way
			item.CanTouch = false
			table.insert(parts, item)
		end
	end
	copy.Parent = workspace
	stand = copy
	view = view or viewOf(copy)
	for _, part in parts do
		part.CanQuery = false
	end
end

local function takeDown()
	if stand then
		stand:Destroy()
		stand = nil
	end
end

local function setShowing(show: boolean, phase: string?)
	if show == showing then
		return
	end
	showing = show
	gui.Enabled = show
	if show then
		Hud.cover(true)
		putUp()
		RunService:BindToRenderStep("LoadingScreenCamera", Enum.RenderPriority.Last.Value + 4, function()
			if view then
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = view
			end
		end)
	else
		RunService:UnbindFromRenderStep("LoadingScreenCamera")
		takeDown()
		camera.CameraType = Enum.CameraType.Custom
		if phase ~= "select" then -- agent select covers the HUD itself, and is showing now
			Hud.cover(false)
		end
	end
end

local function build()
	gui = New "ScreenGui" {
		Name = "LoadingScreen",
		DisplayOrder = 40,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	}
	-- darker at the edges, so the name reads over any map
	New "Frame" {
		Name = "Shade",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
		New "UIGradient" {
			Transparency = Parts.fade(0, 0.25, 0.5, 0.75, 1, 0.25),
			Rotation = 90,
		},
	}
	title = Parts.shopText(64, {
		Name = "MapName",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 80),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.6,
		Parent = gui,
	})
end

function LoadingScreen.start(_self)
	if not (FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED) or not MatchController.networker then
		return -- no matches, so no lobby to wait in
	end
	build()
	setShowing(true) -- from the start: we are loading in
	task.spawn(function()
		local map = CurrentMap.wait()
		title.Text = string.upper(map:GetAttribute("DisplayName") or map.Name)
		source = sourceOf(map)
		putUp()
		if view then -- the map may be far from anyone, so ask for it
			pcall(player.RequestStreamAroundAsync, player, view.Position, 10)
		end
	end)
	MatchController:onChanged(function(state)
		setShowing(state.phase == "lobby", state.phase)
	end)
end

return LoadingScreen
