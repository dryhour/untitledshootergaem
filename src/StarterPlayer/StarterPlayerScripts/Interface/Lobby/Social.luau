-- The sidebar on the right of the menu: your party, your friends, and who else is in this server, with invites to a party,
-- friend requests and careers. The server (PartyService, CareerService) decides everything that matters: what is worked
-- out here, such as who is a friend, is only for showing.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local UserService = game:GetService("UserService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuConfig")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local player = Players.LocalPlayer

local REFRESH = 30 -- seconds between looks at who is online, while it is open (Roblox keeps the answer that long)
local SENT_FOR = 20 -- seconds an INVITE button says SENT
local CARDS = 12 -- free between the invites and the closed bar
local TAB = 40 -- how much of the closed bar shows on a phone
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
local New: any, Parts: any, Style: any, Section: any, InviteCard: any, CareerPanel: any, Sidebar: any, Rail: any
local sidebar: any, rail: any
local layer: Frame, cards: Frame
local closedAt = 0 -- where the invites end, from the right, while the bar is closed
local partyList: any, friendList: any, serverList: any, leave: TextButton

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
	end)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(layer)
	end
end

-- For the other pages: opens the bar, or someone's career.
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

-- Your own career in `parent`, for its page. Returns how to close it, or nothing while it can't be shown.
function Social.careerIn(parent: GuiObject, closed: () -> ()): (() -> ())?
	if not CareerPanel then
		return nil
	end
	return CareerPanel.show(parent, { id = player.UserId, display = player.DisplayName }, function()
		return Careers.view(player.UserId)
	end, closed)
end

---------------------------------------------------------------------
-- What is shown

local function inviteAction(id: number, outside: boolean): any
	return {
		text = if sent[id] then "SENT" else "INVITE",
		solid = sent[id] == nil,
		off = sent[id] ~= nil,
		run = function()
			invite(id, outside)
		end,
	}
end

