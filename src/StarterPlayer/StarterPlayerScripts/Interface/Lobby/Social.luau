-- The friends panel on the right of the menu: your party, your friends, and who else is in this server, with invites to a party,
-- friend requests and careers. The server (PartyService, CareerService) decides everything that matters: what is worked
-- out here, such as who is a friend, is only for showing.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local UserService = game:GetService("UserService")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuConfig")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local player = Players.LocalPlayer

local REFRESH = 30 -- seconds between looks at who is online, while it is open (Roblox keeps the answer that long)
local SENT_FOR = 20 -- seconds an INVITE button says SENT
local CARDS = 12 -- free between the invites and the closed panel
local TAB = 40 -- how much of the closed panel shows on a phone
local MOST_OFFLINE = 100 -- friends who aren't online, of those who have played

local Social = {
	networker = nil :: any, -- to PartyService
	-- who is in the party (just you, without one), for the other pages; Social.changed tells them when it is different
	now = {
		members = { { id = if player then player.UserId else 0, display = if player then player.DisplayName else "" } } :: { any },
		leader = nil :: number?,
	},
}

local listeners: { () -> () } = {}
function Social.changed(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

-- the components, found by start(): they are in no hurry, and a place without them still has its menu
local New: any, Kit: any, Section: any, InviteCard: any, CareerPanel: any, Sidebar: any, Rail: any
local sidebar: any, rail: any
local canvas: Frame, layer: Frame, cards: Frame
local partyList: any, onlineList: any, serverList: any, offlineList: any, leave: any

type Friend = { id: number, display: string, online: boolean, place: number?, here: boolean? }
local party: any = nil
local invites: { any } = {}
local friends: { Friend } = {}
local isFriend: { [number]: boolean } = {}
local sent: { [number]: number } = {} -- when we invited them
local asked: { [number]: boolean } = {} -- sent a friend request
local loadedFriends = false

local function inParty(id: number): boolean
	for _, member in if party then party.members else {} do
		if member.id == id then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------
-- What the buttons do

local refresh: () -> ()

local function addFriend(id: number)
	local other = Players:GetPlayerByUserId(id)
	if other then
		if pcall(StarterGui.SetCore, StarterGui, "PromptSendFriendRequest", other) then
			asked[id] = true
			refresh()
		end
	end
end

-- `outside`: they aren't in the game at all, so Roblox has to tell them too.
local function invite(id: number, outside: boolean)
	if sent[id] then
		return
	end
	local now = os.clock()
	sent[id] = now
	refresh()
	local ok = Social.networker:fetch("invite", id)
	if not ok then
		sent[id] = nil
		refresh()
		return
	end
	task.delay(SENT_FOR, function()
		if sent[id] == now then
			sent[id] = nil
			refresh()
		end
	end)
	if outside then
		local asking, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player, id)
		if asking and can then
			local options = Instance.new("ExperienceInviteOptions")
			options.InviteUser = id
			pcall(SocialService.PromptGameInvite, SocialService, player, options)
		end
	end
end

local closeCareer: (() -> ())? = nil
local function career(id: number, display: string)
	if closeCareer then
		closeCareer()
	end
	local before = GuiService.SelectedObject
	sidebar.hold(true)
	closeCareer = CareerPanel.show(layer, {
		id = id,
		display = display,
		add = if Players:GetPlayerByUserId(id) and id ~= player.UserId and not isFriend[id]
			then function()
				addFriend(id)
			end
			else nil,
	}, function()
		return Careers.view(id)
	end, function()
		closeCareer = nil
		sidebar.hold(false)
		if before and before:IsDescendantOf(game) then
			GuiService.SelectedObject = before
		end
	end, Vector2.new(Stage.width, Stage.height), Stage.small)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(layer)
	end
end

-- For the other pages: opens the panel, or someone's career.
function Social.open()
	if sidebar then
		sidebar.open()
	end
end

