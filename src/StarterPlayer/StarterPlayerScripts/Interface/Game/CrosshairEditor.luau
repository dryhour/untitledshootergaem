-- The crosshair editor, opened from the Settings panel: a live preview and the saved profiles on the left, and on the
-- right everything that can be set (Shared/CrosshairSettings) in four tabs. Changes show at once and are saved by
-- Settings. The whole of it is laid out for a WIDTH by HEIGHT panel and scaled to the screen.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrosshairSettings = require(Shared:WaitForChild("CrosshairSettings"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local GunSpread = require(Shared:WaitForChild("GunSpread"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Pop = require(Components:WaitForChild("Pop"))
local Style = require(Components:WaitForChild("Crates"):WaitForChild("Style"))
local CrosshairView = require(Components:WaitForChild("Hud"):WaitForChild("CrosshairView"))

local WIDTH, HEIGHT = 860, 600
local FILL = 0.92 -- of the screen, at most
local SMALL, SMALL_FILL = 0.72, 0.96 -- on a phone: how big it is, and it is as high as the screen lets it be
local LESS = 90 -- and how much lower its preview is, for the profiles under it
local LEFT = 250 -- how wide the column with the preview and the profiles is
local EDGE = 16
local ROW = 38
local TABS = { "GENERAL", "PRIMARY", "AIM DOWN SIGHTS", "SNIPER SCOPE" }
local PRIMARY, AIMING, SCOPE = 2, 3, 4
local SPRAY, REST = 1.4, 0.6 -- seconds the preview fires for, and stops for
local SHOTS = 10 -- a second, meanwhile
local ON = Style.Good

local CrosshairEditor = {}

type Row = {
	frame: GuiObject,
	height: number,
	when: (() -> boolean)?, -- it is there only then
	refresh: (() -> ())?,
}

local panel: Frame
local scale: UIScale
local height = HEIGHT -- of the panel
local less = 0 -- how much lower the preview is now
local previewBox: Frame
local under: { GuiObject } = {} -- what is under the preview
local changed: () -> () -- has it saved
local tab = 1
local tabButtons: { TextButton } = {}
local pages: { { frame: ScrollingFrame, rows: { Row } } } = {}
local list: ScrollingFrame
local preview: any -- a CrosshairView
local previewScale: UIScale
local lens: Frame
local lensDot: Frame
local moving, firing = false, false -- what the preview pretends
local dragging: ((number) -> ())? = nil -- takes the pointer's x
local dialog: { frame: Frame, title: TextLabel, box: TextBox, note: TextLabel, ok: TextButton, done: ((string) -> string?)? }

local function current(): CrosshairSettings.Look
	return CrosshairSettings.current()
end

---------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------
-- Puts the rows of the tab that is open in their places, with what they are set to now.
local function layout()
	for index, page in pages do
		page.frame.Visible = index == tab
		tabButtons[index].BackgroundTransparency = if index == tab then 0.05 else 0.5
		tabButtons[index].BackgroundColor3 = if index == tab then Parts.White else Parts.Black
		tabButtons[index].TextColor3 = if index == tab then Parts.Black else Parts.White
	end
	local page = pages[tab]
	local y = 0
	for _, row in page.rows do
		local shown = not row.when or row.when()
		row.frame.Visible = shown
		if shown then
			row.frame.Position = UDim2.fromOffset(0, y)
			y += row.height
			if row.refresh then
				row.refresh()
			end
		end
	end
	page.frame.CanvasSize = UDim2.fromOffset(0, y)
end

local function edited()
	layout()
	changed()
end

local function addRow(page: number, height: number, name: string?, when: (() -> boolean)?): (Frame, Row)
	local frame = New "Frame" {
		Name = name or "Row",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -14, 0, height),
		if name
			then Style.text(14, {
				Name = "Label",
				Text = name,
				FontFace = Font.new(Parts.Bold.Family, Enum.FontWeight.Medium),
				Size = UDim2.new(0, 330, 1, 0),
			})
			else nil,
	}
	frame.Parent = pages[page].frame
	local row: Row = { frame = frame, height = height, when = when }
	table.insert(pages[page].rows, row)
	return frame, row
end

local function addHeader(page: number, text: string, when: (() -> boolean)?)
	local frame = addRow(page, 40, nil, when)
	Style.text(15, { Text = text, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -8) }).Parent = frame
	New("Frame")({
		BackgroundTransparency = 0.7,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -4),
		Size = UDim2.new(1, 0, 0, 1),
	}).Parent = frame
end

-- A switch. `from` gives the table that has `field`, so it follows the profile. `after` runs with each change.
local function addToggle(page: number, name: string, from: () -> any, field: string, when: (() -> boolean)?, after: ((any) -> ())?)
	local frame, row = addRow(page, ROW, name, when)
	local knob = New "Frame" { Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16) }
	local switch = New "TextButton" {
		Name = "Switch",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(46, 22),
		New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.White, Transparency = 0.6 },
		knob,
	}
	switch.Parent = frame
	row.refresh = function()
		local on = from()[field]
		switch.BackgroundColor3 = if on then ON else Parts.Black
		switch.BackgroundTransparency = if on then 0.1 else 0.5
		knob.Position = UDim2.new(if on then 1 else 0, if on then -12 else 12, 0.5, 0)
	end
	switch.Activated:Connect(function()
		local into = from()
		into[field] = not into[field]
		if after then
			after(into)
		end
		edited()
	end)
