-- The locker's first page: every gun with the skin that is on it and who carry it, and the knife.
--   SkinList.new(mine, open, filters) -> { frame, fit(width, height, small), draw(), show(on) }
--   `mine` is what Crates knows of their skins: { counts (by id), slots (ids by Skins.slot), on (by Skins.slot), total }.
--   open(slot) opens a gun's skins. filters: SkinFilters', for what is searched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemTile = require(script.Parent.ItemTile)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Rarities = require(Shared:WaitForChild("Rarities")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any
local Weapons = require(script.Parent.Weapons)

local offset = UDim2.fromOffset

local SkinList = {}

type Gun = { tile: any, slot: string, plain: any, name: string }

function SkinList.new(mine: any, open: (string) -> (), filters: any)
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
			open(slot)
		end)
		tile.users(Weapons.users(model))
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
	local knife: Gun
	local columns: { { { heading: Frame, guns: { Gun } } } } = {}
	for _, names in Weapons.Columns do
		local column = {}
		for _, name in names do
			local section = { heading = Kit.heading(name, 14), guns = {} }
			for _, id in ids do
				local weapon = Skins.Weapons[id]
				if Weapons.group(weapon.Model) == name then
					table.insert(section.guns, makeGun(tostring(id), Weapons.short(weapon.Name), weapon.Model))
				end
			end
			if name == "KNIFE" then
				knife = makeGun(Skins.KNIFE_SLOT, "Default knife", Weapons.PlainKnife)
				table.insert(section.guns, knife)
			end
			if #section.guns > 0 then
				section.heading.Parent = list
				table.insert(column, section)
			end
		end
		table.insert(columns, column)
	end
	local self = { frame = list }
	local shown = false

	function self.fit(width: number, height: number, small: boolean)
		local between, gap, head = if small then 10 else 24, if small then 6 else 12, if small then 25 else 36
		local least, words, foot = if small then 36 else 60, if small then 11 else 15, if small then 31 else 48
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
		local wide = math.floor((width - (if scrolls then 10 else 0) - between * (#columns - 1)) / #columns)
		if not small then
			wide = math.min(wide, 440)
		end
		for i, column in columns do
			local x, y, count = (i - 1) * (wide + between), 0, 0
			for _, section in column do
				count += #section.guns
			end
			local each = math.min(math.floor((high - #column * (head + gap)) / math.max(count, 1)) - gap + math.floor(gap * #column / math.max(count, 1)), if small then 200 else 134)
			if column[1] and column[1].guns[1] == knife then -- big, in the corner
				each = if small then math.floor(high * 0.32) else 268
			end
			for _, section in column do
				section.heading.Position, section.heading.Size = offset(x, y), offset(0, if small then 17 else 26);
				(section.heading :: any).Words.TextSize = if small then 12 else 18
				y += head
				for _, gun in section.guns do
					gun.tile.frame.Position = offset(x, y)
					gun.tile.fit(wide, each, math.min(foot, math.floor(each * (if small then 0.5 else 0.42))), words, 0.64)
					y += each + gap
				end
				y += gap
			end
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
	end

	-- The weapons are only there while it can be seen: WeaponView counts on that.
	function self.show(on: boolean)
		shown, list.Visible = on, on
		self.draw()
	end
	return self
end

return SkinList
