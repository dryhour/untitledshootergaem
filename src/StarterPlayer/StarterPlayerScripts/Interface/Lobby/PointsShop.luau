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
local Layers = require(components:WaitForChild("Menu"):WaitForChild("Layers")) :: any
local Stage = require(script.Parent.Stage)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local ROOM = 4 -- for the lines round the window, which stick out

local player = Players.LocalPlayer

local PointsShop = {}

type Card = { frame: Frame, foot: Frame, more: TextLabel, amount: TextLabel, words: TextLabel, price: TextLabel, robux: number }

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
		card.more.Text = if more > 0 then `{more}% MORE FOR YOUR ROBUX` else ""
	end
end

local function newCard(place: number, bundle: any): Card
	local best = place == #Config.Bundles
	local more = Kit.text(16, { Name = "More", TextColor3 = Kit.Good, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	local amount = Kit.text(70, { Name = "Amount", Text = Kit.comma(bundle.Points), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	local words = Kit.text(17, { Name = "Words", Text = "SEIGE POINTS", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	local price = Kit.text(24, { Name = "Price", Text = if bundle.ProductId == 0 then "COMING SOON" else `{Kit.comma(bundle.Robux)} ROBUX`, TextXAlignment = Enum.TextXAlignment.Center })
	local foot = Kit.foot(76)
	price.Parent = foot
	local edge, rim = Kit.rim(4)
	local glow = Parts.cardGlow(1.2)
	glow.ImageTransparency = 0.94 - place * 0.03 -- the more there are, the brighter
	local frame, button = Kit.pressable(`Bundle{place}`, {
		BackgroundTransparency = 0.25,
		ClipsDescendants = true,
		glow,
		Kit.marks(12),
		more,
		amount,
		words,
		foot,
		edge,
	})
	Button.animate(button)
	local function light(on: boolean)
		rim.Color, rim.Transparency = if on or best then Parts.White else Parts.Line, if on or best then 0 else 0.5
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
	return { frame = frame, foot = foot, more = more, amount = amount, words = words, price = price, robux = bundle.Robux }
end

local function close()
	box.Visible = false; -- so that it grows out again next time (Pop)
	(gui :: ScreenGui).Enabled = false
end

local function build(): ScreenGui
	local header = Kit.header()
	header.title.Text, header.note.Text = "Get Seige Points", have
	header.frame.BackgroundTransparency = 0.05
	balance = header.note
	local corner, cross = Kit.close(36)
	corner.Parent = header.frame
	Button.animate(cross)
	cross.Activated:Connect(close)
	local panel = Kit.panel({ Name = "Window", BackgroundTransparency = 0.12 }, 0.24)
	local inner = Kit.holder("Inner", { AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), header.frame, panel })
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
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
		shade,
		canvas,
	}
	Stage.arranged(function()
		local small = Stage.small
		zoom.Scale = Stage.scale
		canvas.Size = scale(1 / Stage.scale, 1 / Stage.scale)
		local width, height = math.min(Stage.width - 40, 1200), if small then 300 else 600
		local tall, gap, pad, between = if small then 36 else 60, if small then 6 else 10, if small then 10 else 25, if small then 8 else 16
		full = offset(width + ROOM * 2, height + ROOM * 2)
		inner.Size = offset(width, height)
		if box.Visible then
			box.Size = full
		end
		header.frame.Size = offset(width, tall)
		header.fit(tall, small, false)
		local size = if small then 24 else 36
		corner.Size, corner.Position = offset(size, size), offset(width - size - (if small then 8 else 24), (tall - size) / 2)
		header.note.Size = UDim2.new(0.6, -size - (if small then 20 else 42), 1, 0)
		panel.Position, panel.Size = offset(0, tall + gap), offset(width, height - tall - gap)
		local each = (width - pad * 2 - between * (#cards - 1)) / #cards
		for place, card in cards do
			card.frame.Position, card.frame.Size = offset(math.floor(pad + (place - 1) * (each + between)), pad), offset(math.floor(each), height - tall - gap - pad * 2)
			card.foot.Size = UDim2.new(1, 0, 0, if small then 40 else 76)
			card.more.Position, card.more.Size, card.more.TextSize = scale(0, 0.09), scale(1, 0.06), if small then 9 else 16
			card.amount.Position, card.amount.Size, card.amount.TextSize = scale(0, 0.3), scale(1, 0.18), (if small then 34 else 66) + place * (if small then 1 else 3)
			card.words.Position, card.words.Size, card.words.TextSize = scale(0, 0.49), scale(1, 0.06), if small then 11 else 17
			card.price.TextSize = if small then 15 else 24
		end
	end)
	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

-- How many they have, as the bar along the top says it.
function PointsShop.points(text: string)
	have = text
	if gui then
		balance.Text = text
	end
end

function PointsShop.open()
	local screen = gui or build()
	gui = screen
	screen.Enabled = true
	Pop.open(box, full)
end

return PointsShop
