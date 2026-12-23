-- Every key that can be changed (the keybind editor in Settings), what it is by default and what it is now. Whatever
-- makes an InputBinding for one names it here instead of a KeyCode (Keybinds.binding), and it follows from then on.
-- Controllers' buttons (Keybinds.Pad) and WASD (Roblox's own) stay as they are. SettingsService saves what was changed.
-- What an id is bound to can also be pressed from an on-screen button (Keybinds.press, Interface/Game/TouchControls).
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Where: "play", or "cam" while looking through the Dropcam, or "both". Two may share a key if they are never both on.
type Entry = { Id: string, Name: string, Key: Enum.KeyCode, Where: string }
type Group = { Title: string, Keys: { Entry } }

local Key = Enum.KeyCode
local function entry(id: string, name: string, key: Enum.KeyCode, where: string?): Entry
	return { Id = id, Name = name, Key = key, Where = where or "play" }
end

local Keybinds = {}

Keybinds.Groups = {
	{
		Title = "MOVEMENT",
		Keys = {
			entry("Jump", "Jump", Key.Space),
			entry("Walk", "Walk", Key.LeftShift),
			entry("Crouch", "Crouch", Key.LeftControl),
			entry("Crouch2", "Crouch (second key)", Key.C),
		},
	},
	{
		Title = "COMBAT",
		Keys = {
			entry("Fire", "Fire / use ability", Key.MouseLeftButton),
			entry("Aim", "Aim / lob / cancel ability", Key.MouseRightButton),
			entry("Reload", "Reload", Key.R),
			entry("Inspect", "Inspect weapon", Key.T),
			entry("PickUp", "Pick up", Key.F),
			entry("Drop", "Drop weapon", Key.G),
			entry("Use", "Plant / defuse (hold)", Key.Four),
		},
	},
	{
		Title = "ABILITIES",
		Keys = {
			entry("AbilityQ", "Ability", Key.Q, "both"),
			entry("AbilityE", "Signature ability", Key.E, "both"),
			entry("CamDrop", "Dropcam: drop it", Key.F, "cam"),
			entry("CamDetonate", "Dropcam: detonate it", Key.G, "cam"),
		},
	},
	{
		Title = "LOADOUT",
		Keys = {
			entry("Slot1", "Slot 1", Key.One),
			entry("Slot2", "Slot 2", Key.Two),
			entry("Slot3", "Slot 3", Key.Three),
			entry("Slot4", "Slot 4 (gadget)", Key.Four),
			entry("Slot5", "Slot 5", Key.Five),
			entry("Slot6", "Slot 6", Key.Six),
			entry("Slot7", "Slot 7", Key.Seven),
		},
	},
	{
		Title = "INTERFACE",
		Keys = {
			entry("Shop", "Shop", Key.B, "both"),
			entry("Map", "Map", Key.M, "both"),
			entry("Leaderboard", "Leaderboard (hold)", Key.Tab, "both"),
			entry("Ping", "Ping", Key.Z, "both"),
			entry("FreeMouse", "Free the mouse", Key.V, "both"),
			entry("CloseReport", "Close the combat report", Key.X),
		},
	},
} :: { Group }

-- And on a controller. Holding d-pad down drops the weapon, holding View shows the leaderboard.
Keybinds.Pad = {
	Jump = Key.ButtonA,
	Walk = Key.ButtonL3,
	Crouch = Key.ButtonB,
	Fire = Key.ButtonR2,
	Aim = Key.ButtonL2,
	Reload = Key.ButtonX,
	Swap = Key.ButtonY,
	Inspect = Key.DPadLeft,
	PickUp = Key.ButtonR3,
	Drop = Key.DPadDown,
	Use = Key.DPadUp,
	Gadget = Key.DPadUp,
	AbilityQ = Key.ButtonL1,
	AbilityE = Key.ButtonR1,
	CamDrop = Key.ButtonX,
	CamDetonate = Key.ButtonB,
	Shop = Key.DPadDown,
	Map = Key.ButtonSelect,
	Leaderboard = Key.ButtonSelect,
	Ping = Key.DPadRight,
	CloseReport = Key.ButtonB,
} :: { [string]: Enum.KeyCode }

-- What the on-screen buttons say.
local TOUCH: { [string]: string } = {
	Fire = "FIRE",
	Aim = "AIM",
	Jump = "JUMP",
	Crouch = "CROUCH",
	Reload = "RELOAD",
	Swap = "SWAP",
	PickUp = "GRAB",
	Drop = "DROP",
	Use = "USE",
	CamDrop = "DROP",
	CamDetonate = "BLOW",
	Shop = "SHOP",
	Map = "MAP",
	Leaderboard = "SCORES",
	Ping = "PING",
	SpectateNext = "NEXT",
	SpectatePrevious = "BACK",
}

