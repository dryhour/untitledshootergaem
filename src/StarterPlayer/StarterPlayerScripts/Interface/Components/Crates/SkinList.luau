-- The skins a player owns: a button for each gun, and one for the knives, which opens the skins they have for it, to put on
-- and take off.
--   SkinList.new(list, toggle, inspect, matches, filtered) -> { set(skins, equipped), draw(), home() }: `list` is a ScrollingFrame
--   with a list layout; toggle(id) is called when a skin's button is pressed, and inspect(reward) by the one next to it
--   (InspectPanel). matches(id) says whether a skin is to be shown, and filtered() whether any may not be (SkinFilters).
--   set: `skins` is how many of each, by id (Skins); `equipped` what is on, by Skins.slot. draw(): after what matches changed.
--   home(): back to the guns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local RewardTile = require(script.Parent.RewardTile)
local Style = require(script.Parent.Style)
local WeaponView = require(script.Parent.WeaponView)

local SkinList = {}

local TILE = Vector2.new(244, 158)
local BUTTON = 36
local INSPECT = 84 -- how wide the button to look at it is
local CELL = TILE + Vector2.new(0, BUTTON + 6) -- how big a skin's card is
local GUN = Vector2.new(244, 150) -- and a gun's button. Both are as wide as fills the row, but no less than this
local TEXT = 50 -- pixels at its bottom for what it says
local GAP = 14
local HEADER = 40 -- the bar with the weapon's name, over its skins
local PLAIN = "Default" -- the knife they have without a skin, in WeaponModels

