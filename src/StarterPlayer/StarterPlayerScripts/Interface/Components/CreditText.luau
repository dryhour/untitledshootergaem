-- The match's money in words: put(label, "SELL $900") shows the picture of a credit where the "$" is, as big as the
-- words and in their colour. Each "$" of a text gets one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local ItemIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemIcons"))
local New = require(script.Parent.New)

local CreditText = {}

local ROOM = string.rep("\u{A0}", 5) -- what stands in the words where the picture goes
local SIZE = 0.85 -- the picture's, of the text's
local MEASURE = 100 -- the text size that the words are measured at

local puts: { [Instance]: (text: string) -> () } = {} -- of the labels that had a "$" before

local function width(text: string, font: Font): number
	if text == "" then
		return 0
	end
	local params = Instance.new("GetTextBoundsParams")
	params.Text, params.Font, params.Size, params.Width = text, font, MEASURE, 1e5
	return TextService:GetTextBoundsAsync(params).X
end

local function prepare(label: TextLabel | TextButton): (string) -> ()
	local holder: Frame = New "Frame" { Name = "Credits", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = label.ZIndex, Parent = label }
	local pictures: { ImageLabel } = {}
	local starts: { number } = {} -- where each picture's room begins in the words, and how wide it all is, at MEASURE
	local whole = 0
	local function place()
		local box, bounds = holder.AbsoluteSize.X, label.TextBounds.X -- (both in the screen's pixels)
		if whole == 0 or box < 1 then
			return
		end
		local zoom = bounds / whole
		local left = if label.TextXAlignment == Enum.TextXAlignment.Left then 0
			elseif label.TextXAlignment == Enum.TextXAlignment.Right then box - bounds
			else (box - bounds) / 2
		for index, start in starts do
			local size = MEASURE * SIZE * zoom / box
			pictures[index].Position = UDim2.fromScale((left + start * zoom) / box, 0.5)
			pictures[index].Size = UDim2.fromScale(size, size)
		end
	end
	local function tint()
		for _, picture in pictures do
			picture.ImageColor3, picture.ImageTransparency = label.TextColor3, label.TextTransparency
		end
	end
	for _, what in { "TextBounds", "TextXAlignment" } do
		label:GetPropertyChangedSignal(what):Connect(place)
	end
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	label:GetPropertyChangedSignal("TextColor3"):Connect(tint)
	label:GetPropertyChangedSignal("TextTransparency"):Connect(tint)
	return function(text: string)
		local parts = string.split(text, "$")
		local words = table.concat(parts, ROOM)
		label.Text = words
		holder.Visible = #parts > 1
		if #parts == 1 then
			return
		end
		task.spawn(function() -- (the first time that a font is measured takes a moment)
			local all, begins, before = width(words, label.FontFace), {}, ""
			for index = 1, #parts - 1 do
				before ..= parts[index]
				begins[index] = width(before, label.FontFace)
				before ..= ROOM
			end
			if label.Text ~= words then
				return -- it says something else by now
			end
			whole, starts = all, begins
			for index = 1, math.max(#starts, #pictures) do
				if not pictures[index] then
					pictures[index] = New "ImageLabel" {
						Name = "Credit",
						Image = ItemIcons.Credits,
						AnchorPoint = Vector2.new(0, 0.5),
						SizeConstraint = Enum.SizeConstraint.RelativeXX,
						ZIndex = label.ZIndex,
						Parent = holder,
					}
				end
				pictures[index].Visible = starts[index] ~= nil
			end
			tint()
			place()
			task.wait(0.05) -- (TextBounds is only sure to be right once the words have been drawn)
			place()
		end)
	end
end

function CreditText.put(label: TextLabel | TextButton, text: string)
	local put = puts[label]
	if not put then
		if not string.find(text, "$", 1, true) then
			label.Text = text
			return
		end
		put = prepare(label)
		puts[label] = put
		label.Destroying:Once(function()
			puts[label] = nil
		end)
	end
	put(text)
end

return CreditText