local entries: { [string]: Entry } = {}
local now: { [string]: Enum.KeyCode } = {}
for _, group in Keybinds.Groups do
	for _, item in group.Keys do
		entries[item.Id] = item
		now[item.Id] = item.Key
	end
end

-- Roblox's own, or typing's
local RESERVED = {
	[Key.Unknown] = true,
	[Key.W] = true,
	[Key.A] = true,
	[Key.S] = true,
	[Key.D] = true,
	[Key.Up] = true,
	[Key.Down] = true,
	[Key.Left] = true,
	[Key.Right] = true,
	[Key.Escape] = true,
	[Key.Slash] = true,
	[Key.Return] = true,
	[Key.Print] = true,
	[Key.LeftMeta] = true,
	[Key.RightMeta] = true,
	[Key.F9] = true,
	[Key.F11] = true,
	[Key.F12] = true,
}
local MOUSE: { [Enum.KeyCode]: Enum.UserInputType } = {
	[Key.MouseLeftButton] = Enum.UserInputType.MouseButton1,
	[Key.MouseRightButton] = Enum.UserInputType.MouseButton2,
	[Key.MouseMiddleButton] = Enum.UserInputType.MouseButton3,
}

-- Whether something may be put on this key.
function Keybinds.allowed(key: Enum.KeyCode): boolean
	return not RESERVED[key] and (key.Value < 1000 or MOUSE[key] ~= nil) -- (from 1000 on: controllers)
end

-- The key an input is, a mouse button's too; nil for anything else.
function Keybinds.keyOf(input: InputObject): Enum.KeyCode?
	if input.UserInputType == Enum.UserInputType.Keyboard then
		return input.KeyCode
	end
	for key, kind in MOUSE do
		if input.UserInputType == kind then
			return key
		end
	end
	return nil
end

function Keybinds.get(id: string): Enum.KeyCode
	return now[id]
end

-- What they are playing with now: "Keys", "Pad" (a controller) or "Touch".
function Keybinds.device(): string
	if not RunService:IsClient() then
		return "Keys"
	end
	local input = UserInputService.PreferredInput
	return if input == Enum.PreferredInput.Touch then "Touch" elseif input == Enum.PreferredInput.Gamepad then "Pad" else "Keys"
end

local touched: { [string]: { InputBinding } } = {} -- the on-screen buttons that are down, and what each has pressed

-- Whether its key is down (or its mouse button, its button on a controller, or the one on the screen).
function Keybinds.held(id: string): boolean
	if touched[id] then
		return true
	end
	local pad = Keybinds.Pad[id]
	if pad then
		for _, gamepad in UserInputService:GetConnectedGamepads() do
			if UserInputService:IsGamepadButtonDown(gamepad, pad) then
				return true
			end
		end
	end
	local kind = MOUSE[now[id]]
	if kind then
		return UserInputService:IsMouseButtonPressed(kind)
	end
	return UserInputService:IsKeyDown(now[id])
end

---------------------------------------------------------------------
-- What they are called on screen
---------------------------------------------------------------------
local SHORT: { [Enum.KeyCode]: string } = {
	[Key.MouseLeftButton] = "LMB",
	[Key.MouseRightButton] = "RMB",
	[Key.MouseMiddleButton] = "MMB",
	[Key.One] = "1",
	[Key.Two] = "2",
	[Key.Three] = "3",
	[Key.Four] = "4",
	[Key.Five] = "5",
	[Key.Six] = "6",
	[Key.Seven] = "7",
	[Key.Eight] = "8",
	[Key.Nine] = "9",
	[Key.Zero] = "0",
	[Key.LeftShift] = "L SHIFT",
	[Key.RightShift] = "R SHIFT",
	[Key.LeftControl] = "L CTRL",
	[Key.RightControl] = "R CTRL",
	[Key.LeftAlt] = "L ALT",
	[Key.RightAlt] = "R ALT",
	[Key.CapsLock] = "CAPS",
	[Key.Minus] = "-",
	[Key.Equals] = "=",
	[Key.LeftBracket] = "[",
	[Key.RightBracket] = "]",
	[Key.Semicolon] = ";",
	[Key.Quote] = "'",
	[Key.Comma] = ",",
	[Key.Period] = ".",
	[Key.BackSlash] = "\\",
	[Key.Backquote] = "`",
}

function Keybinds.nameOf(key: Enum.KeyCode): string
	return SHORT[key] or string.upper(key.Name)
end

