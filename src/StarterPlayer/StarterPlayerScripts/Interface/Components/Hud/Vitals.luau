-- At the bottom left, one under the other: the shield (and what an ability in use is doing), then a health bar.
--   vitals.set(text, health, most): "" hides the line, nil the bar
-- All of it goes by the height of the box, so it is the same on every shape of screen.
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale
local SLIDE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TRAIL = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- what was just lost, after it
local LOW = 0.3 -- of all their health: at this and under, the bar is red
local RED = Color3.fromRGB(255, 74, 74)

local Vitals = {}

function Vitals.new()
	local words: TextLabel = New "TextLabel" {
		Name = "Shield",
		FontFace = Parts.Roboto,
		LayoutOrder = 1,
		Text = "",
		TextScaled = true,
		TextTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = scale(1.6, 0.36), -- (wider than the bar: an ability's words can be long)
		Visible = false,
	}
	local function side(right: number): Frame
		return New "Frame" {
			Name = "Side",
			AnchorPoint = Vector2.new(right, 0),
			Position = scale(right, 0),
			Size = scale(0.012, 1),
			ZIndex = 4,
		}
	end
	local lost: Frame = New "Frame" { Name = "Lost", BackgroundTransparency = 0.6, Size = scale(1, 1), ZIndex = 2 }
	local fill: Frame = New "Frame" { Name = "HealthFill", Size = scale(1, 1), ZIndex = 3 }
	local number: TextLabel = New "TextLabel" {
		Name = "Number",
		AnchorPoint = Vector2.new(0, 0.5),
		FontFace = Parts.Bold,
		Position = scale(1.03, 0.5),
		Size = scale(0.25, 1.15),
		Text = "",
		TextScaled = true,
		TextTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	local bar: Frame = New "Frame" {
		Name = "HealthBar",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		LayoutOrder = 2,
		Size = scale(1, 0.34),
		Visible = false,
		side(0),
		side(1),
		New "Frame" {
			Name = "Track",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = scale(0.5, 0.5),
			Size = scale(0.955, 0.56),
			lost,
			fill,
		},
		number,
		New "UIBlur" {},
	}
	local frame: Frame = New "Frame" {
		Name = "Vitals",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Position = scale(0, 1),
		Size = scale(1, 0.068),
		Visible = false,
		New "UIAspectRatioConstraint" { AspectRatio = 4, DominantAxis = Enum.DominantAxis.Height },
		New "UIListLayout" {
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			Padding = UDim.new(0.08, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		},
		words,
		bar,
	}

	local at: number? = nil
	local function set(text: string, health: number?, most: number?)
		words.Text = text
		words.Visible = text ~= ""
		bar.Visible = health ~= nil
		if not health then
			at = nil
			return
		end
		local part = math.clamp(health / math.max(most or 100, 1), 0, 1)
		if part == at then
			return
		end
		number.Text = tostring(math.ceil(health))
		fill.BackgroundColor3 = if part <= LOW then RED else Parts.White
		if at then
			-- it slides there, and what a hit took stays a moment longer
			TweenService:Create(fill, SLIDE, { Size = scale(part, 1) }):Play()
			TweenService:Create(lost, if part < at then TRAIL else SLIDE, { Size = scale(part, 1) }):Play()
		else -- just come up, or someone else's now
			fill.Size, lost.Size = scale(part, 1), scale(part, 1)
		end
		at = part
	end
	return { frame = frame, set = set }
end

return Vitals
