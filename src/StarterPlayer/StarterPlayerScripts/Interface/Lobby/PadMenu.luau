-- The main menu on a controller. (In a match it is Interface/Game/PadMenus.) Something is always selected, with a white line
-- round it: the d-pad or the left stick moves it and A presses it. B goes back, or closes what is on top (Components/Menu/
-- Layers); the bumpers go through the pages, X through the tabs in the header, and Y opens the friends; the right stick
-- scrolls. What they do right now is along the bottom of the screen, while a controller is what they play with.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Keybinds = require(Shared:WaitForChild("Keybinds")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local menu = components:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit")) :: any
local Layers = require(menu:WaitForChild("Layers")) :: any
local Intro = require(script.Parent.Intro)
local Pages = require(script.Parent.Pages)
local Queue = require(script.Parent.Queue)
local Social = require(script.Parent.Social)
local Stage = require(script.Parent.Stage)

local AGAIN = 0.1 -- seconds between looks for something to select, while there is nothing
local HISTORY = 24 -- how many of the last things selected are remembered, to go back to
local DEAD = 0.2 -- how far the stick has to be pushed
local SPEED = 1400 -- how fast it scrolls: the menu's pixels in a second
local MARGIN = 12 -- free above and below what is selected in a list
local LEAST = 8 -- pixels: a list with less than this out of sight isn't scrolled
local EDGE = 40 -- of the hints, from the left

local PadMenu = {}

local on = false -- a controller is what they play with
local scope: GuiObject? = nil -- what the selection was in last: a page, or what was on top of it
local layered = false -- it was the latter
local nextLook = 0
local history: { GuiObject } = {}
local lists: { [ScrollingFrame]: boolean } = {}
local stick: InputAction
local hints: Frame, zoom: UIScale
local hinted = ""

local function click()
	Audio.play("Button", nil, { Sound = "Interface/minimal-pop-click-ui" })
end

-- Whether the buttons do anything now: not under Roblox's own menu, or once a match is found.
local function active(): boolean
	return Intro.over and Keybinds.device() == "Pad" and not Queue.leaving and not GuiService.MenuIsOpen
end

---------------------------------------------------------------------
-- What is selected
---------------------------------------------------------------------
-- The last one that can still be selected, in `within`, or anywhere but in `without`.
local function recent(within: GuiObject?, without: GuiObject?): GuiObject?
	for index = #history, 1, -1 do
		local object = history[index]
		if Layers.selectable(object) and (not within or object:IsDescendantOf(within)) and not (without and object:IsDescendantOf(without)) then
			return object
		end
	end
	return nil
end

-- Whether it is all inside the list it is in; and if not, how far the list has to be scrolled.
local function hidden(object: GuiObject, list: ScrollingFrame): Vector2
	local at, size = object.AbsolutePosition - list.AbsolutePosition, object.AbsoluteSize
	local room = list.AbsoluteWindowSize
	local function along(from: number, long: number, most: number): number
		if from < 0 or long > most then
			return from - MARGIN
		end
		return math.max(from + long - most, 0) + (if from + long > most then MARGIN else 0)
	end
	return Vector2.new(along(at.X, size.X, room.X), along(at.Y, size.Y, room.Y))
end

-- How far it can be scrolled.
local function reach(list: ScrollingFrame): Vector2
	local more = list.AbsoluteCanvasSize - list.AbsoluteWindowSize
	return Vector2.new(if more.X > LEAST then more.X else 0, if more.Y > LEAST then more.Y else 0)
end

local function scroll(list: ScrollingFrame, by: Vector2)
	local most = reach(list)
	list.CanvasPosition = (list.CanvasPosition + by):Max(Vector2.zero):Min(most)
end

local function gained()
	local object = GuiService.SelectedObject
	if not object or not on then
		return
	end
	local before = table.find(history, object)
	if before then
		table.remove(history, before)
	end
	table.insert(history, object)
	if #history > HISTORY then
		table.remove(history, 1)
	end
	local list = object:FindFirstAncestorWhichIsA("ScrollingFrame")
	if list then
		scroll(list, hidden(object, list))
	end
end

local function select(layer: any, where: GuiObject?): GuiObject?
	if not where then
		return nil
	elseif layer then
		return recent(where) or layer.first and layer.first() or Layers.first(where)
	elseif layered then
		local before = recent(nil, scope) -- what opened the one that has closed
		if before then
			return before
		end
	end
	return recent(where) or Layers.first(where) or Layers.first(Stage.header.frame) or Layers.first(Stage.nav.frame)
end

-- Sees to it that something is selected, in whatever is on top.
local function look(layer: any)
	local where = if layer then layer.frame else Pages.frame()
	local current = GuiService.SelectedObject
	local good = current ~= nil and Layers.selectable(current)
	if layer then
		good = good and (current == where or (current :: GuiObject):IsDescendantOf(where :: GuiObject))
	elseif where ~= scope and not layered then
		good = false -- another page
	end
	if good then
		scope, layered = where, layer ~= nil
	elseif os.clock() >= nextLook then
		nextLook = os.clock() + AGAIN
		local new = if layer and layer.ready and os.clock() < layer.ready then nil else select(layer, where)
		GuiService.SelectedObject = new
		if new then
			scope, layered = where, layer ~= nil
		end
	end
end

---------------------------------------------------------------------
-- Scrolling
---------------------------------------------------------------------
-- The list the right stick scrolls: the one the selection is in, or else the largest there is.
local function listFor(where: GuiObject?): ScrollingFrame?
	local best: ScrollingFrame?, largest = nil, 0
	local current = GuiService.SelectedObject
	for list in lists do
		if reach(list) ~= Vector2.zero and where and list:IsDescendantOf(where) and Layers.showing(list) then
			local size = if current and current:IsDescendantOf(list) then math.huge else list.AbsoluteSize.X * list.AbsoluteSize.Y
			if size > largest then
				best, largest = list, size
			end
		end
	end
	return best
end

-- Takes the selection along when what was selected has been scrolled away.
local function follow(list: ScrollingFrame)
	local current = GuiService.SelectedObject
	if not current or not current:IsDescendantOf(list) or hidden(current, list) == Vector2.zero then
		return
	end
	local best: GuiObject?, nearest = nil, math.huge
	for _, object in list:GetDescendants() do
		if object:IsA("GuiButton") and Layers.selectable(object) and hidden(object, list) == Vector2.zero then
			local away = (object.AbsolutePosition - current.AbsolutePosition).Magnitude
			if away < nearest then
				best, nearest = object, away
			end
		end
	end
	if best then
		GuiService.SelectedObject = best
	end
end

---------------------------------------------------------------------
-- The hints
---------------------------------------------------------------------
local function hint(layer: any, list: ScrollingFrame?)
	local rows = {}
	local function add(key: string, words: string?)
		if words then
			table.insert(rows, { key, words })
		end
	end
	local function key(id: string): string -- (Keybinds has what the button is called on their controller)
		return Keybinds.label(id)
	end
	local current = GuiService.SelectedObject
	local bumpers = `{key("AbilityQ")} / {key("AbilityE")}`
	if current and current.NextSelectionLeft == current then
		add("D-PAD", "CHANGE") -- a slider
	elseif current and current ~= scope then
		add(key("Jump"), "SELECT")
	end
	if layer then
		add(key("Crouch"), layer.words)
	else
		add(key("Crouch"), if Stage.way() then "BACK" elseif Pages.now() ~= "home" then "HOME" else nil)
		add(bumpers, "PAGES")
	end
	add(key("Reload"), if (if layer then layer.tabs else Pages.tabs()) then "NEXT TAB" else nil)
	if layer and layer.stick then
		add(Keybinds.hint("MOUSE"), "TURN")
		add(bumpers, "ZOOM")
	elseif list then
		add(Keybinds.hint("MOUSE"), "SCROLL")
	end
	add(key("Swap"), if not layer then "FRIENDS" else nil)

	local look = {}
	for _, row in rows do
		table.insert(look, `{row[1]}={row[2]}`)
	end
	local now = table.concat(look, " ")
	if now == hinted then
		return
	end
	hinted = now
	for _, item in hints:GetChildren() do
		if item:IsA("GuiObject") then
			item:Destroy()
		end
	end
	for index, row in rows do
		local box = Kit.text(14, {
			Name = "Key",
			Text = row[1],
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.35,
			Size = UDim2.fromOffset(22, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
			New "UIPadding" { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) },
			New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Parts.White, Transparency = 0.3, Thickness = 1.5, LineJoinMode = Enum.LineJoinMode.Miter },
		})
		Kit.holder("Hint", {
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = index,
			Size = UDim2.fromOffset(0, 22),
			Parent = hints,
			New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder },
			box,
			Kit.text(14, { Name = "Words", Text = row[2], AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1, Size = UDim2.fromOffset(0, 22) }),
		})
	end
