-- What the crate screens share: colours, text, panels and buttons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local Style = {}

Style.Good = Color3.fromRGB(94, 214, 130)
Style.Bad = Color3.fromRGB(255, 96, 96)
Style.Soft = Color3.fromRGB(178, 183, 192) -- text that matters less

-- A line of text. `spec` adds to it.
function Style.text(size: number, spec: { [any]: any }): TextLabel
	spec.FontFace = spec.FontFace or Parts.Bold
	spec.TextSize = size
	spec.TextXAlignment = spec.TextXAlignment or Enum.TextXAlignment.Left
	return New "TextLabel" (spec)
end

-- A dark see-through box with a thin outline.
function Style.panel(spec: { [any]: any }): Frame
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = spec.BackgroundTransparency or 0.35
	table.insert(spec, New "UIStroke" {
		Color = spec.StrokeColor or Parts.Line,
		Transparency = 0.6,
		LineJoinMode = Enum.LineJoinMode.Miter,
	})
	spec.StrokeColor = nil
	return New "Frame" (spec)
end

-- A button with the menu's hover, press and sounds. `solid`: white with black text, for the main thing to do.
function Style.button(text: string, solid: boolean, spec: { [string]: any }): TextButton
	spec.Text = text
	spec.FontFace = Parts.Bold
	spec.TextSize = spec.TextSize or 14
	spec.AutoButtonColor = false
	spec.BorderSizePixel = 0
	spec.TextColor3 = if solid then Parts.Black else Parts.White
	spec.BackgroundColor3 = if solid then Parts.White else Parts.Black
	spec.BackgroundTransparency = if solid then 0.05 else 0.5
	local parent = spec.Parent
	spec.Parent = nil
	local button = Button.new(spec)
	local stroke = New "UIStroke" {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Parts.White,
		Transparency = 0.6,
		LineJoinMode = Enum.LineJoinMode.Miter,
	}
	stroke.Parent = button
	button.MouseEnter:Connect(function()
		stroke.Transparency = 0
	end)
	button.MouseLeave:Connect(function()
		stroke.Transparency = 0.6
	end)
	button.Parent = parent
	return button
end

return Style
