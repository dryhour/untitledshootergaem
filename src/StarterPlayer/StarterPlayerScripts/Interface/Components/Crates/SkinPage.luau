-- One gun's skins (or the knives): all they have on the left, and the one picked on the right, to turn round, put on, look
-- at up close or sell.
--   SkinPage.new(mine, actions, filters) -> { frame, fit(width, height, small), draw(), show(slot or nil) }
--   `mine` and `filters` are SkinList's. actions: toggle(id) puts a skin on or takes it off, inspect(reward) opens
--   InspectPanel, sell(id), cases().
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local ItemTile = require(script.Parent.ItemTile)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Rarities = require(Shared:WaitForChild("Rarities")) :: any
local SkinPacks = require(Shared:WaitForChild("SkinPacks")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any
local Turning = require(script.Parent.Turning)
local WeaponView = require(script.Parent.WeaponView)
local Weapons = require(script.Parent.Weapons)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local SkinPage = {}

local COLUMNS, SMALL_COLUMNS = 4, 3
local GLOW = "rbxassetid://6673021984"
local LEFT = 0.5 -- of the width, for the list

function SkinPage.new(mine: any, actions: any, filters: any)
	local slot: string? = nil
	local picked: number? = nil

	-- the list
	local grid = New "UIGridLayout" { SortOrder = Enum.SortOrder.LayoutOrder }
	local list = New "ScrollingFrame" {
		Name = "Skins",
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		grid,
	}
	local message = Kit.text(17, { Name = "Message", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true })
	local none = ItemTile.new({ name = "NoSkin", foot = false })
	local noneWords = Kit.text(17, { Name = "Words", Parent = none.button })

	-- the one picked
	local title = Kit.text(50, { Name = "Title", TextTruncate = Enum.TextTruncate.AtEnd })
	local rarity = Kit.text(19, { Name = "Rarity" })
	local glow = New "ImageLabel" { Name = "Glow", Image = GLOW, ImageTransparency = 0.45, ZIndex = 0 } -- behind the gun, in its rarity's colour
	local view = WeaponView.new(2.1, { Size = scale(1, 1) })
	local surface: TextButton = New "TextButton" { -- a button, so that dragging on a phone doesn't move anything else
		Name = "Surface",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		view.frame,
	}
	local putBack = Turning.on(surface, view, 1)
	local hint = Kit.text(14, { Name = "Hint", Text = "DRAG TO ROTATE  ·  SCROLL TO ZOOM", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center })
	local facts: { { frame: Frame, name: TextLabel, value: TextLabel } } = {}
	local panel = Kit.panel({ Name = "Facts" })
	for i, name in { "CONDITION", "COMES FROM", "YOU HAVE", "PACK", "USED BY" } do
		local small = Kit.text(14, { Name = "Name", Text = name, TextColor3 = Kit.Soft })
		local value = Kit.text(21, { Name = "Value", TextTruncate = Enum.TextTruncate.AtEnd })
		facts[i] = { name = small, value = value, frame = Kit.holder(name, { Parent = panel, small, value }) }
	end
	local face = New "ImageLabel" { Name = "Face", BackgroundTransparency = 1, Parent = facts[5].frame }
	local equip, look, sell = Kit.button("EQUIP", true, 34), Kit.button("INSPECT", false, 22), Kit.button("SELL", false, 22)

	local frame = Kit.holder("Skins", {
		Visible = false,
		filters.frame,
		list,
		message,
		none.frame,
		title,
		rarity,
		glow,
		surface,
		hint,
		panel,
		equip.frame,
		look.frame,
		sell.frame,
	})
	for _, each in { equip, look, sell } do
		Button.animate(each.button)
	end

	local compact = false
	local cell = Vector2.new(260, 214)
	type Card = { tile: any, slot: string }
	local cards: { [number]: Card } = {} -- made when their gun is first opened

	local self = { frame = frame }

	-- Only the weapons that can be seen are drawn: there can be hundreds, and WeaponView counts on being on the screen.
	local function drawWeapons()
		local top, height = list.AbsolutePosition.Y, list.AbsoluteSize.Y
		for id, card in cards do
			local at, size = card.tile.frame.AbsolutePosition.Y, card.tile.frame.AbsoluteSize.Y
			local seen = slot ~= nil and card.tile.frame.Visible and at + size > top and at < top + height
			card.tile.set(if seen then Weapons.reward(id) else nil)
		end
	end
	local queued = false
	local toPicked = false -- the list is to be scrolled to the one picked, once
	local function drawSoon() -- once the grid has put the cards in their places
		if not queued then
			queued = true
			task.delay(0.05, function()
				queued = false
				local card = picked and cards[picked]
				if toPicked and card then
					toPicked = false
					local zoom = list.AbsoluteSize.Y / math.max(list.Size.Y.Offset, 1)
					local at = (card.tile.frame.AbsolutePosition.Y - list.AbsolutePosition.Y) / zoom + list.CanvasPosition.Y
					if at + cell.Y > list.Size.Y.Offset then
						list.CanvasPosition = Vector2.new(0, at - list.Size.Y.Offset + cell.Y)
					end
				end
				drawWeapons()
			end)
		end
	end
	for _, property in { "CanvasPosition", "AbsoluteSize", "AbsoluteCanvasSize" } do
		list:GetPropertyChangedSignal(property):Connect(drawSoon)
	end

	local function plain(): any
		return { Model = if slot == Skins.KNIFE_SLOT then Weapons.PlainKnife else Skins.Weapons[tonumber(slot)].Model }
	end
	local plains: { [string]: any } = {} -- the same table each time, or it would be drawn again

	local function drawPicked()
		local at = slot :: string
		plains[at] = plains[at] or plain()
		none.set(plains[at])
		local id = picked
		local skin = id and Skins.All[id]
		view.set(if id then Weapons.reward(id) else plains[at])
		local color = if skin then Rarities[skin.Rarity].Color else ItemTile.Plain
		title.Text = string.upper(if skin then skin.Wrap.Name else "No skins yet")
		rarity.Text = if not skin then "THEY COME OUT OF CASES" elseif at == Skins.KNIFE_SLOT then `{Rarities[skin.Rarity].Name}  ·  {string.upper(skin.Weapon.Name)}` else Rarities[skin.Rarity].Name
		rarity.TextColor3, glow.ImageColor3 = if skin then color else Kit.Soft, color
		panel.Visible, look.frame.Visible, sell.frame.Visible = skin ~= nil, skin ~= nil, skin ~= nil
		if not id or not skin then
			equip.label.Text = "SEE CASES"
			return
		end
		local user = Weapons.user(skin.Weapon.Model)
		for i, value in {
			skin.Condition.Name,
			Weapons.cases(id),
			tostring(mine.counts[id] or 0),
			SkinPacks.of(id % 100),
			if user then user.Name else "All",
		} do
			facts[i].value.Text = string.upper(value)
		end
		face.Image = user and user.Icon or ""
		face.Visible = user ~= nil
		facts[5].value.Position = UDim2.new(0, if user then 44 else 0, 0.42, 0)
		equip.label.Text = if mine.on[at] == id then "TAKE OFF" else "EQUIP"
	end

	local function pick(id: number?)
		if id ~= picked then
			picked = id
			putBack()
		end
		for other, card in cards do
			card.tile.pick(other == id)
		end
		drawPicked()
	end

	local function fitCard(tile: any)
		tile.fit(cell.X, cell.Y, if compact then 30 else 48, if compact then 11 else 14)
	end
	local function makeCard(id: number): Card
		local skin = Skins.All[id]
		local knife = Skins.slot(id) == Skins.KNIFE_SLOT
		local tile = ItemTile.new({
			name = tostring(id),
			title = string.upper(skin.Wrap.Name),
			line = string.upper(if knife then `{skin.Weapon.Name}  ·  {skin.Condition.Name}` else skin.Condition.Name),
		})
		tile.tone(Rarities[skin.Rarity].Color)
		fitCard(tile)
		tile.button.Activated:Connect(function()
			pick(id)
		end)
		-- the best first, and the conditions of a wrap next to each other
		tile.frame.LayoutOrder = -Rarities[skin.Rarity].Order * 1000000 + Skins.inCondition(id, 1) * 10 + table.find(Skins.Conditions, skin.Condition)
		tile.frame.Parent = list
		return { tile = tile, slot = Skins.slot(id) }
	end

	function self.draw()
		local at = slot
		if not at then
			drawSoon()
			return
		end
		local ids = mine.slots[at] or {}
		for id, card in cards do
			if not mine.counts[id] then
				card.tile.frame:Destroy()
				cards[id] = nil
			end
		end
		for _, id in ids do
			cards[id] = cards[id] or makeCard(id)
		end
		local on, some = mine.on[at], 0
		for id, card in cards do
			local visible = card.slot == at and filters.matches(id)
			some += if visible then 1 else 0
			card.tile.frame.Visible = visible
			card.tile.badge(if on == id then "EQUIPPED" elseif mine.counts[id] > 1 then `x{mine.counts[id]}` else nil, if on == id then Kit.Good else nil)
		end
		message.Text = if some > 0 then "" elseif #ids == 0 then "NO SKINS FOR THIS YET" else "NONE OF YOUR SKINS MATCH"
		message.Visible = some == 0
		noneWords.Text = if at == Skins.KNIFE_SLOT then "DEFAULT KNIFE" else "NO SKIN"
		none.pick(on == nil)
		if picked and not mine.counts[picked] then
			picked = nil -- sold
		end
		if not picked then -- the one that is on, or the best
			local best, first = on, math.huge
			if not best then
				for _, id in ids do
					if cards[id].tile.frame.LayoutOrder < first then
						best, first = id, cards[id].tile.frame.LayoutOrder
					end
				end
			end
			picked = best
		end
		pick(picked)
		drawSoon()
	end

	function self.show(what: string?)
		frame.Visible = what ~= nil
		if what ~= slot then
			slot, picked, toPicked = what, nil, true
			list.CanvasPosition = Vector2.zero
			putBack()
		end
		if not what then
			view.set(nil)
			none.set(nil)
		end
		self.draw()
	end

	function self.fit(width: number, height: number, small: boolean)
		compact = small
		frame.Size = offset(width, height)
		local left = math.floor(width * LEFT)
		local bar, gap, row = if small then 27 else 36, if small then 6 else 10, if small then 34 else 60
		filters.fit(left - 16, bar, small)
		local from = bar + (if small then 8 else 18)
		list.Position, list.Size = offset(0, from), offset(left, height - from - row - gap)
		message.Position, message.Size, message.TextSize = offset(0, from + (if small then 30 else 80)), offset(left - 16, 40), if small then 12 else 17
		local columns = if small then SMALL_COLUMNS else COLUMNS
		cell = Vector2.new(math.floor((left - 16 - gap * (columns - 1)) / columns), if small then 84 else 172)
		grid.CellSize, grid.CellPadding = offset(cell.X, cell.Y), offset(gap, gap)
		for _, card in cards do
			fitCard(card.tile)
		end
		none.frame.Position = offset(0, height - row)
		none.fit(if small then left - 16 else cell.X * 2 + gap, row, 0, if small then 12 else 14, 0.4)
		noneWords.Position, noneWords.Size, noneWords.TextSize = offset(if small then 8 else 16, 0), scale(0.5, 1), if small then 12 else 14

		local x = left + (if small then 12 else 56)
		local wide = width - x
		rarity.Position, rarity.Size, rarity.TextSize = offset(x, 0), offset(wide, if small then 14 else 20), if small then 12 else 15
		title.Position, title.Size, title.TextSize = offset(x, if small then 13 else 20), offset(wide, if small then 24 else 58), if small then 20 else 54
		local press = if small then 36 else 58
		local high = if small then 42 else 76
		local y = height - press
		local two = math.floor(wide * 0.277)
		local each = if small then 6 else 14
		equip.frame.Position, equip.frame.Size = offset(x, y), offset(wide - (two + each) * 2, press)
		look.frame.Position, look.frame.Size = offset(x + wide - two * 2 - each, y), offset(two, press)
		sell.frame.Position, sell.frame.Size = offset(x + wide - two, y), offset(two, press)
		equip.label.TextSize, look.label.TextSize, sell.label.TextSize = if small then 15 else 20, if small then 13 else 16, if small then 13 else 16
		y -= high + (if small then 8 else 16)
		panel.Position, panel.Size = offset(x, y), offset(wide, high)
		local count = if small then 3 else 5 -- there is no room for the rest on a phone
		local pad = if small then 8 else 18
		for i, fact in facts do
			fact.frame.Visible = i <= count
			fact.frame.Position = offset(math.floor(pad + (i - 1) * (wide - pad) / count), 0)
			fact.frame.Size = offset(math.floor((wide - pad) / count - 8), high)
			fact.name.TextSize, fact.value.TextSize = if small then 9 else 12, if small then 13 else 16
			fact.name.Position, fact.name.Size = scale(0, 0.16), scale(1, 0.28)
			fact.value.Position, fact.value.Size = scale(0, 0.42), scale(1, 0.4)
		end
		face.Position, face.Size = UDim2.new(0, 0, 0.62, -15), offset(30, 30)
		facts[5].value.Size = UDim2.new(1, -44, 0.4, 0)
		y -= if small then 13 else 34
		hint.Position, hint.Size, hint.TextSize = offset(x, y), offset(wide, if small then 11 else 16), if small then 9 else 12
		local top = if small then 40 else 88
		surface.Position, surface.Size = offset(x, top), offset(wide, y - top - 4)
		glow.Position, glow.Size = offset(x + wide * 0.05, top + (y - top) * 0.02), offset(wide * 0.9, (y - top) * 0.96)
		view.shape(wide / math.max(y - top - 4, 1))
		if slot then
			self.draw()
		end
	end

	none.button.Activated:Connect(function()
		local on = slot and mine.on[slot]
		if on then
			actions.toggle(on)
		end
	end)
	equip.button.Activated:Connect(function()
		if picked then
			actions.toggle(picked)
		else
			actions.cases()
		end
	end)
	look.button.Activated:Connect(function()
		if picked then
			actions.inspect(Weapons.reward(picked))
		end
	end)
	sell.button.Activated:Connect(function()
		if picked then
			actions.sell(picked)
		end
	end)
	return self
end

return SkinPage