-- A controller's: "A" or "CROSS", "RT" or "R2", by whose it is.
local PADS: { [Enum.KeyCode]: string } = {
	[Key.ButtonL1] = "LB",
	[Key.ButtonR1] = "RB",
	[Key.ButtonL2] = "LT",
	[Key.ButtonR2] = "RT",
	[Key.ButtonL3] = "L STICK",
	[Key.ButtonR3] = "R STICK",
	[Key.ButtonSelect] = "VIEW",
	[Key.DPadUp] = "D-PAD UP",
	[Key.DPadDown] = "D-PAD DOWN",
	[Key.DPadLeft] = "D-PAD LEFT",
	[Key.DPadRight] = "D-PAD RIGHT",
}
local function padName(key: Enum.KeyCode): string
	local own = UserInputService:GetStringForKeyCode(key)
	local xbox = UserInputService:GetStringForKeyCode(Key.ButtonA) == "ButtonA"
	if PADS[key] and (xbox or own == "" or own == key.Name and key.Name:sub(1, 4) == "DPad") then
		return PADS[key]
	end
	return string.upper((string.gsub(if own ~= "" then own else key.Name, "^Button", "")))
end

function Keybinds.touchLabel(id: string): string
	return TOUCH[id] or "TAP"
end

-- What to press for it on what they are playing with.
function Keybinds.label(id: string): string
	local device = Keybinds.device()
	if device == "Touch" then
		return Keybinds.touchLabel(id)
	elseif device == "Pad" then
		local pad = Keybinds.Pad[if string.match(id, "^Slot[4-7]$") then "Gadget" elseif string.match(id, "^Slot") then "Swap" else id]
		if pad then
			return padName(pad)
		end
	end
	return Keybinds.nameOf(now[id])
end

-- The words the hints are written with, and "@" with an id for any other.
local WORDS: { [string]: string } = { LMB = "Fire", RMB = "Aim", SPACE = "Jump", Q = "AbilityQ", E = "AbilityE" }
for slot = 1, 7 do
	WORDS[tostring(slot)] = `Slot{slot}`
end
-- and for what isn't a key: { on a controller, on a touch screen }
local OTHERS: { [string]: { string } } = { WASD = { "L STICK", "STICK" }, MOUSE = { "R STICK", "DRAG" } }
function Keybinds.hint(word: string): string
	local other = OTHERS[word]
	if other then
		local device = Keybinds.device()
		return if device == "Pad" then other[1] elseif device == "Touch" then other[2] else word
	end
	local id = string.match(word, "^@(.+)$") or WORDS[word]
	if id then
		return Keybinds.label(id)
	end
	local after = string.match(word, "^HOLD (.+)$")
	return if after then `HOLD {Keybinds.hint(after)}` else word
end

---------------------------------------------------------------------
-- What they are bound to
---------------------------------------------------------------------
local bindings: { [string]: { InputBinding } } = {}
local listeners: { () -> () } = {}

local actions: { [string]: { InputAction } } = {} -- what an on-screen button for each would press

-- `action` is what an on-screen button for `id` presses, with any others of that id.
function Keybinds.register(id: string, action: InputAction)
	actions[id] = actions[id] or {}
	if not table.find(actions[id], action) then
		table.insert(actions[id], action)
	end
end

-- Those of an id that would hear it: in contexts that are on, and none under one that keeps it to itself (Sink).
local function hearing(id: string): { InputAction }
	local on, highest = {}, -math.huge
	for _, action in actions[id] or {} do
		local context = action:FindFirstAncestorOfClass("InputContext")
		if context and context.Enabled and action.Enabled and action:IsDescendantOf(game) then
			table.insert(on, { action = action, priority = context.Priority })
			if context.Sink then
				highest = math.max(highest, context.Priority)
			end
		end
	end
	local heard = {}
	for _, item in on do
		if item.priority >= highest then
			table.insert(heard, item.action)
		end
	end
	return heard
end

-- Presses it from the screen, until Keybinds.release.
function Keybinds.press(id: string)
	if touched[id] then
		return
	end
	local pressed: { InputBinding } = {}
	touched[id] = pressed
	for _, action in hearing(id) do
		local binding = action:FindFirstChild("OnScreen") :: InputBinding?
		if not binding then
			local new = Instance.new("InputBinding")
			new.Name = "OnScreen"
			new.Type = Enum.InputBindingType.Scriptable
			new.Parent = action
			binding = new
		end
		table.insert(pressed, binding :: InputBinding);
		(binding :: InputBinding):Fire(true)
	end
end

function Keybinds.release(id: string)
	local pressed = touched[id]
	touched[id] = nil
	for _, binding in pressed or {} do
		if binding.Parent then
			binding:Fire(false)
		end
	end
end

-- Whether everything the on-screen button pressed is still held: not when a context of it was switched off since.
function Keybinds.pressing(id: string): boolean
	for _, binding in touched[id] or {} do
		local action = binding.Parent :: InputAction?
		if not action or not action:GetState() then
			return false
		end
	end
	return touched[id] ~= nil
end