function refresh()
	local mayInvite = not party or party.leader == player.UserId

	local list = {}
	for _, member in if party then party.members else { { id = player.UserId, display = player.DisplayName } } do
		table.insert(list, {
			id = member.id,
			display = member.display,
			line = if party and member.id == party.leader
				then "PARTY LEADER"
				elseif member.id == player.UserId then "YOU"
				else "IN YOUR PARTY",
			tone = if party and member.id == party.leader then Style.Good else nil,
			open = function()
				career(member.id, member.display)
			end,
		})
	end
	partyList.set(list, `{#list}/{Config.MaxPlayers}`)
	leave.Visible = party ~= nil

	Social.now = {
		members = if party then party.members else { { id = player.UserId, display = player.DisplayName } },
		leader = if party then party.leader else nil,
	}

	list = {}
	local online = 0
	local there = {} -- the friends who are online and not in the party
	for _, friend in friends do
		local here = Players:GetPlayerByUserId(friend.id) ~= nil
		local line, tone = "OFFLINE", nil
		if here then
			line, tone = "IN YOUR SERVER", Style.Good
		elseif friend.online and friend.place == game.PlaceId then
			line, tone = "IN THE MENU", Style.Good
		elseif friend.online and friend.place == Config.GamePlaceId then
			line, tone = "IN A MATCH", Style.Good
		elseif friend.online then
			line = "ONLINE"
		end
		if here or friend.online then
			online += 1
			if not inParty(friend.id) then
				table.insert(there, friend)
			end
		end
		if inParty(friend.id) then
			line, tone = "IN YOUR PARTY", Style.Good
		end
		table.insert(list, {
			id = friend.id,
			display = friend.display,
			line = line,
			tone = tone,
			dim = not here and not friend.online,
			open = function()
				career(friend.id, friend.display)
			end,
			actions = if mayInvite and not inParty(friend.id) then { inviteAction(friend.id, tone == nil) } else nil,
		})
	end
	friendList.set(list, if loadedFriends then `{online} ONLINE` else "LOADING...")

	list = {}
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		local actions = {}
		if not isFriend[other.UserId] then
			table.insert(actions, {
				text = if asked[other.UserId] then "ASKED" else "ADD",
				off = asked[other.UserId],
				run = function()
					addFriend(other.UserId)
				end,
			})
		end
		if mayInvite and not inParty(other.UserId) then
			table.insert(actions, inviteAction(other.UserId, false))
		end
		table.insert(list, {
			id = other.UserId,
			display = other.DisplayName,
			line = if inParty(other.UserId) then "IN YOUR PARTY" elseif isFriend[other.UserId] then "FRIEND" else `@{other.Name}`,
			open = function()
				career(other.UserId, other.DisplayName)
			end,
			actions = actions,
		})
	end
	table.sort(list, function(a, b)
		return a.display:lower() < b.display:lower()
	end)
	serverList.set(list, tostring(#list))

	rail.set({
		members = Social.now.members,
		friends = there,
		online = online,
		full = #Social.now.members >= Config.MaxPlayers or not mayInvite,
		pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
	})
	for _, listener in listeners do
		listener()
	end
	sidebar.badge(if party then `PARTY {#party.members}` elseif online > 0 then `{online} ONLINE` else "")
end

-- The invites are beside the bar, clear of where the mouse opens it, so they can be answered without it.
local function showInvites()
	for _, card in cards:GetChildren() do
		if card:IsA("GuiObject") then
			card:Destroy()
		end
	end
	for _, item in invites do
		InviteCard.new(item, function()
			Social.networker:fire("accept", item.id)
		end, function()
			Social.networker:fire("decline", item.id)
		end).Parent = cards
	end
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

-- Under the menu's top bar and as big as it (Stage), beside the pages. A phone has no room for the rail: a tab, as before.
local function arrange()
	local size = Stage.scale / Parts.pixels()
	local top = math.floor(Stage.top * size)
	local wide = if Stage.small then nil else math.floor(Rail.WIDTH * size)
	rail.scale.Scale = size
	rail.frame.Size = UDim2.new(0, Rail.WIDTH, 1 / size, 0)
	sidebar.shape(top, wide)
	closedAt = -(wide or TAB) - CARDS
	cards.Position = UDim2.new(1, if sidebar.isOpen() then cards.Position.X.Offset else closedAt, 0, top + 10)
end

local function build()
	local gui = New "ScreenGui" {
		Name = "Social",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 2, -- over the menu and the crates
	}
	-- drawn in pixels, so on a big screen all of it is scaled
	local size = Parts.fit()
	local canvas = New "Frame" { Name = "Canvas", BackgroundTransparency = 1, Parent = gui, size }
	Parts.onScreen(canvas, function()
		canvas.Size = UDim2.fromScale(1 / Parts.pixels(), 1 / Parts.pixels())
	end)
	rail = Rail.new()
	sidebar = Sidebar.new(canvas, rail.frame)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	partyList = Section.new("PARTY", 1, "")
	leave = Style.button("LEAVE PARTY", false, {
		Name = "Leave",
		LayoutOrder = 1000,
		Size = UDim2.new(1, 0, 0, 30),
		TextSize = 12,
		Visible = false,
		Parent = partyList.frame,
	})
	leave.Activated:Connect(function()
		Social.networker:fire("leave")
	end)
	serverList = Section.new("IN YOUR SERVER", 2, "Nobody else is in this server")
	friendList = Section.new("FRIENDS", 3, "Friends who are online or have played will be here") -- the longest, so last
	Style.text(11, {
		Name = "Hint",
		Text = "Press a player to see their career",
		TextColor3 = Style.Soft,
		Size = UDim2.new(1, 0, 0, 14),
		Parent = sidebar.content,
	})
	for _, section in { partyList, friendList, serverList } do
		section.frame.Parent = sidebar.content
	end
	cards = New "Frame" {
		Name = "Invites",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.new(0, 270, 1, -86),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = canvas,
		New "UIListLayout" { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right },
	}
	layer = New "Frame" { Name = "Layer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, Parent = canvas }
	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
	Stage.arranged(arrange)
end

function Social.start(self)
	local components = script.Parent.Parent:WaitForChild("Components")
	local folder = components:WaitForChild("Social", 10)
	if not folder or not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	New = require(components:WaitForChild("New")) :: any
	Parts = require(components:WaitForChild("Parts")) :: any
	Style = require(components:WaitForChild("Crates"):WaitForChild("Style")) :: any
	Section = require(folder:WaitForChild("Section")) :: any
	InviteCard = require(folder:WaitForChild("InviteCard")) :: any
	CareerPanel = require(folder:WaitForChild("CareerPanel")) :: any
	Sidebar = require(folder:WaitForChild("Sidebar")) :: any
	Rail = require(components:WaitForChild("Menu"):WaitForChild("Rail")) :: any
	build()
	self.networker = Networker.client.new("PartyService", self)

	local wake = Instance.new("BindableEvent")
	local lastLoad = -math.huge
	sidebar.onMoved = function(open: boolean, width: number)
		local place = UDim2.new(1, if open then -width - 10 else closedAt, 0, cards.Position.Y.Offset)
		TweenService:Create(cards, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { Position = place }):Play()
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
