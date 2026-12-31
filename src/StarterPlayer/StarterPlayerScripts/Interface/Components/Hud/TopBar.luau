-- The bar at the top: both teams, the score, and the clock alone in its diamond, which hangs out of the bar, with what phase
-- the round is in (or the bomb's banner) under it. Interface/Game/TopBar fills it in.
--   bar.setTeam(ours, states): a PlayerIcon for each of `states`
--   bar.foot(): how far under the top of the bar all that ends, in pixels
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local PlayerIcon = require(script.Parent.PlayerIcon)

local scale = UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)

-- The clock, in times the bar's height: its diamond's sides, and how far over the bar the diamond's point is
local CLOCK, OVER = 1.3, 0.42
local CORNER = math.sqrt(2) / 2 -- from the middle of a square to its corner, in its sides
local GROWS = 0.6 -- how much of what everything is made bigger by on a short screen (Parts.boost) the clock is
local TEAMS = 0.16 -- how far from the middle the teams' icons begin, in the bar's widths

local TopBar = {}

local function score(name: string, x: number): TextLabel
	return New "TextLabel" {
		Name = name,
		Text = "0",
		FontFace = Parts.Bold,
		TextScaled = true,
		TextStrokeTransparency = 0,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		AnchorPoint = MIDDLE,
		Position = scale(x, 0.5),
		Size = scale(1, 0.6),
		Parts.aspect(),
	}
end

-- Moves a score along the bar, wherever Glitch has put it (it gives every label a frame of its own).
local function place(label: TextLabel, x: number)
	local around = label.Parent
	local box = if around and around:GetAttribute("GlitchWrap") then around :: GuiObject else label
	box.Position = scale(x, 0.5)
end