end

local function inputBox(spec: { [any]: any }): TextBox
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = 0.5
	spec.FontFace = Parts.Bold
	spec.TextSize = 14
	spec.TextColor3 = Parts.White
	spec.PlaceholderColor3 = Style.Soft
	spec.ClipsDescendants = true
	return New "TextBox" (spec)
end

local function plain(value: number): string
	return (string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", ""))
end

-- A slider with its value beside it, which can be typed in too. `percent` shows it as one. `after` runs with each change.
-- `label`: what it is called now, if that changes.
type SliderSpec = { from: () -> any, field: string, percent: boolean?, when: (() -> boolean)?, after: ((any) -> ())?, label: (() -> string)? }
local STEP = 1 / 20 -- of a slider, for each press of a controller's d-pad
local function addSlider(page: number, name: string, spec: SliderSpec): Frame
	local frame, row = addRow(page, ROW, name, spec.when)
	local limits = CrosshairSettings.Limits[spec.field]
	local low, high = limits[1], limits[2]
	local fill = New "Frame" { Name = "Fill" }
	local knob = New "Frame" {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(14, 14),
		ZIndex = 2,
		New "UIStroke" { Color = Parts.Black, Thickness = 2 },
	}
	local track = New "Frame" {
		Name = "Track",
		BackgroundTransparency = 0.75,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -76, 0.5, 0),
		Size = UDim2.fromOffset(200, 6),
		fill,
		knob,
	}
	track.Parent = frame
	-- taller than the track, so it is easy to grab
	local grab = New "TextButton" {
		Name = "Grab",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 14, 0, 28),
		ZIndex = 3,
	}
	grab.Parent = track
	local box = inputBox {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(56, 24),
		Text = "",
		ClearTextOnFocus = true,
	}
	box.Parent = frame

	row.refresh = function()
		local value = spec.from()[spec.field]
		local along = (value - low) / (high - low)
		fill.Size = UDim2.fromScale(along, 1)
		knob.Position = UDim2.fromScale(along, 0.5)
		if not box:IsFocused() then
			box.Text = if spec.percent then `{math.round(value * 100)}%` else plain(value)
		end
		if spec.label then
			(frame :: any).Label.Text = spec.label()
		end
	end
	local function set(value: number)
		local into = spec.from()
		into[spec.field] = CrosshairSettings.limit(spec.field, math.round(value * 100) / 100)
		if spec.after then
			spec.after(into)
		end
		edited()
	end
	grab.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = function(x)
				local along = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				set(low + (high - low) * along)
			end;
			(dragging :: any)(input.Position.X)
		end
	end)
	grab.NextSelectionLeft, grab.NextSelectionRight = grab, grab
	UserInputService.InputBegan:Connect(function(input)
		local way = if input.KeyCode == Enum.KeyCode.DPadRight then 1 elseif input.KeyCode == Enum.KeyCode.DPadLeft then -1 else 0
		if way ~= 0 and GuiService.SelectedObject == grab then
			local value = spec.from()[spec.field]
			local to = CrosshairSettings.limit(spec.field, value + way * STEP * (high - low))
			set(if to == value then value + way else to) -- (in whole pixels, a small step can come to nothing)
		end
	end)
	box.FocusLost:Connect(function()
		local typed = tonumber((box.Text:gsub("[%%%s]", "")))
		if typed and typed == typed then
			set(if spec.percent then typed / 100 else typed)
		else
			layout() -- puts the old one back
		end
	end)
	return frame
