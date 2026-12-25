-- The loading screen with a map's name over it, darker at the edges so the name reads over any map. In the game what is behind
-- it is the map itself (Interface/Game/LoadingScreen); with `picture` it brings its own (Shared/MapViews), for the menu
-- (Interface/Lobby/MatchFound) and for the way between the servers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MapViews = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapViews"))
local New = require(script.Parent.New)
local Parts = require(script.Parent.Parts)

local SKY = Color3.fromRGB(122, 164, 214) -- behind the map in the picture
local FOV = 70 -- the game's camera, as it is while it loads

local MapScreen = {}

-- What the one the player brings along through a teleport is called.
MapScreen.Carried = "CarriedMapScreen"

function MapScreen.new(map: string, picture: boolean?): ScreenGui
	local gui: ScreenGui = New "ScreenGui" {
		Name = "LoadingScreen",
		DisplayOrder = 40,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}
	gui:SetAttribute("Map", map)
	local image = if picture then MapViews.image(map) else nil
	if image then
		New "ImageLabel" {
			Name = "Picture",
			Active = true, -- nothing behind it can be clicked
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0,
			Image = image,
			ScaleType = Enum.ScaleType.Crop,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
			Parent = gui,
		}
	elseif picture then
		local model = MapViews.build(map)
		local camera = New "Camera" { FieldOfView = FOV, CFrame = MapViews.camera(map) or CFrame.identity }
		New "ViewportFrame" {
			Name = "Picture",
			Active = true, -- nothing behind it can be clicked
			BackgroundColor3 = if model then SKY else Parts.Black,
			BackgroundTransparency = 0,
			Ambient = Color3.fromRGB(190, 195, 205),
			LightColor = Color3.fromRGB(255, 245, 225),
			LightDirection = Vector3.new(0.56, -0.73, 0.4), -- away from where the sun is in the game
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
			camera,
			CurrentCamera = camera,
			model,
			Parent = gui,
		}
	end
	New "Frame" {
		Name = "Shade",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = gui,
		New "UIGradient" {
			Transparency = Parts.fade(0, 0.25, 0.5, 0.75, 1, 0.25),
			Rotation = 90,
		},
	}
	Parts.shopText(64, {
		Name = "MapName",
		Text = string.upper(map),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 80),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.6,
		ZIndex = 3,
		Parent = gui,
		Parts.fit(function()
			return math.max(workspace.CurrentCamera.ViewportSize.Y / 1080, 0.7)
		end),
	})
	return gui
end

-- Fades all of it in or out over `seconds` (0: at once).
function MapScreen.fade(gui: ScreenGui, shown: boolean, seconds: number)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local hidden = if shown then 0 else 1
	local goals = {
		Picture = { BackgroundTransparency = hidden, ImageTransparency = hidden },
		Shade = { BackgroundTransparency = hidden },
		MapName = { TextTransparency = hidden, TextStrokeTransparency = if shown then 0.6 else 1 },
	}
	for name, goal in goals do
		local piece = gui:FindFirstChild(name) :: any
		if not piece then
			continue
		elseif seconds > 0 then
			TweenService:Create(piece, info, goal):Play()
		else
			for property, value in goal :: { [string]: number } do
				piece[property] = value
			end
		end
	end
end

return MapScreen
