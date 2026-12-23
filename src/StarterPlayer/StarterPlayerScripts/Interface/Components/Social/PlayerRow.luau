-- One player in the sidebar: their picture, name and a line about them, with buttons on the right. Pressing the row
-- itself opens their career.
--   PlayerRow.new({ id, display, line, tone (of the line), dim, open = function, actions = { { text, solid, off, run } } })
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Style = require(script.Parent.Parent.Crates.Style)

local PlayerRow = {}

PlayerRow.HEIGHT = 46
local PICTURE = 34
local BUTTON, GAP = Vector2.new(58, 26), 5
local REST, OVER = 0.92, 0.8 -- the row's transparency, and with the mouse on it

-- Their head, for wherever a player is shown.
function PlayerRow.picture(id: number, size: number): ImageLabel
	return New "ImageLabel" {
		Name = "Picture",
		Image = `rbxthumb://type=AvatarHeadShot&id={math.max(id, 1)}&w=150&h=150`,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		Size = UDim2.fromOffset(size, size),
	}
end

function PlayerRow.new(info: any): TextButton
	local actions = info.actions or {}
	local room = #actions * (BUTTON.X + GAP) + 8
	local picture = PlayerRow.picture(info.id, PICTURE)
	picture.AnchorPoint = Vector2.new(0, 0.5)
	picture.Position = UDim2.new(0, 6, 0.5, 0)
	picture.ImageTransparency = if info.dim then 0.5 else 0
	local row = New "TextButton" {
		Name = "Player",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, PlayerRow.HEIGHT),
		BackgroundTransparency = REST,
		picture,
		Style.text(13, {
			Name = "PlayerName",
			Text = info.display,
			TextTransparency = if info.dim then 0.4 else 0,
			Position = UDim2.fromOffset(PICTURE + 14, 7),
			Size = UDim2.new(1, -PICTURE - 14 - room, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Style.text(10, {
			Name = "Line",
			Text = info.line or "",
			TextColor3 = info.tone or Style.Soft,
			Position = UDim2.fromOffset(PICTURE + 14, 25),
			Size = UDim2.new(1, -PICTURE - 14 - room, 0, 13),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	}
	local function over(on: boolean)
		row.BackgroundTransparency = if on then OVER else REST
	end
	row.MouseEnter:Connect(function()
		over(true)
	end)
	row.MouseLeave:Connect(function()
		over(false)
	end)
	row.SelectionGained:Connect(function()
		over(true)
	end)
	row.SelectionLost:Connect(function()
		over(false)
	end)
	row.Activated:Connect(info.open)
	for index, action in actions do
		local button = Style.button(action.text, action.solid == true, {
			Name = action.text,
			AnchorPoint = Vector2.new(0.5, 0.5), -- (it is scaled from there)
			Position = UDim2.new(1, -8 - (#actions - index) * (BUTTON.X + GAP) - BUTTON.X / 2, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON.X, BUTTON.Y),
			TextSize = 11,
			Parent = row,
		})
		if action.off then
			button.Interactable = false
			button.TextTransparency = 0.5
		else
			button.Activated:Connect(action.run)
		end
	end
	return row
end

return PlayerRow