function Social.career(id: number, display: string)
	if sidebar then
		career(id, display)
	end
end

---------------------------------------------------------------------
-- What is shown

local function inviteAction(id: number, outside: boolean): any
	return {
		text = if sent[id] then "SENT" else "INVITE",
		solid = sent[id] == nil and not outside,
		off = sent[id] ~= nil,
		run = function()
			invite(id, outside)
		end,
	}
end

-- Their level, where the server has it: everyone's data is in their player.
local function levelOf(other: Player): number?
	local data = other:FindFirstChild("PlayerData")
	local value = data and data:FindFirstChild("AccountLevel") :: any
	return value and value.Value
end

function refresh()
	local mayInvite = not party or party.leader == player.UserId
	local members = if party then party.members else { { id = player.UserId, display = player.DisplayName } }

	local list = {}
	for _, member in members do
		local leads = party ~= nil and member.id == party.leader
		table.insert(list, {
			id = member.id,
			display = if member.id == player.UserId then "YOU" else member.display,
			line = if leads then "Party leader" elseif member.id == player.UserId then "Nobody else yet" else "Ready",
			tone = if party and not leads then Kit.Good else nil,
			there = true,
			open = function()
				career(member.id, member.display)
			end,
		})
	end
	if party and party.leader ~= player.UserId then
		for _, row in list do
			if row.id == player.UserId then
				row.line = "Ready"
			end
		end
	end
	partyList.set(list, `{#list}/{Config.MaxPlayers}`)
	leave.frame.Visible = party ~= nil

	Social.now = {
		members = members,
		leader = if party then party.leader else nil,
	}

	local online, offline = {}, {}
	local count = 0
	local there = {} -- the friends who are online and not in the party
	local listed: { [number]: boolean } = {}
	for _, friend in friends do
		local here = Players:GetPlayerByUserId(friend.id) ~= nil
		local on = here or friend.online
		count += if on then 1 else 0
		listed[friend.id] = true
		if inParty(friend.id) then
			continue -- they are above
		end
		local line = "Offline"
		if here then
			line = "In this server"
		elseif friend.online and friend.place == game.PlaceId then
			line = "In the lobby"
		elseif friend.online and friend.place == Config.GamePlaceId then
			line = "In a match"
		elseif friend.online then
			line = "Online"
		end
		if on then
			table.insert(there, friend)
		end
		table.insert(if on then online else offline, {
			id = friend.id,
			display = friend.display,
			line = line,
			there = on,
			dim = not on,
			open = function()
				career(friend.id, friend.display)
			end,
			actions = if mayInvite then { inviteAction(friend.id, line == "Online" or line == "Offline") } else nil,
		})
	end
	onlineList.set(online, if loadedFriends then nil else "LOADING...")
	offlineList.set(offline)

	list = {}
	for _, other in Players:GetPlayers() do
		if other == player or listed[other.UserId] or inParty(other.UserId) then
			continue
		end
		local actions = {}
		if not isFriend[other.UserId] then
			table.insert(actions, {
				text = if asked[other.UserId] then "ASKED" elseif mayInvite then "ADD" else "ADD FRIEND",
				off = asked[other.UserId],
				run = function()
					addFriend(other.UserId)
				end,
			})
		end
		if mayInvite then
			table.insert(actions, inviteAction(other.UserId, false))
		end
		local level = levelOf(other)
		table.insert(list, {
			id = other.UserId,
			display = other.DisplayName,
			line = if isFriend[other.UserId] then "Friend" elseif level then `Level {level}` else `@{other.Name}`,
			there = true,
			open = function()
				career(other.UserId, other.DisplayName)
			end,
			actions = actions,
		})
	end
	table.sort(list, function(a, b)
		return a.display:lower() < b.display:lower()
	end)
	serverList.set(list)

	rail.set({
		members = Social.now.members,
		friends = there,
		online = count,
		full = #Social.now.members >= Config.MaxPlayers or not mayInvite,
		pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
	})
	for _, listener in listeners do
		listener()
	end
	sidebar.badge(if party then `PARTY {#party.members}` elseif count > 0 then `{count} ONLINE` else "")
