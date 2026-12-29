-- One agent, on the left of their page (Lobby/Roster), all of it on one black card: their role, name and what they are like,
-- what they carry with what it does and costs, their passive, and their guns. Beside the name is how you do with them, and
-- at the foot the button that buys them.
--   panel.set(id, stats of CareerStats.agents, or nil); panel.fit(width, height, small); panel.owned(whether they are yours)
--   panel.buy is a Kit.button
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
local Weapons = require(script.Parent.Parent:WaitForChild("Crates"):WaitForChild("Weapons")) :: any

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MEDIUM = Font.new(Parts.Roboto.Family, Enum.FontWeight.Medium)
local HEAVY = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
local PALE = Color3.fromRGB(200, 204, 211)

local AgentPanel = {}

AgentPanel.Slots = { -- what they carry besides guns: { which of Agents, what it is called, the key }
	{ "Gadget", "GADGET", "Slot4" },
	{ "Ability", "ABILITY", "AbilityQ" },
	{ "Expensive", "SIGNATURE", "AbilityE" },
}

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

local function paragraph(name: string, spec: { [any]: any }): TextLabel
	spec.Name = name
	spec.TextColor3 = spec.TextColor3 or PALE
	spec.TextWrapped = true
	spec.TextYAlignment = Enum.TextYAlignment.Top
	local text = Kit.text(15, spec)
	text.FontFace = MEDIUM
	return text
end

local function heavy(name: string, spec: { [any]: any }): TextLabel
	spec.Name = name
	local text = Kit.text(18, spec)
	text.FontFace = HEAVY
	return text
end

