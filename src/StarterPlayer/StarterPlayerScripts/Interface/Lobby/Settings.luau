-- The menu's settings: the same ones as in a match (Interface/Game/Settings), saved by the same SettingsService. On the
-- left what they are about, on the right all of them, one under the other; KEYBINDS and CROSSHAIR have the right side for
-- themselves. Pages shows and hides the page; Settings.title() is what the window says.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings")) :: any
local CrosshairSettings = require(Shared:WaitForChild("CrosshairSettings")) :: any
local GunConfig = require(Shared:WaitForChild("GunConfig")) :: any
local GunSpread = require(Shared:WaitForChild("GunSpread")) :: any
local Keybinds = require(Shared:WaitForChild("Keybinds")) :: any
local MapViews = require(Shared:WaitForChild("MapViews")) :: any
local MinimapSettings = require(Shared:WaitForChild("MinimapSettings")) :: any
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Sensitivity = require(Shared:WaitForChild("Sensitivity")) :: any
local ViewmodelSettings = require(Shared:WaitForChild("ViewmodelSettings")) :: any
local VignetteSettings = require(Shared:WaitForChild("VignetteSettings")) :: any
local Volume = require(Shared:WaitForChild("Volume")) :: any
local interface = script.Parent.Parent
local components = interface:WaitForChild("Components")
local Confirm = require(components:WaitForChild("Confirm")) :: any
local CrosshairEditor = require(interface:WaitForChild("Game"):WaitForChild("CrosshairEditor")) :: any
local CrosshairView = require(components:WaitForChild("Hud"):WaitForChild("CrosshairView")) :: any
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local Pop = require(components:WaitForChild("Pop")) :: any
local menu = components:WaitForChild("Menu")
local KeyList = require(menu:WaitForChild("KeyList")) :: any
local Kit = require(menu:WaitForChild("Kit")) :: any
local Layers = require(menu:WaitForChild("Layers")) :: any
local SettingRow = require(menu:WaitForChild("SettingRow")) :: any
local Stage = require(script.Parent.Stage)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local SAVE_AFTER = 1 -- seconds without a change before they are sent to be saved
-- Low graphics mode turns these switches off and these sliders all the way down, and holds them there until it is off again.
local HIGH_END = { muzzlelight = true, lamplight = true, richcolors = true, farblur = true, volumetricfog = true, globalillum = true }
local QUALITY = { smoke = true, gi = true }

local player = Players.LocalPlayer

local Settings = {
	onTitle = nil :: (() -> ())?, -- called when what title() says changes
}

---------------------------------------------------------------------
-- What there is to set
---------------------------------------------------------------------
-- These two only count in a match, and their modules are only there: here is what they are saved as (Shared/SmokeSettings
-- and GlobalIllumSettings have what they are until then).
local kept = { smoke = 2, gi = 1 }

local function percent(value: number): string
	return `{math.round(value * 100)}%`
end
local function fromPercent(text: string): number?
	local number = tonumber((string.gsub(text, "%%", "")))
	return if number then number / 100 else nil
end
-- With as many decimals as it needs (up to three).
local function exact(value: number): string
	return (string.format("%.3f", value):gsub("0+$", ""):gsub("%.$", ""))
end

type Entry = { [string]: any }

local function slider(name: string, key: string, from: any, field: string, min: number, max: number, show: (number) -> string, parse: ((string) -> number?)?): Entry
	return {
		name = name,
		key = key,
		min = min,
		max = max,
		read = function()
			return from[field]
		end,
		write = function(value)
			from[field] = value
		end,
		show = show,
		parse = parse or tonumber,
	}
end
local function volume(name: string, key: string, group: string): Entry
	return {
		name = name,
		key = key,
		min = 0,
		max = 1,
		read = function()
			return Volume.get(group)
		end,
		write = function(value)
			Volume.set(group, value)
		end,
		show = percent,
		parse = fromPercent,
	}
