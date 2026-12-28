-- One agent, on the left of their page (Lobby/Roster): their role and name, a row of tabs, and under it everything about
-- them, one of their abilities, or their guns. Under the overview is how you do with them, or the button that buys them.
--   panel.set(id, stats of CareerStats.agents, or nil); panel.pick(tab: "info", "gadget", "ability", "expensive" or "guns")
--   panel.next(): to the tab after this one, returns its button
--   panel.fit(width, height, small); panel.owned(whether they are yours); panel.buy is a Kit.button; panel.onTab(tab)
--   AgentPanel.tag(): a label for a role, in the agent's colour
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Keybinds = require(Shared:WaitForChild("Keybinds")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local AgentWords = require(script.Parent.AgentWords)
local GunPicture = require(script.Parent.GunPicture)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MEDIUM = Font.new(Parts.Roboto.Family, Enum.FontWeight.Medium)
local HEAVY = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
local PALE = Color3.fromRGB(224, 227, 232)

local AgentPanel = {}

AgentPanel.Slots = { -- what they carry besides guns: { which of Agents, what it is called, the key }
	{ "Gadget", "GADGET", "Slot4" },
	{ "Ability", "ABILITY", "AbilityQ" },
	{ "Expensive", "SIGNATURE", "AbilityE" },
}
local TABS = { "info", "gadget", "ability", "expensive", "guns" }

function AgentPanel.key(slot: { string }): string
	return Keybinds.nameOf(Keybinds.get(slot[3]))
end

function AgentPanel.tag(): TextLabel
	return Kit.text(14, {
		Name = "Role",
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		New "UIPadding" { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) },
	})
end

