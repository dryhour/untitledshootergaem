local Components = script.Parent.Parent
local New = require(Components.New)
local Style = require(Components.Crates.Style)
local Theme = require(script.Parent.Theme)
local PlayerRow = require(script.Parent.PlayerRow)

local HEADING = 26

local TeamTable = { Heading = HEADING }

local function heading(title: string, color: Color3): (Frame, TextLabel)
	local columns = Theme.Columns
	local label = Style.text(13, {
		Name = "Team",
		Text = title,
		TextColor3 = color,
		Position = UDim2.fromOffset(columns.Status.x, 0),
		Size = UDim2.new(0, columns.Kills.x - columns.Status.x, 1, 0),
	})
	local frame = New "Frame" {
		Name = "Heading",
		BackgroundTransparency = 1,
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, HEADING),
		label,
	}
	for name, column in columns do
		if column.title and name ~= "Name" then
			Style.text(11, {
				Name = name,
				Text = column.title,
				TextColor3 = Theme.Soft,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(column.x, 0),
				Size = UDim2.new(0, column.width, 1, 0),
				Parent = frame,
			})
		end
	end
	return frame, label
end

function TeamTable.new(order: number, title: string, color: Color3)
	local head, label = heading(title, color)
	local rows: { any } = {}
	local frame: Frame = New "Frame" {
		Name = title,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		New "UIListLayout" { Padding = UDim.new(0, Theme.RowGap), SortOrder = Enum.SortOrder.LayoutOrder },
		head,
	}

	local function set(players: { any }, localId: number)
		local alive = 0
		for index, player in players do
			if not rows[index] then
				rows[index] = PlayerRow.new(index, color)
				rows[index].frame.Parent = frame
			end
			rows[index].set(player, player.id == localId)
			rows[index].frame.Visible = true
			alive += if player.alive then 1 else 0
		end
		for index = #players + 1, #rows do
			rows[index].frame.Visible = false
		end
		label.Text = `{title}  ·  {alive}/{#players} ALIVE`
	end

	return { frame = frame, set = set }
end

return TeamTable
