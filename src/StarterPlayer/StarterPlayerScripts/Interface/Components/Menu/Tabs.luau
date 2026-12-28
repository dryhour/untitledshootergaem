-- A row of tabs: the one picked has a line under it.
--   Tabs.new({ { id, words }, ... }, pressed) -> { frame, select(id), next(), fit(height, size, width) }: pressed(id) is
--   called when one is pressed (or by next(), the one after), but only select() picks it. With a `width` they share it; without, each is as wide as its words. fit()
--   returns how wide they are together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local Tabs = {}

function Tabs.new(list: { { string } }, pressed: (string) -> ())
	local frame = Kit.holder("Tabs", {})
	local items = {}
	for _, each in list do
		local id, words = each[1], each[2]
		local label = Kit.text(16, { Name = "Label", Text = words, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center })
		local under = New "Frame" { Name = "Under", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0.6, 0, 0, 3), Visible = false }
		local place, button = Kit.pressable(id, { BackgroundTransparency = 0.6, label, under })
		place.Parent = frame
		Button.animate(button)
		button.Activated:Connect(function()
			pressed(id)
		end)
		table.insert(items, { id = id, words = words, place = place, button = button, label = label, under = under })
	end

	local tabs = { frame = frame }
	local now = 0
	function tabs.next()
		pressed(items[now % #items + 1].id)
	end
	function tabs.select(id: string)
		for index, item in items do
			local on = item.id == id
			now = if on then index else now
			item.under.Visible = on
			item.label.TextColor3 = if on then Parts.White else Kit.Soft
			item.button.BackgroundTransparency = if on then 0.1 else 0.6
		end
	end
	function tabs.fit(height: number, size: number, width: number?): number
		local gap = if size < 14 then 4 else 8
		local x = 0
		for _, item in items do
			local wide = if width then (width - gap * (#items - 1)) / #items else #item.words * size * 0.64 + size * 2.4
			item.label.TextSize = size
			item.under.Size = UDim2.new(0.6, 0, 0, if size < 14 then 2 else 3)
			item.place.Position, item.place.Size = UDim2.fromOffset(math.floor(x), 0), UDim2.fromOffset(math.floor(wide), height)
			x += wide + gap
		end
		frame.Size = UDim2.fromOffset(math.floor(x - gap), height)
		return x - gap
	end
	return tabs
end

return Tabs
