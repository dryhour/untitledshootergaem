-- A line of news under the top bar, in a band that fades out to both sides: the buy phase, a round won, the bomb.
--   notice.set(text, color): nil hides it.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale

local Notice = {}

-- `y`: how far down the screen.
function Notice.new(name: string, y: number)
	local label: TextLabel = New "TextLabel" {
		Name = "Text",
		Text = "",
		FontFace = Parts.Roboto,
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = scale(0.5, 0.5),
		Size = scale(1, 1),
	}
	local frame: Frame = New "Frame" {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Parts.Black,
		Position = scale(0.5, y),
		Size = scale(0.25, 0.08),
		Visible = false,
		New "Frame" {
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
		},
		New "UIBlur" { New "UIGradient" { Transparency = Parts.fade(0, 1, 0.1956, 1, 0.5021, 0.7869, 0.7045, 1, 1, 1) } },
		Parts.outline(0.07, { New "UIGradient" { Transparency = Parts.fade(0, 1, 0.1984, 1, 0.4952, 0, 0.8044, 1, 1, 1) } }),
		Parts.aspect(10),
		Parts.dots(scale(0.015, 0.2), 0, New "UIGradient" { Transparency = Parts.fade(0, 1, 0.5021, 0.7869, 1, 1) }),
		New "UIGradient" { Transparency = Parts.fade(0, 1, 0.4993, 0.6175, 1, 1) },
	}
	local function set(text: string?, color: Color3?)
		frame.Visible = text ~= nil
		if text then
			label.Text = text
			label.TextColor3 = color or Parts.White
		end
	end
	return { frame = frame, label = label, set = set }
end

return Notice