end
local function switch(name: string, key: string, from: any, field: string, ask: { string }?): Entry
	return {
		name = name,
		key = key,
		switch = true,
		ask = ask,
		read = function()
			return from[field]
		end,
		write = function(on)
			from[field] = on
		end,
	}
end
local function comfort(name: string, key: string, ask: { string }?): Entry
	return switch(name, key, ComfortSettings, key, ask)
end
local function quality(name: string, key: string, words: { string }): Entry
	local entry = slider(name, key, kept, key, 1, #words, function(value)
		return words[math.round(value)]
	end)
	entry.whole = true -- nothing between them
	entry.parse = function(text)
		for index, word in words do
			if string.lower(word) == string.lower(text) then
				return index
			end
		end
		return tonumber(text)
	end
	return entry
end

local hip = slider("Sensitivity", "hip", Sensitivity, "hip", Sensitivity.MinHip, Sensitivity.MaxHip, exact)
local side = ViewmodelSettings.MaxSide
local across = slider("Weapon left / right", "viewside", ViewmodelSettings, "side", ViewmodelSettings.MinSide, side, function(value)
	local much = math.round(value / side * 100)
	return if math.abs(much) < 3 then "0" else tostring(much)
end, function(text)
	local number = tonumber(text)
	return if number then number / 100 * side else nil
end)
across.write = function(value)
	ViewmodelSettings.side = if math.abs(value) < side * 0.03 then 0 else value -- easy to put back in the middle
end

local SECTIONS: { { any } } = {
	{ "SOUND", volume("Master volume", "volume", "Master"), volume("Music", "music", "Music"), volume("Sound effects", "sfx", "SFX"), volume("Ambient", "ambient", "Ambient"), volume("Interface", "ui", "UI"), volume("Voice chat", "voice", "Voice") },
	{
		"LOOKING",
		hip,
		slider("ADS sensitivity", "aim", Sensitivity, "aim", Sensitivity.MinAim, Sensitivity.MaxAim, exact),
		slider("Map sensitivity", "map", Sensitivity, "map", Sensitivity.MinMap, Sensitivity.MaxMap, exact),
	},
	{
		"MINIMAP",
		slider("Map zoom", "mapzoom", MinimapSettings, "zoom", MinimapSettings.MinZoom, MinimapSettings.MaxZoom, function(value)
			return tostring(math.round(value))
		end),
		slider("Map size", "mapsize", MinimapSettings, "size", MinimapSettings.MinSize, MinimapSettings.MaxSize, percent, fromPercent),
		switch("Map follows you", "mapmode", MinimapSettings, "zoomed"),
		switch("Show callouts on the map", "callouts", MinimapSettings, "callouts"),
	},
	{ "GAMEPLAY", across, comfort("Reload by itself when empty", "autoreload"), comfort("Mouse wheel changes weapon", "scrollswap"), comfort("Mute when the game isn't in focus", "mutefocus") },
	{ "HUD", comfort("Fade out the loadout", "fadeloadout"), comfort("Hitmarker", "hitmarker"), comfort("HUD moves with the camera", "hudsway"), comfort("HUD glitch effect", "hudglitch"), comfort("Show FPS and ping", "performance") },
	{ "GRAPHICS", comfort("Enable blood", "blood"), comfort("Low graphics mode", "lowgraphics"), quality("Smoke quality", "smoke", { "LOW", "MEDIUM", "HIGH", "ULTRA" }) },
	{
		"LIGHTING",
		comfort("Muzzle flash lighting", "muzzlelight"),
		comfort("Lamp lighting and shadows", "lamplight"),
		comfort("Rich colors", "richcolors"),
		comfort("Distance blur", "farblur"),
		comfort("Volumetric fog", "volumetricfog", { "Turn on volumetric fog?", "Are you sure you want to turn this on? It can lower your frame rate, and makes it harder to see far away." }),
		comfort("GI (Experimental)", "globalillum", { "Turn on Global Illumination?", "Are you sure you want to turn this on? It's very experimental and can tank performance." }),
		quality("GI quality", "gi", { "LOW", "MEDIUM", "HIGH" }),
	},
	{ "SCREEN EFFECTS", switch("Vignette", "vignette", VignetteSettings, "enabled"), comfort("Headshot kill flash", "headflash") },
}
local NOTES = { LIGHTING = "HIGH-END DEVICES" } -- beside the heading

