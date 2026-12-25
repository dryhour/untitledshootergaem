-- Moving between the menu's pages, and the points, level and XP along the top.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Crates = require(script.Parent.Crates)
local Market = require(script.Parent.Market)
local PointsShop = require(script.Parent.PointsShop)
local Parts = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Parts"))

local player = Players.LocalPlayer

local Pages = {}

local function comma(number: number): string
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

-- The Career page isn't in the place, so it is made here.
local function buildCareer(body: Frame): (Frame, TextLabel)
	local page = Instance.new("Frame")
	page.Name = "CareerPage"
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.Visible = false

	local text = Instance.new("TextLabel")
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromOffset(360, 220)
	text.BackgroundColor3 = Color3.new(0, 0, 0)
	text.BackgroundTransparency = 0.7
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextSize = 22
	text.LineHeight = 1.5
	Parts.fit().Parent = text
	text.Parent = page
	page.Parent = body
	return page, text
end

-- The Crates button isn't in the place either: a copy of the Market one, after it, with room made in the row.
local function addCratesButton(row: any): TextButton
	local market = row:WaitForChild("MarketplaceButton")
	local divider = row:WaitForChild("JDivider"):Clone()
	divider.Name = "NDivider" -- the row is in order of name
	local button = market:Clone()
	button.Name = "OpenCratesButton"
	button.Text = "CASES"
	-- Intro may have hidden the Market one just before this copied it, so they fade in together
	market:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		button.TextTransparency = market.TextTransparency
	end)
	row.Size = UDim2.new(row.Size.X.Scale * 1.5, row.Size.X.Offset, row.Size.Y.Scale, row.Size.Y.Offset)
	for _, each in { row:WaitForChild("HomeButton"), market, button } do
		each.Size = UDim2.fromScale(1 / 3, 1)
		local normal = each.TextSize
		local function fit() -- as big as it was, or smaller where three don't fit
			each.TextSize = math.min(normal, row.AbsoluteSize.X / 3 / 4.4)
		end
		row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	end
	divider.Parent = row
	button.Parent = row
	return button
end

function Pages.start(_self)
	local main = player:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main")
	local nav = main:WaitForChild("NavBar")
	local body = main:WaitForChild("Body")
	local row1 = body:WaitForChild("HomePage"):WaitForChild("LeftFloat"):WaitForChild("Row1Buttons")
	local row2 = row1.Parent:WaitForChild("Row2Buttons")

	local career, careerText = buildCareer(body)
	local pages = { home = body.HomePage, market = Market.build(), career = career, crates = Crates.build() }
	local function show(name: string)
		for other, page in pages do
			page.Visible = other == name
		end
	end
	local buttons = {
		[nav:WaitForChild("Buttons"):WaitForChild("HomeButton")] = "home",
		[nav.Buttons:WaitForChild("MarketplaceButton")] = "market",
		[addCratesButton(nav.Buttons)] = "crates",
		[row2:WaitForChild("ShopButton")] = "market",
		[row2:WaitForChild("CareerButton")] = "career",
	}
	for button, page in buttons do
		button.Activated:Connect(function()
			show(page)
		end)
	end
	show("home")

	-- the rest needs the menu's data, which only DataService makes
	local data = player:WaitForChild("PlayerData", 10)
	if not data then
		return
	end
	local points = nav:WaitForChild("SeigePoints")
	points:WaitForChild("TextButton").Activated:Connect(function()
		PointsShop.open()
	end)

	local bar = nav:WaitForChild("Frame")
	local fill = bar:WaitForChild("Frame"):WaitForChild("Frame")
	local function refresh()
		local level, xp, max = data.AccountLevel.Value, data.AccountXP.Value, data.MaxAccountXP.Value
		points.Text = `{comma(data.SeigePoints.Value)} SP`
		bar.TextLabel.Text = `LVL. {level}`
		TweenService:Create(fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(xp / max, 0, 1), 1) }):Play()
		careerText.Text = `{player.DisplayName}\nLevel {level}\nXP {comma(xp)} / {comma(max)}\n{comma(data.SeigePoints.Value)} Seige Points`
	end
	for _, value in data:GetChildren() do
		value.Changed:Connect(refresh)
	end
	refresh()
end

return Pages