local function team(name: string, right: number, alignment: Enum.HorizontalAlignment): Frame
	return New "Frame" {
		Name = name,
		AnchorPoint = Vector2.new(right, 0),
		BackgroundTransparency = 1,
		Position = scale(right, 0),
		Size = scale(0.35, 1),
		New "UIGridLayout" {
			CellPadding = scale(0.02, 0),
			CellSize = scale(0.184, 1),
			HorizontalAlignment = alignment,
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
		Parts.padding(0.1, 0.1, 0.2, 0.2),
	}
end

local function clockBox(): Frame
	return New "Frame" {
		Name = "TimerBox",
		BackgroundColor3 = Color3.fromRGB(35, 35, 35),
		BackgroundTransparency = 0.55,
		Rotation = 45,
		Size = scale(1, 1),
		ZIndex = 2,
		Parts.outline(0.06, { New "UIGradient" { Rotation = 45, Transparency = Parts.fade(0, 0, 0.5014, 1, 1, 0) } }),
		Parts.aspect(),
		New "UIShadow" {
			BlurRadius = UDim.new(0, 20),
			ShowBehindParent = false,
			Spread = scale(0.2, 0.2),
			Transparency = 0.47,
			New "UIGradient" { Rotation = 40, Transparency = Parts.fade(0, 0, 0.2992, 0, 0.5014, 1, 0.7022, 0, 1, 0) },
		},
		Parts.outline(0.13, {
			Color = Parts.Black,
			Transparency = 0.55,
			ZIndex = 0,
			New "UIGradient" { Rotation = 45, Transparency = Parts.fade(0, 0, 0.5014, 1, 1, 0) },
		}),
		New "UIBlur" {},
	}
end

function TopBar.new()
	local left = team("LeftTeam", 0, Enum.HorizontalAlignment.Right)
	local right = team("RightTeam", 1, Enum.HorizontalAlignment.Left)
	local ourScore, theirScore = score("ScoreLeft", 0.4), score("ScoreRight", 0.6)
	local status: TextLabel = New "TextLabel" {
		Name = "RoundStatus",
		Text = "",
		FontFace = Parts.Roboto,
		TextScaled = true,
		TextStrokeTransparency = 0.6,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = scale(0.5, 0.5 + CORNER + 0.1), -- under the diamond's point
		Size = scale(3, 0.29),
		ZIndex = 2,
		New "UIShadow" { BlurRadius = UDim.new(0, 20), Spread = scale(-0.4, -0.4), Transparency = 0.5 },
	}
	local timer: TextLabel = New "TextLabel" {
		Name = "TimerText",
		Text = "",
		FontFace = Parts.Bold,
		TextScaled = true,
		AnchorPoint = MIDDLE,
		Position = scale(0.5, 0.5),
		Size = scale(2, 1),
		ZIndex = 3,
		Parts.scale(0.54),
		New "UIShadow" { BlurRadius = UDim.new(0, 20), Mode = Enum.ApplyShadowMode.Text, Spread = scale(-0.3, -0.3), ZIndex = 0 },
	}
	local planted: Frame = New "Frame" {
		Name = "BombBanner",
		AnchorPoint = MIDDLE,
		BackgroundTransparency = 1,
		Position = scale(0.5, 0.5 + CORNER + 0.27), -- (where the phase is said)
		Size = scale(3, 0.4),
		Visible = false,
		New "TextLabel" {
			Name = "BombBannerText",
			Text = "BOMB PLANTED",
			FontFace = Parts.Bold,
			TextScaled = true,
			TextColor3 = Parts.Black,
			AnchorPoint = MIDDLE,
			Position = scale(0.5, 0.5),
			Size = scale(1, 1),
			ZIndex = 5,
			New "UIGradient" { Offset = Vector2.new(0, 0.2), Rotation = 90, Transparency = Parts.fade(0, 0, 1, 1) },
		},
	}
	local glow = Parts.textGlow(Parts.White, 0, 1.71)
	glow.ZIndex = 4 -- over the clock's diamond, under the words
	glow.Parent = planted
	local aspect = Parts.aspect(15)
	local edges = Parts.fade(0, 0.4809, 0.3292, 1, 0.4973, 1, 0.6981, 0.9563, 1, 0.4481)
	local clock: Frame = New "Frame" {
		Name = "Clock",
		AnchorPoint = MIDDLE,
		BackgroundTransparency = 1,
		clockBox(),
		timer,
		Parts.aspect(),
		status,
		planted,
	}
	local frame: Frame = New "Frame" {
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		Position = scale(0.5, 0),
		Size = scale(0.55, 1),
		Visible = false,
		Parts.outline(0.06, { Transparency = 0.14, New "UIGradient" { Rotation = -85, Transparency = edges } }),
		Parts.trim({
			Parts.innerShadow(20, 0.7, New "UIGradient" { Transparency = Parts.fade(0, 0, 0.2964, 1, 0.4973, 1, 0.6967, 1, 1, 0) }),
		}),
		clock,
		aspect,
		ourScore,
		theirScore,
		left,
		right,
		New "UIGradient" { Transparency = Parts.fade(0, 0, 0.3092, 0, 0.4973, 1, 0.6813, 0, 1, 0) },
		New "Frame" {
			Name = "Pattern",
			BackgroundTransparency = 0.9,
			Size = scale(1, 1),
			Parts.dots(scale(0.015, 0.2), 0.9, New "UIGradient" {
				Rotation = 2,
				Scale = 3.1,
				TileMode = Enum.GradientTileMode.Repeat,
				Transparency = Parts.fade(0, 1, 0.1653, 1, 0.4932, 0, 0.6995, 0, 0.7992, 1, 0.9918, 1, 1, 0),
				Type = Enum.GradientType.Elliptical,
			}),
			New "UIGradient" { Transparency = Parts.fade(0, 0, 1, 1), Type = Enum.GradientType.Radial },
		},
		Parts.outline(0.12, { Color = Parts.Black, Transparency = 0.48, ZIndex = 0, New "UIGradient" { Transparency = edges } }),
		New "UIBlur" {},
	}

	local icons = { [left] = {}, [right] = {} } :: { [Frame]: { any } }
	local function setTeam(ours: boolean, states: { PlayerIcon.State })
		local side = if ours then left else right
		local list = icons[side]
		for index, state in states do
			if not list[index] then
				list[index] = PlayerIcon.new(index, if ours then -45 else 45)
				list[index].frame.Parent = side
			end
			list[index].set(state)
			list[index].frame.Visible = true
		end
		for index = #states + 1, #list do
			list[index].frame.Visible = false
		end
	end
	local bar = { size = frame.Size } -- when it is open

	-- On a short screen the clock is bigger beside the bar: it hangs further out of it, and the score makes room.
	local grown = 1
	local function placeClock()
		local ratio = aspect.AspectRatio
		local most = (TEAMS * ratio - 0.48) / (CLOCK * CORNER) -- (0.48: half of a score, and a gap)
		grown = math.clamp(1 + (Parts.boost() - 1) * GROWS, 1, math.max(most, 1))
		local half = CLOCK * grown * CORNER
		clock.Size = scale(1, CLOCK * grown)
		clock.Position = scale(0.5, half - OVER)
		local aside = math.max(0.1, (half + 0.48) / ratio)
		place(ourScore, 0.5 - aside)
		place(theirScore, 0.5 + aside)
	end
	placeClock()

	-- (By the size it has once it is open.)
	function bar.foot(): number
		local screen = frame.Parent :: ScreenGui
		local high = screen.AbsoluteSize.X * 0.95 * bar.size.X.Scale / aspect.AspectRatio -- (the HUD's padding)
		return high * (CLOCK * grown * (CORNER * 2 + 0.1) - OVER)
	end

	-- No wider than `width` pixels: a shorter bar, a little taller for its width.
	function bar.fit(width: number)
		local screen = frame.Parent :: ScreenGui
		local room = screen.AbsoluteSize.X * 0.95 -- (the HUD's padding)
		local short = room * 0.55 > width
		aspect.AspectRatio = if short then 11 else 15
		local open = frame.Size == bar.size
		bar.size = scale(if short then width / room else 0.55, 1)
		if open then
			frame.Size = bar.size
		end
		placeClock()
	end

	local made = {
		frame = frame,
		ourScore = ourScore,
		theirScore = theirScore,
		status = status,
		timer = timer,
		planted = planted,
		setTeam = setTeam,
	}
	for name, value in made do
		(bar :: any)[name] = value
	end
	return bar :: typeof(bar) & typeof(made)
end

return TopBar