---------------------------------------------------------------------
-- Saving them
---------------------------------------------------------------------
local networker: any = nil
local loaded = false -- the saved ones have come (or there were none): only then is anything saved
local note = ""
local entries: { Entry } = {}
local waiting: { [string]: number } = {}

local function say(text: string)
	if note ~= text then
		note = text
		if Settings.onTitle then
			Settings.onTitle()
		end
	end
end

-- Sends what `pack` gives, SAVE_AFTER seconds after the last change.
local function send(method: string, pack: () -> any)
	if not loaded or not networker then
		return
	end
	local id = (waiting[method] or 0) + 1
	waiting[method] = id
	say("Saving")
	task.delay(SAVE_AFTER, function()
		if waiting[method] == id then
			networker:fire(method, pack())
			say("Saved")
		end
	end)
end
local function save()
	send("save", function()
		local values = {}
		for _, entry in entries do
			values[entry.key] = entry.read()
		end
		return values
	end)
end
local function saveCrosshair()
	send("saveCrosshair", function()
		return CrosshairSettings.pack(CrosshairSettings.mine)
	end)
end
local function saveKeybinds()
	send("saveKeybinds", Keybinds.pack)
end

local focused = true -- the game's window is the one in front
local function applyMute()
	Volume.mute(ComfortSettings.mutefocus and not focused)
end

local function held(entry: Entry): boolean
	return ComfortSettings.lowgraphics == true and (HIGH_END[entry.key] or QUALITY[entry.key]) == true
end

local function change(entry: Entry, value: any)
	if entry.switch then
		value = value and not held(entry)
		entry.write(value)
		entry.row.show(if value then 1 else 0, if value then "ON" else "OFF")
		if entry.key == "mutefocus" then
			applyMute()
		elseif entry.key == "lowgraphics" then
			for _, other in entries do -- all it holds, down or let go of
				if HIGH_END[other.key] or QUALITY[other.key] then
					if value then
						change(other, if other.switch then false else other.min)
					end
					other.row.hold(value)
				end
			end
		end
	else
		if type(value) ~= "number" or value ~= value then
			value = entry.read()
		end
		value = math.clamp(if entry.whole then math.round(value) else value, entry.min, entry.max)
		entry.write(if held(entry) then entry.min else value)
		value = entry.read()
		entry.row.show((value - entry.min) / (entry.max - entry.min), entry.show(value))
	end
	save()
end

---------------------------------------------------------------------
-- The page
---------------------------------------------------------------------
local page: Frame? = nil
local list: ScrollingFrame
local keys: any, cross: Frame, look: any, lookZoom: UIScale, edit: any
local buttons: { any } = {}
local sections: Frame -- what they are in, on the left
local parts: { any } = {} -- the sections: their heading, their rows, and where they are
local picked = "SOUND"
local shade: TextButton, box: Frame

local function paint()
	for _, button in buttons do
		local on = button.id == picked
		button.label.TextColor3 = if on then Parts.Black else Parts.White
		button.button.BackgroundTransparency = if on then 0 else 1
		button.tip.Visible, button.rule.Visible = on, not on
		button.mark.BackgroundTransparency = if on then 0 else 1
		button.line.Color = if on then Parts.Black else Parts.White
	end
	local own = picked == "KEYBINDS" or picked == "CROSSHAIR"
	list.Visible = not own
	keys.frame.Visible, cross.Visible = picked == "KEYBINDS", picked == "CROSSHAIR"
end