end

-- While the panel is closed the invites are beside it, clear of where the mouse opens it, so they can be answered without
-- it; and while it is open they are in it, over the rest.
local function putInvites()
	local open, small = sidebar.isOpen(), Stage.small
	cards.Visible = #invites > 0
	cards.Size = if open then UDim2.fromScale(1, 0) else UDim2.fromOffset(if small then Sidebar.SMALL else Sidebar.WIDTH, 0)
	cards.Position = if open then UDim2.new() else UDim2.new(1, -(if small then TAB else Rail.WIDTH) - CARDS, 0, Stage.top + 10)
	cards.AnchorPoint = Vector2.new(if open then 0 else 1, 0)
	cards.Parent = if open then sidebar.content else canvas
end

local function showInvites()
	for _, card in cards:GetChildren() do
		if card:IsA("GuiObject") then
			card:Destroy()
		end
	end
	for _, item in invites do
		InviteCard.new(item, Stage.small, function()
			Social.networker:fire("accept", item.id)
		end, function()
			Social.networker:fire("decline", item.id)
		end).Parent = cards
	end
	putInvites()
end

-- Who is online now, then those who have played this game and aren't.
local function loadFriends()
	local list: { Friend }, known = {}, {}
	local ok, online = pcall(player.GetFriendsOnlineAsync, player, 200)
	for _, friend in (if ok then online else {}) :: { any } do
		known[friend.VisitorId] = true
		table.insert(list, {
			id = friend.VisitorId,
			display = if friend.DisplayName and friend.DisplayName ~= "" then friend.DisplayName else friend.UserName,
			online = true,
			place = friend.PlaceId,
		})
	end
	local ids = {}
	local found, played = pcall(player.GetFriendsWhoPlayedAsync, player)
	for _, id in (if found then played else {}) :: { any } do
		if not known[id] and #ids < MOST_OFFLINE then
			table.insert(ids, id)
		end
	end
	if #ids > 0 then
		local named, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, ids)
		for _, info in (if named then infos else {}) :: { any } do
			known[info.Id] = true
			table.insert(list, { id = info.Id, display = info.DisplayName, online = false })
		end
	end
	if not ok and not found then
		loadedFriends = true
		refresh()
		return -- Roblox didn't answer: what was there stays
	end
	local function rank(friend: Friend): number
		if Players:GetPlayerByUserId(friend.id) then
			return 1
		elseif not friend.online then
			return 4
		end
		return if friend.place == game.PlaceId or friend.place == Config.GamePlaceId then 2 else 3
	end
	table.sort(list, function(a, b)
		local first, second = rank(a), rank(b)
		if first ~= second then
			return first < second
		end
		return a.display:lower() < b.display:lower()
	end)
	friends, loadedFriends = list, true
	for id in known do
		isFriend[id] = true
	end
	refresh()
end

local function checkFriend(other: Player)
	if other ~= player then
		local ok, friend = pcall(player.IsFriendsWithAsync, player, other.UserId)
		isFriend[other.UserId] = (ok and friend) or nil
	end
	refresh()
end

---------------------------------------------------------------------
-- From the server

function Social.party(_self, new: any)
	party = new
	refresh()
end

function Social.invites(_self, new: { any })
	invites = new
	showInvites()
	for _, item in invites do
		task.delay(item.left, function()
			local index = table.find(invites, item)
			if index then
				table.remove(invites, index)
				showInvites()
			end
		end)
	end
end

