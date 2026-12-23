-- Two to five kills in one round (KillFeedService counts them): the name of it over the middle of the lower screen, with
-- a mark for each kill, and more of everything with each one: rings, sparks, light round the edges of the screen and the
-- sound under it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local fade = Parts.fade

local ORDER = 6 -- over the HUD
local SCREEN = 900 -- pixels high, what the sizes are for
local PLACE = 0.7 -- how far down the screen
local MARKS = 5
local GLOW = "rbxassetid://6673021984"

-- Pitch: of its chime. Sparks: how many fly out. Edge: how bright the sides of the screen are lit (0 to 1).
-- Boom: how loud the thump under it is.
type Tier = { Name: string, Color: Color3, Time: number, Size: number, Rings: number, Sparks: number, Pitch: number, Edge: number, Boom: number }
local TIERS: { [number]: Tier } = {
	[2] = { Name = "DOUBLE KILL", Color = Color3.fromRGB(120, 190, 255), Time = 1.9, Size = 34, Rings = 1, Sparks = 8, Pitch = 1, Edge = 0, Boom = 0 },
	[3] = { Name = "TRIPLE KILL", Color = Color3.fromRGB(90, 235, 215), Time = 2.1, Size = 38, Rings = 1, Sparks = 14, Pitch = 1.12, Edge = 0.25, Boom = 0.25 },
	[4] = { Name = "QUADRA KILL", Color = Color3.fromRGB(190, 110, 255), Time = 2.4, Size = 44, Rings = 2, Sparks = 22, Pitch = 1.26, Edge = 0.5, Boom = 0.5 },
	[5] = { Name = "PENTAKILL", Color = Color3.fromRGB(255, 190, 60), Time = 3.4, Size = 58, Rings = 3, Sparks = 40, Pitch = 1.5, Edge = 0.9, Boom = 0.9 },
}

local MultiKill = {}

local rng = Random.new()
local holder: Frame, title: TextLabel, titleScale: UIScale, scale: UIScale, glow: ImageLabel
local marks: { { frame: Frame, scale: UIScale, stroke: UIStroke } } = {}
local edges: { Frame } = {}
local current = 0
local built = false

local function play(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, delay: number?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay or 0), goal):Play()
end

local function build()
	if built then
		return
	end
	built = true
	local gui = UI.gui("MultiKill", ORDER, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	for index, side in { { 0, 0 }, { 1, 180 } } do
		edges[index] = New "Frame" {
			Name = "Edge",
			AnchorPoint = Vector2.new(side[1], 0),
			Position = UDim2.fromScale(side[1], 0),
			Size = UDim2.fromScale(0.2, 1),
			BackgroundTransparency = 1,
			New "UIGradient" { Rotation = side[2], Transparency = fade(0, 0.35, 0.5, 0.8, 1, 1) },
			Parent = gui,
		}
	end
	titleScale, scale = Parts.scale(1), Parts.scale(1)
	title = New "TextLabel" {
		Name = "Title",
		FontFace = Parts.Bold,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(700, 60),
		TextTransparency = 1,
		ZIndex = 4,
		titleScale,
		New "UIStroke" { Color = Parts.Black, Thickness = 2, Transparency = 1 },
	}
	glow = New "ImageLabel" {
		Name = "Glow",
		Image = GLOW,
		ImageTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(500, 160),
		ZIndex = 1,
	}
	holder = New "Frame" {
		Name = "Holder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, PLACE),
		Size = UDim2.fromOffset(700, 60),
		BackgroundTransparency = 1,
		Visible = false,
		glow,
		title,
		scale,
		Parent = gui,
	}
	for index = 1, MARKS do -- a row of diamonds under the title
		local markScale = Parts.scale(1)
		local stroke = New "UIStroke" { Color = Parts.White, Thickness = 1.5, Transparency = 1, LineJoinMode = Enum.LineJoinMode.Miter }
		local frame = New "Frame" {
			Name = "Mark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (index - (MARKS + 1) / 2) * 26, 1, 16),
			Size = UDim2.fromOffset(11, 11),
			Rotation = 45,
			BackgroundTransparency = 1,
			ZIndex = 3,
			markScale,
			stroke,
			Parent = holder,
		}
		marks[index] = { frame = frame, scale = markScale, stroke = stroke }
	end
end

-- A diamond outline that opens out from behind the title.
local function ring(tier: Tier, delay: number, size: number)
	local stroke = New "UIStroke" { Color = tier.Color, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Miter }
	local frame = New "Frame" {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		Rotation = 45,
		BackgroundTransparency = 1,
		ZIndex = 1,
		stroke,
	}
	task.delay(delay, function()
		frame.Parent = holder
		play(frame, 0.7, { Size = UDim2.fromOffset(size, size), Rotation = 90 + 45 })
		play(stroke, 0.7, { Transparency = 1, Thickness = 0.5 }, Enum.EasingStyle.Quad)
		task.delay(0.75, frame.Destroy, frame)
	end)
end

-- Short streaks flying out of it, mostly to the sides.
local function sparks(tier: Tier)
	for _ = 1, tier.Sparks do
		local angle = rng:NextNumber(0, math.pi * 2)
		local way = Vector2.new(math.cos(angle), math.sin(angle) * 0.45)
		local from, to = way * rng:NextNumber(30, 90), way * rng:NextNumber(170, 230 + tier.Sparks * 5)
		local frame = New "Frame" {
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, from.X, 0.5, from.Y),
			Size = UDim2.fromOffset(rng:NextInteger(14, 30), 2),
			Rotation = math.deg(math.atan2(way.Y, way.X)),
			BackgroundColor3 = tier.Color:Lerp(Parts.White, rng:NextNumber(0, 0.6)),
			ZIndex = 2,
			Parent = holder,
		}
		local seconds = rng:NextNumber(0.45, 0.9)
		play(frame, seconds, { Position = UDim2.new(0.5, to.X, 0.5, to.Y), Size = UDim2.fromOffset(2, 1), BackgroundTransparency = 1 }, Enum.EasingStyle.Quart)
		task.delay(seconds, frame.Destroy, frame)
	end
