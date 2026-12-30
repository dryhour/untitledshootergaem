-- Our kills in one round (KillFeedService counts them): a small emblem just over the abilities,
-- without words. A soldier on a diamond of armour plate, with more round it for each kill: two stripes, a second
-- frame with three diamonds, night vision with four tubes, wings and five stars. Shot in the head, the helmet has a hole; by the knife, one is driven
-- down through the plate. The parts are pictures from art/kills (sheets.js), moved here.
-- Each kill has a sound of its own, a gun and a note that climbs, over everything else (Volume.duck); past five it is the fifth's.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local Volume = require(Shared:WaitForChild("Volume"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Hud = require(script.Parent.Hud)
local fade = Parts.fade

local ORDER = 6 -- over the HUD
local SCREEN = 900 -- pixels high, what the sizes are for
local SMALLEST = 0.5 -- of its size there, on a phone
local GAP = 8 -- pixels between it and the abilities
local BAR_TOP = 0.076 -- where the diamonds begin, in heights of the ability bar
local BOTTOM = 0.79 -- how far down the screen it reaches when there are no abilities
local TOP = 0.53 -- it stays under this, clear of the crosshair: on a phone it goes over the abilities rather than that
local MOST = 5 -- kills
local LAND = 0.16 -- seconds until the soldier lands on the plate
local STAB = 0.1 -- and from then until the knife is through
local OUT = 0.25 -- to fade out

-- The pictures: one for each kill, and one for what they share. Each is four squares of 512 pixels; SPAN is how far a square reaches from the
-- middle of the emblem, whose plate is 142 high from there.
local SHEETS = { "rbxassetid://110077804575260", "rbxassetid://135293071771433", "rbxassetid://82571078914736", "rbxassetid://123485225905118", "rbxassetid://113854703337784" }
local COMMON = "rbxassetid://112997840048043"
local CELL = 512
local BACK, PLATE, HEAD, SHOT = Vector2.new(0, 0), Vector2.new(CELL, 0), Vector2.new(0, CELL), Vector2.new(CELL, CELL)
local KNIFE, STARS, GLOW, BLANK = BACK, PLATE, HEAD, SHOT -- on COMMON
local SPAN = { Back = 245, Plate = 154, Head = 134 }
local PLATE_UP = 142
local KNIFE_SIZE = 0.85
local KNIFE_UP, KNIFE_DOWN = 236 * KNIFE_SIZE, 214 * KNIFE_SIZE -- how far from the middle its ends are

-- Scale: of the emblem. Down: how far it reaches below its middle. From: where what is behind the plate comes out from,
-- inwards and down. Hole: where the helmet is hit. Edge: how bright the sides of the screen are lit (0 to 1).
-- Level, Hold: how loud everything else is meanwhile, and for how many seconds. Note: the pitch of its ring.
type Tier = {
	Color: Color3, Time: number, Scale: number, Down: number, From: Vector2, Hole: Vector2,
	Rings: number, Sparks: number, Edge: number, Level: number, Hold: number, Note: number,
}
local TIERS: { Tier } = {
	{ Color = Color3.fromRGB(226, 234, 242), Time = 1.5, Scale = 0.28, Down = 148, From = Vector2.zero, Hole = Vector2.new(8, -75), Rings = 1, Sparks = 6, Edge = 0, Level = 0.5, Hold = 0.22, Note = 0.5 },
	{ Color = Color3.fromRGB(98, 176, 255), Time = 1.9, Scale = 0.285, Down = 220, From = Vector2.new(0, -95), Hole = Vector2.new(8, -75), Rings = 1, Sparks = 10, Edge = 0, Level = 0.45, Hold = 0.26, Note = 0.5625 },
	{ Color = Color3.fromRGB(61, 255, 220), Time = 2.1, Scale = 0.29, Down = 212, From = Vector2.new(75, 0), Hole = Vector2.new(8, -75), Rings = 1, Sparks = 16, Edge = 0.25, Level = 0.4, Hold = 0.32, Note = 0.667 },
	{ Color = Color3.fromRGB(203, 116, 255), Time = 2.4, Scale = 0.31, Down = 148, From = Vector2.new(80, 0), Hole = Vector2.new(39, -75), Rings = 2, Sparks = 24, Edge = 0.5, Level = 0.35, Hold = 0.42, Note = 0.75 },
	{ Color = Color3.fromRGB(255, 184, 31), Time = 3.4, Scale = 0.33, Down = 209, From = Vector2.new(95, 60), Hole = Vector2.new(8, -75), Rings = 3, Sparks = 42, Edge = 0.9, Level = 0.28, Hold = 0.7, Note = 1 },
}

