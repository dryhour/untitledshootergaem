-- A dark band across the screen with a big line over a small one, for who won: the round (RoundResult) and the match
-- (MatchScreens). It opens from its middle with a flash of its colour, and a streak of light runs through it.
--   local banner = Banner.new(gui, { Position = 0.2, Height = 150, Title = 64, Line = 20 })
--   banner:show("ROUND WON", "BOMB DEFUSED", color)
--   banner:hide()
-- Its sizes are for a screen 900 pixels high; it is scaled to the one it is on.
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.New)
local Parts = require(script.Parent.Parts)
local fade = Parts.fade

local SCREEN = 900
local OPEN, CLOSE = 0.28, 0.3 -- seconds

export type Spec = { Position: number, Height: number, Title: number, Line: number }

local Banner = {}
Banner.__index = Banner

local function play(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, delay: number?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay or 0), goal):Play()
end

-- A thin line along an edge of the band, brightest in the middle.
local function edge(name: string, y: number): Frame
	return New "Frame" {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.new(0, 0, 0, 2),
		New "UIGradient" { Transparency = fade(0, 1, 0.3, 0.2, 0.7, 0.2, 1, 1) },
	}
end

local function label(name: string, size: number, y: number, font: Font): TextLabel
	return New "TextLabel" {
		Name = name,
		FontFace = font,
		TextSize = size,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.new(1, 0, 0, size),
		TextTransparency = 1,
		RichText = true,
		ZIndex = 4,
	}
end

function Banner.new(gui: ScreenGui, spec: Spec)
	local title = label("Title", spec.Title, 0.42, Parts.Bold)
	local titleScale = Parts.scale(1)
	titleScale.Parent = title
	local line = label("Line", spec.Line, 0.79, Parts.Bold)
	local tint = New "Frame" { -- the colour of whoever won
		Name = "Tint",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		New "UIGradient" { Transparency = fade(0, 1, 0.25, 0.75, 0.5, 0.35, 0.75, 0.75, 1, 1) },
	}
	local streak = New "Frame" {
		Name = "Streak",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(-0.2, 0),
		Size = UDim2.fromScale(0.22, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		New "UIGradient" { Transparency = fade(0, 1, 0.5, 0.45, 1, 1), Rotation = 12 },
	}
	local top, bottom = edge("Top", 0), edge("Bottom", 1)
	local scale = Parts.scale(1)
	local frame = New "Frame" {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, spec.Position),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = false,
		New "Frame" {
			Name = "Inside",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			New "Frame" {
				Name = "Band",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Parts.Black,
				New "UIGradient" { Transparency = fade(0, 1, 0.28, 0.4, 0.72, 0.4, 1, 1) },
			},
			tint,
			streak,
		},
		top,
		bottom,
		title,
		line,
		Parent = gui,
	}
	scale.Parent = frame
	return setmetatable({
		frame = frame,
		title = title,
		titleScale = titleScale,
		line = line,
		tint = tint,
		streak = streak,
		edges = { top, bottom },
		scale = scale,
		spec = spec,
		shown = 0, -- goes up with every show and hide, so an old hide doesn't take down a new banner
	}, Banner)
end

-- How big it is drawn, on a screen this high.
function Banner.size(height: number): number
	return math.clamp(height / SCREEN, 0.7, 3)
end

function Banner.show(self: any, title: string, line: string, color: Color3)
	self.shown += 1
	local gui = self.frame.Parent :: ScreenGui
	local scale = Banner.size(gui.AbsoluteSize.Y)
	self.scale.Scale = scale
	-- (scaled about its middle, so its ends come short of the screen's: made wider by as much)
	local frame = self.frame
	frame.Size = UDim2.new(1 / scale, 0, 0, 0)
	frame.Visible = true
	play(frame, OPEN, { Size = UDim2.new(1 / scale, 0, 0, self.spec.Height) })

	self.tint.BackgroundColor3 = color
	self.tint.BackgroundTransparency = 0
	play(self.tint, 1.2, { BackgroundTransparency = 0.55 }, Enum.EasingStyle.Quad)
	for _, each in self.edges do
		each.BackgroundColor3 = color
		each.BackgroundTransparency = 0
		each.Size = UDim2.new(0, 0, 0, 2)
		play(each, 0.7, { Size = UDim2.new(0.8, 0, 0, 2) })
	end
	self.streak.Position = UDim2.fromScale(-0.2, 0)
	self.streak.BackgroundTransparency = 0.35
	play(self.streak, 0.9, { Position = UDim2.fromScale(1.2, 0) }, Enum.EasingStyle.Quad, 0.15)

	-- the big line lands: from larger, onto the band
	self.title.Text = title
	self.title.TextColor3 = color:Lerp(Parts.White, 0.35)
	self.title.TextTransparency = 1
	self.titleScale.Scale = 1.7
	play(self.titleScale, 0.32, { Scale = 1 })
	play(self.title, 0.18, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
	play(self.title, 0.5, { TextColor3 = Parts.White }, Enum.EasingStyle.Quad, 0.3)
	self.line.Text = line
	self.line.TextTransparency = 1
	self.line.Position = UDim2.fromScale(0.5, 0.92)
	play(self.line, 0.35, { TextTransparency = 0.1, Position = UDim2.fromScale(0.5, 0.79) }, Enum.EasingStyle.Quint, 0.22)
end

function Banner.hide(self: any)
	if not self.frame.Visible then
		return
	end
	self.shown += 1
	local shown = self.shown
	play(self.title, CLOSE * 0.6, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
	play(self.line, CLOSE * 0.6, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
	for _, each in self.edges do
		play(each, CLOSE, { Size = UDim2.new(0, 0, 0, 2) })
	end
	play(self.frame, CLOSE, { Size = UDim2.new(self.frame.Size.X.Scale, 0, 0, 0) })
	task.delay(CLOSE, function()
		if self.shown == shown then
			self.frame.Visible = false
		end
	end)
end

return Banner
