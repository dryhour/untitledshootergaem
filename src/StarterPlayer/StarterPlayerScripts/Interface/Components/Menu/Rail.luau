-- What the social bar shows while it is closed: who is in your party, a + to ask someone, and the friends who are online.
-- It is all one button (the bar's strip): pressing it opens the bar.
--   rail.set({ members, friends (online), online (how many), full, pad (says that Y opens it) })
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset = UDim2.fromOffset

local Rail = {}

Rail.WIDTH = 88
local HEAD = 46
local MOST = 7 -- heads at most, or they would run off a low screen

local function words(text: string, order: number): TextLabel
	return Kit.text(14, { Name = "Words", Text = text, LayoutOrder = order, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 16) })
end

function Rail.new()
	local list = Kit.holder("List", {
		Size = UDim2.fromScale(1, 1),
		New "UIListLayout" { Padding = UDim.new(0, 15), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder },
		New "UIPadding" { PaddingTop = UDim.new(0, 8) },
	})
	local grow = New "UIScale" {}
	local frame = Kit.holder("Rail", { Size = UDim2.new(0, Rail.WIDTH, 1, 0), list, grow })
	local rail = { frame = frame, scale = grow }
	local before = ""

	function rail.set(now: any)
		local parts = { tostring(now.online), tostring(now.full), tostring(now.pad) }
		for _, each in { now.members, now.friends } do
			for _, person in each do
				table.insert(parts, tostring(person.id))
			end
			table.insert(parts, "/")
		end
		local look = table.concat(parts, " ")
		if look == before then
			return
		end
		before = look
		for _, item in list:GetChildren() do
			if item:IsA("GuiObject") then
				item:Destroy()
			end
		end
		words(if now.pad then "PARTY (Y)" else "PARTY", 1).Parent = list
		local shown = 0
		for index, person in now.members do
			if index <= 5 then
				shown += 1
				local head = Kit.head(person.id, HEAD, Kit.Good)
				head.LayoutOrder = 1 + index
				head.Parent = list
			end
		end
		if not now.full then
			local plus = Kit.square(HEAD, "+", { Name = "Plus", LayoutOrder = 10 })
			plus.Parent = list
		end
		if now.online > 0 then
			words(`{now.online} ON`, 20).Parent = list
			for index, person in now.friends do
				if shown < MOST then
					shown += 1
					local head = Kit.head(person.id, HEAD, Kit.Good)
					head.LayoutOrder = 20 + index
					head.Parent = list
				end
			end
		end
	end
	return rail
end

return Rail
