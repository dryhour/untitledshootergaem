-- Our kills in one round (KillFeedService counts them): an emblem over the abilities,
-- without words. A soldier on a diamond of armour plate, with more round it for each kill: two stripes, a second
-- frame with three diamonds, night vision with four tubes, wings and five stars. Shot in the head, the helmet has a hole; by the knife, one is driven
-- down through the plate. The parts are pictures from art/kills (sheets.js), moved here.
-- Each kill has a sound of its own, a gun and a note that climbs, over everything else (Volume.duck); past five it is the fifth's.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local Pictures = require(Shared:WaitForChild("KillPictures"))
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
local GAP = 38 -- pixels between it and the abilities
local BAR_TOP = 0.076 -- where the diamonds begin, in heights of the ability bar
local BOTTOM = 0.755 -- how far down the screen it reaches when there are no abilities
local TOP = 0.53 -- it stays under this, clear of the crosshair: where there is no room (a phone) it is smaller, by LEAST at most,
-- and then goes over the abilities rather than that
local LEAST = 0.75
local MOST = 5 -- kills
local LAND = 0.18 -- seconds until the soldier lands on the plate
local STAB = 0.1 -- and from then until the knife is through
local OUT = 0.28 -- to go out
local OPEN = 0.36 -- that what is behind the plate takes to come out
local SHINE, SHINE_EVERY = 0.45, 1.05 -- that a light takes across the plate, and how often
local WARM = 1.5 -- that every picture is drawn unseen at the start

-- The pictures: one for each kill, and one for what they share. Each is four squares of 512 pixels; SPAN is how far a square reaches from the
-- middle of the emblem, whose plate is 142 high from there.
local SHEETS, COMMON = Pictures.Kills, Pictures.Common
local CELL = 512
local BACK, PLATE, HEAD, SHOT = Vector2.new(0, 0), Vector2.new(CELL, 0), Vector2.new(0, CELL), Vector2.new(CELL, CELL)
local KNIFE, STARS, GLOW, BLANK = BACK, PLATE, HEAD, SHOT -- on COMMON
local SPAN = { Back = 245, Plate = 154, Head = 134 }
local PLATE_UP = 142
local STAR = 31 -- half as wide as the square round each star
local STAR_AT = { Vector2.new(-96, 78), Vector2.new(-48, 128), Vector2.new(0, 178), Vector2.new(48, 128), Vector2.new(96, 78) }
local KNIFE_SIZE = 0.85
local KNIFE_UP, KNIFE_DOWN = 236 * KNIFE_SIZE, 214 * KNIFE_SIZE -- how far from the middle its ends are

-- Scale: of the emblem. Down: how far it reaches below its middle. From: where what is behind the plate comes out from,
-- inwards and down. Embers: how many rise round it each second. Hole: where the helmet is hit. Edge: how bright the sides of the screen are lit (0 to 1).
-- Level, Hold: how loud everything else is meanwhile, and for how many seconds. Note: the pitch of its ring.
type Tier = {
	Color: Color3, Time: number, Scale: number, Down: number, From: Vector2, Embers: number, Hole: Vector2,
	Rings: number, Sparks: number, Edge: number, Level: number, Hold: number, Note: number,
}
local TIERS: { Tier } = {
	{ Color = Color3.fromRGB(226, 234, 242), Time = 1.5, Scale = 0.37, Down = 148, From = Vector2.zero, Embers = 0, Hole = Vector2.new(8, -75), Rings = 1, Sparks = 6, Edge = 0, Level = 0.5, Hold = 0.22, Note = 0.5 },
	{ Color = Color3.fromRGB(98, 176, 255), Time = 1.9, Scale = 0.375, Down = 220, From = Vector2.new(0, -95), Embers = 0, Hole = Vector2.new(8, -75), Rings = 1, Sparks = 10, Edge = 0, Level = 0.45, Hold = 0.26, Note = 0.5625 },
	{ Color = Color3.fromRGB(61, 255, 220), Time = 2.1, Scale = 0.385, Down = 212, From = Vector2.zero, Embers = 9, Hole = Vector2.new(8, -75), Rings = 1, Sparks = 16, Edge = 0.25, Level = 0.4, Hold = 0.32, Note = 0.667 },
	{ Color = Color3.fromRGB(203, 116, 255), Time = 2.4, Scale = 0.41, Down = 148, From = Vector2.new(80, 0), Embers = 14, Hole = Vector2.new(39, -75), Rings = 2, Sparks = 24, Edge = 0.5, Level = 0.35, Hold = 0.42, Note = 0.75 },
	{ Color = Color3.fromRGB(255, 184, 31), Time = 3.4, Scale = 0.43, Down = 209, From = Vector2.new(30, 20), Embers = 22, Hole = Vector2.new(8, -75), Rings = 3, Sparks = 42, Edge = 0.9, Level = 0.28, Hold = 0.7, Note = 1 },
}

