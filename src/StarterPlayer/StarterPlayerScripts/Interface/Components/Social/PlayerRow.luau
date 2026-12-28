-- One player in the friends panel: their picture, name and a line about them, with buttons on the right. Pressing the row
-- itself opens their career.
--   PlayerRow.new({ id, display, line, tone (of the line), there (online), dim, open = function, actions = { { text, solid,
--   off, run } } }, small)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local offset = UDim2.fromOffset

local PlayerRow = {}

local REST, OVER = 0.6, 0.3 -- the row's transparency, and with the mouse on it
local AWAY = Color3.fromRGB(110, 114, 124) -- the line under the picture of someone who isn't online

function PlayerRow.new(info: any, small: boolean): TextButton
	local actions = info.actions or {}
	local high, face, gap = if small then 42 else 62, if small then 26 else 40, if small then 5 else 7
	local size = if small then 10 else 14
	local head = Kit.head(info.id, face, if info.there then Kit.Good else AWAY, if small then 9 else 13)
	head.Position = offset(if small then 9 else 13, if small then 5 else 7)
	if info.dim then
		(head:FindFirstChild("Picture") :: ImageLabel).ImageTransparency = 0.5
	end
	local x = face + (if small then 20 else 28)
	local room = if small then 6 else 10
	local buttons = {}
	for index = #actions, 1, -1 do
		local action = actions[index]
		local wide = math.floor(#action.text * size * 0.64 + (if small then 16 else 26))
		local button = Kit.button(action.text, action.solid == true, size)
		button.frame.Name = action.text
		button.frame.AnchorPoint = Vector2.new(1, 0.5)
		button.frame.Position = UDim2.new(1, -room, 0.5, 0)
		button.frame.Size = offset(wide, if small then 24 else 38)
		room += wide + gap
		if action.off then
			button.button.Interactable = false
			button.label.TextTransparency = 0.4
		else
			Button.animate(button.button)
			button.button.Activated:Connect(action.run)
		end
		table.insert(buttons, button.frame)
	end
	local row = New "TextButton" {
		Name = "Player",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, high),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = REST,
		head,
		Kit.text(if small then 12 else 17, {
			Name = "PlayerName",
			Text = info.display,
			TextTransparency = if info.dim then 0.4 else 0,
			Position = offset(x, if small then 6 else 11),
			Size = UDim2.new(1, -x - room, 0, if small then 15 else 20),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Kit.text(if small then 10 else 14, {
			Name = "Line",
			Text = info.line or "",
			TextColor3 = info.tone or Kit.Soft,
			Position = offset(x, if small then 22 else 33),
			Size = UDim2.new(1, -x - room, 0, if small then 13 else 18),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	}
	local before: GuiButton = row -- on a controller, the buttons are to the right of the row they are in
	for index = #buttons, 1, -1 do
		local button = buttons[index]:FindFirstChildWhichIsA("GuiButton") :: GuiButton
		buttons[index].Parent = row
		if button.Interactable then
			before.NextSelectionRight, button.NextSelectionLeft = button, before
			before = button
		end
	end
	for signal, on in { [row.MouseEnter] = true, [row.SelectionGained] = true, [row.MouseLeave] = false, [row.SelectionLost] = false } do
		signal:Connect(function()
			row.BackgroundTransparency = if on then OVER else REST
		end)
	end
	row.Activated:Connect(info.open)
	return row
end

return PlayerRow
