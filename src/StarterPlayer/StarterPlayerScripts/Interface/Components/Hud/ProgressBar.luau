-- How far along planting or defusing is.
--   bar.set(alpha): 0 to 1; nil hides it.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale

local ProgressBar = {}

function ProgressBar.new(order: number)
	local fill: Frame = New "Frame" {
		Name = "Fill",
		BackgroundColor3 = Color3.fromRGB(255, 170, 0),
		Size = scale(0, 1),
		New "Frame" {
			Name = "Tip",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = scale(1, 0.5),
			Size = UDim2.new(0, 5, 1, 10),
		},
	}
	local frame: Frame = New "Frame" {
		Name = "BombProgress",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		LayoutOrder = order,
		Size = scale(0.3, 0.1),
		Visible = false,
		fill,
		Parts.aspect(20),
	}
	local function set(alpha: number?)
		frame.Visible = alpha ~= nil
		fill.Size = scale(math.clamp(alpha or 0, 0, 1), 1)
	end
	return { frame = frame, set = set }
end

return ProgressBar
