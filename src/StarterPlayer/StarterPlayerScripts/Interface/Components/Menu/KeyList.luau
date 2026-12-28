-- Every key that can be changed (Shared/Keybinds), for the menu's settings: press one, then the key it should be (a mouse
-- button too); Escape leaves it. What had that key already gets the old one.
--   KeyList.new(changed) -> { frame, fit(width, height, small), stop() }: `changed` is called after each change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Keybinds = require(Shared:WaitForChild("Keybinds")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Layers = require(script.Parent.Layers)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local REGULAR = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)
local SETTLE = 0.1 -- seconds after the new key is let go before anything can be pressed again
local HELP = "PRESS A KEY HERE, THEN THE NEW ONE"

local KeyList = {}

function KeyList.new(changed: () -> ())
	local listening: string? = nil
	local buttons: { [string]: any } = {}
	local groups = {}
	local status = Kit.text(16, { Name = "Status", TextTruncate = Enum.TextTruncate.AtEnd })
	local reset = Kit.button("RESET ALL", false, 16)
	local list = New "ScrollingFrame" { Name = "Keys", BackgroundTransparency = 1, ScrollBarThickness = 4, ScrollBarImageColor3 = Parts.White, ScrollingDirection = Enum.ScrollingDirection.Y }
	local cover: TextButton = New "TextButton" { -- so that a click is only ever that key
		Name = "WaitingForKey",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Modal = true,
		Selectable = false,
		Position = scale(-1, -1),
		Size = scale(3, 3),
		Text = "",
		Visible = false,
		ZIndex = 50,
	}
	local keys = { frame = Kit.holder("KeyList", { status, reset.frame, list, cover }) }
	Layers.add(cover, function() end) -- (any button of a controller stops it: below)

	local function say(words: string?, color: Color3?)
		status.Text, status.TextColor3 = words or HELP, color or Kit.Soft
	end
	local function refresh()
		for id, button in buttons do
			button.label.Text = if listening == id then "PRESS A KEY" else Keybinds.nameOf(Keybinds.get(id))
			button.look(listening == id)
		end
	end
	-- Stops waiting; anything can be pressed again once `input` has been let go.
	local function stop(input: InputObject?)
		if not listening then
			return
		end
		listening = nil
		refresh()
		if not input then
			cover.Visible = false
			return
		end
		task.spawn(function()
			local since = os.clock()
			while input.UserInputState ~= Enum.UserInputState.End and os.clock() - since < 3 do
				task.wait()
			end
			task.wait(SETTLE)
			cover.Visible = false
		end)
	end
	function keys.stop()
		stop()
		say()
	end

	for _, group in Keybinds.Groups do
		local heading = Kit.heading(group.Title, 17)
		heading.Parent = list
		local rows = {}
		for _, entry in group.Keys do
			local label = Kit.text(18, { Name = "Label", Text = entry.Name, FontFace = REGULAR, TextTruncate = Enum.TextTruncate.AtEnd })
			local button = Kit.button("", false, 15)
			Button.animate(button.button)
			button.button.Activated:Connect(function()
				if listening or cover.Visible then
					return
				end
				listening = entry.Id
				cover.Visible = true
				say("PRESS THE NEW KEY  ·  ESC TO CANCEL", Parts.White)
				refresh()
			end)
			buttons[entry.Id] = button
			table.insert(rows, { frame = Kit.holder(entry.Id, { Parent = list, label, button.frame }), label = label, button = button })
		end
		table.insert(groups, { heading = heading, rows = rows })
	end
	Button.animate(reset.button)
	reset.button.Activated:Connect(function()
		Keybinds.reset()
		say("ALL KEYS ARE AS THEY COME", Kit.Good)
		changed()
	end)

	UserInputService.InputBegan:Connect(function(input)
		local id = listening
		if not id then
			return
		end
		local kind, key = input.UserInputType, Keybinds.keyOf(input)
		if kind == Enum.UserInputType.Touch or string.find(kind.Name, "^Gamepad") and input.KeyCode ~= Enum.KeyCode.Unknown then
			say("ONLY A KEYBOARD'S KEYS CAN BE CHANGED", Kit.Bad)
			stop(input)
		elseif key == Enum.KeyCode.Escape then
			say()
			stop(input)
		elseif key then
			local ok, about = Keybinds.set(id, key)
			say(about, if ok then Kit.Good else Kit.Bad)
			if ok then
				changed()
			end
			stop(input)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(keys.stop)
	Keybinds.onChanged(refresh)
	say()
	refresh()

	function keys.fit(width: number, height: number, small: boolean)
		keys.frame.Size = offset(width, height)
		local high, wide = if small then 24 else 42, if small then 80 else 150
		status.TextSize, status.Size = if small then 11 else 16, offset(width - wide - 10, high)
		reset.label.TextSize = if small then 11 else 16
		reset.frame.Position, reset.frame.Size = offset(width - wide, 0), offset(wide, high)
		list.Position, list.Size = offset(0, high + (if small then 6 else 14)), offset(width + (if small then 6 else 14), height - high - (if small then 6 else 14))
		-- two columns, where there is room
		local columns = if small then 1 else 2
		local gap, row = if small then 0 else 48, if small then 28 else 44
		local each = (width - gap * (columns - 1)) / columns
		local down = table.create(columns, 0)
		for _, group in groups do
			local column = 1
			for other = 2, columns do
				if down[other] < down[column] then
					column = other
				end
			end
			local x, y = (column - 1) * (each + gap), down[column]
			local words = group.heading:FindFirstChild("Words") :: TextLabel
			words.TextSize = if small then 12 else 17
			group.heading.Position, group.heading.Size = offset(x, y + 4), offset(0, if small then 16 else 24)
			y += if small then 26 else 42
			for _, line in group.rows do
				line.frame.Position, line.frame.Size = offset(x, y), offset(each, row)
				local press = if small then 96 else 170
				line.label.TextSize, line.button.label.TextSize = if small then 13 else 18, if small then 11 else 15
				line.label.Size = UDim2.new(1, -press - 8, 1, 0)
				line.button.frame.Position, line.button.frame.Size = UDim2.new(1, -press, 0, 2), offset(press, row - 5)
				y += row
			end
			down[column] = y + (if small then 8 else 18)
		end
		local most = 0
		for _, y in down do
			most = math.max(most, y)
		end
		list.CanvasSize = offset(0, most)
	end
	return keys
end

return KeyList
