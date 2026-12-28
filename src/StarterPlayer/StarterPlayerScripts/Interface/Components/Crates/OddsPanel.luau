-- What is inside a case: the case itself, the button that opens one (buying it first if they have none), and every skin
-- that can come out of it with its chance, by rarity.
--   OddsPanel.new(open) -> { frame, fit(width, height, small), show(crate or nil), state(owned, points, allowed), refuse() }
--   open(crate) is run by the button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Config = require(Shared:WaitForChild("CrateConfig")) :: any
local CrateView = require(script.Parent.CrateView)
local ItemTile = require(script.Parent.ItemTile)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Rarities = require(Shared:WaitForChild("Rarities")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any
local Weapons = require(script.Parent.Weapons)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local OddsPanel = {}

local LEFT = 0.42 -- of the width, for the case
local ROWS = 3 -- the rarities are put in this many rows, as even as they go

type Group = { name: string, color: Color3, chance: number, items: { { id: number, name: string, line: string } } }

local function namesOf(weapons: { number }): string
	local names = {}
	for _, id in weapons do
		table.insert(names, Weapons.short(Skins.Weapons[id].Name))
	end
	return table.concat(names, ", ")
end

-- What can come out of it, the rarest first.
local function groupsOf(crate: any): { Group }
	local groups: { Group } = {}
	local knives = crate.Knives
	if knives then
		local each = knives.Chance / (#crate.Wraps + #knives.Wraps)
		local items = {}
		for i, wrap in knives.Wraps do
			table.insert(items, { id = Skins.id(knives.Ids[(i * 2) % #knives.Ids + 1], wrap), name = Skins.Wraps[wrap].Name, line = `ANY KNIFE  ·  {Config.percent(each)}` })
		end
		if #items == 0 then
			local best = crate.Wraps[#crate.Wraps].Id
			table.insert(items, { id = Skins.id(knives.Ids[2] or knives.Ids[1], best), name = "Any skin here", line = `ANY KNIFE  ·  {Config.percent(each)} EACH` })
		end
		table.insert(groups, { name = "KNIVES", color = Rarities.Mythic.Color, chance = knives.Chance, items = items })
	end
	local order = {}
	for key, rarity in Rarities do
		table.insert(order, { key = key, rarity = rarity })
	end
	table.sort(order, function(a, b)
		return a.rarity.Order > b.rarity.Order
	end)
	local guns = {}
	for _, gun in crate.Guns do
		if not Skins.Weapons[gun].Knife then
			table.insert(guns, gun)
		end
	end
	local at = crate.Points // 500 -- so that each case starts with another gun
	for _, tier in order do
		local group: Group = { name = tier.rarity.Name, color = tier.rarity.Color, chance = 0, items = {} }
		for _, drop in crate.Wraps do
			if Skins.Wraps[drop.Id].Rarity == tier.key then
				at += 4
				group.chance += drop.Chance
				table.insert(group.items, { id = Skins.id(guns[at % #guns + 1], drop.Id), name = Skins.Wraps[drop.Id].Name, line = `ANY GUN  ·  {Config.percent(drop.Chance)}` })
			end
		end
		if #group.items > 0 then
			table.insert(groups, group)
		end
	end
	return groups
end

-- In rows, keeping their order: of all the ways to do it, the one with the most even rows.
local function rowsOf(groups: { Group }): { { Group } }
	local best, least = nil, math.huge
	local function try(from: number, rows: { { Group } }, sum: number)
		if from > #groups then
			if sum < least then
				best, least = table.clone(rows), sum
			end
			return
		elseif #rows == ROWS then
			return
		end
		local row, count = {}, 0
		for i = from, #groups do
			row = table.clone(row)
			table.insert(row, groups[i])
			count += #groups[i].items
			table.insert(rows, row)
			try(i + 1, rows, sum + count * count)
			table.remove(rows)
		end
	end
	try(1, {}, 0)
	return best or {}
end

function OddsPanel.new(open: (any) -> ())
	local crate: any = nil
	local view: any = nil
	local rows: { { { group: Group, head: Frame, tiles: { any } } } } = {}
	local width, height, small = 1744, 796, false
	local owned, points, allowed = 0, 0, true

	local glow = New "ImageLabel" { Name = "Glow", Image = "rbxassetid://6673021984", ImageTransparency = 0.3, AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Size = scale(1.1, 1.05), ZIndex = 0 }
	local case = Kit.holder("Case", { glow })
	local about = Kit.text(19, { Name = "About", TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true })
	about.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)
	local main = Kit.button("", true, 27)
	Button.animate(main.button)
	local have = Kit.text(17, { Name = "Have", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true })
	have.FontFace = about.FontFace

	local heading = Kit.heading("WHAT'S INSIDE", 21)
	local chance = Kit.text(16, { Name = "Chance", Text = "CHANCE EACH TIME YOU OPEN ONE", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
	local note = Kit.text(14, { Name = "Note", TextColor3 = Kit.Soft, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	note.FontFace = about.FontFace
	local list = New "ScrollingFrame" {
		Name = "Skins",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		heading,
		chance,
		note,
	}
	local panel = Kit.panel({ Name = "Panel", list })
	local frame = Kit.holder("Inside", { Visible = false, case, about, main.frame, have, panel })
	local self = { frame = frame }
	local at = offset(0, 0)

	local function arrange()
		frame.Size = offset(width, height)
		local left = math.floor(width * LEFT)
		local across = left - (if small then 14 else 50)
		local press, under = if small then 38 else 62, if small then 30 else 50
		local y = height - under - press - (if small then 0 else 30)
		at = offset(0, y)
		main.frame.Position, main.frame.Size = at, offset(across, press)
		main.label.TextSize = if small then 16 else 20
		have.Position, have.Size, have.TextSize = offset(0, y + press + (if small then 4 else 10)), offset(across, under - 8), if small then 11 else 14
		y -= if small then 34 else 66
		about.Position, about.Size, about.TextSize = offset(0, y), offset(across, if small then 30 else 52), if small then 12 else 15
		case.Position, case.Size = offset(0, 0), offset(across, y - 6)

		local pad = if small then 8 else 24
		panel.Position, panel.Size = offset(left, 0), offset(width - left, height)
		list.Position, list.Size = offset(pad, 0), UDim2.new(1, -pad - 6, 1, 0)
		local wide = width - left - pad * 2 - (if small then 2 else 0)
		local top = if small then 30 else 58
		heading.Position, heading.Size = offset(0, if small then 5 else 14), offset(0, if small then 17 else 30);
		(heading :: any).Words.TextSize = if small then 13 else 20
		chance.Position, chance.Size, chance.TextSize = offset(wide * 0.4, if small then 5 else 14), offset(wide * 0.6, if small then 17 else 32), if small then 9 else 13
		local gap, between, head = if small then 6 else 12, if small then 12 else 22, if small then 19 else 34
		local notes = if small then 62 else 74
		local each = if small then 78 else math.clamp(math.floor((height - top - notes) / math.max(#rows, 1)) - head - 10, 130, 190)
		y = top
		for _, row in rows do
			local count = 0
			for _, block in row do
				count += #block.tiles
			end
			local cell = math.floor((wide - between * (#row - 1) - gap * (count - #row)) / math.max(count, 1))
			local x = 0
			for i, block in row do
				local span = if i == #row then wide - x else #block.tiles * (cell + gap) - gap
				block.head.Position, block.head.Size = offset(x, y), offset(span, head - (if small then 4 else 8))
				local under = block.head:FindFirstChild("Under") :: Frame
				under.Size = UDim2.new(1, 0, 0, if small then 1 else 3)
				for _, name in { "Title", "Chance" } do
					(block.head:FindFirstChild(name) :: TextLabel).TextSize = if small then 11 else 15
				end
				for j, tile in block.tiles do
					tile.frame.Position = offset(x + (j - 1) * (cell + gap), y + head)
					tile.fit(cell, each, if small then 28 else 44, if small then 10 else 13)
					local line = block.group.items[j].line
					tile.line.Text = if small then string.match(line, "[%d%.]+%%") or line else line -- (what it is on is in the note)
				end
				x += span + between
			end
			y += head + each + 10
		end
		note.Position, note.Size, note.TextSize = offset(0, y + 2), offset(wide, 400), if small then 9 else 12
		list.CanvasSize = offset(0, y + note.TextBounds.Y + 12)
	end

	local function draw()
		if not crate then
			return
		end
		local can = allowed or owned > 0
		main.label.Text = if owned > 0 then "OPEN" elseif allowed then `OPEN  ·  {Kit.comma(crate.Points)} SP` else "UNAVAILABLE"
		main.button.BackgroundTransparency = if can then 0 else 0.6
		have.Text = (if owned > 0 then `You own {owned}.` else `You have {Kit.comma(points)} SP.`) .. " The same skin can come out twice."
	end

	function self.fit(newWidth: number, newHeight: number, compact: boolean)
		width, height, small = newWidth, newHeight, compact
		arrange()
	end

	function self.state(newOwned: number, newPoints: number, newAllowed: boolean)
		owned, points, allowed = newOwned, newPoints, newAllowed
		draw()
	end

	function self.show(what: any)
		frame.Visible = what ~= nil
		if what == crate then
			return
		end
		crate = what
		if view then
			view.frame:Destroy()
			view = nil
		end
		for _, row in rows do
			for _, block in row do
				block.head:Destroy()
				for _, tile in block.tiles do
					tile.frame:Destroy()
				end
			end
		end
		rows = {}
		if not what then
			return
		end
		view = CrateView.new(what, { AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Size = scale(1, 1), Parent = case })
		Parts.aspect(1.2).Parent = view.frame
		glow.ImageColor3 = what.Color
		about.Text = string.match(what.Description, "^[^%.]+%.") or what.Description
		for i, groups in rowsOf(groupsOf(what)) do
			rows[i] = {}
			for j, group in groups do
				local head = Kit.holder("Head", {
					Parent = list,
					Kit.text(17, { Name = "Title", Text = group.name, TextColor3 = group.color }),
					Kit.text(17, { Name = "Chance", Text = Config.percent(group.chance), TextXAlignment = Enum.TextXAlignment.Right }),
					New "Frame" { Name = "Under", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = group.color },
				})
				local tiles = {}
				for k, item in group.items do
					local tile = ItemTile.new({ name = item.name, title = string.upper(item.name), line = item.line, still = true })
					tile.tone(group.color)
					tile.set(Weapons.reward(item.id))
					tile.frame.Parent = list
					tiles[k] = tile
				end
				rows[i][j] = { group = group, head = head, tiles = tiles }
			end
		end
		local conditions = {}
		for _, condition in Skins.Conditions do
			table.insert(conditions, `{condition.Name} {Config.percent(condition.Chance)}`)
		end
		local text = `Any gun is one of these, each as likely: {namesOf(what.Guns)}. Condition: {table.concat(conditions, ", ")}.`
		local knives = what.Knives
		if knives then
			text ..= ` Any knife is one of these, each as likely: {namesOf(knives.Ids)}. {if #knives.Wraps > 0 then "A knife can also come" else "It comes"} in any of the gun skins above, each as likely.`
		end
		note.Text = text
		list.CanvasPosition = Vector2.zero
		arrange()
		draw()
	end

	-- The button turns red for a moment: it couldn't be done.
	function self.refuse()
		main.button.BackgroundColor3 = Kit.Bad
		TweenService:Create(main.button, TweenInfo.new(0.6), { BackgroundColor3 = Parts.White }):Play()
		for i = 1, 6 do
			main.frame.Position = at + offset(if i % 2 == 0 then 6 else -6, 0)
			task.wait(0.035)
		end
		main.frame.Position = at
	end

	main.button.Activated:Connect(function()
		if crate and (allowed or owned > 0) then
			open(crate)
		end
	end)
	return self
end

return OddsPanel
