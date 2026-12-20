-- A line of text in a dark box with a bar down each side: the pickup, bomb and mouse hints.
--   prompt.set(text): nil hides it.
-- MatchScreens' toast and receipt are built from it too, and grow in with Pop, which keeps `inside` whole meanwhile.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale

local Prompt = {}

-- `spec` says where the box goes; `color` is of the bars and the text.
function Prompt.new(color: Color3, spec: { [any]: any })
	local function side(right: number): Frame
		return New "Frame" {
			Name = "Side",
			AnchorPoint = Vector2.new(right, 0),
			BackgroundColor3 = color,
			Position = scale(right, 0),
			Size = UDim2.new(0, 3, 1, 0),
		}
	end
	local label: TextLabel = New "TextLabel" {
		Name = "Words",
		Text = "",
		FontFace = Parts.Roboto,
		TextScaled = true,
		TextColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = scale(0.5, 0.5),
		Size = scale(1, 1),
	}
	spec.AnchorPoint = Vector2.new(0.5, 0)
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = 0.5
	spec.Visible = false
	local frame: Frame = New "Frame" (spec)
	local inside: Frame = New "Frame" {
		Name = "Inside",
		BackgroundTransparency = 1,
		Size = scale(1, 1),
		New "UIPadding" {
			PaddingBottom = UDim.new(0, 5),
			PaddingLeft = UDim.new(0.1, 0),
			PaddingRight = UDim.new(0.1, 0),
			PaddingTop = UDim.new(0, 5),
		},
		label,
	}
	for _, part in {
		side(0),
		inside,
		side(1),
		New "UIBlur" {},
	} do
		part.Parent = frame
	end
	local function set(text: string?)
		frame.Visible = text ~= nil
		if text then
			label.Text = text
		end
	end
	return { frame = frame, inside = inside, label = label, set = set }
end

return Prompt
