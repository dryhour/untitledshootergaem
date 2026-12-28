-- Moving between the menu's pages with the bar along the top (Stage), and the points and the level on it.
local Players = game:GetService("Players")

local Career = require(script.Parent.Career)
local Crates = require(script.Parent.Crates) :: any
local Home = require(script.Parent.Home)
local Market = require(script.Parent.Market)
local Play = require(script.Parent.Play)
local PointsShop = require(script.Parent.PointsShop)
local Queue = require(script.Parent.Queue)
local Roster = require(script.Parent.Roster)
local Settings = require(script.Parent.Settings)
local Social = require(script.Parent.Social)
local Stage = require(script.Parent.Stage)

local player = Players.LocalPlayer

local Pages = {}

local TABS = { locker = "skins", cases = "shop" } -- both are the crates' page

local ORDER = { "home", "agents", "locker", "play", "cases", "market", "career", "settings" } -- as the bar along the top has them

local now = "home"
local pages: { [string]: GuiObject } = {}

-- For a controller (PadMenu): the page that is open, its frame, and the one before or after it.
function Pages.now(): string
	return now
end

function Pages.frame(): GuiObject?
	return pages[now]
end

-- What X goes through: the tabs in the header, or the page's own.
function Pages.tabs(): any
	return Stage.tabs() or (if now == "settings" then Settings.sections elseif now == "agents" then Roster.tabs() else nil)
end

function Pages.show(name: string)
	if Stage.nav.onTab then
		Stage.nav.onTab(name)
	end
end

function Pages.step(way: number)
	Pages.show(ORDER[((table.find(ORDER, now) or 1) - 1 + way) % #ORDER + 1])
end

local function comma(number: number): string
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

function Pages.start(_self)
	local nav = Stage.nav
	pages = { home = Home.build(), play = Play.build(), market = Market.build(), career = Career.build(), cases = Crates.build(), agents = Roster.build(), settings = Settings.build() }
	pages.locker = pages.cases

	local function title()
		if now == "home" then
			Stage.window(nil)
		elseif now == "play" then
			Stage.window(Play.title())
		elseif TABS[now] then
			Stage.window(Crates.title())
		elseif now == "market" then
			Stage.window(Market.title())
		elseif now == "career" then
			Stage.window(Career.title())
		elseif now == "agents" then
			Stage.window(Roster.title())
		elseif now == "settings" then
			Stage.window(Settings.title())
		end
	end
	local show: (string, string?) -> ()
	function show(name: string, mode: string?) -- `mode`: of PLAY, or the agent whose page it is
		now = name
		for _, page in pages do
			page.Visible = page == pages[name]
		end
		if TABS[name] then
			Crates.tab(TABS[name])
		end
		if mode and name == "play" then
			Play.choose(mode)
		elseif name == "career" then
			Career.open()
		elseif name == "agents" then
			Roster.open(mode)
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
	for name, page in { market = Market, agents = Roster, settings = Settings } :: { [string]: any } do
		page.onTitle = function()
			if now == name then
				title()
			end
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
		if now == "career" or now == "agents" then
			title() -- a phone's is another width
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
		local note = `{comma(data.SeigePoints.Value)} SP`
		nav.points(note)
		PointsShop.points(note)
		Career.xp(xp, max)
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
