-- Crosshair profiles: what can be set about a crosshair (the editor, Interface/Game/CrosshairEditor), and the one-line
-- codes they are saved, shared and shown to spectators as. CrosshairView draws them; SettingsService saves them.
-- The codes are written the way Valorant writes its own, so a code copied from there can be imported:
--   0;P;c;5;h;0;0l;4;0o;2;0a;1;0f;0;1b;0
-- "P" starts the primary crosshair, "A" the one for aiming down sights and "S" the sniper scope. Then come pairs of a key
-- and its value; whatever isn't there has its usual value (USUAL_...), which are Valorant's.
local CrosshairSettings = {
	MaxProfiles = 15,
	MaxName = 24, -- letters in a profile's name
	MaxCode = 700, -- and in a code
}

export type Lines = {
	Show: boolean,
	Opacity: number,
	Length: number, -- of the ones to the sides, in pixels; and of all four unless Split
	Vertical: number, -- of the ones above and below, with Split
	Split: boolean,
	Thickness: number,
	Offset: number, -- from the middle of the screen
	Move: boolean, -- they open up with what moving does to your accuracy
	MoveScale: number,
	Fire: boolean, -- and with what firing does
	FireScale: number,
}
export type Look = {
	Color: string, -- hex, six digits
	Outlines: boolean,
	OutlineOpacity: number,
	OutlineThickness: number,
	Dot: boolean,
	DotOpacity: number,
	DotThickness: number,
	FiringOffset: boolean, -- firing opens the lines from their own offset, not from where the bullets go at rest
	ForAll: boolean, -- the primary one for every gun, shotguns too, and while aiming down sights
	Fade: boolean, -- the top line goes as firing makes you less accurate
	Hidden: boolean, -- no crosshair at all
	Aims: boolean, -- there is a crosshair while aiming down sights (Aim, with the dot), not only the gun's sights
	OverSight: boolean, -- and it takes the place of a holosight's reticle; otherwise the reticle takes its place
	Primary: { Lines }, -- the inner ones, then the outer ones
	Aim: { Lines }, -- the same, aiming down sights
	ScopeDot: boolean,
	ScopeColor: string,
	ScopeThickness: number,
	ScopeOpacity: number,
}
export type Profile = { Name: string, Look: Look }
export type Saved = {
	Selected: number,
	Spectated: boolean, -- while spectating, their crosshair instead of ours
	Profiles: { Profile },
}

-- The colours to pick from; a code gives the first eight by number, from 0, and any other as hex.
CrosshairSettings.Colors = {
	{ Name = "White", Hex = "FFFFFF" },
	{ Name = "Green", Hex = "00FF00" },
	{ Name = "Yellow green", Hex = "7FFF00" },
	{ Name = "Green yellow", Hex = "DFFF00" },
	{ Name = "Yellow", Hex = "FFFF00" },
	{ Name = "Cyan", Hex = "00FFFF" },
	{ Name = "Pink", Hex = "FF00FF" },
	{ Name = "Red", Hex = "FF0000" },
	{ Name = "Blue", Hex = "5A8CFF" },
}
local NUMBERED = 8
local CUSTOM = 8 -- the number that says it is in hex

-- What each can be set to.
CrosshairSettings.Limits = {
	Opacity = { 0, 1 },
	OutlineOpacity = { 0, 1 },
	OutlineThickness = { 1, 6 },
	DotOpacity = { 0, 1 },
	DotThickness = { 1, 12 },
	Length = { 0, 30 },
	Vertical = { 0, 30 },
	Thickness = { 0, 10 },
	Offset = { 0, 40 },
	MoveScale = { 0, 3 },
	FireScale = { 0, 3 },
	ScopeThickness = { 1, 12 },
	ScopeOpacity = { 0, 1 },
}
-- The ones in whole pixels.
local WHOLE = { OutlineThickness = true, DotThickness = true, Length = true, Vertical = true, Thickness = true, Offset = true, ScopeThickness = true }