local function paragraph(name: string, color: Color3?): TextLabel
	local text = Kit.text(17, { Name = name, TextColor3 = color or PALE, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	text.FontFace = MEDIUM
	return text
end

-- A gun on steel, with its name and price under it.
local function gunCard(parent: Frame)
	local gun = GunPicture.new({ ZIndex = 2 })
	local kind = Kit.text(12, { Name = "Kind", TextColor3 = Kit.Soft })
	local name = Kit.text(16, { Name = "GunName", TextTruncate = Enum.TextTruncate.AtEnd })
	local price = Kit.text(16, { Name = "Price", TextXAlignment = Enum.TextXAlignment.Right })
	local foot = Kit.foot(44)
	local pad = New "UIPadding" {}
	Kit.holder("Words", { Size = scale(1, 1), Parent = foot, pad, kind, name, price })
	local frame: Frame = New "Frame" { Name = "Gun", Parent = parent, Kit.steel(), Kit.line(0.84), gun.frame, foot }
	return {
		frame = frame,
		set = function(info: any)
			gun.set(info.Gun)
			kind.Text, name.Text = string.upper(info.Kind), string.upper(info.Gun)
			price.Text = if info.Price then Kit.comma(info.Price) else "FREE"
			price.TextColor3 = if info.Price then Parts.White else Kit.Good
		end,
		fit = function(high: number, size: number, both: boolean) -- `both`: what kind it is, too
			local inset = if size < 13 then 6 else 14
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0, inset), UDim.new(0, inset)
			foot.Size = UDim2.new(1, 0, 0, high)
			gun.frame.Position, gun.frame.Size = offset(inset, 6), UDim2.new(1, -inset * 2, 1, -high - 10)
			kind.Visible = both
			kind.TextSize, name.TextSize, price.TextSize = math.max(size - 4, 9), size, size
			kind.Position, kind.Size = scale(0, 0.1), scale(0.7, 0.34)
			name.Position, name.Size = scale(0, if both then 0.42 else 0), scale(0.76, if both then 0.5 else 1)
		end,
	}
end

function AgentPanel.new()
	local panel = { onTab = nil :: ((string) -> ())? }
	local agent: any = nil
	local picked = "info"

	local role = AgentPanel.tag()
	local called = Kit.text(88, { Name = "AgentName" })
	called.FontFace = HEAVY

	-- the tabs
	local tabs = {}
	local bar = Kit.holder("Tabs", {})
	for index, id in TABS do
		local face = New "ImageLabel" { Name = "Face", ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0), Position = scale(0.5, 0), Visible = id == "info" }
		local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.8)
		local gun = GunPicture.new({ Size = scale(1, 1), Visible = id == "guns" })
		icon.frame.Visible = index > 1 and index < 5
		local art = Kit.holder("Art", { ClipsDescendants = true, face, icon.frame, gun.frame })
		local label = Kit.text(15, { Name = "Label", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1) })
		local edge = Kit.line(0.75)
		local place, button = Kit.pressable(id, { BackgroundColor3 = Parts.White, BackgroundTransparency = 0.92, art, label, edge })
		place.Parent = bar
		Button.animate(button)
		button.Activated:Connect(function()
			if panel.onTab then
				panel.onTab(id)
			end
		end)
		tabs[index] = { id = id, place = place, button = button, art = art, label = label, edge = edge, icon = icon, gun = gun, face = face }
	end

	-- everything about them
	local about = paragraph("About")
	local info = Kit.holder("Info", { Size = scale(1, 1), about })
	local cards = {}
	for index = 1, #AgentPanel.Slots do
		local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.8)
		local place = Kit.holder("Icon", { icon.frame })
		local key = Kit.text(13, { Name = "Key", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
		local name = Kit.text(18, { Name = "ItemName", TextTruncate = Enum.TextTruncate.AtEnd })
		local text = paragraph("Line", Color3.fromRGB(184, 189, 198))
		cards[index] = { icon = icon, place = place, key = key, name = name, text = text, frame = Kit.panel({ Name = "Item", Parent = info, place, key, name, text }) }
	end
	local gunsWords = Kit.text(14, { Name = "GunsWords", Text = "GUNS", TextColor3 = Kit.Soft, Parent = info })
	local few, guns = {}, {} -- small ones here, and large ones on their own tab
	local gunPage = Kit.holder("Guns", { Size = scale(1, 1), Visible = false })
	for index = 1, 3 do
		few[index], guns[index] = gunCard(info), gunCard(gunPage)
	end
	local numbers, boxes = {}, {}
	local stats = Kit.holder("Stats", { Parent = info })
	for index, words in { "MATCHES", "WINS", "K/D" } do
		numbers[index] = Kit.text(30, { Name = "Number", Size = scale(1, 0.62) })
		boxes[index] = Kit.holder(words, {
			Size = scale(0.3, 1),
			Parent = stats,
			numbers[index],
			Kit.text(13, { Name = "Words", Text = words, TextColor3 = Kit.Soft, Position = scale(0, 0.62), Size = scale(1, 0.34) }),
		})
	end
	local buy = Kit.button("", true, 19)
	Button.animate(buy.button)
	buy.frame.Parent = info
	panel.buy = buy

	-- one of their abilities
	local small = Kit.text(14, { Name = "Small", TextColor3 = Kit.Soft })
	local title = Kit.text(46, { Name = "Title" })
	local words = paragraph("Text")
	local big = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.58)
	local art = Kit.panel({ Name = "Art", Kit.marks(11), big.frame })
	local facts = {}
	local list = Kit.holder("Facts", {})
	for index, name in { "KEY", "PRICE", "USES", "STOPPED BY" } do
		local value = Kit.text(15, { Name = "Value", TextXAlignment = Enum.TextXAlignment.Right })
		local label = Kit.text(15, { Name = "Label", Text = name, TextColor3 = Kit.Soft })
		local rule = New "Frame" { Name = "Rule", BackgroundTransparency = 0.84, Size = UDim2.new(1, 0, 0, 1) }
		facts[index] = { value = value, label = label, frame = Kit.holder(name, { Parent = list, rule, label, value }) }
	end
	local passiveSmall = Kit.text(13, { Name = "Small", Text = "PASSIVE", TextColor3 = Kit.Soft })
	local passiveName = Kit.text(18, { Name = "PassiveName" })
	local passiveText = paragraph("Text", Color3.fromRGB(184, 189, 198))
	local passive = Kit.panel({ Name = "Passive", passiveSmall, passiveName, passiveText })
	local ability = Kit.holder("OneAbility", { Size = scale(1, 1), Visible = false, small, title, words, art, list, passive })

	local content = New "ScrollingFrame" {
		Name = "Content",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Parts.White,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		info,
		ability,
		gunPage,
	}
	panel.frame = Kit.holder("Agent", { Visible = false, role, called, bar, content })

	local wide, high, compact = 700, 796, false
	local mine = true

	local function shape()
		local gap = if compact then 4 else 12
		local top = 0
		role.Visible, called.Visible = not compact, not compact
		if not compact then
			role.Size = offset(0, 28)
			called.Position, called.Size = offset(-4, 32), offset(wide, 92)
			called.TextSize = if #called.Text > 8 then 74 else 92
			top = 140
		end
		local tall = if compact then 46 else 98
		bar.Position, bar.Size = offset(0, top), offset(wide, tall)
		local each = if compact then (wide - gap * 4) / 5 else 108
		for index, tab in tabs do
			tab.place.Position, tab.place.Size = offset(math.floor((index - 1) * (each + (if compact then gap else 10))), 0), offset(math.floor(each), tall)
			tab.label.TextSize = if compact then 10 else 14
			tab.label.Position, tab.label.Size = UDim2.new(0, 0, 1, if compact then -2 else -10), UDim2.new(1, 0, 0, if compact then 13 else 18)
			local room = tall - (if compact then 17 else 42)
			tab.art.Position, tab.art.Size = offset(8, if compact then 3 else 8), UDim2.new(1, -16, 0, room)
			tab.face.Size = offset(room * 1.5, room * 2)
		end
		top += tall + (if compact then 6 else 24)
		content.Position, content.Size = offset(0, top), offset(wide + (if compact then 6 else 14), high - top)
		local room = high - top
		local third = math.floor((wide - gap * 2) / 3)

		-- the overview
		about.TextSize = if compact then 12 else 17
		about.Size = offset(wide, if compact then 28 else 44)
		local y = if compact then 32 else 56
		local card = if compact then 82 else 172
		for index, each in cards do
			local pad, icon = if compact then 7 else 16, if compact then 22 else 40
			each.frame.Position, each.frame.Size = offset((index - 1) * (third + gap), y), offset(third, card)
			each.place.Position, each.place.Size = offset(pad, pad), offset(icon, icon)
			each.key.Position, each.key.Size, each.key.TextSize = offset(pad, pad), UDim2.new(1, -pad * 2, 0, 14), if compact then 9 else 13
			each.name.Position, each.name.Size, each.name.TextSize = offset(pad, pad + icon + (if compact then 3 else 12)), UDim2.new(1, -pad * 2, 0, if compact then 13 else 20), if compact then 11 else 17
			local from = pad + icon + (if compact then 17 else 36)
			each.text.Position, each.text.Size, each.text.TextSize = offset(pad, from), UDim2.new(1, -pad * 2, 1, -from - 4), if compact then 9 else 14
		end
		y += card + (if compact then 6 else 22)
		gunsWords.Visible = not compact
		if not compact then
			gunsWords.Position, gunsWords.Size = offset(0, y), offset(200, 18)
			y += 28
		end
		card = if compact then 58 else 132
		for index, each in few do
			each.frame.Position, each.frame.Size = offset((index - 1) * (third + gap), y), offset(third, card)
			each.fit(if compact then 18 else 34, if compact then 10 else 14, false)
		end
		y += card + (if compact then 6 else 24)
		local last = if compact then 32 else 58
		stats.Position, stats.Size = offset(0, y), offset(wide, last)
		for index, number in numbers do
			number.TextSize = if compact then 16 else 30
			boxes[index].Position = offset((index - 1) * (if compact then 80 else 130), 0);
			(boxes[index]:FindFirstChild("Words") :: TextLabel).TextSize = if compact then 9 else 13
		end
		buy.frame.Position, buy.frame.Size = stats.Position, stats.Size
		buy.label.TextSize = if compact then 14 else 19
		local bottom = y + last

		if picked == "guns" then
			local each = if compact then 96 else math.min((room - gap * 2) / 3, 178)
			for index, gun in guns do
				gun.frame.Position, gun.frame.Size = offset(0, math.floor((index - 1) * (each + gap))), offset(wide, math.floor(each))
				gun.fit(if compact then 32 else 46, if compact then 14 else 18, true)
			end
			bottom = each * 3 + gap * 2
		elseif picked ~= "info" then
			small.TextSize, title.TextSize, words.TextSize = if compact then 11 else 15, if compact then 22 else 46, if compact then 13 else 17
			small.Size = offset(wide, if compact then 13 else 20)
			title.Position, title.Size = offset(0, if compact then 13 else 24), offset(wide, if compact then 26 else 50)
			words.Position, words.Size = offset(0, if compact then 41 else 84), offset(wide, if compact then 32 else 54)
			local from = if compact then 76 else 152
			local box = if compact then 104 else math.min(214, room - from - 146)
			local half = math.floor(wide * 0.56)
			local between = if compact then 8 else 24
			art.Position, art.Size = offset(0, from), offset(half, box)
			list.Position, list.Size = offset(half + between, from), offset(wide - half - between, box)
			local at = 0
			local step = if compact then 26 else math.min(box / 4, 46)
			for _, fact in facts do
				fact.label.TextSize, fact.value.TextSize = if compact then 10 else 14, if compact then 10 else 14
				if fact.frame.Visible then
					fact.frame.Position, fact.frame.Size = offset(0, math.floor(at)), UDim2.new(1, 0, 0, math.floor(step))
					at += step
				end
			end
			local side = if compact then 10 else 20
			passive.Position, passive.Size = offset(0, from + box + (if compact then 6 else 22)), offset(wide, if compact then 58 else 118)
			passiveSmall.TextSize, passiveName.TextSize, passiveText.TextSize = if compact then 9 else 13, if compact then 14 else 18, if compact then 11 else 15
			passiveSmall.Position, passiveSmall.Size = offset(side, if compact then 5 else 16), UDim2.new(1, -side * 2, 0, if compact then 10 else 16)
			passiveName.Position, passiveName.Size = offset(side, if compact then 15 else 34), UDim2.new(1, -side * 2, 0, if compact then 16 else 24)
			passiveText.Position, passiveText.Size = offset(side, if compact then 31 else 62), UDim2.new(1, -side * 2, 0, if compact then 26 else 48)
			bottom = from + box + (if passive.Visible then (if compact then 64 else 142) else 0)
		end
		content.CanvasSize = offset(0, if bottom > room + 1 then math.ceil(bottom) + 4 else 0)
	end

	function panel.fit(width: number, height: number, isSmall: boolean)
		wide, high, compact = math.floor(width), height, isSmall
		panel.frame.Size = offset(wide, height)
		shape()
	end
	function panel.next(): GuiButton
		local after = tabs[(table.find(TABS, picked) :: number) % #TABS + 1]
		if panel.onTab then
			panel.onTab(after.id)
		end
		return after.button
	end
	function panel.pick(id: string)
		local same = picked == id
		picked = id
		for _, tab in tabs do
			local on = tab.id == id
			local color = if on then Parts.Black else Parts.White
			tab.button.BackgroundTransparency, tab.edge.Enabled = if on then 0 else 0.92, not on
			tab.label.TextColor3 = color;
			(tab.icon.frame:FindFirstChild("Picture") :: ImageLabel).ImageColor3 = color;
			(tab.icon.frame:FindFirstChild("Initials") :: TextLabel).TextColor3 = color
		end
		info.Visible, gunPage.Visible = id == "info", id == "guns"
		ability.Visible = not info.Visible and not gunPage.Visible
		if ability.Visible and agent then
			local slot = AgentPanel.Slots[(table.find(TABS, id) :: number) - 1]
			local item = agent[slot[1]]
			local about = AgentWords.Items[item.Item]
			small.Text, title.Text, words.Text = slot[2], string.upper(item.Name), if about then about.Text else ""
			big.set(item.Item, item.Name)
			facts[1].value.Text = AgentPanel.key(slot)
			facts[2].value.Text = Kit.comma(item.Price)
			facts[3].value.Text = if AgentWords.Recharges[item.Item] then "RECHARGES" else "1 FOR EACH BUY"
			facts[4].frame.Visible = about ~= nil and about.Stopped ~= nil
			facts[4].value.Text = about and about.Stopped or ""
		end
		if not same then
			content.CanvasPosition = Vector2.zero
		end
		shape()
	end
	function panel.set(id: string, own: any)
		agent = Agents.All[id]
		role.Text, role.BackgroundColor3, role.TextColor3 = string.upper(agent.Role), agent.Color, Kit.on(agent.Color)
		called.Text = string.upper(agent.Name)
		about.Text = AgentWords.Agents[id] or ""
		tabs[1].face.Image = Pictures.Agents[id] or agent.Icon
		tabs[1].label.Text, tabs[5].label.Text = "INFO", "GUNS"
		tabs[5].gun.set(agent.Guns[2].Gun)
		for index, gun in agent.Guns do
			few[index].set(gun)
			guns[index].set(gun)
		end
		for index, slot in AgentPanel.Slots do
			local item = agent[slot[1]]
			local key = AgentPanel.key(slot)
			local about = AgentWords.Items[item.Item]
			local card = cards[index]
			card.icon.set(item.Item, item.Name)
			card.key.Text, card.name.Text, card.text.Text = `{slot[2]}  ·  {key}`, item.Name, if about then about.Text else ""
			tabs[index + 1].icon.set(item.Item, item.Name)
			tabs[index + 1].label.Text = key
		end
		passive.Visible = agent.Passive ~= nil
		if agent.Passive then
			passiveName.Text, passiveText.Text = string.upper(agent.Passive.Name), agent.Passive.Text
		end
		local played = own and own.matches or 0
		numbers[1].Text = tostring(played)
		numbers[2].Text = if played > 0 then `{math.round(own.wins / played * 100)}%` else "-"
		numbers[3].Text = if played > 0 then string.format("%.2f", own.kills / math.max(own.deaths, 1)) else "-"
		panel.pick(picked)
	end
	function panel.owned(on: boolean)
		mine = on
		stats.Visible, buy.frame.Visible = mine, not mine
	end
	return panel
end

return AgentPanel
