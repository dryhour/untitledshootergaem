-- "Are you sure?": a box with a title, a line or two of text, CANCEL and the button that goes ahead.
--   Confirm.box(): the empty box, hidden, for the middle of whatever it is put in.
--   Confirm.show(box, spec): fills it and opens it (Pop). spec: Title, Text, Yes (that button's text) and Answered,
--   called with whether they went ahead. Closing it is up to whoever opened it (Pop.close).
local Parts = require(script.Parent:WaitForChild("Parts"))
local Pop = require(script.Parent:WaitForChild("Pop"))
local Style = require(script.Parent:WaitForChild("Crates"):WaitForChild("Style"))
local New = require(script.Parent:WaitForChild("New"))

local SIZE = UDim2.fromOffset(420, 190)
local SHEER = 0.4 -- how see-through it is, as the settings panel

local Confirm = {}

function Confirm.box(): Frame
	return New "Frame" {
		Name = "Prompt",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = SIZE,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = SHEER,
		BorderSizePixel = 0,
		Visible = false,
	}
end

local function text(name: string, words: string, size: number, font: Enum.Font, y: number, height: number, parent: Instance)
	local label: TextLabel = New "TextLabel" {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, y),
		Size = UDim2.new(1, -32, 0, height),
		Font = font,
		TextSize = size,
		TextColor3 = Parts.White,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = words,
	}
	label.Parent = parent
end

function Confirm.show(box: Frame, spec: { Title: string, Text: string, Yes: string, Answered: (boolean) -> () })
	box:ClearAllChildren()
	Parts.fit().Parent = box
	text("Title", spec.Title, 18, Enum.Font.GothamBold, 14, 22, box)
	text("Text", spec.Text, 15, Enum.Font.Gotham, 46, 76, box)
	local answered = false
	local function button(yes: boolean)
		Style.button(if yes then spec.Yes else "CANCEL", not yes, {
			Name = if yes then "Accept" else "Cancel",
			Position = if yes then UDim2.new(0.5, 6, 1, -54) else UDim2.new(0, 16, 1, -54),
			Size = UDim2.new(0.5, -22, 0, 38),
			Parent = box,
		}).Activated:Connect(function()
			if answered or not Pop.isOpen(box) then
				return -- it is on its way out
			end
			answered = true
			spec.Answered(yes)
		end)
	end
	button(false)
	button(true)
	Pop.open(box, SIZE)
end

return Confirm