end

-- The colours to pick from, and a box for any other as hex.
local function addColor(page: number, name: string, field: string, when: (() -> boolean)?)
	local frame, row = addRow(page, ROW, name, when)
	local strokes = {}
	local count = #CrosshairSettings.Colors
	for index, color in CrosshairSettings.Colors do
		local stroke = New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.White }
		strokes[index] = stroke
		local swatch = New "TextButton" {
			Name = color.Name,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = CrosshairSettings.color(color.Hex),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -96 - (count - index) * 26, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			stroke,
		}
		swatch.Parent = frame
		swatch.Activated:Connect(function()
			(current() :: any)[field] = color.Hex
			edited()
		end)
	end
	local sample = New "Frame" { Name = "Sample", Size = UDim2.new(0, 6, 1, 0) }
	local box = inputBox {
		Name = "Hex",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(84, 24),
		Text = "",
		PlaceholderText = "#FFFFFF",
		ClearTextOnFocus = false,
		sample,
	}
	box.Parent = frame
	row.refresh = function()
		local hex = (current() :: any)[field]
		for index, stroke in strokes do
			local picked = CrosshairSettings.Colors[index].Hex == hex
			stroke.Thickness = if picked then 3 else 1
			stroke.Transparency = if picked then 0 else 0.7
		end
		sample.BackgroundColor3 = CrosshairSettings.color(hex)
		if not box:IsFocused() then
			box.Text = "#" .. hex
		end
	end
	box.FocusLost:Connect(function()
		local hex = CrosshairSettings.hex(box.Text)
		if hex then
			(current() :: any)[field] = hex
			edited()
		else
			layout()
		end
	end)
end

---------------------------------------------------------------------
-- The tabs
---------------------------------------------------------------------
local function addGeneral()
	local function has(field: string): () -> boolean
		return function()
			return (current() :: any)[field]
		end
	end
	addHeader(1, "CROSSHAIR")
	addColor(1, "Crosshair Color", "Color")
	addToggle(1, "Outlines", current, "Outlines")
	addSlider(1, "Outline Opacity", { from = current, field = "OutlineOpacity", percent = true, when = has("Outlines") })
	addSlider(1, "Outline Thickness", { from = current, field = "OutlineThickness", when = has("Outlines") })
	addToggle(1, "Center Dot", current, "Dot")
	addSlider(1, "Center Dot Opacity", { from = current, field = "DotOpacity", percent = true, when = has("Dot") })
	addSlider(1, "Center Dot Thickness", { from = current, field = "DotThickness", when = has("Dot") })
	addHeader(1, "BEHAVIOR")
	addToggle(1, "Override Firing Error Offset With Crosshair Offset", current, "FiringOffset")
	addToggle(1, "Override All Primary Crosshairs With My Primary", current, "ForAll")
	addToggle(1, "Fade Crosshair With Firing Error", current, "Fade")
	addToggle(1, "Show Spectated Player's Crosshair", function()
		return CrosshairSettings.mine
	end, "Spectated")
	addToggle(1, "Disable Crosshair", current, "Hidden")
end

