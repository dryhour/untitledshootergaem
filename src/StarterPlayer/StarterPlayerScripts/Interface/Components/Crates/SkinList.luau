-- The skins a player owns, a card for each kind, to put on and take off: a section for each gun, and one for the knives.
--   SkinList.new(list, toggle) -> { set(skins, equipped) }: `list` is a ScrollingFrame with a list layout; toggle(id) is called
--   when a card's button is pressed. `skins` has an id (Skins) for each copy; `equipped` what is on, by Skins.slot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)
local RewardTile = require(script.Parent.RewardTile)
local Style = require(script.Parent.Style)

local SkinList = {}

local TILE = Vector2.new(244, 158)
local BUTTON = 36
local CELL = TILE + Vector2.new(0, BUTTON + 6) -- how big a card is
local GAP = 14
local HEADER = 30 -- the bar with the weapon's name

function SkinList.new(list: ScrollingFrame, toggle: (number) -> ())
	local Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins")) :: any
	local Rarities = require(ReplicatedStorage.Shared:WaitForChild("Rarities")) :: any

	type Card = { frame: Frame, tile: any, count: TextLabel, button: TextButton, outline: UIStroke }
	local cards: { [number]: Card } = {}
	type Section = { frame: Frame, grid: Frame, on: TextLabel }
	local sections: { [string]: Section } = {} -- by Skins.slot

	-- The guns' places in the list, which goes by number: in order of name, after the knives.
	local names = {}
	for id, weapon in Skins.Weapons do
		if not weapon.Knife then
			table.insert(names, { slot = tostring(id), name = string.lower(weapon.Name) })
		end
	end
	table.sort(names, function(a, b)
		return a.name < b.name
	end)
	local places = { [Skins.KNIFE_SLOT] = 0 }
	for place, each in names do
		places[each.slot] = place
	end

	local function makeSection(slot: string): Section
		local knives = slot == Skins.KNIFE_SLOT
		local name = if knives then "KNIVES" else string.upper(Skins.Weapons[tonumber(slot)].Name)
		local on = Style.text(13, {
			Name = "On",
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
		})
		local grid = New "Frame" {
			Name = "Cards",
			Position = UDim2.fromOffset(0, HEADER + 10),
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			New "UIGridLayout" {
				CellSize = UDim2.fromOffset(CELL.X, CELL.Y),
				CellPadding = UDim2.fromOffset(GAP, GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			},
		}
		local frame = New "Frame" {
			Name = name,
			LayoutOrder = places[slot],
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			New "Frame" {
				Name = "Header",
				Size = UDim2.new(1, 0, 0, HEADER),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = 0.4,
				Style.text(16, {
					Name = "Title",
					Text = name,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(0.5, -14, 1, 0),
				}),
				on,
			},
			grid,
		}
		frame.Parent = list
		return { frame = frame, grid = grid, on = on }
	end

	local function make(id: number, parent: Frame): Card
		local skin = Skins.All[id]
		local tile = RewardTile.new({
			Name = skin.Wrap.Name,
			Weapon = skin.Weapon.Name,
			Model = skin.Weapon.Model,
			Wrap = skin.Wrap,
			Rarity = Rarities[skin.Rarity],
		}, TILE, {})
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
			Size = UDim2.new(1, 0, 0, BUTTON),
			Parent = frame,
		})
		button.Activated:Connect(function()
			toggle(id)
		end)
		-- the best first
		frame.LayoutOrder = -Rarities[skin.Rarity].Order * 100000 + id
		frame.Parent = parent
		return { frame = frame, tile = tile, count = count, button = button, outline = outline }
	end

	-- Only the weapons that can be seen are drawn: there can be hundreds.
	local function draw()
		local top, height = list.AbsolutePosition.Y, list.AbsoluteSize.Y
		for _, card in cards do
			local at, size = card.frame.AbsolutePosition.Y, card.frame.AbsoluteSize.Y
			card.tile.draw(list.Visible and at + size > top - height / 2 and at < top + height * 1.5)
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

	local function set(skins: { number }, equipped: { [string]: number })
		local counts: { [number]: number } = {}
		for _, id in skins do
			if Skins.slot(id) then -- (not the starter, which is for nothing in particular)
				counts[id] = (counts[id] or 0) + 1
			end
		end
		for id, card in cards do
			if not counts[id] then
				card.frame:Destroy()
				cards[id] = nil
			end
		end
		local wanted = {}
		if next(counts) then
			wanted[Skins.KNIFE_SLOT] = true -- always there, so that they know there are knives
		end
		local ownsKnife = false
		for id in counts do
			wanted[Skins.slot(id)] = true
			ownsKnife = ownsKnife or Skins.slot(id) == Skins.KNIFE_SLOT
		end
		for slot, section in sections do
			if not wanted[slot] then
				section.frame:Destroy()
				sections[slot] = nil
			end
		end
		for slot in wanted do
			local section = sections[slot] or makeSection(slot)
			sections[slot] = section
			local on = equipped[slot]
			local knives = slot == Skins.KNIFE_SLOT
			section.on.Text = if on
				then `{if knives then Skins.All[on].Name else Skins.All[on].Wrap.Name} EQUIPPED`
				elseif knives and not ownsKnife then "NONE YET: A RARE DROP FROM CRATES"
				elseif knives then "DEFAULT KNIFE EQUIPPED"
				else "NO SKIN EQUIPPED"
			section.on.TextColor3 = if on then Style.Good else Style.Soft
		end
		for id, count in counts do
			local card = cards[id] or make(id, sections[Skins.slot(id)].grid)
			cards[id] = card
			local on = equipped[Skins.slot(id)] == id
			card.count.Text = if count > 1 then `x{count}` else ""
			card.button.Text = if on then "EQUIPPED" else "EQUIP"
			card.button.BackgroundColor3 = if on then Style.Good else Color3.new(1, 1, 1)
			card.outline.Enabled = on
		end
		drawSoon()
	end

	return { set = set }
end

return SkinList