-- Whether it does anything now, other than how we walk (MovementService's own context, which is always on).
function Keybinds.live(id: string): boolean
	for _, action in hearing(id) do
		local context = action:FindFirstAncestorOfClass("InputContext") :: InputContext
		if context.Name ~= "MovementContext" then
			return true
		end
	end
	return false
end

-- Whether what is in the context called `name` would hear it now.
function Keybinds.reaches(id: string, name: string): boolean
	for _, action in hearing(id) do
		if (action:FindFirstAncestorOfClass("InputContext") :: InputContext).Name == name then
			return true
		end
	end
	return false
end

-- Has this binding be on `id`'s key from now on.
function Keybinds.track(id: string, binding: InputBinding)
	assert(entries[id], `no such key: {id}`)
	bindings[id] = bindings[id] or {}
	table.insert(bindings[id], binding)
	binding.KeyCode = now[id]
end

-- A binding of `action`: for one of ours (its id), or for a key that is always the same.
function Keybinds.binding(key: string | Enum.KeyCode, action: Instance): InputBinding
	local binding = Instance.new("InputBinding")
	if type(key) == "string" then
		Keybinds.register(key, action :: InputAction)
		binding.Name = key
		Keybinds.track(key, binding)
	else
		binding.Name = key.Name
		binding.KeyCode = key
	end
	binding.Parent = action
	return binding
end

-- Calls `listener` whenever any of them changes, or they take up a controller, the keyboard or the screen.
function Keybinds.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

if RunService:IsClient() then
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		for _, listener in listeners do
			task.spawn(listener)
		end
	end)
end

local function apply(wanted: { [string]: Enum.KeyCode })
	for id, key in wanted do
		now[id] = key
		for _, binding in bindings[id] or {} do
			if binding.KeyCode ~= key then
				binding.KeyCode = key
			end
		end
	end
	for _, listener in listeners do
		task.spawn(listener)
	end
end

-- Whether two of them can't be on one key. Planting and defusing may share a slot's: the slot gives way to it.
local function clash(a: Entry, b: Entry): boolean
	if a == b or (a.Where == "play" and b.Where == "cam") or (a.Where == "cam" and b.Where == "play") then
		return false
	end
	local function shares(use: Entry, slot: Entry): boolean
		return use.Id == "Use" and string.match(slot.Id, "^Slot") ~= nil
	end
	return not (shares(a, b) or shares(b, a))
end

local function clashIn(keys: { [string]: Enum.KeyCode }): (Entry?, Entry?)
	for idA, a in entries do
		for idB, b in entries do
			if idA < idB and keys[idA] == keys[idB] and clash(a, b) then
				return a, b
			end
		end
	end
	return nil, nil
end

-- Puts `id` on `key`. What was on that key gets the one `id` had. Returns whether it could, and what to say about it.
function Keybinds.set(id: string, key: Enum.KeyCode): (boolean, string?)
	local mine = entries[id]
	if not Keybinds.allowed(key) then
		return false, `{Keybinds.nameOf(key)} CAN'T BE USED`
	end
	local before = now[id]
	if before == key then
		return true, nil
	end
	local wanted = table.clone(now)
	wanted[id] = key
	local swapped = {}
	for other, item in entries do
		if now[other] == key and clash(mine, item) then
			wanted[other] = before
			table.insert(swapped, string.upper(item.Name))
		end
	end
	if clashIn(wanted) then
		return false, `{Keybinds.nameOf(key)} IS TAKEN BY {table.concat(swapped, ", ")}`
	end
	apply(wanted)
	return true, if #swapped > 0 then `SWAPPED: {table.concat(swapped, ", ")} IS NOW {Keybinds.nameOf(before)}` else nil
end

function Keybinds.reset()
	local wanted = {}
	for id, item in entries do
		wanted[id] = item.Key
	end
	apply(wanted)
end

-- The ones that aren't as they come, by the name of their key: what is saved.
function Keybinds.pack(): { [string]: string }
	local changed = {}
	for id, key in now do
		if key ~= entries[id].Key then
			changed[id] = key.Name
		end
	end
	return changed
end

-- What is right in something that says it was packed (the server, before saving it).
function Keybinds.clean(packed: any): { [string]: string }
	local good = {}
	for id in entries do
		local name = if type(packed) == "table" then packed[id] else nil
		local key = if type(name) == "string" then Key:FromName(name) else nil
		if key and Keybinds.allowed(key :: Enum.KeyCode) then
			good[id] = name
		end
	end
	return good
end

-- Back to what was saved. One that fits badly with the rest (the keys themselves have changed since) is left out whole.
function Keybinds.unpack(packed: any)
	local wanted: { [string]: Enum.KeyCode } = {}
	for id, item in entries do
		wanted[id] = item.Key
	end
	for id, name in Keybinds.clean(packed) do
		wanted[id] = Key:FromName(name) :: Enum.KeyCode
	end
	if not clashIn(wanted) then
		apply(wanted)
	end
end

return Keybinds
