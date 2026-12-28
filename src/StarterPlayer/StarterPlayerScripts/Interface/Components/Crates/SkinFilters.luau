-- The bar over the player's skins that picks which are shown: by name, case, rarity and pack.
--   SkinFilters.new(props, layer, changed, lists) -> { frame, fit(width, height, small), matches(id, more), active(), clear(),
--   search(text), words(), picked(title) }: `props` are the bar's own, `layer` is what a list of choices opens over, and
--   changed() is called when what is picked changes. `id` is a skin's (Skins). clear() leaves the words typed as they are;
--   search() types others. The market has other `lists`, whose choices are also asked about `more`, a listing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local Layers = require(script.Parent.Parent.Menu:WaitForChild("Layers"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local SkinFilters = {}

local SEARCH = 0.31 -- of the bar's width: the box to type in. The lists share the rest
local MOST = 8 -- choices seen at once: the rest are scrolled to

type Choice = { name: string, color: Color3?, has: (number, any) -> boolean }
type List = { title: string, all: string, list: { Choice } }

function SkinFilters.rarities(): List
	local Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins")) :: any
	local Rarities = require(ReplicatedStorage.Shared:WaitForChild("Rarities")) :: any
	local rarities: { Choice } = {}
	local order = {}
	for key, rarity in Rarities do
		table.insert(order, { key = key, rarity = rarity })
	end
	table.sort(order, function(a, b)
		return a.rarity.Order < b.rarity.Order
	end)
	for _, each in order do
		table.insert(rarities, {
			name = each.rarity.Name,
			color = each.rarity.Color,
			has = function(id)
				return Skins.All[id].Rarity == each.key
			end,
		})
	end
	return { title = "RARITY", all = "ALL RARITIES", list = rarities }
end

-- What there is to pick from in each list.
local function choices(): { List }
	local Shared = ReplicatedStorage.Shared
	local Skins = require(Shared:WaitForChild("Skins")) :: any
	local Config = require(Shared:WaitForChild("CrateConfig")) :: any
	local SkinPacks = require(Shared:WaitForChild("SkinPacks")) :: any

	local cases: { Choice } = {}
	for _, crate in Config.List do
		local inside: { [number]: boolean } = {} -- by the skin in its first condition, as the crate has it
		for _, reward in crate.Rewards do
			inside[reward.Id] = true
		end
		table.insert(cases, {
			name = crate.Name,
			has = function(id)
				return inside[Skins.inCondition(id, 1)] == true
			end,
		})
	end

	local packs: { Choice } = {}
	local used, other = {}, false
	for wrap in Skins.Wraps do
		local name = SkinPacks.of(wrap)
		used[name] = true
		other = other or name == SkinPacks.OTHER
	end
	local function pack(name: string)
		table.insert(packs, {
			name = string.upper(name),
			has = function(id)
				return SkinPacks.of(id % 100) == name
			end,
		})
	end
	for _, each in SkinPacks.List do
		if used[each.Name] then
			pack(each.Name)
		end
	end
	if other then
		pack(SkinPacks.OTHER)
	end

	return {
		{ title = "CASE", all = "ALL CASES", list = cases },
		SkinFilters.rarities(),
		{ title = "PACK", all = "ALL PACKS", list = packs },
	}
end

function SkinFilters.new(props: { [string]: any }, layer: GuiObject, changed: () -> (), lists: { List }?)
	local Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins")) :: any

	local words: { string } = {} -- typed: a skin has to have them all
	local picked: { [string]: Choice } = {} -- by the list's title
	local drawn: { () -> () } = {} -- draws each list's button again

	local bar = Kit.holder("Filters", {})
	for key, value in props do
		bar[key] = value
	end
	local box = Kit.search("SEARCH BY NAME", { Parent = bar })
	local small = false

	local function active(): boolean
		return #words > 0 or next(picked) ~= nil
	end
	local function update()
		for _, draw in drawn do
			draw()
		end
		changed()
	end

	-- The list of choices under a button, over the rest of the page. Pressing anywhere else closes it.
	local function open(button: GuiObject, all: string, title: string, list: { Choice })
		local ROW = if small then 26 else 36 -- how high each choice is
		local scale = layer:FindFirstChildOfClass("UIScale")
		local zoom = if scale then scale.Scale else 1
		local at = (button.AbsolutePosition - layer.AbsolutePosition) / zoom
		local size = button.AbsoluteSize / zoom
		local cover = New "TextButton" {
			Name = "Choices",
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 18,
			Parent = layer,
		}
		cover.Activated:Connect(function()
			cover:Destroy()
		end)
		local rows = New "ScrollingFrame" {
			Name = "Rows",
			Position = UDim2.fromOffset(at.X, at.Y + size.Y + 4),
			Size = UDim2.fromOffset(math.max(size.X, 112), math.min(#list + 1, MOST) * ROW),
			CanvasSize = UDim2.fromOffset(0, (#list + 1) * ROW),
			BackgroundColor3 = Kit.Bar,
			BackgroundTransparency = 0.04,
			ScrollBarThickness = 5,
			Parent = cover,
			New "UIListLayout" { SortOrder = Enum.SortOrder.LayoutOrder },
			New "UIStroke" { Color = Parts.Line, Transparency = 0.5, LineJoinMode = Enum.LineJoinMode.Miter },
		}
		local function row(order: number, name: string, choice: Choice?)
			local on = picked[title] == choice
			local each = New "TextButton" {
				Name = name,
				LayoutOrder = order,
				Text = name,
				FontFace = Parts.Roboto,
				TextSize = if small then 11 else 15,
				TextColor3 = choice and choice.color or Parts.White,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoButtonColor = false,
				BackgroundColor3 = Parts.White,
				BackgroundTransparency = if on then 0.85 else 1,
				Size = UDim2.new(1, 0, 0, ROW),
				Parent = rows,
				New "UIPadding" { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 10) },
			}
			local function light(hovered: boolean)
				each.BackgroundTransparency = if hovered then 0.75 elseif on then 0.85 else 1
			end
			each.MouseEnter:Connect(function()
				light(true)
			end)
			each.MouseLeave:Connect(function()
				light(false)
			end)
			each.Activated:Connect(function()
				cover:Destroy()
				if picked[title] ~= choice then
					picked[title] = choice :: any
					update()
				end
			end)
		end
		row(0, all, nil)
		for order, choice in list do
			row(order, choice.name, choice)
		end
		Layers.add(cover, function()
			cover:Destroy()
		end, "CLOSE").first = function()
			local choice = picked[title]
			return rows:FindFirstChild(if choice then choice.name else all) :: GuiObject?
		end
	end

	local places: { { place: Frame, label: TextLabel, arrow: TextLabel } } = {}
	for _, each in lists or choices() do
		local label = Kit.text(16, { Name = "Label", Text = each.all, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -36, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
		local arrow = Kit.text(12, { Name = "Arrow", Text = "▼", TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -12, 1, 0) })
		local place, button = Kit.pressable(each.title, {
			BackgroundTransparency = 0.4,
			label,
			arrow,
			New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.White, Transparency = 0.8, LineJoinMode = Enum.LineJoinMode.Miter },
		})
		place.Parent = bar
		button.SelectionOrder = 1 -- a controller starts on the skins
		Button.animate(button)
		button.Activated:Connect(function()
			open(place, each.all, each.title, each.list)
		end)
		table.insert(places, { place = place, label = label, arrow = arrow })
		table.insert(drawn, function()
			local choice = picked[each.title]
			label.Text = if choice then choice.name elseif small then each.title else each.all
			label.TextColor3 = choice and choice.color or Parts.White
		end)
	end

	local function fit(width: number, height: number, compact: boolean)
		small = compact
		local gap = if small then 5 else 9
		bar.Size = UDim2.fromOffset(width, height)
		local first = math.floor(width * SEARCH)
		box.Size, box.TextSize = UDim2.fromOffset(first, height), if small then 11 else 16
		box.PlaceholderText = if small then "SEARCH" else "SEARCH BY NAME"
		local each = (width - first) / #places - gap
		for order, list in places do
			list.place.Position = UDim2.fromOffset(math.floor(first + gap + (order - 1) * (each + gap)), 0)
			list.place.Size = UDim2.fromOffset(math.floor(each), height)
			list.label.TextSize, list.arrow.TextSize = if small then 11 else 16, if small then 8 else 12
			list.label.Position, list.label.Size = UDim2.fromOffset(if small then 7 else 14, 0), UDim2.new(1, if small then -20 else -36, 1, 0)
			list.arrow.Size = UDim2.new(1, if small then -6 else -12, 1, 0)
		end
		for _, draw in drawn do
			draw()
		end
	end

	box:GetPropertyChangedSignal("Text"):Connect(function()
		words = string.split(string.lower(box.Text), " ")
		for i = #words, 1, -1 do
			if words[i] == "" then
				table.remove(words, i)
			end
		end
		update()
	end)

	local function clear()
		table.clear(picked)
		update()
	end
	local function search(text: string)
		if box.Text ~= text then
			box.Text = text -- which updates
		end
	end

	-- Whether a skin is one of those picked. Its name has its condition and its weapon in it too.
	local function matches(id: number, more: any): boolean
		local name = string.lower(Skins.All[id].Name)
		for _, word in words do
			if not string.find(name, word, 1, true) then
				return false
			end
		end
		for _, choice in picked do
			if not choice.has(id, more) then
				return false
			end
		end
		return true
	end

	return {
		frame = bar,
		fit = fit,
		matches = matches,
		active = active,
		clear = clear,
		search = search,
		words = function(): string
			return box.Text
		end,
		picked = function(title: string): any
			return picked[title]
		end,
	}
end

return SkinFilters
