-- The locker's first page: every gun with the skin that is on it, the knife, and how many skins of each rarity they have.
--   SkinList.new(mine, actions, filters) -> { frame, fit(width, height, small), draw(), show(on) }
--   `mine` is what Crates knows of their skins: { counts (by id), slots (ids by Skins.slot), on (by Skins.slot), total }.
--   actions.open(slot) opens a gun's skins, and actions.cases() the cases. filters: SkinFilters', for what is searched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local ItemTile = require(script.Parent.ItemTile)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Rarities = require(Shared:WaitForChild("Rarities")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any
local Weapons = require(script.Parent.Weapons)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local SkinList = {}

type Gun = { tile: any, slot: string, plain: any, name: string }

function SkinList.new(mine: any, actions: any, filters: any)
	local list = New "ScrollingFrame" {
		Name = "Guns",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}

	local guns: { Gun } = {}
	local function makeGun(slot: string, name: string, model: string): Gun
		local tile = ItemTile.new({ name = name, title = string.upper(name) })
		tile.frame.Parent = list
		tile.button.Activated:Connect(function()
			actions.open(slot)
		end)
		local gun = { tile = tile, slot = slot, plain = { Model = model }, name = name }
		table.insert(guns, gun)
		return gun
	end

	-- the guns by kind, in the order of their ids: that of the agents who carry them
	local ids = {}
	for id, weapon in Skins.Weapons do
		if not weapon.Knife then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local columns: { { { heading: Frame, guns: { Gun } } } } = {}
	for _, names in Weapons.Columns do
		local column = {}
		for _, name in names do
			local section = { heading = Kit.heading(name, 19), guns = {} }
			for _, id in ids do
				local weapon = Skins.Weapons[id]
				if Weapons.group(weapon.Model) == name then
					table.insert(section.guns, makeGun(tostring(id), Weapons.short(weapon.Name), weapon.Model))
				end
			end
			if #section.guns > 0 then
				section.heading.Parent = list
				table.insert(column, section)
			end
		end
		table.insert(columns, column)
	end
	local knifeHeading, ownHeading = Kit.heading("KNIFE", 19), Kit.heading("COLLECTION", 19)
	knifeHeading.Parent, ownHeading.Parent = list, list
	local knife = makeGun(Skins.KNIFE_SLOT, "Default knife", Weapons.PlainKnife)

	-- how many they have
	local number = Kit.text(56, { Name = "Number", Size = scale(0, 1), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1 })
	local owned = Kit.text(17, { Name = "Owned", TextColor3 = Kit.Soft, Size = scale(0, 1), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2 })
	local spaced = New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }
	local total = Kit.holder("Total", { spaced, number, owned })
	local shares = Kit.holder("Shares", { New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder } })
	local cases = Kit.button("OPEN CASES", false, 20)
	Button.animate(cases.button)
	cases.button.Activated:Connect(actions.cases)
	local own: Frame = New "Frame" {
		Name = "Collection",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.45,
		Parent = list,
		New "UIStroke" { Color = Parts.White, Transparency = 0.85, LineJoinMode = Enum.LineJoinMode.Miter },
		Kit.checks(0.95),
		total,
		shares,
		cases.frame,
	}
	local order = {}
	for key, rarity in Rarities do
		table.insert(order, { key = key, rarity = rarity })
	end
	table.sort(order, function(a, b)
		return a.rarity.Order < b.rarity.Order
	end)
	local rows = {}
	for i, each in order do
		local count = Kit.text(16, { Name = "Count", TextXAlignment = Enum.TextXAlignment.Right })
		local name = Kit.text(16, { Name = "Name", Text = each.rarity.Name, TextColor3 = each.rarity.Color })
		local share = New "Frame" { Name = each.key, LayoutOrder = i, BackgroundTransparency = 1, Parent = shares, New "Frame" { Name = "Fill", Size = UDim2.new(1, -3, 1, 0), BackgroundColor3 = each.rarity.Color } }
		rows[i] = { key = each.key, count = count, name = name, share = share, frame = Kit.holder(each.key, { Parent = own, name, count }) }
	end

	local self = { frame = list }
	local shown = false

	function self.fit(width: number, height: number, small: boolean)
		local between, gap, head = if small then 10 else 26, if small then 6 else 13, if small then 25 else 40
		local least, words, foot = if small then 62 else 104, if small then 11 else 17, if small then 31 else 56
		local most = 0 -- what the fullest column needs
		for _, column in columns do
			local need = 0
			for _, section in column do
				need += head + #section.guns * (least + gap)
			end
			most = math.max(most, need)
		end
		local scrolls = most > height
		local high = math.max(most, height)
		list.Size, list.CanvasSize = offset(width, height), offset(0, if scrolls then high else 0)
		local wide = math.floor((width - (if scrolls then 10 else 0) - between * 3) / 4)
		local function title(heading: Frame, x: number, y: number)
			heading.Position, heading.Size = offset(x, y), offset(0, if small then 17 else 26);
			(heading :: any).Words.TextSize = if small then 13 else 19
		end
		for i, column in columns do
			local x, y, count = (i - 1) * (wide + between), 0, 0
			for _, section in column do
				count += #section.guns
			end
			local each = math.floor((high - #column * (head + gap)) / math.max(count, 1)) - gap + (if #column > 0 then math.floor(gap * #column / math.max(count, 1)) else 0)
			for _, section in column do
				title(section.heading, x, y)
				y += head
				for _, gun in section.guns do
					gun.tile.frame.Position = offset(x, y)
					gun.tile.fit(wide, each, math.min(foot, math.floor(each * (if small then 0.5 else 0.42))), words, 0.64)
					y += each + gap
				end
				y += gap
			end
		end
		local x = 3 * (wide + between)
		local tall = math.floor(high * (if small then 0.32 else 0.37))
		title(knifeHeading, x, 0)
		knife.tile.frame.Position = offset(x, head)
		knife.tile.fit(wide, tall, if small then 34 else 70, if small then 13 else 21)
		local y = head + tall + (if small then 10 else 24)
		title(ownHeading, x, y)
		y += head
		local room = high - y - 1
		own.Position, own.Size = offset(x, y), offset(wide, room)
		local pad = if small then 9 else 22
		local big = if small then 26 else 56
		total.Position, total.Size = offset(pad, pad * 0.7), UDim2.new(1, -pad * 2, 0, big)
		spaced.Padding = UDim.new(0, if small then 6 else 12)
		number.TextSize, owned.TextSize = big, if small then 10 else 17
		local press = if small then 26 else 48
		cases.frame.Position, cases.frame.Size = UDim2.new(0, pad, 1, -pad - press), UDim2.new(1, -pad * 2, 0, press)
		cases.label.TextSize = if small then 12 else 20
		local from = pad * 0.7 + big + (if small then 6 else 16)
		shares.Position, shares.Size = offset(pad, from), UDim2.new(1, -pad * 2, 0, if small then 5 else 12)
		from += if small then 9 else 24
		local step = math.min((room - pad - press - from - 4) / #rows, 40)
		for i, row in rows do
			row.frame.Position, row.frame.Size = offset(pad, from + (i - 1) * step), UDim2.new(1, -pad * 2, 0, step)
			row.name.TextSize, row.count.TextSize = if small then 10 else 17, if small then 10 else 17
		end
	end

	function self.draw()
		local searching = filters.active()
		for _, gun in guns do
			local on = mine.on[gun.slot]
			local skin = on and Skins.All[on]
			gun.tile.set(if not shown then nil elseif on then Weapons.reward(on) else gun.plain)
			gun.tile.tone(if skin then Rarities[skin.Rarity].Color else nil)
			gun.tile.line.Text = if skin then string.upper(skin.Wrap.Name) else "NO SKIN ON"
			gun.tile.line.TextColor3 = if skin then Rarities[skin.Rarity].Color else Kit.Soft
			if gun == knife then
				gun.tile.title.Text = string.upper(if skin then skin.Weapon.Name else gun.name)
			end
			local found = 0
			for _, id in mine.slots[gun.slot] or {} do
				found += if searching and filters.matches(id) then 1 else 0
			end
			gun.tile.badge(if found > 0 then `{found} FOUND` else nil)
			gun.tile.dim(searching and found == 0)
		end
		local counts = {}
		for id, count in mine.counts do
			local rarity = Skins.All[id].Rarity
			counts[rarity] = (counts[rarity] or 0) + count
		end
		number.Text = tostring(mine.total)
		owned.Text = if mine.total == 1 then "SKIN OWNED" else "SKINS OWNED"
		for _, row in rows do
			local count = counts[row.key] or 0
			row.count.Text = tostring(count)
			row.share.Size = scale(count / math.max(mine.total, 1), 1)
			row.share.Visible = count > 0
		end
	end

	-- The weapons are only there while it can be seen: WeaponView counts on that.
	function self.show(on: boolean)
		shown, list.Visible = on, on
		self.draw()
	end
	return self
end

return SkinList
