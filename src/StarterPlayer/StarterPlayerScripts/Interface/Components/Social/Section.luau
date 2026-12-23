-- A titled list in the sidebar. `set` takes PlayerRow's tables, in order, and only makes again the rows that changed, so
-- a list that is refreshed doesn't lose the button under the mouse. `empty` is what it says with nobody in it.
local New = require(script.Parent.Parent.New)
local PlayerRow = require(script.Parent.PlayerRow)
local Style = require(script.Parent.Parent.Crates.Style)

local Section = {}

-- What a row looks like, to tell whether it has changed.
local function look(info: any): string
	local parts = { info.display, info.line or "", tostring(info.tone), tostring(info.dim) }
	for _, action in info.actions or {} do
		table.insert(parts, `{action.text}{action.solid}{action.off}`)
	end
	return table.concat(parts, "\0")
end

function Section.new(name: string, order: number, empty: string)
	local title = Style.text(12, { Name = "Title", Text = name, TextColor3 = Style.Soft, Size = UDim2.new(1, 0, 0, 22) })
	local nobody = Style.text(12, {
		Name = "Nobody",
		Text = empty,
		LayoutOrder = 1,
		TextColor3 = Style.Soft,
		TextTransparency = 0.3,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 22),
	})
	local frame = New "Frame" {
		Name = name,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		New "UIListLayout" { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
		title,
		nobody,
	}
	local rows: { [number]: { frame: GuiObject, look: string } } = {}

	local self = { frame = frame }
	function self.set(list: { any }, count: string?)
		title.Text = if count then `{name}  {count}` else name
		nobody.Visible = #list == 0
		local still = {}
		for index, info in list do
			still[info.id] = true
			local row = rows[info.id]
			local now = look(info)
			if not row or row.look ~= now then
				if row then
					row.frame:Destroy()
				end
				row = { frame = PlayerRow.new(info), look = now }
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
	return self
end

return Section