-- Under the menu's top bar and as big as it (Stage), beside the pages. A phone has no room for the rail: a tab instead.
local function arrange()
	local size, small = Stage.scale, Stage.small
	canvas.Size = UDim2.fromScale(1 / size, 1 / size);
	(canvas:FindFirstChildOfClass("UIScale") :: UIScale).Scale = size
	sidebar.shape(Stage.top, if small then TAB else Rail.WIDTH, not small, size, small)
	for _, section in { partyList, onlineList, serverList, offlineList } do
		section.fit(small)
	end
	leave.frame.Size, leave.label.TextSize = UDim2.new(1, 0, 0, if small then 28 else 42), if small then 11 else 17
	showInvites()
end

local function build()
	canvas = Kit.holder("Canvas", { New "UIScale" {} })
	rail = Rail.new()
	sidebar = Sidebar.new(canvas, rail.frame)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	partyList = Section.new("YOUR PARTY", 1)
	leave = Kit.button("LEAVE PARTY", false, 17)
	leave.frame.LayoutOrder = 1000
	leave.frame.Visible = false
	leave.frame.Parent = partyList.frame
	Button.animate(leave.button)
	leave.button.Activated:Connect(function()
		Social.networker:fire("leave")
	end)
	onlineList = Section.new("ONLINE", 2, "No friends are online right now")
	serverList = Section.new("IN THIS SERVER", 3)
	offlineList = Section.new("OFFLINE", 4) -- the longest, so last
	for _, section in { partyList, onlineList, serverList, offlineList } do
		section.frame.Parent = sidebar.content
	end
	cards = Kit.holder("Invites", {
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 0,
		ZIndex = 3,
		Parent = canvas,
		New "UIListLayout" { Padding = UDim.new(0, 8) },
	})
	layer = Kit.holder("Layer", { Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = canvas })
	refresh()
	New "ScreenGui" {
		Name = "Social",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 2, -- over the menu and the crates
		canvas,
		Parent = player:WaitForChild("PlayerGui"),
	}
	Stage.arranged(arrange)
end

function Social.start(self)
	local components = script.Parent.Parent:WaitForChild("Components")
	local folder = components:WaitForChild("Social", 10)
	if not folder or not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	New = require(components:WaitForChild("New")) :: any
	Kit = require(components:WaitForChild("Menu"):WaitForChild("Kit")) :: any
	Section = require(folder:WaitForChild("Section")) :: any
	InviteCard = require(folder:WaitForChild("InviteCard")) :: any
	CareerPanel = require(folder:WaitForChild("CareerPanel")) :: any
	Sidebar = require(folder:WaitForChild("Sidebar")) :: any
	Rail = require(components:WaitForChild("Menu"):WaitForChild("Rail")) :: any
	build()
	self.networker = Networker.client.new("PartyService", self)

	local wake = Instance.new("BindableEvent")
	local lastLoad = -math.huge
	sidebar.onMoved = function(open: boolean)
		putInvites()
		if open then
			wake:Fire()
		end
	end
	Players.PlayerAdded:Connect(checkFriend)
	Players.PlayerRemoving:Connect(function(other)
		asked[other.UserId] = nil
		task.defer(refresh)
	end)
	for _, other in Players:GetPlayers() do
		task.spawn(checkFriend, other)
	end
	task.spawn(function() -- these need Roblox's own scripts to be ready
		for _, change in { { name = "PlayerFriendedEvent", friend = true }, { name = "PlayerUnfriendedEvent" } } do
			for _ = 1, 50 do
				local ok, event = pcall(StarterGui.GetCore, StarterGui, change.name)
				if ok and event then
					(event :: BindableEvent).Event:Connect(function(other: Player)
						isFriend[other.UserId] = change.friend
						asked[other.UserId] = nil
						refresh()
					end)
					break
				end
				task.wait(0.2)
			end
		end
	end)

	local mine, waiting = self.networker:fetch("ready")
	Social.party(self, mine)
	Social.invites(self, waiting or {})
	while true do
		if os.clock() - lastLoad >= REFRESH then
			lastLoad = os.clock()
			loadFriends()
		end
		if sidebar.isOpen() then
			task.wait(1)
		else
			wake.Event:Wait()
		end
	end
end

return Social