local MultiKill = {}

local rng = Random.new()
local holder: Frame, scale: UIScale
local emblem: Frame, size: UIScale
local glow: ImageLabel, left: ImageLabel, right: ImageLabel, knife: ImageLabel, plate: ImageLabel, stars: ImageLabel
local head: ImageLabel, eyes: ImageLabel, flash: ImageLabel, hit: ImageLabel, cut: Frame
local headScale: UIScale, plateScale: UIScale, starScale: UIScale
local edges: { Frame } = {}
local current = 0
local built = false

local function play(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), goal):Play()
end

-- At once, though something may still be moving it (the last kill's emblem, when this one comes soon after).
local function set(object: Instance, goal: { [string]: any })
	TweenService:Create(object, TweenInfo.new(0), goal):Play()
	for name, value in goal do
		(object :: any)[name] = value
	end
end

-- Does it `seconds` from now, unless another kill has taken over by then.
local function later(seconds: number, act: () -> ())
	local this = current
	task.delay(seconds, function()
		if current == this then
			act()
		end
	end)
end

-- One square of a sheet, centred on the emblem's middle.
local function picture(name: string, cell: Vector2, span: number, order: number): ImageLabel
	return New "ImageLabel" {
		Name = name,
		Image = COMMON,
		ImageRectOffset = cell,
		ImageRectSize = Vector2.new(CELL, CELL),
		ImageTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(span * 2, span * 2),
		ZIndex = order,
	}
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

	size, headScale, plateScale, starScale = Parts.scale(1), Parts.scale(1), Parts.scale(1), Parts.scale(1)
	glow = picture("Glow", GLOW, 260, 1)
	-- what is behind the plate, in two halves that come out to their own sides
	left, right = picture("Left", BACK, SPAN.Back, 3), picture("Right", BACK + Vector2.new(CELL / 2, 0), SPAN.Back, 3)
	for _, half in { left, right } do
		half.ImageRectSize = Vector2.new(CELL / 2, CELL)
		half.Size = UDim2.fromOffset(SPAN.Back, SPAN.Back * 2)
		half.AnchorPoint = Vector2.new(if half == left then 1 else 0, 0.5)
	end
	knife = picture("Knife", KNIFE, SPAN.Back * KNIFE_SIZE, 4)
	plate = picture("Plate", PLATE, SPAN.Plate, 5)
	plateScale.Parent = plate
	stars = picture("Stars", STARS, SPAN.Back, 6)
	starScale.Parent = stars
	head = picture("Soldier", HEAD, SPAN.Head, 7)
	headScale.Parent = head
	eyes = picture("Eyes", GLOW, 100, 8) -- the light of the goggles
	eyes.Position = UDim2.fromOffset(0, -6)
	flash = picture("Flash", BLANK, SPAN.Plate, 9)
	hit = picture("Hit", GLOW, 60, 10)
	cut = New "Frame" { -- the light along the knife's cut
		Name = "Cut",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = -38,
		BackgroundTransparency = 1,
		ZIndex = 11,
		New "UIGradient" { Transparency = fade(0, 1, 0.5, 0, 1, 1) },
	}
	emblem = New "Frame" {
		Name = "Emblem",
		Size = UDim2.new(),
		BackgroundTransparency = 1,
		glow, left, right, knife, plate, stars, head, eyes, flash, hit, cut,
		size,
	}

	scale = Parts.scale(1)
	holder = New "Frame" {
		Name = "Holder",
		Size = UDim2.new(), -- its bottom end
		BackgroundTransparency = 1,
		Visible = false,
		emblem,
		scale,
		Parent = gui,
	}
end

-- A diamond outline that opens out from behind the plate.
local function ring(tier: Tier, reach: number)
	local stroke = New "UIStroke" { Color = tier.Color, Thickness = 5, LineJoinMode = Enum.LineJoinMode.Miter }
	local frame = New "Frame" {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(150, 150),
		Rotation = 45,
		BackgroundTransparency = 1,
		ZIndex = 2,
		stroke,
		Parent = emblem,
	}
	play(frame, 0.6, { Size = UDim2.fromOffset(reach, reach) })
	play(stroke, 0.6, { Transparency = 1, Thickness = 0.5 }, Enum.EasingStyle.Quad)
	task.delay(0.65, frame.Destroy, frame)
end

-- Short streaks flying out of it, mostly to the sides.
local function sparks(tier: Tier, count: number)
	for _ = 1, count do
		local angle = rng:NextNumber(0, math.pi * 2)
		local way = Vector2.new(math.cos(angle), math.sin(angle) * 0.6)
		local from, to = way * rng:NextNumber(90, 150), way * rng:NextNumber(270, 340 + tier.Sparks * 5)
		local frame = New "Frame" {
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(from.X, from.Y),
			Size = UDim2.fromOffset(rng:NextInteger(26, 56), 4),
			Rotation = math.deg(math.atan2(way.Y, way.X)),
			BackgroundColor3 = tier.Color:Lerp(Parts.White, rng:NextNumber(0, 0.6)),
			ZIndex = 2,
			Parent = emblem,
		}
		local seconds = rng:NextNumber(0.4, 0.85)
		play(frame, seconds, { Position = UDim2.fromOffset(to.X, to.Y), Size = UDim2.fromOffset(4, 2), BackgroundTransparency = 1 }, Enum.EasingStyle.Quart)
		task.delay(seconds, frame.Destroy, frame)
	end
end

local function hide()
	for _, item in emblem:GetChildren() do
		if item:IsA("ImageLabel") then
			play(item, OUT, { ImageTransparency = 1 }, Enum.EasingStyle.Quad)
		end
	end
	play(size, OUT, { Scale = size.Scale * 0.88 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	later(OUT + 0.05, function()
		holder.Visible = false
	end)
end

-- The gun of this kill, the notes that lead up to its own, and more weight under them with each. In the head, so that
-- they are heard over everything else, which is turned down meanwhile.
local function sound(kills: number, byKnife: boolean)
	local tier = TIERS[kills]
	local function hear(name: string, delay: number, volume: number, speed: number?)
		task.delay(delay, Audio.play, name, nil, { InHead = true, Volume = volume, Speed = speed })
	end
	Volume.duck(tier.Level, tier.Hold, 0.4)
	hear(`KillGun{kills}`, 0, if byKnife then 0.5 else 1)
	hear("KillClank", 0.02, 0.5 + 0.12 * kills, 1.1 - 0.1 * kills)
	local first = math.max(kills - 2, 1)
	for step = first, kills do
		hear("KillRing", 0.05 + (step - first) * 0.065, if step == kills then 1 else 0.5, TIERS[step].Note)
	end
	if kills >= 3 then
		hear("KillThump", 0.03, 0.4 + 0.2 * (kills - 2), 0.5)
	end
	if kills == MOST then
		hear("KillBell", 0.18, 1, 1)
	end
	if byKnife then
		hear("KnifeDeep", LAND + STAB - 0.04, 1)
		hear("KnifeFlick", LAND + STAB, 1.3, 0.9)
	end
end

-- Our `count`th kill of the round (KillFeed), `byKnife` or through the `inHead`.
function MultiKill.show(count: number, byKnife: boolean?, inHead: boolean?)
	local kills = math.clamp(count, 1, MOST)
	local tier = TIERS[kills]
	build()
	current += 1
	local this = current
	local gui = holder.Parent :: ScreenGui
	local screen = gui.AbsoluteSize.Y
	scale.Scale = math.clamp(screen / SCREEN, SMALLEST, 3)
	local full = tier.Scale
	local up = (if byKnife then KNIFE_UP else PLATE_UP) * full
	local down = (if byKnife then math.max(tier.Down, KNIFE_DOWN) else tier.Down) * full
	local bar = Hud.parts().abilityBar.frame
	local bottom = screen * BOTTOM
	if bar.Visible then
		bottom = bar.AbsolutePosition.Y - gui.AbsolutePosition.Y + bar.AbsoluteSize.Y * BAR_TOP - GAP * scale.Scale
	end
	holder.Position = UDim2.new(0.5, 0, 0, math.round(math.max(bottom, screen * TOP + (up + down) * scale.Scale)))
	holder.Visible = true

	-- the plate closes in, and the soldier comes down on it
	local middle = UDim2.fromOffset(0, -math.round(down))
	set(emblem, { Position = middle })
	set(size, { Scale = full })
	local sheet = SHEETS[kills]
	plate.Image, head.Image, left.Image, right.Image = sheet, sheet, sheet, sheet
	head.ImageRectOffset = HEAD
	set(plate, { ImageTransparency = 1, Rotation = -14 })
	set(plateScale, { Scale = 1.8 })
	play(plateScale, LAND, { Scale = 1 })
	play(plate, LAND, { ImageTransparency = 0, Rotation = 0 })
	set(head, { ImageTransparency = 1 })
	set(headScale, { Scale = 2.4 })
	play(head, LAND, { ImageTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	play(headScale, LAND, { Scale = 1 }, Enum.EasingStyle.Cubic, Enum.EasingDirection.In)
	for _, item in { left, right, knife, stars, eyes, flash, hit, glow } do
		set(item, { ImageTransparency = 1 })
	end
	set(cut, { BackgroundTransparency = 1 })
	glow.ImageColor3, eyes.ImageColor3 = tier.Color, tier.Color

	later(LAND, function()
		flash.ImageTransparency = 0.1
		play(flash, 0.32, { ImageTransparency = 1 }, Enum.EasingStyle.Quad)
		glow.ImageTransparency = 0.25
		play(glow, tier.Time, { ImageTransparency = 0.7 }, Enum.EasingStyle.Quad)
		eyes.ImageTransparency = 0
		eyes.Size = UDim2.fromOffset(420, 90)
		play(eyes, 0.7, { ImageTransparency = 0.75, Size = UDim2.fromOffset(230, 110) }, Enum.EasingStyle.Quad)
		size.Scale = full * 1.14
		play(size, 0.3, { Scale = full }, Enum.EasingStyle.Back)
		if inHead then
			head.ImageRectOffset = SHOT
			hit.Position = UDim2.fromOffset(tier.Hole.X, tier.Hole.Y)
			hit.Size = UDim2.fromOffset(190, 190)
			hit.ImageTransparency = 0
			play(hit, 0.4, { ImageTransparency = 1, Size = UDim2.fromOffset(60, 60) }, Enum.EasingStyle.Quad)
		end
		if kills > 1 then
			local from = tier.From
			left.Position, right.Position = UDim2.fromOffset(from.X, from.Y), UDim2.fromOffset(-from.X, from.Y)
			play(left, 0.34, { ImageTransparency = 0, Position = UDim2.new() }, Enum.EasingStyle.Back)
			play(right, 0.34, { ImageTransparency = 0, Position = UDim2.new() }, Enum.EasingStyle.Back)
		end
		sparks(tier, tier.Sparks)
		for index = 1, tier.Rings do
			later((index - 1) * 0.11, function()
				ring(tier, 330 + 110 * tier.Rings - 60 * (index - 1))
			end)
		end
	end)
	if kills == MOST then -- its stars, last of all
		later(LAND + 0.2, function()
			starScale.Scale = 1.5
			stars.ImageTransparency = 0
			play(starScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			ring(tier, 520)
		end)
	end
	later(LAND + 0.32, function() -- it goes on growing a little until it goes
		play(size, tier.Time, { Scale = full * 1.05 }, Enum.EasingStyle.Linear)
	end)

	if byKnife then
		set(knife, { Position = UDim2.fromOffset(0, -230) })
		later(LAND, function()
			knife.ImageTransparency = 0
			play(knife, STAB, { Position = UDim2.new() }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		later(LAND + STAB, function() -- through
			flash.ImageTransparency = 0.25
			play(flash, 0.25, { ImageTransparency = 1 }, Enum.EasingStyle.Quad)
			cut.BackgroundTransparency = 0
			cut.Size = UDim2.fromOffset(60, 14)
			play(cut, 0.35, { Size = UDim2.fromOffset(720, 2), BackgroundTransparency = 1 })
			play(emblem, 0.05, { Position = middle + UDim2.fromOffset(0, 9) }, Enum.EasingStyle.Quad)
			later(0.05, function()
				play(emblem, 0.25, { Position = middle }, Enum.EasingStyle.Back)
			end)
			sparks(tier, 14)
		end)
	end

	if tier.Edge > 0 and ComfortSettings.headflash then
		for _, edge in edges do
			edge.BackgroundColor3 = tier.Color
			edge.BackgroundTransparency = 1 - tier.Edge
			play(edge, 0.5 + tier.Edge, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		end
	end

	sound(kills, byKnife == true)
	task.delay(tier.Time, function()
		if current == this then
			hide()
		end
	end)
end

function MultiKill.init(_self)
	build()
	Audio.keep({ "KillGun1", "KillGun2", "KillGun3", "KillGun4", "KillGun5", "KillRing", "KillClank", "KillThump", "KillBell" }) -- with the kill, not a moment late
	task.spawn(function()
		local pictures: { string } = table.clone(SHEETS)
		table.insert(pictures, COMMON)
		ContentProvider:PreloadAsync(pictures)
	end)
end

return MultiKill