-- A gun, black, with its name and price under it.
local function gunCard(parent: Frame)
	local gun = GunPicture.new({ ZIndex = 2 })
	local kind = Kit.text(12, { Name = "Kind", TextColor3 = Kit.Soft, ZIndex = 3 })
	local price = Kit.text(16, { Name = "Price", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
	local name = heavy("GunName", { TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	local wash = Kit.wash(Parts.White, 0.32)
	local bar = New "Frame" { Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), ZIndex = 3 }
	local frame: Frame = New "Frame" { Name = "Gun", Parent = parent, Kit.black(), wash, Kit.dots(0.8), Kit.glow(nil, 0, 34), Kit.line(0.8), gun.frame, kind, price, name, bar }
	return {
		frame = frame,
		set = function(info: any, color: Color3)
			gun.set(info.Gun)
			kind.Text, name.Text = string.upper(info.Kind), string.upper(Weapons.short(info.Gun))
			price.Text = if info.Price then Kit.comma(info.Price) else "FREE"
			price.TextColor3 = if info.Price then Parts.White else Kit.Good
			bar.BackgroundColor3, wash.BackgroundColor3 = color, color
		end,
		fit = function(small: boolean)
			local inset, line = if small then 6 else 12, if small then 10 else 14
			kind.TextSize, price.TextSize, name.TextSize = line - 1, line, if small then 10 else 15
			kind.Position, kind.Size = offset(inset, if small then 3 else 9), UDim2.new(1, -inset * 2, 0, line + 2)
			price.Position, price.Size = kind.Position, kind.Size
			local foot = if small then 15 else 30
			name.Position, name.Size = UDim2.new(0, inset, 1, -foot), UDim2.new(1, -inset * 2, 0, if small then 12 else 20)
			gun.frame.Position = offset(inset, if small then 13 else 26)
			gun.frame.Size = UDim2.new(1, -inset * 2, 1, -foot - (if small then 13 else 28))
			bar.Size = UDim2.new(1, 0, 0, if small then 2 else 3)
		end,
	}
end

-- One of the things they carry: its picture, what it is called and does, and on the right its price and what stops it.
local function itemRow(parent: Frame)
	local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.74)
	local wash = Kit.wash(Parts.White, 0.55)
	local box = New "Frame" { Name = "Box", Kit.black(), wash, Kit.line(0.72), icon.frame }
	local key = Kit.text(13, { Name = "Key", TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0.88 })
	local slot = Kit.text(13, { Name = "Slot", TextColor3 = Kit.Soft })
	local name = heavy("ItemName", { TextTruncate = Enum.TextTruncate.AtEnd })
	local text = paragraph("Text", {})
	local price = Kit.text(20, { Name = "Price", TextXAlignment = Enum.TextXAlignment.Right })
	local uses = Kit.text(12, { Name = "Uses", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right })
	local frame = Kit.holder("Item", { Parent = parent, box, key, slot, name, text, price, uses })
	return {
		frame = frame,
		set = function(kind: { string }, item: any, color: Color3)
			local about = AgentWords.Items[item.Item]
			icon.set(item.Item, item.Name)
			wash.BackgroundColor3 = color
			key.Text, slot.Text, name.Text = AgentPanel.key(kind), kind[2], string.upper(item.Name)
			text.Text = if about then about.Text else ""
			price.Text = Kit.comma(item.Price)
			uses.Text = if AgentWords.Recharges[item.Item] then "RECHARGES" else "ONE USE"
		end,
		fit = function(width: number, high: number, small: boolean)
			local side = math.min(high, if small then 44 else 84)
			box.Position, box.Size = offset(0, math.floor((high - side) / 2)), offset(side, side)
			local x = side + (if small then 8 else 18)
			local last = if small then 56 else 96 -- the price's column
			local line = if small then 11 else 16
			local from = if small then 0 else math.max(math.floor((high - 84) / 2), 0)
			key.TextSize, slot.TextSize = if small then 9 else 13, if small then 9 else 13
			key.Position, key.Size = offset(x, from), offset(math.max(#key.Text * 9 + 6, line + 4), line + 2)
			slot.Position, slot.Size = offset(x + key.Size.X.Offset + 7, from), offset(200, line + 2)
			name.TextSize, price.TextSize, uses.TextSize = if small then 12 else 21, if small then 13 else 22, if small then 8 else 12
			name.Position, name.Size = offset(x, from + line + 3), offset(width - x - last, if small then 14 else 24)
			local under = from + line + (if small then 17 else 29)
			text.TextSize = if small then 10 else 15
			text.Position, text.Size = offset(x, under), offset(width - x - (if small then 4 else last), high - under + 2)
			price.Position, price.Size = offset(width - last, from), offset(last, if small then 14 else 24)
			uses.Position, uses.Size = offset(width - last, from + (if small then 14 else 26)), offset(last, if small then 10 else 16)
		end,
	}
end

function AgentPanel.new()
	local panel = {}
	local role = AgentPanel.tag()
	local called = heavy("AgentName", {})
	local about = paragraph("About", { TextColor3 = Parts.White })

	local numbers = {}
	local stats = Kit.holder("Stats", {})
	for index, words in { "MATCHES", "WINS", "K/D" } do
		numbers[index] = heavy("Number", { TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center, Size = scale(1, 0.62) })
		Kit.holder(words, {
			Position = scale((index - 1) / 3, 0),
			Size = scale(1 / 3, 1),
			Parent = stats,
			numbers[index],
			Kit.text(12, { Name = "Words", Text = words, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = scale(0, 0.62), Size = scale(1, 0.34) }),
			if index > 1 then New "Frame" { Name = "Between", BackgroundTransparency = 0.8, Position = scale(0, 0.12), Size = UDim2.new(0, 1, 0.76, 0) } else New "UIPadding" {},
		})
	end

	local parts = Kit.holder("Parts", {})
	local carries, passes, shoots = Kit.rule("ABILITIES", 15), Kit.rule("PASSIVE", 15), Kit.rule("GUNS", 15)
	local passiveName = heavy("PassiveName", {})
	local passiveText = paragraph("PassiveText", {})
	for _, piece in { carries, passes, shoots, passiveName, passiveText } :: { GuiObject } do
		piece.Parent = parts
	end
	local items, guns, between = {}, {}, {}
	for index = 1, 3 do
		items[index], guns[index] = itemRow(parts), gunCard(parts)
		between[index] = if index > 1 then New "Frame" { Name = "Between", BackgroundTransparency = 0.9, Parent = parts } else nil
	end

	local buy = Kit.button("", true, 19)
	Button.animate(buy.button)
	panel.buy = buy

	local side = New "Frame" { Name = "Side", Size = UDim2.new(0, 4, 1, 0) }
	local content = New "ScrollingFrame" {
		Name = "Content",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Parts.White,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		role,
		called,
		about,
		stats,
		parts,
	}
	panel.frame = Kit.card({ Name = "Agent", Visible = false, side, content, buy.frame })

	local wide, high, compact = 700, 796, false
	local mine, passive = true, false

	local function shape()
		local pad, gap = if compact then 10 else 30, if compact then 6 else 16
		local width = wide - pad * 2 - (if compact then 2 else 0)
		content.Position, content.Size = offset(pad, if compact then 6 else 24), offset(wide - pad - 3, high - (if compact then 10 else 44))
		local press = if mine then 0 else (if compact then 30 else 54) + gap -- it stays at the foot, whatever the rest scrolls to
		content.Size -= offset(0, press)
		local room = content.Size.Y.Offset
		stats.Visible, buy.frame.Visible = mine and not compact, not mine

		-- who they are (a phone has their name in the window's header)
		local y = 0
		role.Visible, called.Visible = not compact, not compact
		if not compact then
			role.Size = offset(0, 26)
			called.TextSize = if #called.Text > 8 then 62 else 78
			called.Position, called.Size = offset(-3, 28), offset(width, 74)
			stats.Position, stats.Size = offset(width - 270, 34), offset(270, 58)
			y = 104
		end
		about.TextSize = if compact then 11 else 17
		about.Position, about.Size = offset(0, y), offset(width, if compact then 14 else 22)
		y += (if compact then 14 else 22) + gap

		-- the rest shares what is left
		local title, after = if compact then 12 else 18, if compact then 4 else 11
		local words = if compact then 27 else 48 -- the passive's
		local fixed = (title + after) * (if passive then 3 else 2) + gap * (if passive then 2 else 1) + (if passive then words else 0)
		local left = room - y - fixed
		local gunHigh = math.clamp(left * 0.32, if compact then 58 else 112, 170)
		local step = if compact then 5 else 12 -- between the abilities
		local each = math.clamp((left - gunHigh - step * 2) / 3, if not compact then 82 elseif mine then 52 else 46, 112)
		parts.Position = offset(0, y)
		local at = 0
		local function head(rule: Frame)
			rule.Position, rule.Size = offset(if compact then 2 else 0, math.floor(at)), offset(width, title);
			(rule:FindFirstChild("Words") :: TextLabel).TextSize = if compact then 10 else 15
			at += title + after
		end
		head(carries)
		for index, item in items do
			item.frame.Position, item.frame.Size = offset(0, math.floor(at)), offset(width, math.floor(each))
			item.fit(width, math.floor(each), compact)
			if between[index] then
				between[index].Position, between[index].Size = offset(0, math.floor(at - step / 2) - 1), offset(width, 2)
			end
			at += each + (if index < 3 then step else gap)
		end
		passes.Visible, passiveName.Visible, passiveText.Visible = passive, passive, passive
		if passive then
			head(passes)
			passiveName.TextSize, passiveText.TextSize = if compact then 11 else 18, if compact then 10 else 15
			local line = if compact then 13 else 22
			passiveName.Position, passiveName.Size = offset(0, math.floor(at)), offset(width, line)
			passiveText.Position, passiveText.Size = offset(0, math.floor(at + line)), offset(width, words - line)
			at += words + gap
		end
		head(shoots)
		local across = if compact then 6 else 14
		local third = math.floor((width - across * 2) / 3)
		for index, gun in guns do
			gun.frame.Position, gun.frame.Size = offset((index - 1) * (third + across), math.floor(at)), offset(third, math.floor(gunHigh))
			gun.fit(compact)
		end
		at += gunHigh
		parts.Size = offset(width, at)
		y += at
		if not mine then
			buy.frame.Position, buy.frame.Size = offset(pad, high - press + gap - (if compact then 6 else 20)), offset(width, press - gap)
			buy.label.TextSize = if compact then 14 else 19
		end
		content.CanvasSize = offset(0, if y > room + 2 then math.ceil(y) + 4 else 0)
	end

	function panel.fit(width: number, height: number, isSmall: boolean)
		wide, high, compact = math.floor(width), math.floor(height), isSmall
		panel.frame.Size = offset(wide, high)
		shape()
	end
	function panel.set(id: string, own: any)
		local agent = Agents.All[id]
		role.Text, role.BackgroundColor3, role.TextColor3 = string.upper(agent.Role), agent.Color, Kit.on(agent.Color)
		side.BackgroundColor3 = agent.Color
		called.Text = string.upper(agent.Name)
		about.Text = AgentWords.Agents[id] or ""
		for index, slot in AgentPanel.Slots do
			items[index].set(slot, agent[slot[1]], agent.Color)
		end
		for index, gun in agent.Guns do
			guns[index].set(gun, agent.Color)
		end
		passive = agent.Passive ~= nil
		if passive then
			passiveName.Text, passiveText.Text = string.upper(agent.Passive.Name), agent.Passive.Text
		end
		local played = own and own.matches or 0
		numbers[1].Text = tostring(played)
		numbers[2].Text = if played > 0 then `{math.round(own.wins / played * 100)}%` else "-"
		numbers[3].Text = if played > 0 then string.format("%.2f", own.kills / math.max(own.deaths, 1)) else "-"
		shape()
	end
	function panel.owned(on: boolean)
		mine = on
		shape()
	end
	return panel
end

return AgentPanel
