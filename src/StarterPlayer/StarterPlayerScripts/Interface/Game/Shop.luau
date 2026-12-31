-- The shop, during a match: B opens and closes it (the mouse is freed while it is open). Your agent's three guns,
-- the first one free; attachments for each gun you have; your gadget, abilities and armor; and your team's
-- credits and best guns. Click something to buy it, and right click it to sell it back, in the round it was bought.
-- Right click a gun you don't have to ask your team for it; a teammate's request shows on their card, with a
-- button to buy it for them. A bot buys it for you if it has the credits. Under it: your credits, and the least you will have next round.
-- Only in the buy phase; MatchService decides everything.
--
-- In deathmatch it is the armory alone: three free guns (DeathmatchConfig.Armory), and the one taken is yours every life
-- (DeathmatchService). It opens by itself on spawning and is there only while the spawn force field is up: it goes
-- when you move away or the time is up. B closes it, or opens it again meanwhile.
--
-- What it looks like is in Interface/Components/Shop. The cards are made once and only told what changed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Bots = require(Shared:WaitForChild("Bots"))
local DeathmatchConfig = require(Shared:WaitForChild("DeathmatchConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Shop = require(Shared:WaitForChild("Shop"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Pieces = script.Parent.Parent:WaitForChild("Components"):WaitForChild("Shop")
local ArmorCard = require(Pieces:WaitForChild("ArmorCard"))
local AttachmentCard = require(Pieces:WaitForChild("AttachmentCard"))
local CreditText = require(Pieces.Parent:WaitForChild("CreditText"))
local GunCard = require(Pieces:WaitForChild("GunCard"))
local ItemCard = require(Pieces:WaitForChild("ItemCard"))
local PlayerPreview = require(Pieces:WaitForChild("PlayerPreview"))
local TeamCard = require(Pieces:WaitForChild("TeamCard"))
local Window = require(Pieces:WaitForChild("Window"))
local Parts = require(Pieces.Parent:WaitForChild("Parts"))
local GunHud = require(script.Parent.GunHud)
local Hud = require(script.Parent.Hud)
local DeathmatchController = require(script.Parent.Parent.Parent.Controllers.DeathmatchController)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)
local ViewmodelController = require(script.Parent.Parent.Parent.Controllers.ViewmodelController)

local HINTS = {
	Keys = "CLICK BUYS  ·  RIGHT CLICK SELLS BACK, OR ASKS YOUR TEAM FOR A GUN",
	Pad = "A BUYS  ·  X SELLS BACK, OR ASKS YOUR TEAM FOR A GUN  ·  B CLOSES",
	Touch = "TAP BUYS  ·  HOLD SELLS BACK, OR ASKS YOUR TEAM FOR A GUN",
}
local KINDS = { "gadget", "ability", "expensive" } -- the row of items, as me.gadget, me.gadgetFresh, ...
local THINGS = { gadget = "Gadget", ability = "Ability", expensive = "Expensive" } -- and what Agents calls them
local TEAM_MAX = 5 -- cards down the side

local player = Players.LocalPlayer

local ShopScreen = {
	open = false,
	deathmatch = false, -- the armory of deathmatch, not the match's shop
}

local taken: string? = nil -- the gun last taken from the armory

local window: any
local preview: any -- our own player, on the right
local team: { any } = {}
local guns: { { card: any, attachments: { [string]: any } } } = {}
local items: { [string]: any } = {}
local armor: { [string]: any } = {}

-- (a "$" is shown as the picture of a credit: CreditText)
local function price(amount: number): string
	return if amount > 0 then "$" .. UI.credits(amount) else "FREE"
end

local function canBuy(state: any): boolean
	return not state.roundOver and workspace:GetServerTimeNow() < state.buyEnds and player:GetAttribute("Alive") == true
end

-- Buys `item`, or with `selling` sells it back; or says why not.
local function trade(item: string, selling: boolean?)
	local state = MatchController.current
	if not state then
		return
	end
	if not canBuy(state) then
		MatchController:say(if not player:GetAttribute("Alive") then "YOU CAN'T BUY WHILE DEAD"
			elseif selling then "YOU CAN ONLY SELL DURING THE BUY PHASE"
			else "YOU CAN ONLY BUY DURING THE BUY PHASE")
		return
	end
	MatchController:send(if selling then "sell" else "buy", item)
end

local function buying(item: string): () -> ()
	return function()
		trade(item)
	end
end

local function selling(item: string): () -> ()
	return function()
		trade(item, true)
	end
end

---------------------------------------------------------------------
-- Filling in the cards
---------------------------------------------------------------------
local function fillTeam()
	local list = Bots.squad(MatchController:squad())
	for index, card in team do
		local other = list[index]
		card.frame.Visible = other ~= nil
		if not other then
			continue
		end
		local id = other:GetAttribute("Agent")
		local agent = id and Agents.All[id]
		local owned = string.split((other:GetAttribute("Guns") or "") :: string, ",")
		local best = owned[#owned]
		card.set({
			name = Bots.nameOf(other),
			credits = "$" .. UI.credits((other:GetAttribute("Credits") or 0) :: number),
			agent = if agent then agent.Name else "",
			gun = best,
			model = Shop.modelOf(best),
		})
		-- a gun they have asked for: anyone else can buy it for them
		local wants = other:GetAttribute("Wants")
		local asked = agent and type(wants) == "number" and agent.Guns[wants]
		if asked then
			card.ask(asked.Gun, if other ~= player then price(asked.Price or 0) else nil)
		else
			card.ask(nil)
		end
		card.onGift = function()
			if other:IsA("Player") then -- bots never ask
				MatchController:send("gift", other.UserId)
			end
		end
	end
end

local function fillGun(index: number, entry: any, me: any)
	local card, attachments = guns[index].card, guns[index].attachments
	local gun = me.guns[index]
	local owned = gun ~= false and gun ~= nil
	local fresh = owned and gun.fresh == true -- bought this round, so it can be sold
	local cost = entry.Price or 0
	local asked = not owned and me.request == index
	card.set(entry.Kind, entry.Gun, Shop.modelOf(entry.Gun))
	card.state(
		if fresh then (if gun.gift then "A GIFT" else `SELL ${UI.credits(cost)}`)
			elseif owned then "OWNED"
			elseif asked then "ASKED FOR"
			else price(cost),
		{ owned = owned, bought = fresh or asked, poor = cost > me.credits }
	)
	card.onBuy = if owned then nil else buying(`gun:{index}`)
	card.onSell = nil
	if fresh then
		card.onSell = selling(`gun:{index}`)
	elseif not owned and entry.Price then
		card.onSell = function() -- ask the team to buy it for us, or take that back
			local state = MatchController.current
			if state and not asked and not canBuy(state) then
				trade(`gun:{index}`) -- says why not
			else
				MatchController:send("request", index)
			end
		end
	end

	for _, offer in Shop.Attachments do
		local attachment = attachments[offer.Key]
		local name = Shop.attachmentFor(entry.Gun, offer.Key)
		attachment.frame.Visible = name ~= nil
		if not name then
			continue
		end
		local item = `attachment:{index}:{offer.Key}`
		local on = owned and gun.fitted[offer.Slot] == offer.Key
		local mine = on and gun.parts[offer.Key] == true -- bought this round
		attachment.set(offer.Name, Shop.modelOf(name))
		attachment.state(
			if mine then `SELL ${offer.Price}` elseif on then "ON" else price(offer.Price),
			{ owned = on, bought = mine, poor = offer.Price > me.credits, off = not owned }
		)
		attachment.onBuy = if owned and not on then buying(item) else nil
		attachment.onSell = if mine then selling(item) else nil
	end
end

-- A gadget, an ability or a shield: whether we have it, and whether it was bought this round (`fresh`). `again`: it can
-- be bought while we have it.
local function fillThing(card: any, item: string, thing: any, has: boolean, fresh: boolean, again: boolean, me: any)
	if thing.Taken then
		-- never bought (Graverobber's): it comes from her other ability, and a click only says so
		local agent = me.agent and Agents.All[me.agent]
		local from = string.upper(if agent then agent.Expensive.Name else "ability")
		card.state(`VIA {from}`, { owned = false, bought = false, poor = false, off = true })
		card.onBuy = function()
			MatchController:say(`YOU CAN'T BUY THIS: USE {from} ON DEAD ENEMIES`)
		end
		card.onSell = nil
		return
	end
	card.state(
		if fresh then `SELL ${UI.credits(thing.Price)}` elseif has then "OWNED" else price(thing.Price),
		{ owned = has, bought = fresh, poor = thing.Price > me.credits }
	)
	card.onBuy = if not has or again then buying(item) else nil
	card.onSell = if fresh then selling(item) else nil
end

local function fillGoods(me: any)
	local agent = me.agent and Agents.All[me.agent]
	for index in guns do
		local entry = agent and agent.Guns[index]
		window.columns[index].Visible = entry ~= nil
		if entry then
			fillGun(index, entry, me)
		end
	end
	for _, kind in KINDS do
		local thing = agent and agent[THINGS[kind]]
		items[kind].frame.Visible = thing ~= nil
		if thing then
			items[kind].set(thing.Item, if thing.Taken then "Stolen" else thing.Name) -- (short: where it comes from is beside it)
			fillThing(items[kind], kind, thing, me[kind] == true, me[kind .. "Fresh"] == true, false, me)
		end
	end
	for _, shield in Shop.Armor do
		local on = me.armor == shield.Key
		-- a shield that has taken hits can be bought again
		fillThing(armor[shield.Key], `armor:{shield.Key}`, shield, on, on and me.armorFresh == true, true, me)
	end
end

local function alive(): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- When our spawn force field ends (server time), while it is up.
local function fieldEnds(): number?
	local character = player.Character
	return character and character:GetAttribute(DeathmatchConfig.FieldAttribute) :: number?
end

local function deathmatchOver(): boolean
	local folder = ReplicatedStorage:FindFirstChild(DeathmatchConfig.FolderName)
	local phase = folder and folder:GetAttribute("Phase")
	return phase == "finale" or phase == "ended"
end

local function toolOf(gun: string): Tool?
	for _, place in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, tool in if place then place:GetChildren() else {} do
			if tool:IsA("Tool") and tool:GetAttribute("GunType") == gun then
				return tool
			end
		end
	end
	return nil
end

local function fillArmory()
	for index, slot in guns do
		local entry = DeathmatchConfig.Armory[index]
		window.columns[index].Visible = entry ~= nil
		if not entry then
			continue
		end
		local owned = if taken then taken == entry.Gun else toolOf(entry.Gun) ~= nil
		slot.card.set(entry.Kind, entry.Gun, Shop.modelOf(entry.Gun))
		slot.card.state(if owned then "EQUIPPED" else "FREE", { owned = owned })
		slot.card.onBuy = function()
			taken = entry.Gun
			DeathmatchController.networker:fire("pick", index)
			fillArmory() -- it stays up: they may change their mind
		end
		for _, attachment in slot.attachments do
			attachment.frame.Visible = false
		end
	end
end

local function refresh()
	if ShopScreen.deathmatch then
		if ShopScreen.open then
			fillArmory()
		end
		return
	end
	local state = MatchController.current
	if not ShopScreen.open or not state or not state.me then
		return
	end
	local least, fresh = MatchController:minNext(state)
	CreditText.put(window.credits, `CREDITS  ${UI.credits(state.me.credits)}`)
	CreditText.put(window.nextRound, if fresh then `NEXT ROUND  ${UI.credits(least)}  ({fresh})` else `MIN NEXT ROUND  ${UI.credits(least)}`)
	fillTeam()
	fillGoods(state.me)
end

-- The best gun we have, as a Tool (the last of our agent's that we own: they go from cheapest to best).
local function bestGun(): Tool?
	if ShopScreen.deathmatch then
		local own = taken and toolOf(taken)
		return own or (player.Character and player.Character:FindFirstChildOfClass("Tool"))
	end
	local state = MatchController.current
	local me = state and state.me
	local agent = me and me.agent and Agents.All[me.agent]
	for index = if agent then #agent.Guns else 0, 1, -1 do
		if me.guns[index] then
			for _, place in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
				for _, tool in if place then place:GetChildren() else {} do
					if tool:IsA("Tool") and tool:GetAttribute("GunType") == agent.Guns[index].Gun then
						return tool
					end
				end
			end
		end
	end
	return nil
end

function ShopScreen.setOpen(self, open: boolean)
	local state = MatchController.current
	if open and self.deathmatch then
		if not alive() or deathmatchOver() or not fieldEnds() then
			return
		end
	elseif open and (not state or state.phase ~= "playing" or not state.me or state.roundOver or workspace:GetServerTimeNow() >= state.buyEnds) then
		return -- only in the buy phase
	end
	if open == self.open then
		return
	end
	self.open = open
	-- the shop has the screen to itself: no HUD, no crosshair and nothing in our hands
	Hud.cover(open)
	GunHud:refresh()
	ViewmodelController:hideAll(open)
	-- nor the chat, which lies over the top of the guns and takes their clicks
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not open)
	refresh()
	window.gui.Enabled = open
	window.shade.Enabled = open
	if open then
		window.grow()
		if not Parts.compact() then -- the shop takes all of a phone's screen
			preview.show(bestGun)
		end
	else
		preview.hide()
	end
	MouseController:setFree(open)
end

---------------------------------------------------------------------
-- Building it
---------------------------------------------------------------------
local function build()
	window = Window.new("ShopScreen")
	window.message.Text = HINTS[Keybinds.device()]
	window.close.Activated:Connect(function()
		ShopScreen:setOpen(false)
	end)
	for index = 1, TEAM_MAX do
		team[index] = TeamCard.new(index)
		team[index].frame.Parent = window.team
	end
	for index, column in window.columns do
		local card = GunCard.new()
		card.frame.Parent = column
		local attachments = {}
		for order, offer in Shop.Attachments do
			-- under the gun, the last of them (the suppressor) first
			local attachment = AttachmentCard.new(2 + #Shop.Attachments - order)
			attachment.frame.Parent = column
			attachments[offer.Key] = attachment
		end
		guns[index] = { card = card, attachments = attachments }
	end
	for order, kind in KINDS do
		items[kind] = ItemCard.new(order)
		items[kind].frame.Parent = window.items
	end
	for order, shield in Shop.Armor do
		local card = ArmorCard.new(order)
		card.set(shield.Key .. " armor", shield.Amount)
		card.frame.Parent = window.armor
		armor[shield.Key] = card
	end
	preview = PlayerPreview.new()
	preview.frame.Parent = window.gui
	window.gui.Parent = player:WaitForChild("PlayerGui")
	window.shade.Parent = window.gui.Parent
end

-- Only the guns are left of the window: no team, items, armor or credits.
local function strip()
	window.team.Parent.Visible = false
	window.items.Visible = false
	window.armor.Visible = false
	window.credits.Visible = false
	window.nextRound.Visible = false
	window.columns[1].Parent.Parent.Position = UDim2.fromScale(0.1475, 0) -- the guns in the middle
end

-- Opens the armory as each new life's force field goes up, and shuts it as it comes down.
local function follow(character: Model)
	local up = false
	local function changed()
		if player.Character ~= character then
			return
		end
		local now = character:GetAttribute(DeathmatchConfig.FieldAttribute) ~= nil
		if now ~= up then
			up = now
			ShopScreen:setOpen(now)
			if now then
				task.delay(0.5, refresh) -- the guns may come after the body
			end
		end
	end
	character:GetAttributeChangedSignal(DeathmatchConfig.FieldAttribute):Connect(changed)
	task.defer(changed)
end

function ShopScreen.start(self)
	self.deathmatch = not (FLAGS.TEAMS_ENABLED or FLAGS.MATCHES_ENABLED or FLAGS.GUN_GAME or FLAGS.testing() or FLAGS.MODE == "tutorial")
	if not self.deathmatch and not MatchController.networker then
		return -- no matches
	end
	build()
	if self.deathmatch then
		strip()
	end
	local context = Instance.new("InputContext")
	context.Name = "ShopContext"
	local action = Instance.new("InputAction")
	action.Name = "Shop"
	action.Parent = context
	Keybinds.binding("Shop", action)
	-- on a controller it only opens it: the d-pad moves about in it, and B closes it (PadMenus)
	local pad = Instance.new("InputAction")
	pad.Name = "OpenShop"
	Keybinds.binding(Keybinds.Pad.Shop, pad)
	pad.Parent = context
	pad.Pressed:Connect(function()
		if not MouseController.free then
			self:setOpen(true)
		end
	end)
	context.Parent = script
	action.Pressed:Connect(function()
		self:setOpen(not self.open)
	end)
	MouseController:onChanged(function(free)
		if not free then
			self:setOpen(false) -- the mouse was locked again (V)
		end
	end)
	if not self.deathmatch then
		MatchController:onChanged(function(state)
			if state.phase ~= "playing" or not state.me then
				self:setOpen(false)
			end
			refresh()
		end)
	end
	RunService.PreRender:Connect(function()
		if self.deathmatch then
			if self.open then
				local ends = fieldEnds()
				if not alive() or deathmatchOver() or not ends then
					self:setOpen(false)
				else
					local left = math.max(math.ceil(ends - workspace:GetServerTimeNow()), 0)
					local folder = ReplicatedStorage:FindFirstChild(DeathmatchConfig.FolderName)
					-- before the start the field's clock isn't running yet
					window.timer.Text = if folder and folder:GetAttribute("Phase") == "playing"
						then string.format("Ends in %02d:%02d", left // 60, left % 60)
						else ""
					window.message.Text = "PICK A GUN  ·  MOVING AWAY CLOSES THE ARMORY"
				end
			end
			return
		end
		local state = MatchController.current
		if not self.open or not state then
			return
		end
		local left = math.ceil(state.buyEnds - workspace:GetServerTimeNow())
		if left <= 0 or state.roundOver then
			self:setOpen(false) -- the buy phase is over
			return
		end
		window.timer.Text = string.format("Ends in %02d:%02d", left // 60, left % 60)
		window.message.Text = if canBuy(state) then HINTS[Keybinds.device()] else "YOU CAN'T BUY WHILE DEAD"
	end)
	if self.deathmatch then
		player.CharacterAdded:Connect(function(character)
			self:setOpen(false) -- the last life's
			follow(character)
		end)
		if player.Character then
			follow(player.Character)
		end
	end
end

return ShopScreen
