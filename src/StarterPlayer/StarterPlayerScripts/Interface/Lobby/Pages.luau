-- Moving between the menu's pages with the bar along the top (Stage), and the points and the level on it.
local Players = game:GetService("Players")

local Crates = require(script.Parent.Crates) :: any
local Home = require(script.Parent.Home)
local Market = require(script.Parent.Market)
local Play = require(script.Parent.Play)
local PointsShop = require(script.Parent.PointsShop)
local Queue = require(script.Parent.Queue)
local Social = require(script.Parent.Social)
local Stage = require(script.Parent.Stage)
local agents = script.Parent:FindFirstChild("Operators") -- (not everywhere yet)

local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any

local player = Players.LocalPlayer

local Pages = {}

local TITLES = { agents = "Agents", market = "Market", career = "Career" }
local TABS = { locker = "skins", cases = "shop" } -- both are the crates' page

local now = "home"

local function comma(number: number): string
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

-- The career's page: the panel that shows anyone's (Social) goes in `inside`.
local function buildCareer(): (Frame, Frame)
	local size = New "UIScale" {}
	local inside = New "Frame" { Name = "Inside", BackgroundTransparency = 1, size }
	local page = New "Frame" { Name = "CareerPage", BackgroundTransparency = 1, Visible = false, inside }
	Stage.arranged(function()
		size.Scale = Stage.scale
		inside.Size = UDim2.fromScale(1 / Stage.scale, 1 / Stage.scale)
	end)
	New "ScreenGui" {
		Name = "Career",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		page,
	}
	return page, inside
end

function Pages.start(_self)
	local nav = Stage.nav
	local pages: { [string]: GuiObject } = { home = Home.build(), play = Play.build(), market = Market.build(), cases = Crates.build() }
	pages.locker = pages.cases
	local careerInside: Frame
	pages.career, careerInside = buildCareer()
	if agents then
		pages.agents = (require(agents) :: any).build()
	end
	local closeCareer: (() -> ())? = nil
	local note = ""

	local function title()
		if now == "home" then
			Stage.window(nil)
		elseif now == "play" then
			Stage.window(Play.title())
		elseif TABS[now] then
			Stage.window(Crates.title())
		else
			Stage.window(TITLES[now], note)
		end
	end
	local show: (string, string?) -> ()
	function show(name: string, mode: string?)
		if not pages[name] then
			Stage.news("COMING SOON", 3)
			return
		end
		if closeCareer then
			local close = closeCareer
			closeCareer = nil
			close()
		end
		now = name
		for _, page in pages do
			page.Visible = page == pages[name]
		end
		if TABS[name] then
			Crates.tab(TABS[name])
		end
		if mode then
			Play.choose(mode)
		end
		if name == "career" then
			closeCareer = Social.careerIn(careerInside, function()
				if closeCareer then -- closed by its own button
					closeCareer = nil
					show("home")
				end
			end)
			if not closeCareer then
				Stage.news("STILL LOADING, TRY AGAIN", 3)
			end
		end
		nav.select(name)
		title()
	end
	Crates.onTitle = function(tab: string) -- it goes from the one to the other by itself, too
		if pages.cases.Visible then
			now = if tab == "skins" then "locker" else "cases"
			nav.select(now)
			title()
		end
	end
	Crates.onSell = function(skin: number)
		show("market")
		Market.sell(skin)
	end
	Crates.onSkins = Home.skins
	Home.onOpen = show
	nav.onTab = show
	nav.onPlus = PointsShop.open
	Stage.arranged(function()
		for name, page in pages do
			if name ~= "home" and name ~= "play" then
				Stage.place(page)
			end
		end
	end)
	Queue.changed(function()
		nav.queue(Queue.time())
		if now == "play" then
			title()
		end
	end)
	Social.changed(function()
		if now == "play" then
			title()
		end
	end)
	show("home")

	-- the rest needs the menu's data, which only DataService makes
	local data = player:WaitForChild("PlayerData", 10) :: any
	if not data then
		return
	end
	local function refresh()
		local level, xp, max = data.AccountLevel.Value, data.AccountXP.Value, data.MaxAccountXP.Value
		note = `{comma(data.SeigePoints.Value)} SP`
		nav.points(note)
		Crates.points(data.SeigePoints.Value)
		nav.level(level, xp / math.max(max, 1))
		Home.level(level, xp, max, comma)
		title()
	end
	for _, value in data:GetChildren() do
		value.Changed:Connect(refresh)
	end
	refresh()
end

return Pages