local MultiKill = {}

local rng = Random.new()
local holder: Frame, scale: UIScale
local emblem: Frame, size: UIScale
local glow: ImageLabel, left: ImageLabel, right: ImageLabel, knife: ImageLabel, plate: ImageLabel, shine: ImageLabel
local leftSide: Frame, rightSide: Frame, leftScale: UIScale, rightScale: UIScale -- what `left` and `right` are in, to turn round the emblem's middle
local shineBand: UIGradient
local stars: { { label: ImageLabel, scale: UIScale } } = {}
local pictures: { ImageLabel } = {} -- all of them
local moving: RBXScriptConnection? = nil
local head: ImageLabel, eyes: ImageLabel, flash: ImageLabel, hit: ImageLabel, cut: Frame
local headScale: UIScale, plateScale: UIScale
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
	local label = New "ImageLabel" {
		Name = name,
		Image = COMMON,
		ImageRectOffset = cell,
		ImageRectSize = Vector2.new(CELL, CELL),
		ImageTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(span * 2, span * 2),
		ZIndex = order,
	}
	table.insert(pictures, label)
	return label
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

	size, headScale, plateScale = Parts.scale(1), Parts.scale(1), Parts.scale(1)
	glow = picture("Glow", GLOW, 260, 1)
	-- what is behind the plate, in two halves that come out to their own sides
	left, right = picture("Left", BACK, SPAN.Back, 3), picture("Right", BACK + Vector2.new(CELL / 2, 0), SPAN.Back, 3)
	for _, half in { left, right } do
		half.ImageRectSize = Vector2.new(CELL / 2, CELL)
		half.Size = UDim2.fromOffset(SPAN.Back, SPAN.Back * 2)
		half.AnchorPoint = Vector2.new(if half == left then 1 else 0, 0.5)
	end
	leftScale, rightScale = Parts.scale(1), Parts.scale(1)
	leftSide = New "Frame" { Name = "LeftSide", Size = UDim2.new(), BackgroundTransparency = 1, left, leftScale }
	rightSide = New "Frame" { Name = "RightSide", Size = UDim2.new(), BackgroundTransparency = 1, right, rightScale }
	knife = picture("Knife", KNIFE, SPAN.Back * KNIFE_SIZE, 4)
	plate = picture("Plate", PLATE, SPAN.Plate, 5)
	plateScale.Parent = plate
	head = picture("Soldier", HEAD, SPAN.Head, 7)
	headScale.Parent = head
	eyes = picture("Eyes", GLOW, 100, 8) -- the light of the goggles
	eyes.Position = UDim2.fromOffset(0, -6)
	shineBand = New "UIGradient" { Rotation = 25, Transparency = fade(0, 1, 0.36, 1, 0.5, 0.1, 0.64, 1, 1, 1) }
	shine = picture("Shine", BLANK, SPAN.Plate, 9)
	shineBand.Parent = shine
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
		glow, leftSide, rightSide, knife, plate, head, eyes, shine, flash, hit, cut,
		size,
	}
	local pixels = CELL / (SPAN.Back * 2) -- of the sheet, for a unit of the emblem
	for index, at in STAR_AT do -- each by itself, cut out of their square
		local star = picture("Star", STARS + (at + Vector2.new(SPAN.Back - STAR, SPAN.Back - STAR)) * pixels, STAR, 6)
		star.ImageRectSize = Vector2.new(STAR, STAR) * 2 * pixels
		star.Position = UDim2.fromOffset(at.X, at.Y)
		star.Parent = emblem
		local starScale = Parts.scale(1)
		starScale.Parent = star
		stars[index] = { label = star, scale = starScale }
	end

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

-- A small diamond that floats up past it.
local function ember(tier: Tier)
	local x, y, wide = rng:NextNumber(-150, 150), rng:NextNumber(20, 150), rng:NextNumber(10, 19)
	local frame = New "Frame" {
		Name = "Ember",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(wide, wide),
		Rotation = 45,
		BackgroundColor3 = tier.Color:Lerp(Parts.White, rng:NextNumber(0.1, 0.6)),
		BackgroundTransparency = 0.1,
		ZIndex = 2,
		Parent = emblem,
	}
	local seconds = rng:NextNumber(0.6, 1)
	play(frame, seconds, { Position = UDim2.fromOffset(x * 1.12, y - rng:NextNumber(110, 190)), Size = UDim2.fromOffset(3, 3), Rotation = 225, BackgroundTransparency = 0.8 }, Enum.EasingStyle.Sine)
	task.delay(seconds, frame.Destroy, frame)
