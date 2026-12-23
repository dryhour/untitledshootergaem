-- The window that sells Seige Points for Robux, opened by the + by the points (Pages). PointsService gives them.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local PointsShop = {}

local CARD = Vector2.new(220, 190)
local GAP = 14
local SIZE = Vector2.new(CARD.X * 4 + GAP * 3 + 40, CARD.Y + 100)

local gui: ScreenGui? = nil
local window: Frame -- the panel in it

local function comma(number: number): string
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

local function build(): ScreenGui
	local Config = require(ReplicatedStorage.Shared:WaitForChild("MenuConfig")) :: any
	local components = script.Parent.Parent:WaitForChild("Components")
	local New = require(components:WaitForChild("New")) :: any
	local Parts = require(components:WaitForChild("Parts")) :: any
	local Style = require(components:WaitForChild("Crates"):WaitForChild("Style")) :: any

	local screen = New "ScreenGui" {
		Name = "PointsShop",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 20,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}
	-- dims the menu and keeps clicks off it
	local shade = New "TextButton" {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		Text = "",
		AutoButtonColor = false,
		Modal = true,
		Parent = screen,
	}
	local scale = New "UIScale" {}
	local panel = Style.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
		BackgroundTransparency = 0.05,
		Active = true,
		scale,
	})
	panel.Parent = shade
	window = panel

	Style.text(22, { Text = "GET SEIGE POINTS", Position = UDim2.fromOffset(20, 18), Size = UDim2.new(1, -80, 0, 26), Parent = panel })
	Style.text(13, {
		Text = "BIGGER BUNDLES GIVE MORE FOR EACH ROBUX",
		TextColor3 = Style.Soft,
		Position = UDim2.fromOffset(20, 46),
		Size = UDim2.new(1, -40, 0, 18),
		Parent = panel,
	})
	local close = Style.button("X", false, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(34, 34),
		Parent = panel,
	})
	close.Activated:Connect(function()
		panel.Visible = false -- so that it grows out again next time (Pop)
		screen.Enabled = false
	end)

	local grid = New "Frame" {
		Position = UDim2.fromOffset(20, 80),
		Size = UDim2.new(1, -40, 1, -100),
		BackgroundTransparency = 1,
		New "UIGridLayout" {
			CellSize = UDim2.fromOffset(CARD.X, CARD.Y),
			CellPadding = UDim2.fromOffset(GAP, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
		Parent = panel,
	}

	local prices: { number } = {} -- what each bundle really costs, as far as is known
	local bonuses: { TextLabel } = {}
	for place, bundle in Config.Bundles do
		prices[place] = bundle.Robux
		local card = Style.panel({ LayoutOrder = place, BackgroundTransparency = 0.6, Parent = grid })
		local function line(size: number, y: number, height: number, text: string, color: Color3)
			return Style.text(size, {
				Text = text,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(0, y),
				Size = UDim2.new(1, 0, 0, height),
				Parent = card,
			})
		end
		line(34, 30, 40, comma(bundle.Points), Parts.White)
		line(13, 72, 18, "SEIGE POINTS", Style.Soft)
		bonuses[place] = line(15, 104, 20, "", Style.Good)
		local buy = Style.button("", true, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -10),
			Size = UDim2.new(1, -20, 0, 40),
			TextSize = 16,
			Parent = card,
		})
		buy.Text = if bundle.ProductId == 0 then "COMING SOON" else `{comma(bundle.Robux)} ROBUX`
		buy.Activated:Connect(function()
			if bundle.ProductId ~= 0 then
				MarketplaceService:PromptProductPurchase(player, bundle.ProductId)
			end
		end)
		if bundle.ProductId ~= 0 then
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, bundle.ProductId, Enum.InfoType.Product)
				if ok and info.PriceInRobux then
					prices[place] = info.PriceInRobux
					buy.Text = `{comma(info.PriceInRobux)} ROBUX`
					PointsShop.compare(Config.Bundles, prices, bonuses)
				end
			end)
		end
	end
	PointsShop.compare(Config.Bundles, prices, bonuses)

	local function fit()
		local room = screen.AbsoluteSize
		if room.X > 0 and room.Y > 0 then
			scale.Scale = math.min(room.X / (SIZE.X + 40), room.Y / (SIZE.Y + 40), 1.6)
		end
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	screen.Parent = player:WaitForChild("PlayerGui")
	fit()
	return screen
end

-- How many more points each Robux gets than in the first bundle.
function PointsShop.compare(bundles: { any }, prices: { number }, labels: { TextLabel })
	local base = bundles[1].Points / prices[1]
	for place, label in labels do
		local more = math.floor((bundles[place].Points / prices[place] / base - 1) * 100 + 0.5)
		label.Text = if more > 0 then `{more}% MORE FOR YOUR ROBUX` else ""
	end
end

function PointsShop.open()
	local screen = gui or build()
	gui = screen
	screen.Enabled = true
	local Pop = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Pop")) :: any
	Pop.open(window, UDim2.fromOffset(SIZE.X, SIZE.Y))
end

return PointsShop
