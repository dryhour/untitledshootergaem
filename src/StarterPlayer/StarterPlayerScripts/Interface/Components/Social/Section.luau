-- A titled list in the friends panel. `set` takes PlayerRow's tables, in order, and only makes again the rows that changed, so
-- a list that is refreshed doesn't lose the button under the mouse. `empty` is what it says with nobody in it; without that
-- all of it is gone then. fit(small) is for a phone.
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local PlayerRow = require(script.Parent.PlayerRow)

local Section = {}

-- What a row looks like, to tell whether it has changed.
local function look(info: any, small: boolean): string
	local parts = { info.display, info.line or "", tostring(info.tone), tostring(info.dim), tostring(info.there), tostring(small) }
	for _, action in info.actions or {} do
		table.insert(parts, `{action.text}{action.solid}{action.off}`)
	end
	return table.concat(parts, "\0")
end

function Section.new(name: string, order: number, empty: string?)
	local heading = Kit.rule(name, 15)
	local count = Kit.text(15, {
		Name = "Count",
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 4,
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.88,
		Parent = heading,
		New "UIPadding" { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) },
	})
	local title = Kit.holder("Title", { heading })
	local nobody = Kit.text(14, {
		Name = "Nobody",
		Text = empty or "",
		LayoutOrder = 1,
		TextColor3 = Kit.Soft,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 22),
	})
	local layout = New "UIListLayout" { SortOrder = Enum.SortOrder.LayoutOrder }
	local frame = Kit.holder(name, {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		layout,
		title,
		nobody,
	})
	local rows: { [number]: { frame: GuiObject, look: string } } = {}
	local small = false
	local last: { any }, lastCount = {}, nil :: string?

	local self = { frame = frame }
	function self.set(list: { any }, words: string?)
		last, lastCount = list, words
		count.Text = words or tostring(#list)
		nobody.Visible = #list == 0
		frame.Visible = #list > 0 or empty ~= nil
		local still = {}
		for index, info in list do
			still[info.id] = true
			local row = rows[info.id]
			local now = look(info, small)
			if not row or row.look ~= now then
				if row then
					row.frame:Destroy()
				end
				row = { frame = PlayerRow.new(info, small), look = now }
				rows[info.id] = row
				row.frame.Parent = frame
			end
			row.frame.LayoutOrder = index + 1
		end
		for id, row in rows do
			if not still[id] then
				row.frame:Destroy()
				rows[id] = nil
			end
		end
	end
	function self.fit(compact: boolean)
		small = compact
		local size = if small then 11 else 13;
		(heading:FindFirstChild("Words") :: TextLabel).TextSize, count.TextSize, nobody.TextSize = size, size, if small then 10 else 13
		title.Size = UDim2.new(1, 0, 0, if small then 20 else 28)
		heading.Size = UDim2.new(1, 0, 0, if small then 15 else 22)
		count.Size = UDim2.fromScale(0, 1)
		layout.Padding = UDim.new(0, if small then 4 else 6)
		self.set(last, lastCount)
	end
	return self
end

return Section
