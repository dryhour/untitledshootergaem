-- A setting's row: its name, a slider with a square knob, and a box with what it is. A switch is a slider with only two ends.
--   SettingRow.new(name, isSwitch) -> row; row.show(part, words); row.fit(y, width, height, small); row.hold(on): it can't
--   be changed for now; row.step: how much of it one press of a controller's d-pad is; row.onSlide(part), row.onType(text) and, for a switch, row.onFlip() are called
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local REGULAR = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)
local HELD = 0.6 -- how see-through one that can't be changed is
local STEP = 1 / 20 -- row.step, unless it is set

local SettingRow = {}

local dragging: ((number) -> ())? = nil -- takes the pointer's x

local function presses(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		dragging(input.Position.X)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if presses(input) then
		dragging = nil
	end
end)

function SettingRow.new(name: string, switch: boolean?)
	local row = {
		onSlide = nil :: ((number) -> ())?,
		onType = nil :: ((string) -> ())?,
		onFlip = nil :: (() -> ())?,
	}
	local held, part = false, 0
	local label = Kit.text(19, { Name = "Label", Text = name, FontFace = REGULAR, TextTruncate = Enum.TextTruncate.AtEnd })
	local fill = New "Frame" { Name = "Fill", Size = scale(0, 1) }
	local knob = New "Frame" { Name = "Knob", AnchorPoint = MIDDLE, ZIndex = 2, New "UIStroke" { Color = Parts.Black, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter } }
	local track = New "Frame" { Name = "Track", AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 0.72, fill, knob }
	local grab: TextButton = New "TextButton" { Name = "Grab", AutoButtonColor = false, BackgroundTransparency = 1, Text = "", AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Size = UDim2.new(1, 24, 0, 40), ZIndex = 3, Parent = track }
	local value = if switch then Kit.text(17, { Name = "Value", TextXAlignment = Enum.TextXAlignment.Center }) else New "TextBox" {
		Name = "Value",
		BackgroundTransparency = 1,
		ClearTextOnFocus = true,
		FontFace = Parts.Roboto,
		PlaceholderColor3 = Kit.Soft,
		PlaceholderText = "TYPE",
		Selectable = false,
		Size = scale(1, 1),
		Text = "",
		TextColor3 = Parts.White,
		TextSize = 17,
	}
	local box = New "Frame" { Name = "Box", AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.5, value, Kit.line(0.6) }
	row.frame = Kit.holder(name, { label, track, box, New "Frame" { Name = "Rule", AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 0.9, Position = scale(0, 1), Size = UDim2.new(1, 0, 0, 1) } })

	function row.show(new: number, words: string)
		part = new
		fill.Size, knob.Position = scale(new, 1), scale(new, 0.5)
		value.Text = words
	end
	function row.hold(on: boolean)
		held = on
		local see = if on then HELD else 0
		label.TextTransparency, value.TextTransparency = see, see
		fill.BackgroundTransparency, knob.BackgroundTransparency = see, see
		if not switch then
			value.TextEditable = not on
		end
	end
	function row.fit(y: number, width: number, height: number, small: boolean)
		row.frame.Position, row.frame.Size = offset(0, y), offset(width, height)
		local words, wide = math.floor(width * (if small then 0.42 else 0.36)), if small then 52 else 84
		label.Size = UDim2.new(0, words - 8, 1, 0)
		label.TextSize, value.TextSize = if small then 13 else 17, if small then 12 else 15
		local side = if small then 8 else 10
		knob.Size = offset(side, if small then 16 else 22)
		track.Position, track.Size = UDim2.new(0, words, 0.5, 0), UDim2.new(1, -words - wide - (if small then 16 else 28), 0, 4)
		grab.Size = UDim2.new(1, side + 10, 0, height)
		box.Position, box.Size = scale(1, 0.5), offset(wide, if small then 22 else 34)
	end

	local function slide(x: number)
		if held or not row.onSlide then
			return
		end
		row.onSlide(math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1))
	end
	if switch then
		local function flip()
			if not held and row.onFlip then
				row.onFlip()
			end
		end
		grab.Activated:Connect(flip)
		New "TextButton" { Name = "Flip", BackgroundTransparency = 1, Selectable = false, Text = "", Size = scale(1, 1), ZIndex = 2, Parent = box }.Activated:Connect(flip)
	else
		grab.NextSelectionLeft, grab.NextSelectionRight = grab, grab
		grab.InputBegan:Connect(function(input)
			if presses(input) then
				dragging = slide
				slide(input.Position.X)
			end
		end)
		UserInputService.InputBegan:Connect(function(input)
			local way = if input.KeyCode == Enum.KeyCode.DPadRight then 1 elseif input.KeyCode == Enum.KeyCode.DPadLeft then -1 else 0
			if way ~= 0 and not held and row.onSlide and GuiService.SelectedObject == grab then
				row.onSlide(math.clamp(part + way * (row.step or STEP), 0, 1))
			end
		end)
		value.FocusLost:Connect(function()
			if row.onType then
				row.onType(value.Text)
			end
		end)
	end
	return row
end

return SettingRow
