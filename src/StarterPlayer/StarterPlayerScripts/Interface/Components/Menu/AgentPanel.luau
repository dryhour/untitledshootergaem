-- One agent, in the window (Lobby/Roster): a row of tabs, and under it everything about them, one of their abilities, or
-- their guns. Under the overview is how you do with them, or the button that buys them.
--   panel.set(id, stats of CareerStats.agents, or nil); panel.pick(tab: "info", "gadget", "ability", "expensive" or "guns")
--   panel.next(): to the tab after this one, returns its button
--   panel.fit(width, height, small); panel.owned(whether they are yours); panel.buy is a Kit.button; panel.onTab(tab)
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
local KitRow = require(script.Parent.KitRow)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local REGULAR = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)
local PALE = Color3.fromRGB(214, 217, 222)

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

local function paragraph(name: string): TextLabel
	return Kit.text(17, { Name = name, FontFace = REGULAR, TextColor3 = PALE, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
end

function AgentPanel.new()
	local panel = { onTab = nil :: ((string) -> ())? }
	local agent: any = nil
	local picked = "info"

	-- the tabs
	local tabs = {}
	local bar = Kit.holder("Tabs", {})
	for index, id in TABS do
		local face = New "ImageLabel" { Name = "Face", ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0), Position = scale(0.5, 0), Visible = id == "info" }
		local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.8)
		local gun = GunPicture.new({ Size = scale(1, 1), Visible = id == "guns" })
		icon.frame.Visible = index > 1 and index < 5
		local art = Kit.holder("Art", { ClipsDescendants = true, face, icon.frame, gun.frame })
		local label = Kit.text(15, { Name = "Label", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1) })
		local edge, rim = Kit.rim(4)
		local place, button = Kit.pressable(id, { BackgroundTransparency = 0.5, art, label, edge })
		place.Parent = bar
		Button.animate(button)
		button.Activated:Connect(function()
			if panel.onTab then
				panel.onTab(id)
			end
		end)
		tabs[index] = { id = id, place = place, button = button, art = art, label = label, rim = rim, icon = icon, gun = gun, face = face }
	end

	-- everything about them
	local about = paragraph("About")
	local kit = Kit.text(15, { Name = "KitWords", Text = "KIT", TextColor3 = Kit.Soft })
	local rows = {}
	for index = 1, 6 do
		rows[index] = KitRow.new()
	end
	local numbers, boxes = {}, {}
	local stats = Kit.holder("Stats", {})
	for index, words in { "MATCHES", "WINS", "K/D" } do
		numbers[index] = Kit.text(26, { Name = "Number", TextXAlignment = Enum.TextXAlignment.Center, Position = scale(0, 0.12), Size = scale(1, 0.46) })
		boxes[index] = New "Frame" {
			Name = words,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.5,
			Position = UDim2.new((index - 1) / 3, if index == 1 then 0 else 4, 0, 0),
			Size = UDim2.new(1 / 3, if index == 2 then -8 else -4, 1, 0),
			Parent = stats,
			numbers[index],
			Kit.text(12, { Name = "Words", Text = words, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = scale(0, 0.62), Size = scale(1, 0.24) }),
		}
	end
	local buy = Kit.button("", true, 24)
	Button.animate(buy.button)
	panel.buy = buy
	local info = Kit.holder("Info", { Size = scale(1, 1), about, kit, stats, buy.frame })
	for _, row in rows do
		row.frame.Parent = info
	end

	-- one of their abilities
	local small = Kit.text(16, { Name = "Small", TextColor3 = Kit.Soft })
	local title = Kit.text(44, { Name = "Title" })
	local words = paragraph("Text")
	local big = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.72)
	local art = New "Frame" {
		Name = "Art",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.45,
		Kit.checks(0.9, New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 0.4, 1, 1, 0) }),
		big.frame,
		Kit.marks(10, true),
		(Kit.rim(3)),
	}
	local facts = {}
	local list = Kit.holder("Facts", {})
	for index, name in { "KEY", "PRICE", "USES", "STOPPED BY" } do
		local value = Kit.text(16, { Name = "Value", TextXAlignment = Enum.TextXAlignment.Right, Position = offset(12, 0), Size = UDim2.new(1, -26, 1, 0) })
		local label = Kit.text(15, { Name = "Label", Text = name, TextColor3 = Kit.Soft, Position = offset(14, 0), Size = UDim2.new(1, -28, 1, 0) })
		facts[index] = { value = value, label = label, frame = New "Frame" { Name = name, BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.5, Parent = list, label, value } }
	end
	local passiveSmall = Kit.text(13, { Name = "Small", Text = "PASSIVE", TextColor3 = Kit.Soft })
	local passiveName = Kit.text(20, { Name = "PassiveName" })
	local passiveText = paragraph("Text")
	local passive = New "Frame" { Name = "Passive", BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.5, passiveSmall, passiveName, passiveText }
	local ability = Kit.holder("OneAbility", { Size = scale(1, 1), Visible = false, small, title, words, art, list, passive })

	-- their guns
	local guns = {}
	local gunPage = Kit.holder("Guns", { Size = scale(1, 1), Visible = false })
	for index = 1, 3 do
		local gun = GunPicture.new({ ZIndex = 2 })
		local kind = Kit.text(14, { Name = "Kind", TextColor3 = Kit.Soft })
		local name = Kit.text(24, { Name = "GunName", TextTruncate = Enum.TextTruncate.AtEnd })
		local price = Kit.text(22, { Name = "Price", TextXAlignment = Enum.TextXAlignment.Right })
		local foot = Kit.foot(60)
		New "UIPadding" { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), Parent = Kit.holder("Words", { Size = scale(1, 1), Parent = foot, kind, name, price }) }
		guns[index] = {
			gun = gun,
			kind = kind,
			name = name,
			price = price,
			foot = foot,
			frame = New "Frame" { Name = "Gun", BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.5, Parent = gunPage, gun.frame, foot, Kit.marks(10), (Kit.rim(2)) },
		}
	end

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
	panel.frame = Kit.holder("Agent", { Visible = false, bar, content })

	local wide, high, compact = 700, 796, false
	local mine = true

	local function shape()
		local gap = if compact then 4 else 10
		local tall = if compact then 46 else 102
		bar.Size = offset(wide, tall)
		local each = (wide - gap * 4) / 5
		for index, tab in tabs do
			tab.place.Position, tab.place.Size = offset(math.floor((index - 1) * (each + gap)), 0), offset(math.floor(each), tall)
			tab.label.TextSize = if compact then 10 else 15
			tab.label.Position, tab.label.Size = UDim2.new(0, 0, 1, if compact then -2 else -8), UDim2.new(1, 0, 0, if compact then 13 else 22)
			local room = tall - (if compact then 17 else 36)
			tab.art.Position, tab.art.Size = offset(4, 4), UDim2.new(1, -8, 0, room)
			tab.face.Size = offset(room * 1.5, room * 2)
			tab.rim.Thickness = if compact then 2 else 4
		end
		local top = tall + (if compact then 6 else 20)
		content.Position, content.Size = offset(0, top), offset(wide + (if compact then 6 else 14), high - top)
		local room = high - top

		-- the overview
		about.TextSize, kit.TextSize = if compact then 12 else 18, if compact then 10 else 15
		about.Size = offset(wide, if compact then 28 else 28)
		local y = if compact then 30 else 36
		kit.Position, kit.Size = offset(0, y), offset(wide, if compact then 12 else 20)
		y += if compact then 14 else 26
		local last = if compact then 38 else 70
		local free = room - y - last - (if compact then 0 else 8)
		local plain = if compact then 36 else math.clamp((free - gap * 5) / 6 * 0.86, 54, 78)
		local worded = if compact then 58 else math.clamp((free - gap * 5) / 6 * 1.14, 78, 100)
		for index, row in rows do
			local tallRow = if index > 3 then worded else plain
			row.frame.Position = offset(0, math.floor(y))
			row.fit(wide, tallRow, compact)
			y += tallRow + (if compact then 3 else 8)
		end
		stats.Position, stats.Size = offset(0, math.floor(y)), offset(wide, last)
		for index, number in numbers do
			number.TextSize = if compact then 16 else 26;
			(boxes[index]:FindFirstChild("Words") :: TextLabel).TextSize = if compact then 8 else 12
		end
		buy.frame.Position, buy.frame.Size = stats.Position, stats.Size
		buy.label.TextSize = if compact then 15 else 22
		local bottom = y + last

		-- an ability
		if picked ~= "info" then
			small.TextSize, title.TextSize, words.TextSize = if compact then 11 else 16, if compact then 24 else 44, if compact then 13 else 18
			small.Size = offset(wide, if compact then 13 else 20)
			title.Position, title.Size = offset(0, if compact then 13 else 24), offset(wide, if compact then 26 else 50)
			words.Position, words.Size = offset(0, if compact then 41 else 84), offset(wide, if compact then 32 else 54)
			local from = if compact then 76 else 152
			local box = if compact then 104 else math.min(360, room - from - 140)
			local half = math.floor(wide * 0.6)
			art.Position, art.Size = offset(0, from), offset(half, box)
			list.Position, list.Size = offset(half + gap, from), offset(wide - half - gap, box)
			local shown = 0
			for _, fact in facts do
				shown += if fact.frame.Visible then 1 else 0
			end
			local step = (box + gap) / math.max(shown, 1)
			local at = 0
			for _, fact in facts do
				fact.label.TextSize, fact.value.TextSize = if compact then 10 else 15, if compact then 10 else 16
				if fact.frame.Visible then
					fact.frame.Position, fact.frame.Size = offset(0, math.floor(at)), UDim2.new(1, 0, 0, math.floor(step - gap))
					at += step
				end
			end
			local side = if compact then 10 else 20
			passive.Position, passive.Size = offset(0, from + box + (if compact then 6 else 20)), offset(wide, if compact then 58 else 114)
			passiveSmall.TextSize, passiveName.TextSize, passiveText.TextSize = if compact then 9 else 13, if compact then 14 else 20, if compact then 11 else 16
			passiveSmall.Position, passiveSmall.Size = offset(side, if compact then 5 else 14), UDim2.new(1, -side * 2, 0, if compact then 10 else 16)
			passiveName.Position, passiveName.Size = offset(side, if compact then 15 else 31), UDim2.new(1, -side * 2, 0, if compact then 16 else 26)
			passiveText.Position, passiveText.Size = offset(side, if compact then 31 else 61), UDim2.new(1, -side * 2, 0, if compact then 26 else 46)
			bottom = from + box + (if passive.Visible then (if compact then 64 else 134) else 0)
		end
		if picked == "guns" then
			local each = if compact then 96 else math.min((room - gap * 2 - 4) / 3, 240)
			for index, gun in guns do
				local foot = if compact then 32 else 60
				gun.frame.Position, gun.frame.Size = offset(0, math.floor((index - 1) * (each + gap))), offset(wide, math.floor(each))
				gun.foot.Size = UDim2.new(1, 0, 0, foot)
				gun.gun.frame.Position, gun.gun.frame.Size = offset(12, 8), UDim2.new(1, -24, 1, -foot - 14)
				gun.kind.TextSize, gun.name.TextSize, gun.price.TextSize = if compact then 9 else 14, if compact then 14 else 24, if compact then 14 else 22
				gun.kind.Position, gun.kind.Size = scale(0, 0.08), scale(0.7, 0.34)
				gun.name.Position, gun.name.Size = scale(0, 0.4), scale(0.8, 0.5)
			end
			bottom = each * 3 + gap * 2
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
			tab.rim.Color, tab.rim.Transparency = if on then Parts.White else Parts.Line, if on then 0 else 0.6
			tab.label.TextColor3 = if on then Parts.White else Kit.Soft
		end
		info.Visible, gunPage.Visible = id == "info", id == "guns"
		ability.Visible = not info.Visible and not gunPage.Visible
		if ability.Visible and agent then
			local slot = AgentPanel.Slots[(table.find(TABS, id) :: number) - 1]
			local item = agent[slot[1]]
			local about = AgentWords.Items[item.Item]
			small.Text, title.Text, words.Text = `{slot[2]}  ·  {AgentPanel.key(slot)}`, item.Name, if about then about.Text else ""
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
		about.Text = AgentWords.Agents[id] or ""
		tabs[1].face.Image = Pictures.Agents[id] or agent.Icon
		tabs[1].label.Text, tabs[5].label.Text = "INFO", "GUNS"
		tabs[5].gun.set(agent.Guns[2].Gun)
		for index, gun in agent.Guns do
			rows[index].set({ small = string.upper(gun.Kind), name = gun.Gun, price = gun.Price, gun = gun.Gun })
			local show = guns[index]
			show.gun.set(gun.Gun)
			show.kind.Text, show.name.Text = string.upper(gun.Kind), gun.Gun
			show.price.Text = if gun.Price then Kit.comma(gun.Price) else "FREE"
			show.price.TextColor3 = if gun.Price then Parts.White else Kit.Good
		end
		for index, slot in AgentPanel.Slots do
			local item = agent[slot[1]]
			local key = AgentPanel.key(slot)
			local about = AgentWords.Items[item.Item]
			rows[index + 3].set({ small = `{slot[2]}  ·  {key}`, name = item.Name, text = if about then about.Text else "", price = item.Price, item = item.Item })
			tabs[index + 1].icon.set(item.Item, item.Name)
			tabs[index + 1].label.Text = key
		end
		passive.Visible = agent.Passive ~= nil
		if agent.Passive then
			passiveName.Text, passiveText.Text = agent.Passive.Name, agent.Passive.Text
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
