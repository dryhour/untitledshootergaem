-- The locker's first page: one agent, and what they carry: SIDEARM, PRIMARY and PRIMARY 2, and the knife under them, each with
-- the skin that is on it. The arrows go to the next agent; pressing their picture opens all of them to pick from.
--   SkinList.new(mine, actions) -> { frame, fit(width, height, small), draw(), show(on) }
--   `mine` is what Crates knows of their skins: { counts (by id), slots (ids by Skins.slot), on (by Skins.slot, for the agent
--   that is shown), agent (their id) }. actions: open(slot) opens a gun's skins, agent(id) shows another agent, none() says that a
--   gun has no skins; `layer` is what the list of agents opens over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local ItemTile = require(script.Parent.ItemTile)
local menu = script.Parent.Parent:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit"))
local Layers = require(menu:WaitForChild("Layers"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Pop = require(script.Parent.Parent.Pop)
local Rarities = require(Shared:WaitForChild("Rarities")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any
local Weapons = require(script.Parent.Weapons)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local SkinList = {}

local SLOTS = { "SIDEARM", "PRIMARY", "PRIMARY 2", "KNIFE" } -- the guns as Agents has them, then the knife
local KNIFE = 4
local MOVE = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local COLUMNS = 5 -- in the list of agents

-- An agent's picture with their name under it, as a button.
local function face(name: string)
	local picture = New "ImageLabel" { Name = "Face", ScaleType = Enum.ScaleType.Crop, AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Size = scale(1.12, 1.12), ZIndex = 2 } -- (the icons have an edge, which is cut off)
	local wash = Kit.wash(Parts.White, 0.55)
	local called = Kit.text(24, { Name = "AgentName", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
	called.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	local role = Kit.text(13, { Name = "Role", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
	local bar = New "Frame" { Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), ZIndex = 5 }
	local edge, rim = Kit.rim(1.5)
	local place, button = Kit.pressable(name, { BackgroundColor3 = Parts.White, ClipsDescendants = true, Kit.black(), wash, picture, Kit.rise(0.55, 0.96), called, role, bar, edge })
	Button.animate(button)
	return {
		frame = place,
		button = button,
		set = function(id: string)
			local agent = Agents.All[id]
			picture.Image = agent.Icon
			called.Text, role.Text = string.upper(agent.Name), string.upper(agent.Role)
			role.TextColor3 = agent.Color:Lerp(Parts.White, 0.35)
			bar.BackgroundColor3, wash.BackgroundColor3 = agent.Color, agent.Color
		end,
		pick = function(on: boolean)
			rim.Color, rim.Transparency, rim.Thickness = if on then Parts.White else Parts.Line, if on then 0 else Kit.Faint, if on then 3 else 1.5
		end,
		fit = function(size: Vector2, small: boolean, big: number)
			place.Size = offset(size.X, size.Y)
			local foot, less = if small then 4 else 10, if small then 9 else 13
			role.TextSize, role.Position, role.Size = less, UDim2.new(0, 0, 1, -foot - less - 4), UDim2.new(1, 0, 0, less + 3)
			called.TextSize, called.Position, called.Size = big, UDim2.new(0, 0, 1, -foot - less - 6 - big), UDim2.new(1, 0, 0, big + 2)
			bar.Size = UDim2.new(1, 0, 0, if small then 2 else 4)
		end,
	}
end

function SkinList.new(mine: any, actions: any)
	local frame = Kit.holder("Locker", { Visible = false })
	local compact = false
	local shown = false
	local shownAgent = ""
	local places: { UDim2 } = {} -- of the four boxes
	local self = { frame = frame }

	-- the agent
	local function arrow(name: string, turned: number): (Frame, TextButton)
		local place, button = Kit.pressable(name, {
			BackgroundColor3 = Parts.White,
			Kit.black(),
			Kit.line(0.7),
			Kit.text(44, { Name = "Arrow", Text = "‹", Rotation = turned, TextXAlignment = Enum.TextXAlignment.Center }),
		})
		place.Parent = frame
		Button.animate(button)
		return place, button
	end
	local up, before = arrow("Before", 90)
	local down, after = arrow("After", -90)
	local agent = face("Agent")
	agent.frame.Parent = frame
	Kit.halo().Parent = agent.button
	local function step(way: number)
		local at = table.find(Agents.Order, mine.agent) or 1
		actions.agent(Agents.Order[(at - 1 + way) % #Agents.Order + 1])
	end
	before.Activated:Connect(function()
		step(-1)
	end)
	after.Activated:Connect(function()
		step(1)
	end)

	-- all of them, to pick from
	local all: { [string]: any } = {}
	local cover, box, inner, title
	local full = UDim2.new()
	local function close()
		cover.Visible, box.Visible = false, false
	end
	local function choose()
		if not cover then
			title = Kit.rule("PICK AN OPERATOR", 22)
			inner = Kit.card({ Name = "Inner", AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), title })
			box = Kit.holder("Box", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Visible = false, inner })
			cover = New "TextButton" {
				Name = "PickAgent",
				Text = "",
				AutoButtonColor = false,
				Selectable = false,
				Size = scale(1, 1),
				BackgroundColor3 = Parts.Black,
				BackgroundTransparency = 0.35,
				ZIndex = 10,
				box,
				Parent = actions.layer,
			}
			cover.Activated:Connect(close)
			for _, id in Agents.Order do
				local each = face(id)
				each.set(id)
				each.frame.Parent = inner
				each.button.Activated:Connect(function()
					close()
					actions.agent(id)
				end)
				all[id] = each
			end
			Layers.add(cover, close, "CLOSE").first = function()
				return all[mine.agent].button
			end
		end
		local pad, gap = if compact then 12 else 30, if compact then 8 else 16
		local top = if compact then 34 else 78
		local size = if compact then Vector2.new(104, 118) else Vector2.new(196, 226)
		for index, id in Agents.Order do
			local each = all[id]
			each.fit(size, compact, if compact then 12 else 20)
			each.pick(id == mine.agent)
			-- (the last row in the middle)
			local row = (index - 1) // COLUMNS
			local count = math.min(#Agents.Order - row * COLUMNS, COLUMNS)
			local from = (COLUMNS - count) * (size.X + gap) / 2
			each.frame.Position = offset(pad + from + ((index - 1) % COLUMNS) * (size.X + gap), top + row * (size.Y + gap))
		end
		local rows = math.ceil(#Agents.Order / COLUMNS)
		local wide, high = pad * 2 + COLUMNS * size.X + (COLUMNS - 1) * gap, top + rows * size.Y + (rows - 1) * gap + pad
		title.Position, title.Size = offset(pad, if compact then 8 else 24), offset(wide - pad * 2, if compact then 20 else 34);
		(title:FindFirstChild("Words") :: TextLabel).TextSize = if compact then 14 else 24
		inner.Size = offset(wide, high)
		full = offset(wide + 60, high + 60) -- (with room for the light round it)
		cover.Visible = true
		Pop.open(box, full)
	end
	agent.button.Activated:Connect(choose)

	-- what they carry
	type Slot = { tile: any, slot: string?, model: string, plain: any }
	local slots: { Slot } = {}
	for index, words in SLOTS do
		local tile = ItemTile.new({ name = words, title = "", slot = words, halo = true })
		tile.title.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
		tile.frame.Parent = frame
		slots[index] = { tile = tile, slot = nil, model = "", plain = nil }
		tile.button.Activated:Connect(function()
			local slot = slots[index].slot
			if slot then
				actions.open(slot)
			else
				actions.none()
			end
		end)
	end

	function self.fit(width: number, height: number, small: boolean)
		compact = small
		frame.Size = offset(width, height)
		local gap = if small then 10 else 24
		local high = if small then height else math.min(height, 760)
		local top = math.floor((height - high) / 2)
		local left = if small then 96 else 250
		local press = if small then 34 else 62
		local tall = if small then math.min(high - (press + gap) * 2, 150) else 320
		local y = top + math.floor((high - tall - (press + gap) * 2) / 2)
		up.Position, up.Size = offset(0, y), offset(left, press)
		agent.frame.Position = offset(0, y + press + gap)
		agent.fit(Vector2.new(left, tall), small, if small then 14 else 28)
		down.Position, down.Size = offset(0, y + press + gap + tall + gap), offset(left, press)
		for _, button in { before, after } do
			(button:FindFirstChild("Arrow") :: TextLabel).TextSize = if small then 28 else 48
		end

		local x = left + (if small then 18 else 60)
		local each = math.floor((width - x - gap * 2) / 3)
		local first = math.floor((high - gap) * 0.47)
		local foot, words = if small then 34 else 70, if small then 11 else 22
		for index = 1, 3 do
			places[index] = offset(x + (index - 1) * (each + gap), top)
			slots[index].tile.fit(each, first, foot, words)
		end
		local wide = math.floor(each * 1.65)
		places[KNIFE] = offset(x + math.floor((width - x - wide) / 2), top + first + gap)
		slots[KNIFE].tile.fit(wide, high - first - gap, foot, words)
		for index, place in places do
			slots[index].tile.frame.Position = place
		end
	end

	function self.draw()
		local id = mine.agent
		local now = Agents.All[id]
		agent.set(id)
		for index, each in slots do
			local gun = now.Guns[index]
			local model = if index == KNIFE then Weapons.PlainKnife else gun.Gun
			local weapon = gun and Skins.ByModel[model]
			local slot = if index == KNIFE then Skins.KNIFE_SLOT elseif weapon then tostring(weapon) else nil
			if model ~= each.model then
				each.model, each.plain = model, { Model = model }
			end
			each.slot = slot
			local on = slot and mine.on[slot]
			local skin = on and Skins.All[on]
			local tile = each.tile
			if not shown then
				tile.set(nil)
			elseif slot then
				tile.set(if on then Weapons.reward(on) else each.plain)
			else
				tile.gun(model)
			end
			local color = if skin then Rarities[skin.Rarity].Color else nil
			tile.tone(color)
			tile.title.Text = string.upper(if index == KNIFE then (if skin then skin.Weapon.Name else "Default knife") else Weapons.short(gun.Gun))
			tile.line.Text = if skin then string.upper(skin.Wrap.Name) elseif not slot then "NO SKINS FOR THIS GUN YET" else "NO SKIN ON"
			tile.line.TextColor3 = color or Kit.Soft
			local have = 0
			for _, skinId in slot and mine.slots[slot] or {} do
				have += mine.counts[skinId]
			end
			tile.badge(if have > 0 then (if have == 1 then "1 SKIN" else `{have} SKINS`) else nil)
		end
		-- another agent's things come in one after the other
		if shown and shownAgent ~= id then
			local at, was = table.find(Agents.Order, id) or 1, table.find(Agents.Order, shownAgent)
			local way = if not was then 1 elseif (at - was) % #Agents.Order <= #Agents.Order / 2 then 1 else -1
			shownAgent = id
			for index, place in places do
				local tile = slots[index].tile
				tile.frame.Position = place + offset(0, way * (18 + index * 14))
				TweenService:Create(tile.frame, MOVE, { Position = place }):Play()
			end
		end
	end

	-- The weapons are only there while it can be seen: WeaponView counts on that.
	function self.show(on: boolean)
		shown, frame.Visible = on, on
		if cover and not on then
			close()
		end
		self.draw()
	end
	return self
end

return SkinList