end

---------------------------------------------------------------------
-- All of it
---------------------------------------------------------------------
local function update(dt: number)
	if not active() then
		if on then
			on = false
			hints.Visible = false
			GuiService.SelectedObject = nil
		end
		return
	end
	on = true
	local layer = Layers.top()
	look(layer)
	local list = listFor(if layer then layer.frame else scope)
	local push = stick:GetState() :: Vector2
	if list and push.Magnitude > DEAD and not (layer and layer.stick) then
		scroll(list, Vector2.new(push.X, -push.Y) * SPEED * Stage.scale * dt)
		follow(list)
	end
	hints.Visible = not Stage.small -- a phone has no room for them
	hint(layer, list)
end

local function back()
	local box = UserInputService:GetFocusedTextBox()
	local layer = Layers.top()
	if box then
		box:ReleaseFocus()
	elseif layer then
		layer.back()
	else
		local way = Stage.way()
		if way then
			way()
		elseif Pages.now() ~= "home" then
			Pages.show("home")
		else
			return
		end
	end
	click()
end

local function step(way: number)
	if not Layers.top() then
		Pages.step(way)
		click()
	end
end

local function nextTab()
	local layer = Layers.top()
	local tabs = if layer then layer.tabs else Pages.tabs()
	if tabs then
		local button = tabs.next()
		if button then
			GuiService.SelectedObject = button
		end
		click()
	end
