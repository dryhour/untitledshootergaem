-- A row of tabs: white where it is the one picked.
--   Tabs.new({ { id, words }, ... }, pressed) -> { frame, select(id), next(), fit(height, size, width) }: pressed(id) is
--   called when one is pressed (or by next(), the one after), but only select() picks it. With a `width` they share it; without, each is as wide as its words. fit()
--   returns how wide they are together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local Tabs = {}

function Tabs.new(list: { { string } }, pressed: (string) -> ())
	local frame = Kit.holder("Tabs", {})
	local items = {}
	for _, each in list do
		local id, words = each[1], each[2]
		local label = Kit.text(14, { Name = "Label", Text = words, TextXAlignment = Enum.TextXAlignment.Center })
		local place, button = Kit.pressable(id, { BackgroundColor3 = Parts.White, BackgroundTransparency = 0.86, label })
		place.Parent = frame
		Button.animate(button)
		button.Activated:Connect(function()
			pressed(id)
		end)
		table.insert(items, { id = id, words = words, place = place, button = button, label = label })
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
			item.button.BackgroundTransparency = if on then 0 else 0.86
			item.label.TextColor3 = if on then Parts.Black else Parts.White
		end
	end
	function tabs.fit(height: number, size: number, width: number?): number
		local gap = if size < 13 then 4 else 8
		local x = 0
		for _, item in items do
			local wide = if width then (width - gap * (#items - 1)) / #items else #item.words * size * 0.6 + size * 2
			item.label.TextSize = size
			item.place.Position, item.place.Size = UDim2.fromOffset(math.floor(x), 0), UDim2.fromOffset(math.floor(wide), height)
			x += wide + gap
		end
		frame.Size = UDim2.fromOffset(math.floor(x - gap), height)
		return x - gap
	end
	return tabs
end

return Tabs
