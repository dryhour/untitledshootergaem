-- One case on the cases' page: what it looks like, what it costs, three of the skins in it, and the buttons.
--   CrateCard.new(crate, { buy, buyRobux, open, inside }) -> { frame, fit(width, height, small), count(n), allowed(bool),
--   robux(price), refuse() }. The main button buys one, or opens one while they have any.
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

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local CrateCard = {}

local ROBUX = utf8.char(0xE002)
local SAMPLES = 3

-- What its knives are like, in a few words.
local function knifeWords(crate: any): string
	if not crate.Knives then
		return "NO KNIVES IN THIS ONE"
	end
	local names = {}
	for _, id in crate.Knives.Wraps do
		table.insert(names, string.upper(Skins.Wraps[id].Name))
	end
	if #names == 0 then
		return "KNIVES IN THE SAME SKINS"
	end
	local last = table.remove(names)
	return (if #names > 0 then `{table.concat(names, ", ")} OR {last}` else last) .. " KNIVES"
end

-- The rarest of what is in it: its best wraps on guns, and a knife in place of the last if it has any.
local function samples(crate: any): { any }
	local drops = table.clone(crate.Wraps)
	table.sort(drops, function(a, b)
		local first, second = Rarities[Skins.Wraps[a.Id].Rarity].Order, Rarities[Skins.Wraps[b.Id].Rarity].Order
		return first > second or first == second and a.Id < b.Id
	end)
	local shown = {}
	for i = 1, SAMPLES do
		local drop = drops[math.min(i, #drops)]
		local gun = crate.Guns[(drop.Id * 5 + i) % #crate.Guns + 1]
		if Skins.Weapons[gun].Knife then
			gun = crate.Guns[1]
		end
		shown[i] = Skins.id(gun, drop.Id)
	end
	local knives = crate.Knives
	if knives then
		shown[SAMPLES] = Skins.id(knives.Ids[(crate.Points // 500) % #knives.Ids + 1], knives.Wraps[1] or drops[1].Id)
	end
	return shown
end

function CrateCard.new(crate: any, actions: { [string]: any })
	local view = CrateView.new(crate, { AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Size = scale(1.32, 1.32) }) -- (the card cuts off what is empty round it)
	Parts.aspect(1.15).Parent = view.frame
	local picture = Kit.holder("Picture", { ZIndex = 2, view.frame })
	local press = New "TextButton" { Name = "Look", Text = "", AutoButtonColor = false, Selectable = false, BackgroundTransparency = 1, Size = scale(1, 1), ZIndex = 3, Parent = picture }
	press.Activated:Connect(actions.inside)

	local name = Kit.text(30, { Name = "Title", Text = crate.Name })
	local price = Kit.text(20, { Name = "Price", Text = `{Kit.comma(crate.Points)} SP`, TextXAlignment = Enum.TextXAlignment.Right })
	local foot = Kit.foot(64)
	foot.AnchorPoint, foot.BackgroundTransparency = Vector2.zero, 1
	local words = New "Frame" { Name = "Words", BackgroundTransparency = 1, Size = scale(1, 1), Parent = foot, name, price }
	local about = Kit.text(14, { Name = "About", Text = string.match(crate.Description, "^[^%.]+%.") or crate.Description, TextColor3 = Color3.fromRGB(214, 217, 222), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3 })
	about.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)
	local knives = Kit.text(15, {
		Name = "Knives",
		Text = knifeWords(crate),
		TextColor3 = if crate.Knives then Rarities.Mythic.Color else Kit.Soft,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	})
	local tiles = {}
	for i, id in samples(crate) do
		local tile = ItemTile.new({ name = "Sample", foot = false, still = true, flat = true })
		tile.set(Config.describe({ Type = "skin", Id = id, Chance = 0 }))
		tile.tone(Rarities[Skins.All[id].Rarity].Color)
		tile.frame.ZIndex = 3
		tiles[i] = tile
	end
	local badge = Kit.text(15, {
		Name = "Badge",
		BackgroundColor3 = Parts.White,
		BackgroundTransparency = 0,
		TextColor3 = Parts.Black,
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
		ZIndex = 4,
		New "UIPadding" { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) },
		New "UIScale" {},
	})
	local inside, main = Kit.button("SEE WHAT'S INSIDE", false, 18), Kit.button("", true, 21)
	inside.button.Activated:Connect(actions.inside)
	inside.frame.ZIndex, main.frame.ZIndex = 4, 4
	local robux: any = nil
	if crate.ProductId ~= 0 then
		robux = Kit.button(ROBUX, false, 20)
		robux.frame.ZIndex = 4
		robux.button.Activated:Connect(actions.buyRobux)
	end
	local edge, rim = Kit.rim(2)
	local wash = New "Frame" {
		Name = "Wash",
		Size = scale(1, 1),
		BackgroundColor3 = crate.Color,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0.72, 0.3, 0.42, 0.7, 0.95, 1, 1) },
	}
	local frame: Frame = New "Frame" {
		Name = crate.Id,
		BackgroundColor3 = Color3.fromRGB(17, 19, 23),
		BackgroundTransparency = 0.12,
		ClipsDescendants = true,
		wash,
		picture,
		foot,
		about,
		knives,
		badge,
		inside.frame,
		main.frame,
		edge,
	}
	for _, tile in tiles do
		tile.frame.Parent = frame
	end
	Button.animate(inside.button)
	Button.animate(main.button)
	if robux then
		robux.frame.Parent = frame
		Button.animate(robux.button)
	end
	frame.MouseEnter:Connect(function()
		rim.Color, rim.Transparency = Parts.White, 0
	end)
	frame.MouseLeave:Connect(function()
		rim.Color, rim.Transparency = Parts.Line, Kit.Faint
	end)

	local card = { frame = frame }
	local owned, may = 0, true
	local at = offset(0, 0)

	function card.fit(width: number, height: number, small: boolean)
		frame.Size = offset(width, height)
		local pad, gap = if small then 8 else 18, if small then 5 else 8
		local press1, press2 = if small then 32 else 52, if small then 26 else 42
		local across = width - pad * 2
		local y = height - pad - press1
		at = offset(pad, y)
		main.frame.Position, main.frame.Size = at, offset(if robux then across * 0.62 else across, press1)
		main.label.TextSize = if small then 14 else 19
		if robux then
			robux.frame.Position, robux.frame.Size = offset(pad + across * 0.62 + gap, y), offset(across * 0.38 - gap, press1)
			robux.label.TextSize = if small then 13 else 16
		end
		y -= gap + press2
		inside.frame.Position, inside.frame.Size = offset(pad, y), offset(across, press2)
		inside.label.TextSize = if small then 11 else 13
		local line = if small then 32 else 38
		-- what doesn't fit is left out: first the samples, then the words
		local withSamples, withWords = not small and height >= 700, not small and height >= 460
		if withSamples then
			local each = math.floor((across - gap * 2 * (SAMPLES - 1)) / SAMPLES)
			local tall = math.floor(each * 1.15)
			y -= 16 + tall
			for i, tile in tiles do
				tile.frame.Position = offset(pad + (i - 1) * (each + gap * 2), y)
				tile.fit(each, tall, 0, 12)
			end
			y -= 12
		else
			y -= if small then 6 else 16
		end
		for _, tile in tiles do
			tile.frame.Visible = withSamples
		end
		about.Visible, knives.Visible = withWords, withSamples
		if withSamples then
			y -= 34
			knives.Position, knives.Size, knives.TextSize = offset(pad, y), offset(across, 34), 13
			y -= 4
		end
		if withWords then
			y -= 40
			about.Position, about.Size = offset(pad, y), offset(across, 40)
			y -= 6
		end
		y -= line
		foot.Position, foot.Size = offset(0, y), UDim2.new(1, 0, 0, line)
		words.Position, words.Size = offset(pad, 0), UDim2.new(1, -pad * 2, 1, 0)
		name.TextSize, price.TextSize = if small then 17 else 26, if small then 12 else 15
		picture.Position, picture.Size = offset(pad * 0.5, if small then 4 else 12), offset(width - pad, y - (if small then 6 else 20))
		badge.TextSize = if small then 11 else 13
		badge.Position, badge.Size = offset(0, if small then 16 else 20), offset(0, if small then 19 else 26)
	end

	local function draw()
		badge.Visible, price.Visible = owned > 0, owned > 0 -- (or the button says what it costs)
		badge.Text = `YOU OWN {owned}`
		local can = may or owned > 0
		main.label.Text = if owned > 0 then "OPEN" elseif may then `{Kit.comma(crate.Points)} SP` else "UNAVAILABLE"
		main.button.BackgroundTransparency = if can then 0 else 0.6
		if robux then
			robux.frame.Visible = may
		end
	end

	-- How many the player owns. The badge jumps when that goes up.
	function card.count(count: number)
		if count > owned then
			local grow = badge:FindFirstChildOfClass("UIScale") :: UIScale
			grow.Scale = 1.4
			TweenService:Create(grow, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		owned = count
		draw()
	end

	-- Whether they may buy cases at all.
	function card.allowed(allowed: boolean)
		may = allowed
		draw()
	end

	function card.robux(amount: number)
		if robux then
			robux.label.Text = `{ROBUX} {amount}`
		end
	end

	-- The main button turns red for a moment: it couldn't be done.
	function card.refuse()
		main.button.BackgroundColor3 = Kit.Bad
		TweenService:Create(main.button, TweenInfo.new(0.6), { BackgroundColor3 = Parts.White }):Play()
		for i = 1, 6 do
			main.frame.Position = at + offset(if i % 2 == 0 then 6 else -6, 0)
			task.wait(0.035)
		end
		main.frame.Position = at
	end

	main.button.Activated:Connect(function()
		if owned > 0 then
			actions.open()
		elseif may then
			actions.buy()
		end
	end)
	draw()
	return card
end

return CrateCard
