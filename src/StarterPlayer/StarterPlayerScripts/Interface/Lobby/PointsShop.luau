-- The window that sells Seige Points for Robux, opened by the + by the points (Pages). PointsService gives them.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Config = require(Shared:WaitForChild("MenuConfig")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local Pop = require(components:WaitForChild("Pop")) :: any
local Kit = require(components:WaitForChild("Menu"):WaitForChild("Kit")) :: any
local Pictures = require(components:WaitForChild("Menu"):WaitForChild("Pictures")) :: any
local Layers = require(components:WaitForChild("Menu"):WaitForChild("Layers")) :: any
local Stage = require(script.Parent.Stage)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local ROOM = 26 -- for the lines round the window, which stick out

local player = Players.LocalPlayer

local PointsShop = {}

type Card = { frame: Frame, foot: Frame, more: TextLabel, amount: TextLabel, words: TextLabel, price: TextLabel, picture: ImageLabel, robux: number }

local gui: ScreenGui? = nil
local box: Frame -- the window
local full = UDim2.new() -- how big it is
local balance: TextLabel
local have = ""

-- How many more points each Robux gets than in the first bundle.
local function compare(cards: { Card })
	local base = Config.Bundles[1].Points / cards[1].robux
	for place, card in cards do
		local more = math.floor((Config.Bundles[place].Points / card.robux / base - 1) * 100 + 0.5)
		card.more.Text = if more > 0 then `+{more}% MORE` else ""
		card.more.Visible = more > 0
	end
end

local function newCard(place: number, bundle: any): Card
	local best = place == #Config.Bundles
	local more = Kit.text(16, {
		Name = "More",
		TextColor3 = Parts.Black,
		BackgroundColor3 = Kit.Gold,
		BackgroundTransparency = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 6,
		New "UIPadding" { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) },
	})
	local amount = Kit.text(70, { Name = "Amount", Text = Kit.comma(bundle.Points), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	amount.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	local picture = New "ImageLabel" { Name = "Picture", Image = Pictures.Bundles[place] or Pictures.Coin, AnchorPoint = Vector2.new(0.5, 0), ScaleType = Enum.ScaleType.Fit, ZIndex = 4 }
	local words = Kit.text(17, { Name = "Words", Text = "SEIGE POINTS", TextColor3 = Kit.Gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	local price = Kit.text(24, { Name = "Price", Text = if bundle.ProductId == 0 then "COMING SOON" else `{Kit.comma(bundle.Robux)} ROBUX`, TextXAlignment = Enum.TextXAlignment.Center })
	local foot: Frame = New "Frame" { Name = "Foot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), BackgroundColor3 = if best then Kit.Gold else Parts.Black, BackgroundTransparency = if best then 0 else 0.35, ZIndex = 6, price }
	if best then
		price.TextColor3 = Parts.Black
	else
		Kit.line(0.55).Parent = foot
	end
	local edge, rim = Kit.rim(2)
	local frame, button = Kit.pressable(`Bundle{place}`, {
		BackgroundColor3 = Parts.White,
		ClipsDescendants = true,
		Kit.black(),
		Kit.dots(0.86),
		Kit.wash(Kit.Gold, if best then 0.5 else 0.26),
		Kit.halo(if best then 0.6 else 0.8),
		picture,
		more,
		amount,
		words,
		foot,
		edge,
	})
	Button.animate(button)
	local function light(on: boolean)
		rim.Color, rim.Transparency = if on then Parts.White elseif best then Kit.Gold else Parts.Line, if on or best then 0 else 0.7
	end
	light(false)
	for signal, on in { [button.MouseEnter] = true, [button.SelectionGained] = true, [button.MouseLeave] = false, [button.SelectionLost] = false } do
		signal:Connect(function()
			light(on)
		end)
	end
	button.Activated:Connect(function()
		if bundle.ProductId ~= 0 then
			MarketplaceService:PromptProductPurchase(player, bundle.ProductId)
		end
	end)
	return { frame = frame, foot = foot, more = more, amount = amount, words = words, price = price, picture = picture, robux = bundle.Robux }
end

local function close()
	box.Visible = false; -- so that it grows out again next time (Pop)
	(gui :: ScreenGui).Enabled = false
end

local function build(): ScreenGui
	local header = Kit.header()
	header.title.Text, header.note.Text = "GET SEIGE POINTS", have
	balance = header.note
	local coin = New "ImageLabel" { Name = "Coin", Image = Pictures.Coin, AnchorPoint = Vector2.new(1, 0.5), Parent = balance }
	local function beside() -- left of how many they have
		local size = math.ceil(balance.TextSize * 1.4)
		coin.Size, coin.Position = offset(size, size), UDim2.new(1, -math.ceil(balance.TextBounds.X / Stage.scale) - 7, 0.5, 0)
	end
	balance:GetPropertyChangedSignal("TextBounds"):Connect(beside)
	balance.TextTransparency = 0
	header.title.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	local corner, cross = Kit.close(28)
	corner.Parent = header.frame
	Button.animate(cross)
	cross.Activated:Connect(close)
	local panel = Kit.card({ Name = "Window", BackgroundTransparency = 0.02, Kit.halo() })
	local inner = Kit.holder("Inner", { AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), panel, header.frame })
	box = Kit.holder("Box", { Active = true, AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Visible = false, inner })
	Layers.add(box, close, "CLOSE")
	local cards: { Card } = {}
	for place, bundle in Config.Bundles do
		cards[place] = newCard(place, bundle)
		cards[place].frame.Parent = panel
		if bundle.ProductId ~= 0 then
			task.spawn(function() -- what it really costs
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, bundle.ProductId, Enum.InfoType.Product)
				if ok and info.PriceInRobux then
					cards[place].robux = info.PriceInRobux
					cards[place].price.Text = `{Kit.comma(info.PriceInRobux)} ROBUX`
					compare(cards)
				end
			end)
		end
	end
	compare(cards)

	local zoom = New "UIScale" {}
	local canvas = Kit.holder("Canvas", { zoom, box })
	-- dims the menu and keeps clicks off it
	local shade = New "TextButton" {
		Name = "Shade",
		Size = scale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		BackgroundTransparency = 0.3,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Modal = true,
	}
	shade.Activated:Connect(close)
	local screen: ScreenGui = New "ScreenGui" {
		Name = "PointsShop",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 20,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Enabled = false,
		shade,
		canvas,
	}
	Stage.arranged(function()
		local small = Stage.small
		zoom.Scale = Stage.scale
		canvas.Size = scale(1 / Stage.scale, 1 / Stage.scale)
		local width, height = math.min(Stage.width - 40, 1080), if small then 272 else 540
		local tall, pad, between = if small then 40 else 84, if small then 12 else 30, if small then 8 else 14
		full = offset(width + ROOM * 2, height + ROOM * 2)
		inner.Size = offset(width, height)
		if box.Visible then
			box.Size = full
		end
		header.frame.Position, header.frame.Size = offset(pad, 0), offset(width - pad * 2, tall)
		header.fit(tall, small, false)
		local size = if small then 24 else 28
		corner.Size, corner.Position = offset(size, size), offset(width - pad * 2 - size, (tall - size) / 2)
		header.note.Size = UDim2.new(0.6, -size - (if small then 10 else 18), 1, 0)
		panel.Size = offset(width, height)
		local each = (width - pad * 2 - between * (#cards - 1)) / #cards
		for place, card in cards do
			card.frame.Position, card.frame.Size = offset(math.floor(pad + (place - 1) * (each + between)), tall), offset(math.floor(each), height - tall - pad)
			card.foot.Size = UDim2.new(1, if small then -12 else -28, 0, if small then 34 else 50)
			card.foot.Position = UDim2.new(0.5, 0, 1, if small then -6 else -14)
			local high = height - tall - pad
			local under = if small then 44 else 78 -- the button's
			card.more.Position, card.more.Size, card.more.TextSize = offset(0, 0), offset(0, if small then 15 else 26), if small then 9 else 14
			card.words.Position, card.words.Size, card.words.TextSize = offset(0, high - under - (if small then 14 else 24)), UDim2.new(1, 0, 0, if small then 12 else 18), if small then 9 else 14
			card.amount.TextSize = if small then 22 else 46
			card.amount.Position, card.amount.Size = offset(0, high - under - (if small then 38 else 72)), UDim2.new(1, 0, 0, if small then 24 else 48)
			local from = if small then 12 else 26
			card.picture.Position, card.picture.Size = UDim2.new(0.5, 0, 0, from), UDim2.new(if small then 0.86 else 0.92, 0, 0, high - under - (if small then 40 else 78) - from)
			card.price.TextSize = if small then 14 else 16
		end
	end)
	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

-- How many they have, as the bar along the top says it.
function PointsShop.points(text: string)
	have = (string.gsub(text, " SP$", "")) -- (the coin says what they are)
	if gui then
		balance.Text = have
	end
end

function PointsShop.open()
	local screen = gui or build()
	gui = screen
	screen.Enabled = true
	Pop.open(box, full)
end

return PointsShop