-- How each is written in a code: key and field.
local LOOK_KEYS = {
	{ "h", "Outlines" },
	{ "o", "OutlineOpacity" },
	{ "t", "OutlineThickness" },
	{ "d", "Dot" },
	{ "a", "DotOpacity" },
	{ "z", "DotThickness" },
	{ "m", "FiringOffset" },
	{ "f", "Fade" },
}
local LINE_KEYS = { -- after 0 for the inner ones, 1 for the outer ones
	{ "b", "Show" },
	{ "a", "Opacity" },
	{ "l", "Length" }, -- (and v, Vertical: putLines)
	{ "g", "Split" },
	{ "t", "Thickness" },
	{ "o", "Offset" },
	{ "m", "Move" },
	{ "s", "MoveScale" },
	{ "f", "Fire" },
	{ "e", "FireScale" },
}
local SCOPE_KEYS = {
	{ "d", "ScopeDot" },
	{ "s", "ScopeThickness" },
	{ "o", "ScopeOpacity" },
}
local START_KEYS = { -- before the first section
	{ "c", "ForAll" },
	{ "x", "Hidden" }, -- ours; Valorant has no such thing in its codes
	{ "w", "OverSight" }, -- ours too (and y, Aims: encode)
}

local USUAL: { [string]: any } = {
	Color = "FFFFFF",
	Outlines = true,
	OutlineOpacity = 0.5,
	OutlineThickness = 1,
	Dot = false,
	DotOpacity = 1,
	DotThickness = 2,
	FiringOffset = false,
	ForAll = false,
	Fade = true,
	Hidden = false,
	Aims = false,
	OverSight = false,
	ScopeDot = true,
	ScopeColor = "FF0000",
	ScopeThickness = 1,
	ScopeOpacity = 0.75,
}
local USUAL_LINES: { Lines } = {
	{ Show = true, Opacity = 0.8, Length = 6, Vertical = 6, Split = false, Thickness = 2, Offset = 3, Move = false, MoveScale = 1, Fire = true, FireScale = 1 },
	{ Show = true, Opacity = 0.35, Length = 2, Vertical = 2, Split = false, Thickness = 2, Offset = 10, Move = true, MoveScale = 1, Fire = true, FireScale = 1 },
}

local function copyLines(from: { Lines }): { Lines }
	return { table.clone(from[1]), table.clone(from[2]) }
end
CrosshairSettings.copyLines = copyLines

-- Aiming goes by the gun's own sights unless a crosshair is made for it (Valorant's codes needn't have one).
local function noLines(): { Lines }
	local lines = copyLines(USUAL_LINES)
	lines[1].Show, lines[2].Show = false, false
	return lines
end

local function usual(): Look
	local look: any = table.clone(USUAL)
	look.Primary = copyLines(USUAL_LINES)
	look.Aim = noLines()
	return look
end

function CrosshairSettings.copy(look: Look): Look
	local new: any = table.clone(look)
	new.Primary, new.Aim = copyLines(look.Primary), copyLines(look.Aim)
	return new
end

-- What everyone starts with.
function CrosshairSettings.default(): Look
	local look = usual()
	look.Fade = false
	look.DotThickness = 3
	look.ScopeColor, look.ScopeThickness, look.ScopeOpacity = "FF5046", 3, 1
	local inner = look.Primary[1]
	inner.Opacity, inner.Length, inner.Vertical, inner.Offset, inner.Move = 1, 8, 8, 9, true
	look.Primary[2].Show = false
	return look
end