-- The inner and the outer lines of the primary crosshair ("Primary") or the one for aiming ("Aim"). `when`: they are there
-- only then.
local function addLines(page: number, which: string, when: (() -> boolean)?)
	for ring, kind in { "Inner", "Outer" } do
		local function lines(): any
			return (current() :: any)[which][ring]
		end
		local function shown(field: string?): () -> boolean
			return function()
				local mine = lines()
				return (not when or when()) and mine.Show and (not field or mine[field])
			end
		end
		addHeader(page, `{string.upper(kind)} LINES`, when)
		addToggle(page, `Show {kind} Lines`, lines, "Show", when)
		addSlider(page, "Opacity", { from = lines, field = "Opacity", percent = true, when = shown() })
		local length = addSlider(page, "Length", {
			from = lines,
			field = "Length",
			when = shown(),
			after = function(mine)
				if not mine.Split then
					mine.Vertical = mine.Length
				end
			end,
			label = function()
				return if lines().Split then "Horizontal Length" else "Length"
			end,
		})
		-- the link: whether the vertical ones have a length of their own
		local link = Style.button("", false, {
			Name = "Link",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 148, 0.5, 0),
			Size = UDim2.fromOffset(74, 22),
			TextSize = 11,
			Parent = length,
		})
		local rows = pages[page].rows
		local row = rows[#rows]
		local refresh = row.refresh :: () -> ()
		row.refresh = function()
			refresh()
			link.Text = if lines().Split then "UNLINKED" else "LINKED"
		end
		link.Activated:Connect(function()
			local mine = lines()
			mine.Split = not mine.Split
			if not mine.Split then
				mine.Vertical = mine.Length
			end
			edited()
		end)
		addSlider(page, "Vertical Length", { from = lines, field = "Vertical", when = shown("Split") })
		addSlider(page, "Thickness", { from = lines, field = "Thickness", when = shown() })
		addSlider(page, "Offset", { from = lines, field = "Offset", when = shown() })
		addToggle(page, "Movement Error", lines, "Move", shown())
		addSlider(page, "Movement Error Multiplier", { from = lines, field = "MoveScale", when = shown("Move") })
		addToggle(page, "Firing Error", lines, "Fire", shown())
		addSlider(page, "Firing Error Multiplier", { from = lines, field = "FireScale", when = shown("Fire") })
	end
end

local function addNote(page: number, text: string, when: (() -> boolean)?)
	local frame = addRow(page, 36, nil, when)
	Style.text(12, {
		Text = text,
		TextColor3 = Style.Soft,
		TextWrapped = true,
		FontFace = Font.new(Parts.Bold.Family, Enum.FontWeight.Medium),
		Size = UDim2.fromScale(1, 1),
	}).Parent = frame
end

local function addAiming()
	local function own(): boolean -- it has a crosshair of its own
		local look = current()
		return look.Aims and not look.ForAll
	end
	-- turned on with nothing in it yet, it starts as the primary one
	local function begin(look: CrosshairSettings.Look)
		look.Aims = true
		if not look.ForAll and not CrosshairSettings.drawn(look.Aim) and not look.Dot then
			look.Aim = CrosshairSettings.copyLines(look.Primary)
		end
	end
	addHeader(AIMING, "AIM DOWN SIGHTS")
	addNote(AIMING, "Disable Crosshair is on, so only the gun's own sights show.", function()
		return current().Hidden
	end)
	addNote(AIMING, "Override All Primary Crosshairs is on, so your primary crosshair shows while aiming.", function()
		return current().ForAll
	end)
	addToggle(AIMING, "Show Crosshair While Aiming", current, "Aims", function()
		return not current().ForAll
	end, function(look)
		if look.Aims then
			begin(look)
		else
			look.OverSight = false -- there is nothing to put in its place
		end
	end)
	addToggle(AIMING, "Override Holosight Reticle With My Crosshair", current, "OverSight", nil, function(look)
		if look.OverSight then
			begin(look)
		end
	end)
	addNote(AIMING, "Holosights show only one: your crosshair with this on, their own reticle with it off.")
	addNote(AIMING, "This crosshair has nothing to show. Turn on lines below or the center dot; holosights keep their reticle until then.", function()
		local look = current()
		return (look.ForAll or look.Aims) and not look.Hidden and not CrosshairSettings.aims(look)
	end)
	local frame = addRow(AIMING, 42, nil, own)
	Style.button("COPY PRIMARY CROSSHAIR", false, {
		Name = "CopyPrimary",
		Position = UDim2.fromOffset(1, 4),
		Size = UDim2.new(1, -2, 0, 32),
		Parent = frame,
	}).Activated:Connect(function()
		local look = current()
		look.Aim = CrosshairSettings.copyLines(look.Primary)
		edited()
	end)
	addLines(AIMING, "Aim", own)
end

local function addScope()
	local function dot(): boolean
		return current().ScopeDot
	end
	addHeader(SCOPE, "CENTER DOT")
	addToggle(SCOPE, "Show Center Dot", current, "ScopeDot")
	addColor(SCOPE, "Center Dot Color", "ScopeColor", dot)
	addSlider(SCOPE, "Center Dot Thickness", { from = current, field = "ScopeThickness", when = dot })
	addSlider(SCOPE, "Center Dot Opacity", { from = current, field = "ScopeOpacity", percent = true, when = dot })
end

---------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------
-- Asks for a line of text. `done` gets it, and returns what is wrong with it if it won't do. Without `done` it is only
-- there to be copied.
local function ask(title: string, text: string, button: string, done: ((string) -> string?)?)
	dialog.title.Text = title
	dialog.note.Text = if done then "" else "Click the code, then press Ctrl+A and Ctrl+C to copy it."
	dialog.note.TextColor3 = Style.Soft
	dialog.ok.Text = button
	dialog.done = done
	dialog.box.TextEditable = done ~= nil
	dialog.box.Text = text
	dialog.box.Visible = true
	dialog.frame.Visible = true
	dialog.box:CaptureFocus()
	dialog.box.CursorPosition = #text + 1
	dialog.box.SelectionStart = 1
end

local function answer()
	if dialog.done then
		local wrong = dialog.done(dialog.box.Text)
		if wrong then
			dialog.note.Text = wrong
			dialog.note.TextColor3 = Style.Bad
			return
		end
	end
	dialog.frame.Visible = false
end

local function freeName(name: string): string
	local mine = CrosshairSettings.mine
	local function taken(try: string): boolean
		for _, profile in mine.Profiles do
			if profile.Name == try then
				return true
			end
		end
		return false
	end
	local try, number = name, 1
	while taken(try) do
		number += 1
		local ending = ` {number}`
		local cut = utf8.offset(name, CrosshairSettings.MaxName - #ending + 1)
		try = (if cut then name:sub(1, cut - 1) else name) .. ending
	end
	return try
end

local FULL = `You can keep {CrosshairSettings.MaxProfiles} profiles. Delete one first.`

-- Adds a profile after the others and picks it. Says so when there is no room.
local function addProfile(name: string, look: CrosshairSettings.Look): string?
	local mine = CrosshairSettings.mine
	if #mine.Profiles >= CrosshairSettings.MaxProfiles then
		return FULL
	end
	table.insert(mine.Profiles, { Name = freeName(name), Look = look })
	mine.Selected = #mine.Profiles
	CrosshairEditor:refresh()
	changed()
	list.CanvasPosition = Vector2.new(0, #mine.Profiles * 30)
	return nil
end

-- For the buttons that don't ask for anything: what went wrong, in the same box.
local function tell(wrong: string?)
	if wrong then
		ask("PROFILES", "", "OK", nil)
		dialog.note.Text = wrong
		dialog.note.TextColor3 = Style.Bad
		dialog.box:ReleaseFocus()
		dialog.box.Visible = false
	end
end

local function showProfiles()
	for _, child in list:GetChildren() do
		child:Destroy()
	end
	local mine = CrosshairSettings.mine
	for index, profile in mine.Profiles do
		local picked = index == mine.Selected
		local button = New "TextButton" {
			Name = "Profile",
			AutoButtonColor = false,
			BackgroundColor3 = if picked then Parts.White else Parts.Black,
			BackgroundTransparency = if picked then 0.1 else 0.6,
			Position = UDim2.fromOffset(0, (index - 1) * 30),
			Size = UDim2.new(1, -8, 0, 27),
			Text = profile.Name,
			TextColor3 = if picked then Parts.Black else Parts.White,
			TextSize = 13,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			FontFace = Parts.Bold,
			New "UIPadding" { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 6) },
		}
		button.Parent = list
		button.Activated:Connect(function()
			if mine.Selected ~= index then
				mine.Selected = index
				CrosshairEditor:refresh()
				changed()
			end
		end)
	end
	list.CanvasSize = UDim2.fromOffset(0, #mine.Profiles * 30)
end

local function addProfiles(column: Frame)
	local title = Style.text(15, { Text = "PROFILES", Position = UDim2.fromOffset(0, 246), Size = UDim2.new(1, 0, 0, 20) })
	title.Parent = column
	table.insert(under, title)
	list = New "ScrollingFrame" {
		Name = "Profiles",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 272),
		Size = UDim2.new(1, 0, 1, -272 - 108),
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}
	list.Parent = column
	table.insert(under, list)

	local sure = false -- Delete was clicked once
	local deleteButton: TextButton
	local function unsure()
		sure = false
		deleteButton.Text = "DELETE"
	end
	local function selected(): CrosshairSettings.Profile
		local mine = CrosshairSettings.mine
		return mine.Profiles[mine.Selected]
	end
	local actions = {
		{ "NEW", function()
			tell(addProfile("Crosshair", CrosshairSettings.default()))
		end },
		{ "DUPLICATE", function()
			local profile = selected()
			tell(addProfile(profile.Name, CrosshairSettings.copy(profile.Look)))
		end },
		{ "RENAME", function()
			local profile = selected()
			ask("RENAME PROFILE", profile.Name, "RENAME", function(text)
				if not text:find("%S") then
					return "Type a name for it."
				end
				profile.Name = CrosshairSettings.cleanName(text)
				showProfiles()
				changed()
				return nil
			end)
		end },
		{ "DELETE", function()
			local mine = CrosshairSettings.mine
			if #mine.Profiles <= 1 then
				tell("This is your only profile, so it can't be deleted.")
			elseif not sure then
				sure = true
				deleteButton.Text = "SURE?"
				task.delay(3, unsure)
			else
				unsure()
				table.remove(mine.Profiles, mine.Selected)
				mine.Selected = math.min(mine.Selected, #mine.Profiles)
				CrosshairEditor:refresh()
				changed()
			end
		end },
		{ "IMPORT", function()
			ask("IMPORT PROFILE CODE", "", "IMPORT", function(text)
				local look = CrosshairSettings.decode(text)
				if not look then
					return "That isn't a crosshair code. They look like 0;P;c;5;0l;4"
				end
				return addProfile("Imported", look)
			end)
		end },
		{ "EXPORT", function()
			ask("EXPORT PROFILE CODE", CrosshairSettings.encode(selected().Look), "DONE", nil)
		end },
	}
	for index, action in actions :: { any } do
		local across, down = (index - 1) % 2, (index - 1) // 2
		local button = Style.button(action[1], false, {
			Name = action[1],
			Position = UDim2.new(across * 0.5, across * 4 + 1, 1, -98 + down * 34),
			Size = UDim2.new(0.5, -6, 0, 28),
			TextSize = 12,
			Parent = column,
		})
		if action[1] == "DELETE" then
			deleteButton = button
		end
		button.Activated:Connect(action[2])
	end
end

---------------------------------------------------------------------
-- The preview
---------------------------------------------------------------------
local function addPreview(column: Frame)
	local box = New "Frame" {
		Name = "Preview",
		ClipsDescendants = true,
		Size = UDim2.new(1, 0, 0, 200),
		-- dark on one side and light on the other, to see how it stands out
		New "UIGradient" {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 44, 52)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(104, 112, 112)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(206, 196, 172)),
			}),
			Rotation = 20,
		},
	}
	box.Parent = column
	previewBox = box
	-- the crosshair keeps its true size however the panel is scaled
	previewScale = New "UIScale" {}
	local holder = New "Frame" {
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		ZIndex = 3,
		previewScale,
	}
	holder.Parent = box
	preview = CrosshairView.new()
	preview.frame.Parent = holder
	lensDot = New "Frame" { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5) }
	lensDot.Parent = holder

	local function hair(size: UDim2): Frame
		return New "Frame" {
			BackgroundColor3 = Parts.Black,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,
		}
	end
	lens = New "Frame" {
		Name = "Lens",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(180, 180),
		New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
		New "UIStroke" { Color = Parts.Black, Thickness = 200 },
		hair(UDim2.new(1, 0, 0, 1)),
		hair(UDim2.new(0, 1, 1, 0)),
	}
	lens.Parent = box

	for index, name in { "MOVING", "FIRING" } do
		local button = Style.button(name, false, {
			Name = name,
			Position = UDim2.new((index - 1) * 0.5, (index - 1) * 4 + 1, 0, 208),
			Size = UDim2.new(0.5, -6, 0, 28),
			TextSize = 12,
			Parent = column,
		})
		table.insert(under, button)
		button.Activated:Connect(function()
			local on
			if index == 1 then
				moving = not moving
				on = moving
			else
				firing = not firing
				on = firing
			end
			button.BackgroundColor3 = if on then ON else Parts.Black
			button.TextColor3 = if on then Parts.Black else Parts.White
			button.BackgroundTransparency = if on then 0.1 else 0.5
		end)
	end
