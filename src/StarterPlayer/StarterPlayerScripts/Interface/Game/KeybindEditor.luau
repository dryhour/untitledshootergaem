-- The keybind editor, opened from the Settings panel: every key in Shared/Keybinds. Click one, then press what it should
-- be (a mouse button too); Escape leaves it. What had that key already gets the old one. Settings saves them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Pop = require(Components:WaitForChild("Pop"))
local Style = require(Components:WaitForChild("Crates"):WaitForChild("Style"))

local WIDTH, HEIGHT = 460, 640
local MARGIN = 0.074 -- of the screen's height, kept free above and below it
local TOP, EDGE = 74, 14
local HEADER, ROW = 34, 34
local SETTLE = 0.1 -- seconds after the new key is let go before it does anything
local HELP = "CLICK A KEY, THEN PRESS THE NEW ONE"

local player = Players.LocalPlayer

local KeybindEditor = {}

local panel: Frame
local status: TextLabel
local cover: TextButton -- over everything while it waits for a key, so that a click is only ever that key
local buttons: { [string]: TextButton } = {}
local changed: () -> () -- has them saved
local listening: string? = nil
local paused: { InputContext } = {}

local function refresh()
	for id, button in buttons do
		button.Text = if listening == id then "PRESS A KEY" else Keybinds.nameOf(Keybinds.get(id))
	end
end

local function say(text: string?, color: Color3?)
	status.Text = text or HELP
	status.TextColor3 = color or Style.Soft
end

-- Nothing else hears the keys meanwhile: V would lock the mouse, B open the shop.
local function pause()
	for _, item in player:GetDescendants() do
		if item:IsA("InputContext") and item.Enabled then
			item.Enabled = false
			table.insert(paused, item)
		end
	end
end

local function resume()
	for _, context in paused do
		if context.Parent then
			context.Enabled = true
		end
	end
	table.clear(paused)
	cover.Visible = false
end

local function listen(id: string)
	if listening or cover.Visible then
		return
	end
	listening = id
	cover.Visible = true
	pause()
	say("PRESS THE NEW KEY  ·  ESC TO CANCEL", Parts.White)
	refresh()
end

-- Stops waiting; the rest hears keys again once `input` has been let go.
local function stop(input: InputObject?)
	if not listening then
		return
	end
	listening = nil
	refresh()
	if not input then
		resume()
		return
	end
	task.spawn(function()
		local since = os.clock()
		while input.UserInputState ~= Enum.UserInputState.End and os.clock() - since < 3 do
			task.wait()
		end
		task.wait(SETTLE)
		resume()
	end)
end

local function onInput(input: InputObject)
	local id = listening
	local key = Keybinds.keyOf(input)
	local kind = input.UserInputType
	if id and (kind == Enum.UserInputType.Touch or string.find(kind.Name, "^Gamepad") and input.KeyCode ~= Enum.KeyCode.Unknown) then
		say("ONLY A KEYBOARD'S KEYS CAN BE CHANGED", Style.Bad)
		stop(input)
		return
	end
	if not id or not key then
		return
	end
	if key == Enum.KeyCode.Escape then
		say(nil)
	else
		local ok, about = Keybinds.set(id, key)
		say(about, if ok then Style.Good else Style.Bad)
		if ok then
			changed()
		end
	end
	stop(input)
end

function KeybindEditor.build(_self, gui: ScreenGui, onChange: () -> (), onClose: () -> ())
	changed = onChange
	panel = Style.panel {
		Name = "KeybindEditor",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0.25,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Visible = false,
		Style.text(18, { Text = "KEYBINDS", Position = UDim2.fromOffset(EDGE, 12), Size = UDim2.fromOffset(150, 28) }),
	}
	Parts.fit().Parent = panel
	status = Style.text(12, {
		Name = "Status",
		Position = UDim2.fromOffset(EDGE, 46),
		Size = UDim2.new(1, -EDGE * 2, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	say(nil)
	Style.button("CLOSE", true, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -EDGE, 0, 12),
		Size = UDim2.fromOffset(80, 28),
		TextSize = 12,
		Parent = panel,
	}).Activated:Connect(onClose)
	Style.button("RESET ALL", false, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -EDGE - 88, 0, 12),
		Size = UDim2.fromOffset(96, 28),
		TextSize = 12,
		Parent = panel,
	}).Activated:Connect(function()
		Keybinds.reset()
		say("ALL KEYS ARE AS THEY COME", Style.Good)
		changed()
	end)

	local list: ScrollingFrame = New "ScrollingFrame" {
		Name = "Keys",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, TOP),
		ScrollBarThickness = 5,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Size = UDim2.new(1, 0, 1, -TOP - EDGE),
	}
	local y = 0
	for _, group in Keybinds.Groups do
		Style.text(12, {
			Name = group.Title,
			Text = group.Title,
			TextColor3 = Style.Soft,
			Position = UDim2.fromOffset(EDGE, y + 8),
			Size = UDim2.new(1, -EDGE * 2, 0, 18),
			Parent = list,
		})
		y += HEADER
		for _, entry in group.Keys do
			Style.text(14, {
				Name = entry.Id .. "Name",
				Text = entry.Name,
				Position = UDim2.fromOffset(EDGE, y),
				Size = UDim2.new(1, -EDGE * 2 - 140, 0, ROW),
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = list,
			})
			local button = Style.button("", false, {
				Name = entry.Id,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -EDGE - 4, 0, y + 3),
				Size = UDim2.fromOffset(120, ROW - 6),
				TextSize = 13,
				Parent = list,
			})
			buttons[entry.Id] = button
			button.Activated:Connect(function()
				listen(entry.Id)
			end)
			y += ROW
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, y + 4)
	list.Parent = panel
	panel.Parent = gui
	cover = New "TextButton" {
		Name = "WaitingForKey",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Visible = false,
		ZIndex = 50,
	}
	cover.Parent = gui

	Keybinds.onChanged(refresh)
	refresh()
	UserInputService.InputBegan:Connect(onInput)
	UserInputService.WindowFocusReleased:Connect(function()
		if listening then
			say(nil)
			stop()
		end
	end)
end

function KeybindEditor.setOpen(_self, open: boolean)
	if open then
		say(nil)
		local safe = (panel.Parent :: ScreenGui).AbsoluteSize.Y - 16 -- (under the strip at the top)
		local room = math.min(workspace.CurrentCamera.ViewportSize.Y * (1 - MARGIN * 2), safe) / Parts.pixels()
		Pop.open(panel, UDim2.fromOffset(WIDTH, math.clamp(room, 200, HEIGHT)))
	else
		stop()
		Pop.close(panel)
	end
end

return KeybindEditor