end

local function hide()
	play(title, 0.25, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
	play(title:FindFirstChildOfClass("UIStroke") :: any, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad)
	play(glow, 0.25, { ImageTransparency = 1 }, Enum.EasingStyle.Quad)
	for _, mark in marks do
		play(mark.frame, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		play(mark.stroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad)
	end
	local this = current
	task.delay(0.3, function()
		if current == this then
			holder.Visible = false
		end
	end)
end

-- Our `kills`th of the round (KillFeed). Nothing for the first, nor past a whole team.
function MultiKill.show(kills: number)
	local tier = TIERS[kills]
	if not tier then
		return
	end
	build()
	current += 1
	local this = current
	local gui = holder.Parent :: ScreenGui
	scale.Scale = math.clamp(gui.AbsoluteSize.Y / SCREEN, 0.55, 1.6)
	holder.Visible = true

	title.Text = tier.Name
	title.TextSize = tier.Size
	title.TextColor3 = Parts.White
	title.TextTransparency = 0
	titleScale.Scale = 1.9
	play(titleScale, 0.28, { Scale = 1 })
	play(title, 0.5, { TextColor3 = tier.Color:Lerp(Parts.White, 0.25) }, Enum.EasingStyle.Quad, 0.12)
	local stroke = title:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Transparency = 0.55
	glow.ImageColor3 = tier.Color
	glow.ImageTransparency = 0.2
	play(glow, tier.Time, { ImageTransparency = 0.75 }, Enum.EasingStyle.Quad)

	for index, mark in marks do
		local filled = index <= kills
		mark.frame.BackgroundColor3 = tier.Color
		mark.frame.BackgroundTransparency = if filled then 0 else 1
		mark.stroke.Color = if filled then tier.Color:Lerp(Parts.White, 0.5) else Parts.White
		mark.stroke.Transparency = if filled then 0 else 0.65
		mark.scale.Scale = if index == kills then 3 else 1 -- the new one lands
		play(mark.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back, 0.05)
	end
	for index = 1, tier.Rings do
		ring(tier, (index - 1) * 0.12, 190 + 70 * tier.Rings - 40 * (index - 1))
	end
	sparks(tier)
	if tier.Edge > 0 and ComfortSettings.headflash then
		for _, edge in edges do
			edge.BackgroundColor3 = tier.Color
			edge.BackgroundTransparency = 1 - tier.Edge
			play(edge, 0.5 + tier.Edge, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		end
	end

	-- a chime that climbs with each kill, more of them running up to it for the bigger ones, and a thump under them
	for step = 3, kills do
		task.delay((step - 3) * 0.07, Audio.play, "MultiKill", nil, { Speed = TIERS[step - 1].Pitch, Volume = 0.6 })
	end
	task.delay(math.max(kills - 2, 0) * 0.07, Audio.play, "MultiKill", nil, { Speed = tier.Pitch })
	if tier.Boom > 0 then
		Audio.play("MultiKillBoom", nil, { Volume = tier.Boom })
	end
	task.delay(tier.Time, function()
		if current == this then
			hide()
		end
	end)
end

function MultiKill.init(_self)
	build()
end

return MultiKill
