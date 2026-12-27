-- The bar over the player's skins that picks which are shown: by name, case, rarity and pack.
--   SkinFilters.new(props, layer, changed) -> { frame, matches(id), active(), clear() }: `props` are the bar's own, `layer` is
--   what a list of choices opens over, and changed() is called when what is picked changes. `id` is a skin's (Skins).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Style = require(script.Parent.Style)

local SkinFilters = {}

SkinFilters.HEIGHT = 40
local SEARCH, CLEAR, GAP = 290, 90, 10 -- how wide the box to type in is, and the button that clears it all
local ROW = 34 -- how high each choice is
local MOST = 8 -- choices seen at once: the rest are scrolled to

type Choice = { name: string, color: Color3?, has: (number) -> boolean }

-- What there is to pick from in each list.
local function choices(): { { title: string, all: string, list: { Choice } } }
	local Shared = ReplicatedStorage.Shared
	local Skins = require(Shared:WaitForChild("Skins")) :: any
	local Rarities = require(Shared:WaitForChild("Rarities")) :: any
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
		{ title = "RARITY", all = "ALL RARITIES", list = rarities },
		{ title = "PACK", all = "ALL PACKS", list = packs },
	}
end

function SkinFilters.new(props: { [string]: any }, layer: GuiObject, changed: () -> ())
	local Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins")) :: any

	local words: { string } = {} -- typed: a skin has to have them all
	local picked: { [string]: Choice } = {} -- by the list's title
	local drawn: { () -> () } = {} -- draws each list's button again

	local bar = New "Frame" { Name = "Filters", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, SkinFilters.HEIGHT) }
	for key, value in props do
		bar[key] = value
	end

	local box = New "TextBox" {
		Name = "Search",
		Size = UDim2.new(0, SEARCH, 1, 0),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		Text = "",
		PlaceholderText = "SEARCH BY NAME",
		PlaceholderColor3 = Style.Soft,
		ClearTextOnFocus = false,
		FontFace = Parts.Bold,
		TextSize = 14,
		TextColor3 = Parts.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = bar,
		New "UIPadding" { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) },
		New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.White, Transparency = 0.6, LineJoinMode = Enum.LineJoinMode.Miter },
	}
	local lists = New "Frame" {
		Name = "Lists",
		Position = UDim2.fromOffset(SEARCH + GAP, 0),
		Size = UDim2.new(1, -SEARCH - CLEAR - GAP * 2, 1, 0),
		BackgroundTransparency = 1,
		Parent = bar,
	}
	local clear = Style.button("CLEAR", false, {
		Name = "Clear",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, CLEAR, 1, 0),
		Parent = bar,
	})

	local function active(): boolean
		return #words > 0 or next(picked) ~= nil
	end
	local function update()
		for _, draw in drawn do
			draw()
		end
		clear.TextTransparency = if active() then 0 else 0.6
		changed()
	end

	-- The list of choices under a button, over the rest of the page. Pressing anywhere else closes it.
	local function open(button: GuiButton, all: string, title: string, list: { Choice })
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
			Size = UDim2.fromOffset(size.X, math.min(#list + 1, MOST) * ROW),
			CanvasSize = UDim2.fromOffset(0, (#list + 1) * ROW),
			BackgroundColor3 = Color3.fromRGB(18, 20, 24),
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
				FontFace = Parts.Bold,
				TextSize = 13,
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
	end

	local all = choices()
	for order, each in all do
		local button = Style.button(each.all, false, {
			Name = each.title,
			Position = UDim2.new((order - 1) / #all, if order == 1 then 0 else GAP / 2, 0, 0),
			Size = UDim2.new(1 / #all, if order == 1 or order == #all then -GAP / 2 else -GAP, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = lists,
		})
		New "UIPadding" { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 30), Parent = button }
		Style.text(18, {
			Name = "Arrow",
			Text = "▼",
			TextColor3 = Style.Soft,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(1, 6, 0.5, 0),
			Size = UDim2.fromOffset(16, 16),
			Parent = button,
		})
		button.Activated:Connect(function()
			open(button, each.all, each.title, each.list)
		end)
		table.insert(drawn, function()
			local choice = picked[each.title]
			button.Text = if choice then choice.name else each.all
			button.TextColor3 = choice and choice.color or Parts.White
		end)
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

	local function reset()
		table.clear(picked)
		if box.Text ~= "" then
			box.Text = "" -- which updates
		else
			update()
		end
	end
	clear.Activated:Connect(reset)
	clear.TextTransparency = 0.6

	-- Whether a skin is one of those picked. Its name has its condition and its weapon in it too.
	local function matches(id: number): boolean
		local name = string.lower(Skins.All[id].Name)
		for _, word in words do
			if not string.find(name, word, 1, true) then
				return false
			end
		end
		for _, choice in picked do
			if not choice.has(id) then
				return false
			end
		end
		return true
	end

	return { frame = bar, matches = matches, active = active, clear = reset }
end

return SkinFilters