end

-- From 0 to 1, going a little too far on the way.
local function spring(x: number): number
	local back = math.clamp(x, 0, 1) - 1
	return 1 + 2.9 * back ^ 3 + 1.9 * back ^ 2
end

-- What dies away after a blow `since` seconds ago (0 before it): a shake, `speed` how fast.
local function shake(since: number, fading: number, speed: number): number
	return if since > 0 then math.exp(-fading * since) * math.sin(speed * since) else 0
end

-- Everything that goes on moving, `t` seconds after the kill (the rest are tweens, of other properties than these).
local function move(t: number, kills: number, byKnife: boolean, inHead: boolean)
	local tier = TIERS[kills]
	local since = math.max(t - LAND, 0)
	local stabbed = if byKnife then t - LAND - STAB else 0
	-- it rocks as it is hit, and hangs swaying; the soldier looks about, a little in front of the plate
	emblem.Rotation = shake(since, 6, 34) * (4 + kills * 1.4) + shake(stabbed, 6, 40) * 8 + math.sin(since * 1.7) * 1.4
	local look = Vector2.new(math.sin(since * 1.9) * 5, math.sin(since * 3.1) * 3)
	head.Position = UDim2.fromOffset(look.X, look.Y)
	head.Rotation = math.sin(since * 1.9) * 2.5 - (if inHead then 20 * math.exp(-5 * since) * math.min(since * 16, 1) else 0) -- thrown back by the bullet
	eyes.Position = UDim2.fromOffset(look.X * 1.3, look.Y - 6)
	knife.Rotation = shake(stabbed, 7, 55) * 6 -- it quivers
	if since > 0.72 then -- (until then they are still coming down from the flash)
		local pulse = math.sin((since - 0.72) * 6)
		eyes.Size = UDim2.fromOffset(230 + pulse * 46, 110 + pulse * 22)
	end
	local wide = 520 + math.sin(since * 4) * 36
	glow.Size = UDim2.fromOffset(wide, wide)

	-- what is behind the plate, in a way of its own for each kill
	local open = spring(since / OPEN)
	local both, wing, away, drop, grown = 0, 0, 0, 0, 1
	if kills == 2 then -- the stripes bounce
		drop = math.abs(math.sin(since * 4.2)) * 13 * math.exp(-0.9 * since)
	elseif kills == 3 then -- the second frame spins into place, and breathes
		both = -180 * (1 - open)
		grown = 0.5 + 0.5 * open + math.sin(since * 4) * 0.025
	elseif kills == 4 then -- the arrows beat outwards
		away = math.max(math.sin(since * 7.5), 0) * 13
	elseif kills == 5 then -- the wings unfold, and beat
		wing = -48 * (1 - open) + math.sin(since * 9) * 11 * math.exp(-1.3 * since) + math.sin(since * 2.6) * 3
	end
	local inward = tier.From * (1 - open)
	leftSide.Position = UDim2.fromOffset(inward.X - away, inward.Y + drop)
	rightSide.Position = UDim2.fromOffset(away - inward.X, inward.Y + drop)
	leftSide.Rotation, rightSide.Rotation = both + wing, both - wing
	leftScale.Scale, rightScale.Scale = grown, grown
	for index, star in stars do
		star.label.Rotation = math.sin(since * 4 + index) * 9
	end

	-- a light goes across it now and then
	local crossed = ((since - 0.3) % SHINE_EVERY) / SHINE
	shine.ImageTransparency = if since > 0.3 and crossed < 1 and t < tier.Time then 0.3 else 1
	shineBand.Offset = Vector2.new(crossed * 2 - 1, 0)
end

