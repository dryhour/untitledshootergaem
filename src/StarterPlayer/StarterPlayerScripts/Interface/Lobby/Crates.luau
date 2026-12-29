-- The cases and the locker: buying cases and what is inside them, opening them on a screen of their own, and putting on the
-- skins that came out of them. The server (CrateService, EquipService) decides everything; this asks it and shows what it answered. Pages shows
-- and hides `Crates.build()`'s frame.
local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Stage = require(script.Parent.Stage)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Config = require(Shared:WaitForChild("CrateConfig")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any

local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Kit = require(components:WaitForChild("Menu"):WaitForChild("Kit")) :: any
local folder = components:WaitForChild("Crates")
local CrateCard = require(folder:WaitForChild("CrateCard")) :: any
local InspectPanel = require(folder:WaitForChild("InspectPanel")) :: any
local OddsPanel = require(folder:WaitForChild("OddsPanel")) :: any
local OpenPanel = require(folder:WaitForChild("OpenPanel")) :: any
local Opening = require(folder:WaitForChild("Opening")) :: any
local SkinFilters = require(folder:WaitForChild("SkinFilters")) :: any
local SkinList = require(folder:WaitForChild("SkinList")) :: any
local SkinPage = require(folder:WaitForChild("SkinPage")) :: any
local WeaponView = require(folder:WaitForChild("WeaponView")) :: any
local Weapons = require(folder:WaitForChild("Weapons")) :: any

local player = Players.LocalPlayer

local Crates = {
	networker = nil :: any,
	equips = nil :: any, -- the same for EquipService
	onTitle = nil :: ((string) -> ())?, -- called with the tab ("shop" or "skins") when what title() says changes
	onSkins = nil :: ((number) -> ())?, -- and with how many skins they have
	onSell = nil :: ((number) -> ())?, -- a skin is to be sold (Market)
}

local NARROW = 128 -- the least a case's card can be wide; more of them than fit are scrolled to

local page: Frame? = nil
local root: Frame
local layer: Frame -- over the whole menu, its bar and the friends too: the lists of filters, a skin up close and the opening
local shop: ScrollingFrame
local inside: any, opener: any, guns: any, gun: any, filters: any
local cards: { [string]: any } = {}
local view = "shop" -- or "inside" a case, "open" (where they are opened), "guns" or one "gun"
local crateOpen: any = nil -- whose inside is shown
local slotOpen: string? = nil -- whose skins are

local owned: { [string]: number } = {}
local points, allowed = 0, true
local mine = { -- their skins, as the server last said. SkinList and SkinPage look in here
	counts = {} :: { [number]: number }, -- how many of each
	slots = {} :: { [string]: { number } }, -- the ones they have for each gun, by Skins.slot
	on = {} :: { [string]: number }, -- what is on, by the same, for the agent the locker shows
	agent = Agents.Order[1] :: string, -- who that is
	total = 0,
}
local everyone: { [string]: number } = {} -- what every agent has on who has nothing else for it
local loadouts: { [string]: { [string]: number } } = {} -- and what each has instead, by id: 0 is no skin
local known = false -- which agent the locker showed last
local busy = false -- waiting for the server, or opening

local function say(text: string)
	Stage.news(text, 3)
end

local function drawSkins()
	if view == "guns" then
		guns.draw()
	elseif view == "gun" then
		gun.draw()
	end
end

local function retitle()
	if Crates.onTitle then
		Crates.onTitle(if view == "guns" or view == "gun" then "skins" else "shop")
	end
end

-- What the locker's agent has on.
local function wear()
	mine.on = table.clone(everyone)
	for slot, id in loadouts[mine.agent] or {} do
		mine.on[slot] = if id ~= 0 then id else nil
	end
end

local function setSkins(skins: { [string]: number }?, on: { [string]: number }, own: any)
	everyone, loadouts = on, own or {}
	wear()
	if skins then
		table.clear(mine.counts)
		table.clear(mine.slots)
		mine.total = 0
		for key, count in skins do
			local id = tonumber(key)
			local slot = id and Skins.slot(id)
			if id and slot then -- (not the starter, which is for nothing in particular)
				mine.counts[id] = count
				mine.slots[slot] = mine.slots[slot] or {}
				table.insert(mine.slots[slot], id)
				mine.total += count
			end
		end
		if Crates.onSkins then
			Crates.onSkins(mine.total)
		end
	end
	drawSkins()
	retitle()
end

-- Asks for their skins again: opening a case, or the market, can have changed them.
local function loadSkins()
	local equips = Crates.equips
	if not equips then
		return
	end
	local ok, skins, on, own, last = pcall(equips.fetch, equips, "ready")
	if ok and skins then
		if not known then
			known = true
			mine.agent = if Agents.All[last] then last else mine.agent
		end
		setSkins(skins, on or {}, own)
	end
end

-- Shows another agent in the locker, and has the server remember them.
local function showAgent(id: string)
	mine.agent, known = id, true
	wear()
	drawSkins()
	retitle()
	if Crates.equips then
		Crates.equips:fire("agent", id)
	end
end

local toggling = false
-- Puts a skin on the locker's agent, or takes it off; for `all`, puts it on everyone who can have it.
local function toggleSkin(id: number, all: boolean?)
	local equips = Crates.equips
	if toggling or not equips then
		return
	end
	toggling = true
	local ok, on, own = pcall(equips.fetch, equips, if all then "everyone" else "toggle", id, if all then nil else mine.agent)
	toggling = false
	if ok and on then
		setSkins(nil, on, own)
	else
		say("COULDN'T DO THAT, TRY AGAIN")
		loadSkins()
	end
end

-- Whether everyone who can have it has it on.
local function isOn(id: number): boolean
	local slot = Skins.slot(id)
	for _, own in loadouts do
		if own[slot] and own[slot] ~= id then
			return false
		end
	end
	return everyone[slot] == id
end

-- Puts a skin that just came out of a case on everyone who can have it, if it isn't already. Returns whether it is on now.
local function equip(id: number): boolean
	if not isOn(id) then
		toggleSkin(id, true)
	end
	return isOn(id)
end

-- Goes to one of the views: a case's inside, or a gun's skins, with which. `side`: from the right (1) or the left (-1), as
-- the pages do, instead of from below.
local function go(to: string, what: any, side: number?)
	view = to
	crateOpen = if to == "inside" then what else nil
	slotOpen = if to == "gun" then what else nil
	shop.Visible = to == "shop"
	inside.show(crateOpen)
	opener.show(to == "open")
	guns.show(to == "guns")
	gun.show(slotOpen)
	if side then
		root.Position = UDim2.fromOffset(side * Stage.width * Stage.scale, 0)
	else
		root.Position = UDim2.fromOffset(0, 18)
	end
	TweenService:Create(root, if side then Stage.SLIDE else TweenInfo.new(0.25, Enum.EasingStyle.Quint), { Position = UDim2.fromOffset(0, 0) }):Play()
	retitle()
end

-- "shop" (the cases) or "skins" (the locker), once it is built. `side`: it comes from the other of the two, on that side.
function Crates.tab(name: string, side: number?)
	local from = if side ~= 0 then side else nil
	if name == "skins" then
		filters.search("")
		filters.clear()
		go("guns", nil, from)
		task.spawn(loadSkins)
	else
		go("shop", nil, from)
	end
end

-- How many cases they have to open.
local function unopened(): number
	local count = 0
	for _, crate in Config.List do
		count += owned[crate.Id] or 0
	end
	return count
end

-- What the window says over it: the title, a note, where its button goes back to if it has one, and what else it has.
function Crates.title(): (string, string, (() -> ())?, any)
	if view == "inside" then
		local name = crateOpen.Name
		return name, `{Kit.comma(crateOpen.Points)} SP`, function()
			go("shop")
		end, { crumb = "HOME / CASES" }
	elseif view == "open" then
		local count = unopened()
		return "Open cases", if count == 1 then "1 CASE" else `{count} CASES`, function()
			go("shop")
		end, { crumb = "HOME / CASES" }
	elseif view == "gun" then
		local count = 0
		for _, id in mine.slots[slotOpen] or {} do
			count += mine.counts[id]
		end
		local name = if slotOpen == Skins.KNIFE_SLOT then "Knives" else Weapons.short(Skins.Weapons[tonumber(slotOpen)].Name)
		return name, if count == 1 then "1 SKIN" else `{count} SKINS`, function()
			filters.search("")
			filters.clear()
			go("guns")
		end, { crumb = `HOME / LOCKER / {string.upper(Agents.All[mine.agent].Name)}` }
	elseif view == "guns" then
		return "Locker", if mine.total == 1 then "1 SKIN" else `{mine.total} SKINS`
	end
	local count = unopened()
	local function toOpen()
		go("open")
	end
	return "Cases", "", nil, { act = { words = if count > 0 then `OPEN CASES ({count})` else "OPEN CASES", run = toOpen } }
end

local function refresh()
	for _, crate in Config.List do
		cards[crate.Id].count(owned[crate.Id] or 0)
	end
	inside.state(crateOpen and owned[crateOpen.Id] or 0, points, allowed)
	opener.count(owned)
end

-- How many Seige Points they have (Pages says).
function Crates.points(amount: number)
	points = amount
	if page then
		refresh()
	end
end

-- Runs a request to the server, one at a time. Returns what it answered, or nothing if one is still going.
local function ask(self, method: string, id: string): (any, any, any)
	if busy or not self.networker then
		return nil, nil, nil
	end
	busy = true
	local ok, first, second, third = pcall(self.networker.fetch, self.networker, method, id)
	busy = false
	if not ok then
		warn(`Crates: {method} failed: {first}`)
		return false, "SOMETHING WENT WRONG, TRY AGAIN", nil
	end
	return first, second, third
end

local function buy(self, crate: any, method: string)
	local ok, why = ask(self, method, crate.Id)
	if ok == false then
		say(why or "TRY AGAIN IN A MOMENT")
		task.spawn(if view == "inside" then inside.refuse else cards[crate.Id].refuse)
	elseif ok and method == "buy" then
		say(`{crate.Name} BOUGHT`)
	end
end

local function open(self, crate: any)
	if busy or (owned[crate.Id] or 0) < 1 then
		return
	end
	local index, condition, have = ask(self, "open", crate.Id)
	if not index then
		say("COULDN'T OPEN IT, TRY AGAIN")
		return
	end
	busy = true
	local id = Skins.inCondition(crate.Rewards[index].Id, condition)
	Opening.play(layer, {
		crate = crate,
		index = index,
		condition = condition,
		have = have,
		small = Stage.small,
		on = isOn(id),
		equip = function()
			return equip(id)
		end,
		inspect = function(reward)
			InspectPanel.show(layer, reward, Stage.small)
		end,
		done = function()
			busy = false
			task.spawn(loadSkins)
		end,
	})
end

-- From the server: how many of each case the player has.
function Crates.owned(_self, crates: { [string]: number })
	owned = crates
	if page then
		refresh()
		retitle()
	end
end

-- From the server: a Robux purchase arrived.
function Crates.bought(_self, id: string)
	if page then
		say(`{Config.ById[id].Name} BOUGHT`)
	end
end

local function fit()
	local size, at, small = Stage.scale, Stage.inside, Stage.small
	for _, frame in { root, layer } do
		(frame:FindFirstChildOfClass("UIScale") :: UIScale).Scale = size
	end
	root.Size = UDim2.fromOffset(at.width, at.height)
	layer.Size = UDim2.fromScale(1 / size, 1 / size)
	guns.fit(at.width, at.height, small)
	gun.fit(at.width, at.height, small)
	inside.fit(at.width, at.height, small)
	opener.fit(at.width, at.height, small)
	-- the cases side by side, all of them if they fit
	local gap, count = if small then 8 else 16, #Config.List
	local wide = math.min(math.floor((at.width - gap * (count - 1)) / count), if small then 190 else 400)
	local scrolls = wide < NARROW
	wide = math.max(wide, NARROW)
	local high = if small then at.height - (if scrolls then 8 else 0) else math.min(at.height, 800)
	for i, crate in Config.List do
		local card = cards[crate.Id]
		card.frame.Position = UDim2.fromOffset((i - 1) * (wide + gap), 0)
		card.fit(wide, high, small)
	end
	shop.Size = UDim2.fromOffset(at.width, at.height)
	shop.CanvasSize = UDim2.fromOffset(if scrolls then (wide + gap) * count - gap else 0, 0)
end

-- Makes the page, hidden, in a gui of its own, and returns it: what is opened from it goes over the menu's top bar.
function Crates.build(): Frame
	if page then
		return page
	end
	root = Kit.holder("Root", { New "UIScale" {} })
	layer = Kit.holder("Layer", { ZIndex = 2, New "UIScale" {} })
	local frame = Kit.holder("CratesPage", { Visible = false, root })

	filters = SkinFilters.new({}, layer, drawSkins)

	shop = New "ScrollingFrame" { Name = "Cases", BackgroundTransparency = 1, ScrollBarThickness = 4, ScrollingDirection = Enum.ScrollingDirection.X, Parent = root }
	for _, crate in Config.List do
		local card = CrateCard.new(crate, {
			buy = function()
				buy(Crates, crate, "buy")
			end,
			buyRobux = function()
				buy(Crates, crate, "buyRobux")
			end,
			inside = function()
				go("inside", crate)
				refresh()
			end,
		})
		card.frame.Parent = shop
		cards[crate.Id] = card
	end
	inside = OddsPanel.new(function(crate)
		buy(Crates, crate, "buy")
	end)
	local function toCases()
		go("shop")
	end
	opener = OpenPanel.new(function(crate)
		open(Crates, crate)
	end, toCases)
	guns = SkinList.new(mine, {
		layer = layer,
		agent = showAgent,
		open = function(slot)
			go("gun", slot)
		end,
		none = function()
			say("NO SKINS FOR THIS GUN YET")
		end,
	})
	gun = SkinPage.new(mine, {
		toggle = toggleSkin,
		inspect = function(reward)
			InspectPanel.show(layer, reward, Stage.small)
		end,
		sell = function(id)
			if Crates.onSell then
				Crates.onSell(id)
			end
		end,
		cases = toCases,
	}, filters)
	for _, each in { inside, opener, guns, gun } do
		each.frame.Parent = root
	end

	page = frame
	for order, what in { [1] = frame, [3] = layer } do -- (the friends are on 2)
		New "ScreenGui" {
			Name = if order == 1 then "Crates" else "CratesOver",
			ResetOnSpawn = false,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = order,
			Parent = player:WaitForChild("PlayerGui"),
			what,
		}
	end
	Stage.arranged(fit)
	refresh()
	go("shop")
	return frame
end

-- Gets the weapons and the wraps now, so that they are there by the time a case is opened.
local function preload()
	local models, pictures = {}, {}
	for _, weapon in Skins.Weapons do
		table.insert(models, weapon.Model)
	end
	for _, wrap in Skins.Wraps do
		table.insert(pictures, New "ImageLabel" { Image = wrap.Image })
	end
	task.spawn(WeaponView.load, models)
	ContentProvider:PreloadAsync(pictures)
end

function Crates.start(self)
	if not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	Crates.build()
	task.spawn(preload)
	self.networker = Networker.client.new("CrateService", self)
	local crates, may = self.networker:fetch("ready")
	allowed = may == true
	for _, card in cards do
		card.allowed(allowed)
	end
	Crates.owned(self, crates or {})
	self.equips = Networker.client.new("EquipService", {})
	task.spawn(loadSkins)
	for _, crate in Config.List do
		if crate.ProductId ~= 0 then
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, crate.ProductId, Enum.InfoType.Product)
				if ok and info.PriceInRobux then
					cards[crate.Id].robux(info.PriceInRobux)
				end
			end)
		end
	end
end

return Crates