function SkinList.new(list: ScrollingFrame, toggle: (number) -> (), inspect: (any) -> (), matches: (number) -> boolean, filtered: () -> boolean)
	local Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins")) :: any
	local Rarities = require(ReplicatedStorage.Shared:WaitForChild("Rarities")) :: any

	local counts: { [number]: number } = {} -- how many of each skin they have
	local bySlot: { [string]: { number } } = {} -- the skins they have for each, by Skins.slot
	local equipped: { [string]: number } = {}
	local shown: string? = nil -- the slot whose skins are open; nil: the guns
	local leftAt = Vector2.zero -- how far down the guns were when it was opened

	local rewards: { [number]: any } = {}
	local function rewardOf(id: number): any
		local skin = Skins.All[id]
		rewards[id] = rewards[id] or {
			Name = skin.Wrap.Name,
			Weapon = skin.Weapon.Name,
			Model = skin.Weapon.Model,
			Wrap = skin.Wrap,
			Rarity = Rarities[skin.Rarity],
			Condition = skin.Condition,
		}
		return rewards[id]
	end

	local function newGrid(name: string, cell: Vector2, order: number): Frame
		return New "Frame" {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = list,
			New "UIGridLayout" {
				CellSize = UDim2.fromOffset(cell.X, cell.Y),
				CellPadding = UDim2.fromOffset(GAP, GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			},
		}
	end
	local header = New "Frame" {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, HEADER),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		Parent = list,
	}
	local back = Style.button("< ALL WEAPONS", true, { Name = "Back", Size = UDim2.new(0, 150, 1, 0), Parent = header })
	local title = Style.text(17, {
		Name = "Title",
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(166, 0),
		Size = UDim2.new(0.5, -166, 1, 0),
		Parent = header,
	})
	local wearing = Style.text(13, {
		Name = "On",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0.5, -12, 1, 0),
		Parent = header,
	})
	local message = Style.text(16, {
		Name = "Message",
		LayoutOrder = 2,
		TextColor3 = Style.Soft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 60),
		Parent = list,
	})
	local gunGrid, skinGrid = newGrid("Guns", GUN, 3), newGrid("Skins", CELL, 4)

	-- As many in a row as fit, filling it.
	local function fit()
		local scale = (list.Parent :: Instance):FindFirstChildOfClass("UIScale")
		local width = list.AbsoluteSize.X / (if scale then scale.Scale else 1) - 12 -- (what the list keeps free at its sides)
		local columns = math.max(math.floor((width + GAP) / (GUN.X + GAP)), 1)
		for grid, cell in { [gunGrid] = GUN, [skinGrid] = CELL } do
			(grid:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout).CellSize = UDim2.new(1 / columns, -math.ceil(GAP * (columns - 1) / columns), 0, cell.Y)
		end
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	type Card = { frame: Frame, tile: any, slot: string, count: TextLabel, button: TextButton, outline: UIStroke }
	local cards: { [number]: Card } = {} -- made when their gun is first opened

	-- One skin, under its gun.
	local function makeCard(id: number): Card
		local skin, reward = Skins.All[id], rewardOf(id)
		local tile = RewardTile.new(reward, TILE, { Size = UDim2.new(1, 0, 0, TILE.Y) })
		local view = tile.frame:FindFirstChildOfClass("ViewportFrame") :: ViewportFrame -- in the middle, however wide it is
		view.AnchorPoint, view.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, view.Position.Y.Offset)
		local outline = New "UIStroke" { Color = Style.Good, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter, Parent = tile.frame }
		local count = Style.text(13, {
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 8),
			Size = UDim2.fromOffset(60, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
			Parent = tile.frame,
		})
		local frame = New "Frame" { Name = tostring(id), BackgroundTransparency = 1, tile.frame }
		local button = Style.button("EQUIP", true, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, -INSPECT - 6, 0, BUTTON),
			Parent = frame,
		})
		local look = Style.button("INSPECT", false, {
			Name = "Inspect",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(INSPECT, BUTTON),
			Parent = frame,
		})
		look.Activated:Connect(function()
			inspect(reward)
		end)
		button.Activated:Connect(function()
			toggle(id)
		end)
		-- the best first, and the conditions of a wrap next to each other
		frame.LayoutOrder = -Rarities[skin.Rarity].Order * 1000000 + Skins.inCondition(id, 1) * 10 + table.find(Skins.Conditions, skin.Condition)
		frame.Parent = skinGrid
		return { frame = frame, tile = tile, slot = Skins.slot(id), count = count, button = button, outline = outline }
	end

	type Gun = { button: TextButton, view: any, plain: any, slot: string, name: string, amount: TextLabel, on: TextLabel, bar: Frame }
	local guns: { Gun } = {}

	local place: () -> ()
	local function open(slot: string?)
		if slot and not shown then
			leftAt = list.CanvasPosition
		end
		shown = slot
		place()
		list.CanvasPosition = if slot then Vector2.zero else leftAt
	end

	-- A gun's button: the gun with the skin that is on it, and how many they have for it.
	local function makeGun(slot: string, name: string, model: string, order: number)
		local room = Vector2.new(GUN.X - 16, GUN.Y - 12 - TEXT)
		local view = WeaponView.new(room.X / room.Y, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(room.X, room.Y),
			ZIndex = 2,
		})
		local button = Style.button("", false, { Name = name, LayoutOrder = order, Parent = gunGrid })
		view.frame.Parent = button
		local bar = New "Frame" {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 4),
			ZIndex = 3,
			Parent = button,
		}
		Style.text(14, {
			Name = "Title",
			Text = string.upper(name),
			TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -28),
			Size = UDim2.new(1, -24, 0, 18),
			ZIndex = 3,
			Parent = button,
		})
		local on = Style.text(12, {
			Name = "On",
			TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -11),
			Size = UDim2.new(0.62, -12, 0, 16),
			ZIndex = 3,
			Parent = button,
		})
		local amount = Style.text(12, {
			Name = "Amount",
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -12, 1, -11),
			Size = UDim2.new(0.38, -12, 0, 16),
			ZIndex = 3,
			Parent = button,
		})
		button.Activated:Connect(function()
			open(slot)
		end)
		table.insert(guns, { button = button, view = view, plain = { Model = model }, slot = slot, name = string.upper(name), amount = amount, on = on, bar = bar })
	end

	-- the knives first, then the guns in order of name
	makeGun(Skins.KNIFE_SLOT, "Knives", PLAIN, 0)
	local names = {}
	for id, weapon in Skins.Weapons do
		if not weapon.Knife then
			table.insert(names, { slot = tostring(id), weapon = weapon })
		end
	end
	table.sort(names, function(a, b)
		return string.lower(a.weapon.Name) < string.lower(b.weapon.Name)
	end)
	for order, each in names do
		makeGun(each.slot, each.weapon.Name, each.weapon.Model, order)
	end

	-- Only the weapons that can be seen are drawn: there can be hundreds, and WeaponView counts on being on the screen.
	local function draw()
		local top, height = list.AbsolutePosition.Y, list.AbsoluteSize.Y
		local function seen(frame: GuiObject): boolean
			local at, size = frame.AbsolutePosition.Y, frame.AbsoluteSize.Y
			return list.Visible and frame.Visible and at + size > top and at < top + height
		end
		for _, gun in guns do
			local on = equipped[gun.slot]
			gun.view.set(if not shown and seen(gun.button) then (if on then rewardOf(on) else gun.plain) else nil)
		end
		for _, card in cards do
			card.tile.draw(shown == card.slot and seen(card.frame))
		end
	end
	local queued = false
	local function drawSoon() -- once the grid has put the cards in their places
		if not queued then
			queued = true
			task.delay(0.05, function()
				queued = false
				draw()
			end)
		end
	end
	for _, property in { "CanvasPosition", "AbsoluteSize", "Visible", "AbsoluteCanvasSize" } do
		list:GetPropertyChangedSignal(property):Connect(drawSoon)
	end

	-- What is on a gun, in words, and its colour.
	local function wornOn(slot: string): (string, Color3)
		local on = equipped[slot]
		if not on then
			return if slot == Skins.KNIFE_SLOT then "DEFAULT KNIFE" else "NO SKIN ON", Style.Soft
		end
		local skin = Skins.All[on]
		return if slot == Skins.KNIFE_SLOT then `{skin.Wrap.Name} {skin.Weapon.Name}` else skin.Wrap.Name, Style.Good
	end

	function place()
		local slot = shown
		gunGrid.Visible, skinGrid.Visible, header.Visible = not slot, slot ~= nil, slot ~= nil
		local some, any = 0, next(counts) ~= nil
		local picking = filtered()
		for _, gun in guns do
			local mine = bySlot[gun.slot] or {}
			local found = 0
			for _, id in mine do
				found += if matches(id) then 1 else 0
			end
			local on = equipped[gun.slot]
			local words, color = wornOn(gun.slot)
			gun.on.Text, gun.on.TextColor3 = words, color
			gun.amount.Text = if picking then `{found} FOUND` elseif #mine == 1 then "1 SKIN" elseif #mine > 1 then `{#mine} SKINS` else "NO SKINS"
			gun.amount.TextColor3 = if #mine > 0 then Parts.White else Style.Soft
			gun.bar.BackgroundColor3 = if on then rewardOf(on).Rarity.Color else Parts.Muted
			gun.button.Visible = not picking or found > 0
			if not slot then
				some += found
			elseif gun.slot == slot then
				some = found
				title.Text = gun.name
				wearing.Text, wearing.TextColor3 = if on then `{string.upper(words)} EQUIPPED` else words, color
				for _, id in mine do
					cards[id] = cards[id] or makeCard(id)
				end
			end
		end
		for id, card in cards do
			local on = equipped[card.slot] == id
			card.count.Text = if counts[id] > 1 then `x{counts[id]}` else ""
			card.button.Text = if on then "EQUIPPED" else "EQUIP"
			card.button.BackgroundColor3 = if on then Style.Good else Parts.White
			card.outline.Enabled = on
			card.frame.Visible = card.slot == slot and matches(id)
		end
		message.Text = if not any
			then "NO SKINS YET: THEY COME OUT OF CASES"
			elseif some > 0 then ""
			elseif slot and #(bySlot[slot] or {}) == 0 then "NO SKINS FOR THIS YET: THEY COME OUT OF CASES"
			else "NONE OF YOUR SKINS MATCH"
		message.Visible = message.Text ~= ""
		drawSoon()
	end
	back.Activated:Connect(function()
		open(nil)
	end)

	local function set(skins: { [string]: number }, on: { [string]: number })
		equipped = on
		table.clear(counts)
		table.clear(bySlot)
		for key, count in skins do
			local id = tonumber(key)
			local slot = id and Skins.slot(id)
			if id and slot then -- (not the starter, which is for nothing in particular)
				counts[id] = count
				bySlot[slot] = bySlot[slot] or {}
				table.insert(bySlot[slot], id)
			end
		end
		for id, card in cards do
			if not counts[id] then
				card.frame:Destroy()
				cards[id] = nil
			end
		end
		place()
	end

	place()
	return {
		set = set,
		draw = function()
			place()
		end,
		home = function()
			leftAt = Vector2.zero
			open(nil)
		end,
	}
end

return SkinList