local function hide()
	for _, item in pictures do
		play(item, OUT, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	-- a last beat, and it shuts
	local full = size.Scale
	play(size, OUT * 0.3, { Scale = full * 1.12 }, Enum.EasingStyle.Quad)
	play(plate, OUT, { Rotation = 90 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	later(OUT * 0.3, function()
		play(size, OUT * 0.7, { Scale = full * 0.4 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end)
	later(OUT + 0.05, function()
		holder.Visible = false
		if moving then
			moving:Disconnect()
			moving = nil
		end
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
	local bar = Hud.parts().abilityBar.frame
	local bottom = screen * BOTTOM
	if bar.Visible then
		bottom = bar.AbsolutePosition.Y - gui.AbsolutePosition.Y + bar.AbsoluteSize.Y * BAR_TOP - GAP * scale.Scale
	end
	local up = if byKnife then KNIFE_UP else PLATE_UP
	local down = if byKnife then math.max(tier.Down, KNIFE_DOWN) else tier.Down
	local tall = (up + down) * tier.Scale * scale.Scale
	local fit = math.clamp((bottom - screen * TOP) / tall, LEAST, 1)
	local full = tier.Scale * fit
	holder.Position = UDim2.new(0.5, 0, 0, math.round(math.max(bottom, screen * TOP + tall * fit)))
	holder.Visible = true

	-- the plate closes in, and the soldier comes down on it
	local middle = UDim2.fromOffset(0, -math.round(down * full))
	set(emblem, { Position = middle })
	set(size, { Scale = full })
	local sheet = SHEETS[kills]
	plate.Image, head.Image, left.Image, right.Image = sheet, sheet, sheet, sheet
	head.ImageRectOffset = HEAD
	set(plate, { ImageTransparency = 1, Rotation = -180 })
	set(plateScale, { Scale = 2.1 })
	play(plateScale, LAND, { Scale = 1 })
	play(plate, LAND, { ImageTransparency = 0, Rotation = 0 })
	set(head, { ImageTransparency = 1 })
	set(headScale, { Scale = 2.4 })
	play(head, LAND, { ImageTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	play(headScale, LAND, { Scale = 1 }, Enum.EasingStyle.Cubic, Enum.EasingDirection.In)
	for _, item in pictures do
		if item ~= plate and item ~= head then
			set(item, { ImageTransparency = 1 })
		end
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
		size.Scale = full * 1.2
		play(size, 0.34, { Scale = full }, Enum.EasingStyle.Back)
		head.Size = UDim2.fromOffset(SPAN.Head * 2.36, SPAN.Head * 1.66) -- squashed as he lands
		play(head, 0.55, { Size = UDim2.fromOffset(SPAN.Head * 2, SPAN.Head * 2) }, Enum.EasingStyle.Elastic)
		if inHead then
			head.ImageRectOffset = SHOT
			hit.Position = UDim2.fromOffset(tier.Hole.X, tier.Hole.Y)
			hit.Size = UDim2.fromOffset(190, 190)
			hit.ImageTransparency = 0
			play(hit, 0.4, { ImageTransparency = 1, Size = UDim2.fromOffset(60, 60) }, Enum.EasingStyle.Quad)
		end
		if kills > 1 then
			play(left, 0.08, { ImageTransparency = 0 }, Enum.EasingStyle.Linear) -- (`move` brings them out)
			play(right, 0.08, { ImageTransparency = 0 }, Enum.EasingStyle.Linear)
		end
		sparks(tier, tier.Sparks)
		for index = 1, tier.Rings do
			later((index - 1) * 0.11, function()
				ring(tier, 330 + 110 * tier.Rings - 60 * (index - 1))
			end)
		end
	end)
	if kills == MOST then -- its stars, last of all, one after the other
		for index, star in stars do
			later(LAND + 0.16 + index * 0.075, function()
				star.scale.Scale = 2.6
				star.label.ImageTransparency = 0
				play(star.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
		later(LAND + 0.6, function()
			ring(tier, 520)
			sparks(tier, 16)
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

	-- and what goes on moving
	if moving then
		moving:Disconnect()
	end
	local start = os.clock()
	local nextEmber = LAND
	move(0, kills, byKnife == true, inHead == true)
	moving = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		move(t, kills, byKnife == true, inHead == true)
		if tier.Embers > 0 and t > nextEmber and t < tier.Time then
			nextEmber = t + 1 / tier.Embers
			ember(tier)
		end
	end)

	sound(kills, byKnife == true)
	task.delay(tier.Time, function()
		if current == this then
			hide()
		end
	end)
end

-- Draws every sheet once, all but clear, as the game loads: fetched is not enough, the first one drawn would still wait for it.
local function warm()
	local labels: { Instance } = {}
	for index, sheet in { COMMON, table.unpack(SHEETS) } do
		labels[index] = New "ImageLabel" {
			Name = "Warm",
			Image = sheet,
			ImageTransparency = 0.985,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(CELL, CELL),
			Parent = holder.Parent,
		}
	end
	ContentProvider:PreloadAsync(labels)
	task.wait(WARM)
	for _, label in labels do
		label:Destroy()
	end
end

function MultiKill.init(_self)
	build()
	Audio.keep({ "KillGun1", "KillGun2", "KillGun3", "KillGun4", "KillGun5", "KillRing", "KillClank", "KillThump", "KillBell" }) -- with the kill, not a moment late
	task.spawn(warm)
end

return MultiKill