local going = false -- a button is taking the list there, rather than them
local function pick(id: string)
	if picked == "KEYBINDS" and id ~= picked then
		keys.stop()
	end
	picked = id
	paint()
	for _, part in parts do
		if part.id == id then
			going = true
			list.CanvasPosition = Vector2.new(0, part.y * Stage.scale)
			going = false
		end
	end
end

-- For a controller's X (Pages.tabs): the section after this one, and its button, which is then selected.
Settings.sections = {
	next = function(): GuiButton
		local after = 1
		for index, button in buttons do
			if button.id == picked then
				after = index % #buttons + 1
			end
		end
		pick(buttons[after].id)
		return buttons[after].button
	end,
}

-- Asks before something is turned on. `accept` is only called for a yes.
local function ask(words: { string }, accept: () -> ())
	shade.Visible = true
	Confirm.show(box, {
		Title = words[1],
		Text = words[2],
		Yes = "TURN ON",
		Answered = function(yes)
			if yes then
				accept()
			end
			Pop.close(box)
			shade.Visible = false
		end,
	})
end

local function layout()
	local small, inside = Stage.small, Stage.inside
	local wide = if small then 128 else 300
	sections.Size = offset(wide, inside.height)
	local pad = if small then 6 else 14
	local each = (inside.height - pad * 2) / #buttons
	for index, button in buttons do
		button.frame.Position = offset(pad, math.floor(pad + (index - 1) * each))
		button.frame.Size = offset(wide - pad * 2, math.floor(each))
		button.label.TextSize = if small then 11 else 21
		button.label.Position = offset(if small then 22 else 52, 0)
		local side = if small then 6 else 12
		button.mark.Position, button.mark.Size = UDim2.new(0, if small then 11 else 26, 0.5, 0), offset(side, side)
		button.tip.Size = if small then offset(9, 9) else offset(20, 20)
	end
	local panel = list.Parent :: Frame
	local edge = if small then 12 else 28
	local width, height = if small then inside.width - wide - 10 else math.min(inside.width - wide - 28, 1200), inside.height
	panel.Position, panel.Size = offset(wide + (if small then 10 else 28), 0), offset(width, height)
	local room = width - edge * 2
	local top = if small then 8 else 22

	list.Position, list.Size = offset(edge, top), offset(room + edge - 6, height - top * 2)
	local row = if small then 30 else 52
	local y = 0
	for _, part in parts do
		part.y = y
		local words = part.heading:FindFirstChild("Words") :: TextLabel
		words.TextSize = if small then 13 else 20
		part.heading.Position, part.heading.Size = offset(0, y), offset(0, if small then 17 else 28)
		if part.note then
			part.note.TextSize = if small then 9 else 12
			part.note.Position, part.note.Size = offset(0, y), offset(room, if small then 17 else 28)
		end
		y += if small then 24 else 36
		for _, entry in part.entries do
			entry.row.fit(y, room, row, small)
			y += row
		end
		y += if small then 10 else 26
	end
	local last = parts[#parts]
	list.CanvasSize = offset(0, math.max(last.y + height - top * 2, y)) -- so that the last one can be at the top too

	keys.frame.Position = offset(edge, top)
	keys.fit(room, height - top * 2, small)

	cross.Position, cross.Size = offset(edge, top), offset(room, height - top * 2)
	local press = if small then 36 else 46
	edit.frame.Position, edit.frame.Size = if small then UDim2.new(0, 0, 1, -press) else offset(0, 396), if small then UDim2.new(1, 0, 0, press) else offset(260, press)
	edit.label.TextSize = if small then 14 else 16;
	(cross:FindFirstChild("Preview") :: Frame).Size = if small then UDim2.new(1, 0, 1, -press - 8) else UDim2.new(1, 0, 0, 380)
	lookZoom.Scale = 1 / Stage.scale -- as big as it is in a match
	pick(picked)
end

-- The crosshair they have, standing still.
local function drawLook()
	local cfg = GunConfig.Base
	look:update(CrosshairSettings.current(), CrosshairView.aim(GunSpread.parts(cfg, { aim = 0, speed = 0, landed = math.huge, bloom = 0, crouched = false }), 0, 0), false, false)
end

function Settings.build(): Frame
	if page then
		return page
	end
	list = New "ScrollingFrame" { Name = "List", BackgroundTransparency = 1, ScrollBarThickness = 4, ScrollBarImageColor3 = Parts.White, ScrollingDirection = Enum.ScrollingDirection.Y }
	for _, section in SECTIONS do
		local part = { id = section[1], heading = Kit.heading(section[1], 20), entries = {}, y = 0, note = nil :: TextLabel? }
		part.heading.Parent = list
		if NOTES[part.id] then
			part.note = Kit.text(14, { Name = "Note", Text = NOTES[part.id], TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Parent = list })
		end
		for index = 2, #section do
			local entry = section[index]
			if entry.read() == nil then
				continue -- this place's settings don't have it yet
			end
			local row = SettingRow.new(entry.name, entry.switch)
			entry.row = row
			row.frame.Parent = list
			if entry.switch then
				row.onFlip = function()
					local on = not entry.read()
					if on and entry.ask then
						ask(entry.ask, function()
							change(entry, true)
						end)
					else
						change(entry, on)
					end
				end
			else
				if entry.whole then
					row.step = 1 / (entry.max - entry.min)
				end
				row.onSlide = function(along: number)
					change(entry, entry.min + (entry.max - entry.min) * along)
				end
				row.onType = function(text: string)
					change(entry, entry.parse(text)) -- something that isn't a number puts the old one back
				end
			end
			table.insert(entries, entry)
			table.insert(part.entries, entry)
		end
		table.insert(parts, part)
	end
	for _, entry in entries do
		change(entry, entry.read())
	end

	keys = KeyList.new(saveKeybinds)
	look = CrosshairView.new()
	lookZoom = New "UIScale" {}
	edit = Kit.button("EDIT CROSSHAIR", true, 19)
	Button.animate(edit.button)
	cross = Kit.holder("Crosshair", {
		New "Frame" {
			Name = "Preview",
			ClipsDescendants = true,
			-- dark on one side and light on the other, to see how it stands out
			New "UIGradient" {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 44, 52)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(104, 112, 112)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(206, 196, 172)),
				}),
				Rotation = 20,
			},
			Kit.holder("Middle", { Position = scale(0.5, 0.5), Size = offset(0, 0), lookZoom, look.frame }),
		},
		edit.frame,
	})

	sections = New "Frame" { -- steel, as behind the operators and the weapons
		Name = "Sections",
		BackgroundColor3 = Parts.White,
		BackgroundTransparency = 0.12,
		New "UIGradient" { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(58, 63, 73), Color3.fromRGB(16, 18, 22)) },
		New "ImageLabel" { Name = "Picture", Image = MapViews.image("Oilrig"), ImageTransparency = 0.86, ScaleType = Enum.ScaleType.Crop, Size = scale(1, 1) },
		Kit.line(0.7),
		Kit.marks(8),
	}
	local names = {}
	for _, section in SECTIONS do
		table.insert(names, section[1])
	end
	table.insert(names, "KEYBINDS")
	table.insert(names, "CROSSHAIR")
	for _, name in names do
		local label = Kit.text(18, { Name = "Label", Text = name, ZIndex = 2 })
		label.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
		-- a diamond, as PLAY's; and the one picked points at what is on the right
		local line = New "UIStroke" { Color = Parts.White, Thickness = 1.5, LineJoinMode = Enum.LineJoinMode.Miter }
		local mark = New "Frame" { Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Parts.Black, Rotation = 45, ZIndex = 2, line }
		local tip = New "Frame" { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(1, 0.5), Rotation = 45 }
		local rule = New "Frame" { Name = "Rule", AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 0.88, Position = scale(0, 1), Size = UDim2.new(1, 0, 0, 1) }
		local place, button = Kit.pressable(name, { BackgroundColor3 = Parts.White, tip, mark, label, rule })
		place.Parent = sections
		Button.animate(button)
		for way, see in { MouseEnter = 0.88, MouseLeave = 1 } do
			(button :: any)[way]:Connect(function()
				if name ~= picked then
					button.BackgroundTransparency = see
				end
			end)
		end
		button.Activated:Connect(function()
			pick(name)
		end)
		table.insert(buttons, { id = name, frame = place, button = button, label = label, line = line, mark = mark, tip = tip, rule = rule })
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if going or not list.Visible then
			return
		end
		local at, now = list.CanvasPosition.Y / Stage.scale + 20, parts[1].id
		for _, part in parts do
			if part.y <= at then
				now = part.id
			end
		end
		if now ~= picked then
			picked = now
			paint()
		end
	end)

	local zoom = New "UIScale" {}
	local root = Kit.holder("Root", {
		zoom,
		sections,
		Kit.panel({ Name = "Panel", list, keys.frame, cross }),
	})
	local frame = Kit.holder("SettingsPage", { Visible = false, root })
	page = frame
	Stage.arranged(function()
		zoom.Scale = Stage.scale
		root.Size = offset(Stage.inside.width, Stage.inside.height)
		layout()
	end)

	-- the crosshair editor (the one in a match) and the questions, over everything
	shade = New "TextButton" { Name = "Shade", Text = "", AutoButtonColor = false, Modal = true, Selectable = false, BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.4, Size = scale(1, 1), Visible = false }
	box = Confirm.box()
	box.Active = true
	box.BackgroundTransparency = 0.08 -- (there is more to see through it here than in a match)
	local over = New "ScreenGui" {
		Name = "SettingsOver",
		DisplayOrder = 21,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		shade,
		box,
	}
	local function editing(on: boolean)
		shade.Visible = on
		CrosshairEditor:setOpen(on)
		drawLook()
	end
	CrosshairEditor:build(over, saveCrosshair, function()
		editing(false)
	end)
	edit.button.Activated:Connect(function()
		editing(true)
	end)
	-- on a controller, B closes each of these
	local editor = over:FindFirstChild("CrosshairEditor") :: GuiObject
	local dialog = editor:FindFirstChild("Dialog") :: GuiButton
	dialog.Selectable = false;
	(editor:FindFirstChild("Close") :: GuiButton).SelectionOrder = 2
	Layers.add(editor, function()
		editing(false)
	end, "CLOSE")
	Layers.add(dialog, function()
		dialog.Visible = false
	end, "CLOSE")
	Layers.add(box, function()
		Pop.close(box)
		shade.Visible = false
	end, "CANCEL")
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			drawLook()
		else
			keys.stop()
			if shade.Visible then
				Pop.close(box)
				editing(false)
			end
		end
	end)
	drawLook()

	local playerGui = player:WaitForChild("PlayerGui")
	New "ScreenGui" {
		Name = "MenuSettings",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
		frame,
	}
	over.Parent = playerGui
	return frame
end

function Settings.title(): (string, string?)
	return "Settings", note
end

-- Called by SettingsService: what they saved last time (nil for each one they never changed).
function Settings.loaded(_self, values: any)
	if typeof(values) == "table" then
		for _, entry in entries do
			local value = values[entry.key]
			if type(value) == (if entry.switch then "boolean" else "number") then
				change(entry, value)
			end
		end
		if values.keybinds then
			Keybinds.unpack(values.keybinds)
		end
		local saved = CrosshairSettings.unpack(values.crosshair)
		if saved then
			CrosshairSettings.mine = saved
			CrosshairEditor:refresh()
			drawLook()
		end
	end
	loaded = true
end

function Settings.start(self)
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
		applyMute()
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
		applyMute()
	end)
	Settings.build()
	networker = Networker.client.new("SettingsService", self) -- (it waits for SettingsService; Sounds has one of its own)
	networker:fire("ready")
end

return Settings
