-- Moving between the menu's pages with the bar along the top (Stage), and the points and the level on it.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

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
	return Stage.tabs() or (if now == "settings" then Settings.sections else nil)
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

-- From one page to another they slide past, the way the bar along the top has them.
local moving: { Tween } = {}

local function rest(page: GuiObject) -- where it belongs
	if page == pages.home or page == pages.play then
		page.Position = UDim2.new()
	else
		Stage.place(page)
	end
end

-- Which side a page is on: 1 is the right.
local function way(from: string, to: string): number
	if from == to then
		return 0
	elseif from == "ranked" or to == "ranked" then -- (it is a part of PLAY)
		local other = if from == "ranked" then to else from
		if other == "play" then
			return if to == "ranked" then 1 else -1
		end
		from, to = if from == "ranked" then "play" else from, if to == "ranked" then "play" else to
	end
	return if (table.find(ORDER, to) or 1) > (table.find(ORDER, from) or 1) then 1 else -1
end

local function turn(before: GuiObject?, side: number)
	for _, tween in moving do
		tween:Cancel()
	end
	table.clear(moving)
	local new = pages[now]
	local old = if side ~= 0 and before ~= new then before else nil
	for _, page in pages do
		page.Visible = page == new or page == old
		rest(page)
	end
	if not old then
		return
	end
	local by = UDim2.fromScale(side, 0)
	local gone = TweenService:Create(old, Stage.SLIDE, { Position = old.Position - by })
	local come = TweenService:Create(new, Stage.SLIDE, { Position = new.Position })
	new.Position += by
	gone.Completed:Connect(function(how)
		if how == Enum.PlaybackState.Completed then
			old.Visible = false
			rest(old)
		end
	end)
	table.insert(moving, gone)
	table.insert(moving, come)
	gone:Play()
	come:Play()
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
	function show(name: string, mode: string?) -- `mode`: of PLAY
		local side, before = way(now, name), pages[now]
		if now == "agents" and name ~= now then
			Roster.leave()
		end
		now, Stage.at = name, name
		turn(before, side)
		if TABS[name] then
			Crates.tab(TABS[name], if before == pages[name] then side else 0)
		end
		if mode and name == "play" then
			Play.choose(mode)
		elseif name == "career" then
			Career.open()
		elseif name == "agents" then
			Roster.open()
		end
		nav.select(name)
		title()
		if side ~= 0 then
			Stage.slide(side)
		end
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
		turn(nil, 0)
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
		nav.level(level, xp, max)
		title()
	end
	for _, value in data:GetChildren() do
		value.Changed:Connect(refresh)
	end
	refresh()
end

return Pages