end

local function friends()
	local layer = Layers.top()
	if not layer or layer.friends then
		Social.toggle()
		click()
	end
end

-- The line round what is selected: white, with a dark one inside it for what is white itself. (Only the frame and its
-- strokes are drawn, not what else is in it.)
local function outline(): Frame
	local function line(color: Color3, thickness: number, position: Enum.BorderStrokePosition): UIStroke
		return New "UIStroke" { BorderStrokePosition = position, Color = color, Thickness = thickness, LineJoinMode = Enum.LineJoinMode.Miter }
	end
	return New "Frame" {
		Name = "Selected",
		BackgroundColor3 = Parts.White,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		line(Parts.White, 3, Enum.BorderStrokePosition.Outer),
		line(Parts.Black, 2, Enum.BorderStrokePosition.Inner),
	}
end

function PadMenu.start(_self)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	hints = Kit.holder("Hints", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, EDGE, 1, -3),
		Size = UDim2.new(1, -EDGE * 2, 0, 22),
		Visible = false,
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 22), SortOrder = Enum.SortOrder.LayoutOrder },
	})
	zoom = New "UIScale" {}
	local canvas = Kit.holder("Canvas", { zoom, hints })
	local context = Instance.new("InputContext")
	context.Name = "MenuPad"
	local function action(name: string, key: Enum.KeyCode, pressed: (() -> ())?): InputAction
		local new = Instance.new("InputAction")
		new.Name = name
		new.Type = if pressed then Enum.InputActionType.Bool else Enum.InputActionType.Direction2D
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = new
		new.Parent = context
		if pressed then
			new.Pressed:Connect(function()
				if active() then
					pressed()
				end
			end)
		end
		return new
	end
	action("Back", Enum.KeyCode.ButtonB, back)
	action("PageBefore", Enum.KeyCode.ButtonL1, function()
		step(-1)
	end)
	action("PageAfter", Enum.KeyCode.ButtonR1, function()
		step(1)
	end)
	action("NextTab", Enum.KeyCode.ButtonX, nextTab)
	action("Friends", Enum.KeyCode.ButtonY, friends)
	stick = action("Scroll", Enum.KeyCode.Thumbstick2)
	New "ScreenGui" {
		Name = "PadHints",
		DisplayOrder = 30, -- over everything
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		canvas,
		context,
		Parent = playerGui,
	}
	Stage.arranged(function()
		zoom.Scale = Stage.scale
		canvas.Size = UDim2.fromScale(1 / Stage.scale, 1 / Stage.scale)
	end)
	playerGui.SelectionImageObject = outline()

	-- the lists themselves aren't selected, only what is in them
	local function add(object: Instance)
		if object:IsA("ScrollingFrame") then
			object.Selectable = false
			lists[object] = true
			object.Destroying:Once(function()
				lists[object] = nil
			end)
		end
	end
	playerGui.DescendantAdded:Connect(add)
	for _, object in playerGui:GetDescendants() do
		add(object)
	end
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(gained)
	RunService.PreRender:Connect(update)
end

return PadMenu