end

-- Every frame while it is open.
local function step()
	local gui = panel.Parent :: ScreenGui
	local room = gui.AbsoluteSize
	local small = Parts.compact()
	if small then
		scale.Scale = math.max(math.min(room.X * SMALL_FILL / WIDTH, SMALL), 0.3)
		height = room.Y * SMALL_FILL / scale.Scale
	else
		scale.Scale = math.max(math.min(room.X * FILL / WIDTH, room.Y * FILL / HEIGHT, math.max(1.6, Parts.pixels())), 0.3)
		height = HEIGHT
	end
	local shorter = if small then LESS else 0
	if shorter ~= less then
		local by = shorter - less
		less = shorter
		previewBox.Size -= UDim2.fromOffset(0, by)
		lens.Size -= UDim2.fromOffset(by, by)
		for _, part in under do
			part.Position -= UDim2.fromOffset(0, by)
		end
		list.Size += UDim2.fromOffset(0, by)
	end
	previewScale.Scale = 1 / scale.Scale

	local look = current()
	local scoped = tab == SCOPE
	lens.Visible = scoped
	lensDot.Visible = scoped and look.ScopeDot
	lensDot.Size = UDim2.fromOffset(look.ScopeThickness, look.ScopeThickness)
	lensDot.BackgroundColor3 = CrosshairSettings.color(look.ScopeColor)
	lensDot.BackgroundTransparency = 1 - look.ScopeOpacity
	local time = os.clock() % (SPRAY + REST)
	local aiming = if tab == AIMING then 1 else 0
	local cfg = GunConfig.Base
	preview:update(
		look,
		CrosshairView.aim(
			GunSpread.parts(cfg, {
				aim = aiming,
				speed = if not moving then 0 elseif aiming == 1 then cfg.AimWalkSpeed else MovementConfig.RunSpeed,
				landed = math.huge,
				bloom = if firing and time < SPRAY then math.ceil(time * SHOTS) else 0,
				crouched = false,
			}),
			aiming,
			0
		),
		false,
		scoped
	)