-- "#0ff" or "00FFFF" (or with the opacity after it, which is left off) as six digits; nil if it isn't a colour.
function CrosshairSettings.hex(text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	local digits = string.upper(text):gsub("[#%s]", "")
	if string.find(digits, "[^%dA-F]") then
		return nil
	elseif #digits == 3 then
		return (digits:gsub(".", "%0%0"))
	end
	return if #digits == 6 or #digits == 8 then string.sub(digits, 1, 6) else nil
end

function CrosshairSettings.color(hex: string): Color3
	return Color3.fromHex(hex)
end

-- A value that can be set for `field`, from any number.
function CrosshairSettings.limit(field: string, value: number): number
	local range = CrosshairSettings.Limits[field]
	value = math.clamp(value, range[1], range[2])
	return if WHOLE[field] then math.round(value) else math.round(value * 1000) / 1000
end

---------------------------------------------------------------------
-- Codes
---------------------------------------------------------------------
local function written(value: any): string
	if type(value) == "boolean" then
		return if value then "1" else "0"
	end
	return (string.format("%.3f", value):gsub("0+$", ""):gsub("%.$", ""))
end

-- Adds what isn't as usual.
local function put(out: { string }, keys: { { string } }, prefix: string, from: any, normal: any)
	for _, key in keys do
		local value = from[key[2]]
		if value ~= normal[key[2]] then
			table.insert(out, prefix .. key[1])
			table.insert(out, written(value))
		end
	end
end

local function putColor(out: { string }, key: string, customKey: string, hex: string, normal: string)
	if hex == normal then
		return
	end
	local number = CUSTOM
	for index = 1, NUMBERED do
		if CrosshairSettings.Colors[index].Hex == hex then
			number = index - 1
		end
	end
	table.insert(out, key)
	table.insert(out, tostring(number))
	if number == CUSTOM then
		table.insert(out, customKey)
		table.insert(out, hex .. "FF")
		table.insert(out, "b") -- that there is one
		table.insert(out, "1")
	end
end

local function putLines(out: { string }, lines: { Lines }, normal: { Lines })
	for index = 1, 2 do
		local prefix, mine = tostring(index - 1), lines[index]
		put(out, LINE_KEYS, prefix, mine, normal[index])
		if mine.Vertical ~= mine.Length then -- left out, it is the same as the length
			table.insert(out, prefix .. "v")
			table.insert(out, written(mine.Vertical))
		end
	end
end

function CrosshairSettings.encode(look: Look): string
	local out = { "0" }
	put(out, START_KEYS, "", look, USUAL)
	if look.Aims ~= (look.Aim[1].Show or look.Aim[2].Show) then -- left out, it goes by whether it has lines
		table.insert(out, "y")
		table.insert(out, written(look.Aims))
	end
	local primary: { string } = {}
	putColor(primary, "c", "u", look.Color, USUAL.Color)
	put(primary, LOOK_KEYS, "", look, USUAL)
	putLines(primary, look.Primary, USUAL_LINES)
	local aim: { string } = {}
	putLines(aim, look.Aim, noLines())
	if #aim > 0 then
		-- the lines of a section are there unless it says not
		aim = {}
		putLines(aim, look.Aim, USUAL_LINES)
	end
	local scope: { string } = {}
	putColor(scope, "c", "t", look.ScopeColor, USUAL.ScopeColor)
	put(scope, SCOPE_KEYS, "", look, USUAL)
	local aims = look.Aim[1].Show or look.Aim[2].Show or #aim > 0
	if aims then
		table.insert(out, "p") -- aiming has its own
		table.insert(out, "0")
	end
	for _, section in { { "P", primary, true }, { "A", aim, aims }, { "S", scope, #scope > 0 } } :: { any } do
		if section[3] then
			table.insert(out, section[1])
			table.move(section[2], 1, #section[2], #out + 1, out)
		end
	end
	return table.concat(out, ";")
end

local function readValue(into: any, field: string, text: string)
	if type(into[field]) == "boolean" then
		if text == "0" or text == "1" then
			into[field] = text == "1"
		end
		return
	end
	local number = tonumber(text)
	if number and number == number then
		into[field] = CrosshairSettings.limit(field, number)
	end
end

local function fieldOf(keys: { { string } }, key: string): string?
	for _, entry in keys do
		if entry[1] == key then
			return entry[2]
		end
	end
	return nil
end

local SECTIONS = { P = true, A = true, S = true }

-- The crosshair a code is for, or nil when it isn't one. Keys it doesn't know are passed over.
function CrosshairSettings.decode(code: any): Look?
	if type(code) ~= "string" or #code > CrosshairSettings.MaxCode then
		return nil
	end
	local words = string.split((code:gsub("%s", "")), ";")
	if words[1] ~= "0" then
		return nil
	end
	local look = usual()
	local any: any = look
	local on: { [string]: boolean } = {} -- the section it is in
	local lengths: { [any]: boolean } = {} -- whose up and down length was given
	local aims: boolean? = nil
	local index = 2
	while index <= #words do
		local key = words[index]
		if SECTIONS[key] then
			on = { [key] = true }
			if key == "A" then
				look.Aim = copyLines(USUAL_LINES)
			end
			index += 1
			continue
		end
		local value = words[index + 1]
		if not value then
			break
		end
		index += 2
		if not next(on) then
			local field = fieldOf(START_KEYS, key)
			if key == "y" then
				aims = value == "1"
			elseif field then
				readValue(any, field, value)
			end
		elseif #key == 2 and not on.S then
			local lines = (if on.P then look.Primary else look.Aim)[if key:sub(1, 1) == "0" then 1 else 2]
			local field = if key:sub(2) == "v" then "Vertical" else fieldOf(LINE_KEYS, key:sub(2))
			if field then
				readValue(lines, field, value)
				lengths[lines] = lengths[lines] or field == "Vertical"
			end
		elseif not on.A then -- (aiming has the primary one's colour, outlines and dot)
			local field = fieldOf(if on.P then LOOK_KEYS else SCOPE_KEYS, key)
			local colorField = if on.P then "Color" else "ScopeColor"
			if key == "c" then
				local number = tonumber(value)
				local preset = if number and number % 1 == 0 and number >= 0 and number < NUMBERED then CrosshairSettings.Colors[number + 1] else nil
				if preset then
					any[colorField] = preset.Hex
				end
			elseif key == (if on.P then "u" else "t") then
				any[colorField] = CrosshairSettings.hex(value) or any[colorField]
			elseif field then
				readValue(any, field, value)
			end
		end
	end
	if not next(on) then
		return nil
	end
	for _, lines in { look.Primary[1], look.Primary[2], look.Aim[1], look.Aim[2] } do
		if not lengths[lines] then
			lines.Vertical = lines.Length
		end
	end
	look.Aims = if aims ~= nil then aims else look.Aim[1].Show or look.Aim[2].Show
	return look
end

---------------------------------------------------------------------
-- Aiming down sights
---------------------------------------------------------------------
local function drawn(lines: { Lines }): boolean
	for _, mine in lines do
		if mine.Show and mine.Opacity > 0 and mine.Thickness > 0 and (mine.Length > 0 or mine.Vertical > 0) then
			return true
		end
	end
	return false
end
CrosshairSettings.drawn = drawn

-- Whether there is anything of it to see while aiming.
function CrosshairSettings.aims(look: Look): boolean
	if look.Hidden or not (look.ForAll or look.Aims) then
		return false
	end
	return (look.Dot and look.DotOpacity > 0) or drawn(if look.ForAll then look.Primary else look.Aim)
end

-- With a holosight there is only ever one of the two: the crosshair, or the sight's reticle. This says whether it is the
-- crosshair, all the time. (Not when it has nothing to show: there would be nothing to aim with.)
function CrosshairSettings.overSight(look: Look): boolean
	return look.OverSight and CrosshairSettings.aims(look)
end
-- Otherwise the crosshair is gone this far into aiming, and only from there on is the reticle seen.
CrosshairSettings.SightAt = 0.5

---------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------
local function cleanName(name: any): string
	local text = if type(name) == "string" and utf8.len(name) then name:gsub("%c", "") else ""
	text = text:match("^%s*(.-)%s*$") or ""
	local cut = if (utf8.len(text) or 0) > CrosshairSettings.MaxName then utf8.offset(text, CrosshairSettings.MaxName + 1) else nil
	text = if cut then text:sub(1, cut - 1) else text
	return if text == "" then "Crosshair" else text
end
CrosshairSettings.cleanName = cleanName

-- As it is saved and sent: { selected, spectated, profiles = { { name, code } } }.
function CrosshairSettings.pack(saved: Saved): any
	local profiles = {}
	for _, profile in saved.Profiles do
		table.insert(profiles, { name = profile.Name, code = CrosshairSettings.encode(profile.Look) })
	end
	return { selected = saved.Selected, spectated = saved.Spectated, profiles = profiles }
end

-- The other way, from anything at all: what can't be made out is left off. Nil when there is no crosshair in it.
function CrosshairSettings.unpack(data: any): Saved?
	if type(data) ~= "table" or type(data.profiles) ~= "table" then
		return nil
	end
	local profiles: { Profile } = {}
	for index = 1, CrosshairSettings.MaxProfiles do
		local entry = data.profiles[index]
		local look = if type(entry) == "table" then CrosshairSettings.decode(entry.code) else nil
		if look then
			table.insert(profiles, { Name = cleanName(entry.name), Look = look })
		end
	end
	if #profiles == 0 then
		return nil
	end
	local selected = data.selected
	return {
		Selected = if type(selected) == "number" and selected % 1 == 0 then math.clamp(selected, 1, #profiles) else 1,
		Spectated = data.spectated ~= false,
		Profiles = profiles,
	}
end

function CrosshairSettings.fresh(look: Look?): Saved
	return { Selected = 1, Spectated = true, Profiles = { { Name = "Default", Look = look or CrosshairSettings.default() } } }
end

-- What someone had set before there were profiles (numbers called xlength, xthick...), as one; nil if they had nothing.
local OLD_COLORS = { "FFFFFF", "50FF6E", "00E6FF", "5A8CFF", "FFE13C", "FF6EC8", "FF4646" }
function CrosshairSettings.fromOld(old: { [string]: any }): Saved?
	if not (old.xlength or old.xthick or old.xgap or old.xalpha or old.xdot or old.xcolor) then
		return nil
	end
	local function number(key: string, usually: number): number
		local value = old[key]
		return if type(value) == "number" and value == value then value else usually
	end
	local look = CrosshairSettings.default()
	local inner = look.Primary[1]
	local limit = CrosshairSettings.limit
	inner.Length = limit("Length", number("xlength", 8))
	inner.Vertical = inner.Length
	inner.Thickness = limit("Thickness", number("xthick", 2))
	inner.Offset = limit("Offset", inner.Offset + number("xgap", 0))
	inner.Opacity = limit("Opacity", number("xalpha", 1))
	look.DotOpacity = inner.Opacity
	look.Dot = number("xdot", 0) >= 0.5
	look.DotThickness = limit("DotThickness", inner.Thickness + 1)
	look.Color = OLD_COLORS[math.round(number("xcolor", 1))] or OLD_COLORS[1]
	return CrosshairSettings.fresh(look)
end

---------------------------------------------------------------------
-- Ours (client only)
---------------------------------------------------------------------
CrosshairSettings.mine = CrosshairSettings.fresh()

-- The one in use.
function CrosshairSettings.current(): Look
	local mine = CrosshairSettings.mine
	return mine.Profiles[mine.Selected].Look
end

-- The crosshair of someone's "Crosshair" attribute (SettingsService), or the one everyone starts with.
CrosshairSettings.Attribute = "Crosshair"
local lastCode: string?, lastLook = nil, CrosshairSettings.default()
function CrosshairSettings.of(code: any): Look
	if code ~= lastCode then
		lastCode, lastLook = code, CrosshairSettings.decode(code) or CrosshairSettings.default()
	end
	return lastLook
end

return CrosshairSettings