end

local function addDialog()
	local title = Style.text(16, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 22) })
	local note = Style.text(12, { Position = UDim2.fromOffset(16, 88), Size = UDim2.new(1, -32, 0, 18) })
	local box = inputBox {
		Name = "Text",
		Position = UDim2.fromOffset(16, 44),
		Size = UDim2.new(1, -32, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		New "UIPadding" { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) },
	}
	local window = Style.panel {
		Name = "Window",
		BackgroundTransparency = 0.05,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 160),
		title,
		box,
		note,
	}
	local ok = Style.button("OK", true, { Name = "Ok", Position = UDim2.new(1, -126, 1, -44), Size = UDim2.fromOffset(110, 30), Parent = window })
	local cancel = Style.button("CLOSE", false, { Name = "Cancel", Position = UDim2.new(1, -246, 1, -44), Size = UDim2.fromOffset(110, 30), Parent = window })
	local frame = New "TextButton" { -- a button, so what is under it can't be clicked
		Name = "Dialog",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 20,
		Visible = false,
		window,
	}
	frame.Parent = panel
	dialog = { frame = frame, title = title, box = box, note = note, ok = ok, done = nil }
	ok.Activated:Connect(answer)
	cancel.Activated:Connect(function()
		frame.Visible = false
	end)
	box.FocusLost:Connect(function(enter)
		if enter and dialog.done then
			answer()
		end
	end)
end

---------------------------------------------------------------------
-- Opening it
---------------------------------------------------------------------
-- Called by Settings. `save` is called after each change, and `close` when it is closed from here.
function CrosshairEditor.build(_self, gui: ScreenGui, save: () -> (), close: () -> ())
	changed = save
	scale = New "UIScale" {}
	panel = Style.panel {
		Name = "CrosshairEditor",
		BackgroundTransparency = 0.1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Visible = false,
		Active = true,
		scale,
		Style.text(20, { Text = "CROSSHAIR", Position = UDim2.fromOffset(EDGE, 12), Size = UDim2.fromOffset(300, 28) }),
	}
	Style.button("CLOSE", false, {
		Name = "Close",
		Position = UDim2.new(1, -EDGE - 90, 0, 12),
		Size = UDim2.fromOffset(90, 28),
		TextSize = 12,
		Parent = panel,
	}).Activated:Connect(close)

	local column = New "Frame" {
		Name = "Left",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(EDGE, 54),
		Size = UDim2.new(0, LEFT, 1, -54 - EDGE + 6),
	}
	column.Parent = panel
	local right = New "Frame" {
		Name = "Right",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(EDGE * 2 + LEFT, 54),
		Size = UDim2.new(1, -EDGE * 3 - LEFT, 1, -54 - EDGE),
	}
	right.Parent = panel
	for index, name in TABS do
		local button = Style.button(name, false, {
			Name = name,
			Position = UDim2.new((index - 1) / #TABS, 1, 0, 0),
			Size = UDim2.new(1 / #TABS, -6, 0, 30),
			TextSize = 12,
			Parent = right,
		})
		tabButtons[index] = button
		button.Activated:Connect(function()
			tab = index
			layout()
		end)
		local page = New "ScrollingFrame" {
			Name = name .. " page",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 38),
			Size = UDim2.new(1, 0, 1, -38),
			ScrollBarThickness = 5,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Visible = false,
		}
		page.Parent = right
		pages[index] = { frame = page, rows = {} }
	end
	addPreview(column)
	addProfiles(column)
	addGeneral()
	addLines(PRIMARY, "Primary")
	addAiming()
	addScope()
	addDialog()
	panel.Parent = gui
	CrosshairEditor:refresh()

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			dragging(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = nil
		end
	end)
end

-- Shows what CrosshairSettings.mine has now.
function CrosshairEditor.refresh(_self)
	showProfiles()
	layout()
end

local stepping: RBXScriptConnection? = nil
function CrosshairEditor.setOpen(_self, open: boolean)
	dragging = nil
	if open then
		CrosshairEditor:refresh()
		step()
		stepping = stepping or RunService.RenderStepped:Connect(step)
		Pop.open(panel, UDim2.fromOffset(WIDTH, height))
	else
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		dialog.frame.Visible = false
		Pop.close(panel)
	end
end

return CrosshairEditor
