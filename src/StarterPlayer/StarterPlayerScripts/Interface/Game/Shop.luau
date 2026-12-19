-- The shop, during a match: B opens and closes it (the mouse is freed while it is open). Your agent's three guns,
-- the first one free; attachments for each gun you have; your gadget, abilities and shields; and your team's
-- credits and best guns. Click something to buy it, and right click it to sell it back, in the round it was bought.
-- Right click a gun you don't have to ask your team for it; a teammate's request shows by their name, with a
-- button to buy it for them. At the top: the least you will have next round, and what the last round paid.
-- Only in the buy phase; MatchService decides everything.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local Shop = require(Shared:WaitForChild("Shop"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)

local GUN_WIDTH = 196

local player = Players.LocalPlayer

local ShopScreen = { open = false }

local gui: ScreenGui
local credits: TextLabel, status: TextLabel, nextRound: TextLabel, lastRound: TextLabel
local team: Frame, goods: Frame

local function clear(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function canBuy(state: any): boolean
	return not state.roundOver and workspace:GetServerTimeNow() < state.buyEnds and player:GetAttribute("Alive") == true
end

-- A card to click: a small label on top, a name, and a price or what it is now along the bottom. With `model`,
-- a picture of it in the middle, and the name small under it.
local function card(parent: Instance, props: { [string]: any }, top: string, name: string, bottom: string, bottomColor: Color3, owned: boolean, model: Instance?): TextButton
	local button = UI.button(parent, "", 14, props)
	button.BackgroundColor3 = if owned then UI.GoodSoft else UI.White
	UI.stroke(button, if owned then UI.Good else UI.Line)
	UI.text(button, top, 11, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 14), TextColor3 = UI.Muted })
	if model then
		local size = props.Size :: UDim2
		UI.viewport(button, model, (size.X.Offset - 24) / (size.Y.Offset - 70), {
			Position = UDim2.fromOffset(12, 24),
			Size = UDim2.new(1, -24, 1, -70),
		})
		UI.text(button, name, 12, {
			Position = UDim2.new(0, 12, 1, -44),
			Size = UDim2.new(1, -24, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	else
		UI.text(button, name, 16, {
			Position = UDim2.fromOffset(12, 26),
			Size = UDim2.new(1, -24, 0, 40),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
	end
	UI.text(button, bottom, 14, {
		Position = UDim2.new(0, 12, 1, -24),
		Size = UDim2.new(1, -24, 0, 18),
		TextColor3 = bottomColor,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	return button
end

-- A holo sight has no model of its own: a ring with a red dot instead.
local function holoIcon(parent: Instance)
	local ring = Instance.new("Frame")
	ring.Position = UDim2.fromOffset(18, 7)
	ring.Size = UDim2.fromOffset(20, 20)
	ring.BackgroundColor3 = UI.White
	ring.Parent = parent
	UI.corner(ring, 10)
	UI.stroke(ring, UI.Text, 2)
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = UI.Theirs
	dot.Parent = ring
	UI.corner(dot, 3)
end

-- The grenade as it looks in the hand.
local grenade: Model? = nil
local function grenadeModel(): Model
	if not grenade then
		local model = Instance.new("Model")
		local handle, cap = GrenadeFlight.parts(false)
		handle.Parent = model
		cap.Parent = model
		grenade = model
	end
	return grenade :: Model
end

local function fillTeam()
	clear(team)
	UI.text(team, "YOUR TEAM", 12, { LayoutOrder = 0, TextColor3 = UI.Muted })
	local squad = MatchController:squad()
	local list = {}
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Squad") == squad then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	for index, other in list do
		local id = other:GetAttribute("Agent")
		local agent = id and Agents.All[id]
		local row = UI.panel(team, { LayoutOrder = index, Size = UDim2.new(1, 0, 0, 70) })
		UI.text(row, other.DisplayName, 13, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -90, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
		UI.text(row, UI.credits(other:GetAttribute("Credits") or 0), 13, {
			Position = UDim2.new(1, -80, 0, 6),
			Size = UDim2.fromOffset(70, 18),
			TextColor3 = UI.Ours,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		UI.text(row, if agent then string.upper(agent.Name) else "", 11, { Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -20, 0, 14), TextColor3 = UI.Muted })
		local guns = string.split(other:GetAttribute("Guns") or "", ",")
		local model = Shop.modelOf(guns[#guns] or "") -- their best gun
		if model then
			UI.viewport(row, model, 180 / 26, { Position = UDim2.fromOffset(10, 40), Size = UDim2.new(1, -20, 0, 26) })
		end
		-- a gun they have asked for: anyone else can buy it for them
		local wants = other:GetAttribute("Wants")
		local asked = agent and type(wants) == "number" and agent.Guns[wants]
		if asked then
			row.Size = UDim2.new(1, 0, 0, 100)
			UI.text(row, `WANTS {string.upper(asked.Gun)}`, 11, {
				Position = UDim2.fromOffset(10, 72),
				Size = UDim2.new(1, -82, 0, 20),
				TextColor3 = UI.Ours,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			if other ~= player then
				local buy = UI.button(row, `BUY {UI.credits(asked.Price or 0)}`, 11, {
					Position = UDim2.new(1, -72, 0, 70),
					Size = UDim2.fromOffset(64, 24),
					BackgroundColor3 = UI.GoodSoft,
				})
				UI.stroke(buy, UI.Good)
				buy.Activated:Connect(function()
					MatchController:send("gift", other.UserId)
				end)
			end
		end
	end
end

local function fillGoods(state: any)
	clear(goods)
	local me = state.me
	local agent = me and me.agent and Agents.All[me.agent]
	if not agent then
		return
	end
	-- Buys `item`, or with `selling` sells it back.
	local function trade(item: string, selling: boolean)
		if not canBuy(state) then
			MatchController:say(if not player:GetAttribute("Alive") then "YOU CAN'T BUY WHILE DEAD"
				elseif selling then "YOU CAN ONLY SELL DURING THE BUY PHASE"
				else "YOU CAN ONLY BUY DURING THE BUY PHASE")
			return
		end
		MatchController:send(if selling then "sell" else "buy", item)
	end
	local function sell(price: number): string
		return `RIGHT CLICK SELLS  +{UI.credits(price)}`
	end

	for index, entry in agent.Guns do
		local x = (index - 1) * (GUN_WIDTH + 12)
		local gun = me.guns[index]
		local owned = gun ~= false and gun ~= nil
		local fresh = owned and gun.fresh == true -- bought this round, so it can be sold
		local price = entry.Price or 0
		local asked = not owned and me.request == index
		local bottom = if fresh and gun.gift then "A GIFT  ·  R-CLICK RETURNS IT"
			elseif fresh then sell(price)
			elseif owned then "OWNED"
			elseif asked then "ASKED FOR  ·  R-CLICK CANCELS"
			else UI.credits(price)
		local color = if fresh or asked then UI.Ours elseif owned then UI.Good elseif price > me.credits then UI.Theirs else UI.Text
		local kind = if index == 1 then `{string.upper(entry.Kind)}  ·  FREE` else string.upper(entry.Kind)
		local button = card(goods, { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(GUN_WIDTH, 130) }, kind, entry.Gun, bottom, color, owned, Shop.modelOf(entry.Gun))
		if not owned then
			button.Activated:Connect(function()
				trade(`gun:{index}`, false)
			end)
			if entry.Price then
				button.MouseButton2Click:Connect(function() -- ask the team to buy it for us
					if not asked and not canBuy(state) then
						return trade(`gun:{index}`, false) -- says why not
					end
					MatchController:send("request", index)
				end)
			end
		elseif fresh then
			button.MouseButton2Click:Connect(function()
				trade(`gun:{index}`, true)
			end)
		end

		local y = 140
		for _, offer in Shop.Attachments do
			local name = Shop.attachmentFor(entry.Gun, offer.Key)
			if not name then
				continue
			end
			local on = owned and gun.fitted[offer.Slot] == offer.Key
			local mine = on and gun.parts[offer.Key] == true -- bought this round
			local usable = owned and (mine or not on)
			local status = if mine then `R-CLICK SELL +{offer.Price}` elseif on then "ON" else UI.credits(offer.Price)
			local row = UI.button(goods, "", 13, {
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(GUN_WIDTH, 34),
				BackgroundColor3 = if not owned then UI.Soft elseif on then UI.GoodSoft else UI.White,
				AutoButtonColor = usable,
			})
			UI.stroke(row, if on then UI.Good else UI.Line)
			local model = Shop.modelOf(name)
			if model then
				UI.viewport(row, model, 44 / 26, { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(44, 26) })
			else
				holoIcon(row)
			end
			UI.text(row, offer.Name, 12, { Position = UDim2.fromOffset(58, 3), Size = UDim2.new(1, -64, 0, 14), TextColor3 = if owned then UI.Text else UI.Muted })
			UI.text(row, status, 11, {
				Position = UDim2.fromOffset(58, 18),
				Size = UDim2.new(1, -64, 0, 13),
				TextColor3 = if not owned then UI.Muted elseif mine then UI.Ours elseif on then UI.Good else UI.Text,
			})
			if mine then
				row.MouseButton2Click:Connect(function()
					trade(`attachment:{index}:{offer.Key}`, true)
				end)
			elseif usable then
				row.Activated:Connect(function()
					trade(`attachment:{index}:{offer.Key}`, false)
				end)
			end
			y += 40
		end
	end

	-- gadget, abilities and shields, along the bottom
	local things = {
		{ item = "gadget", kind = "GADGET  4", thing = agent.Gadget, has = me.gadget, fresh = me.gadgetFresh },
		{ item = "ability", kind = "ABILITY  Q", thing = agent.Ability, has = me.ability, fresh = me.abilityFresh },
		{ item = "expensive", kind = "ABILITY  E", thing = agent.Expensive, has = me.expensive, fresh = me.expensiveFresh },
	}
	for _, shield in Shop.Armor do
		local on = me.armor == shield.Key
		table.insert(things, { item = `armor:{shield.Key}`, kind = "ARMOR", thing = shield, has = on, fresh = on and me.armorFresh })
	end
	for order, entry in things do
		local thing, has, fresh = entry.thing, entry.has == true, entry.fresh == true
		local bottom = if fresh then `R-CLICK +{thing.Price}` elseif has then "OWNED" else UI.credits(thing.Price)
		local color = if fresh then UI.Ours elseif has then UI.Good elseif thing.Price > me.credits then UI.Theirs else UI.Text
		local button = card(goods, {
			Position = UDim2.new(0, (order - 1) * 126, 1, -120),
			Size = UDim2.fromOffset(116, 120),
		}, entry.kind, thing.Name, bottom, color, has, if thing.Item == "Grenade" then grenadeModel() else nil)
		-- a shield that has taken hits can be bought again
		if not has or entry.kind == "ARMOR" then
			button.Activated:Connect(function()
				trade(entry.item, false)
			end)
		end
		if fresh then
			button.MouseButton2Click:Connect(function()
				trade(entry.item, true)
			end)
		end
	end
end

local function refresh()
	local state = MatchController.current
	if not ShopScreen.open or not state then
		return
	end
	credits.Text = `CREDITS  {UI.credits(if state.me then state.me.credits else 0)}`
	if state.me then
		local least, fresh = MatchController:minNext(state)
		nextRound.Text = if fresh then `NEXT ROUND  {UI.credits(least)}  ({fresh})` else `MIN NEXT ROUND  {UI.credits(least)}`
		lastRound.Text = ""
	end
	fillTeam()
	fillGoods(state)
end

function ShopScreen.setOpen(self, open: boolean)
	local state = MatchController.current
	if open and (not state or state.phase ~= "playing" or not state.me or state.roundOver or workspace:GetServerTimeNow() >= state.buyEnds) then
		return -- only in the buy phase
	end
	if open == self.open then
		return
	end
	self.open = open
	gui.Enabled = open
	MouseController:setFree(open)
	refresh()
end

local function build()
	gui = UI.gui("Shop", 25, player:WaitForChild("PlayerGui"))
	gui.Enabled = false
	local panel = UI.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(880, 560),
	})
	UI.text(panel, "SHOP", 24, { Position = UDim2.fromOffset(20, 16), Font = Enum.Font.GothamBlack })
	status = UI.text(panel, "", 13, { Position = UDim2.fromOffset(100, 24), Size = UDim2.fromOffset(300, 18), TextColor3 = UI.Muted })
	credits = UI.text(panel, "", 20, {
		Position = UDim2.new(1, -330, 0, 18),
		Size = UDim2.fromOffset(260, 26),
		TextColor3 = UI.Ours,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	nextRound = UI.text(panel, "", 12, {
		Position = UDim2.new(1, -330, 0, 44),
		Size = UDim2.fromOffset(260, 16),
		TextColor3 = UI.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	lastRound = UI.text(panel, "", 11, {
		Position = UDim2.new(0, 20, 1, -24),
		Size = UDim2.new(1, -190, 0, 14),
		TextColor3 = UI.Muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local close = UI.button(panel, "X", 16, { Position = UDim2.new(1, -52, 0, 14), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = UI.Soft })
	close.Activated:Connect(function()
		ShopScreen:setOpen(false)
	end)
	UI.text(panel, "CLICK BUYS  ·  RIGHT CLICK SELLS BACK, OR ASKS YOUR TEAM FOR A GUN", 11, {
		Position = UDim2.fromOffset(100, 42),
		Size = UDim2.fromOffset(420, 14),
		TextColor3 = UI.Muted,
	})
	UI.text(panel, "B TO CLOSE", 11, { Position = UDim2.new(1, -150, 1, -24), Size = UDim2.fromOffset(130, 14), TextColor3 = UI.Muted, TextXAlignment = Enum.TextXAlignment.Right })

	team = Instance.new("Frame")
	team.BackgroundTransparency = 1
	team.Position = UDim2.fromOffset(20, 66)
	team.Size = UDim2.fromOffset(200, 460)
	team.Parent = panel
	UI.list(team, false, 8)

	goods = Instance.new("Frame")
	goods.BackgroundTransparency = 1
	goods.Position = UDim2.fromOffset(240, 66)
	goods.Size = UDim2.new(1, -260, 1, -100)
	goods.Parent = panel
end

function ShopScreen.start(self)
	if not MatchController.networker then
		return -- no matches
	end
	build()
	local context = Instance.new("InputContext")
	context.Name = "ShopContext"
	local action = Instance.new("InputAction")
	action.Name = "Shop"
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.Name = "KeyboardBinding"
	binding.KeyCode = Enum.KeyCode.B
	binding.Parent = action
	context.Parent = script
	action.Pressed:Connect(function()
		self:setOpen(not self.open)
	end)
	MouseController:onChanged(function(free)
		if not free then
			self:setOpen(false) -- the mouse was locked again (V)
		end
	end)
	MatchController:onChanged(function(state)
		if state.phase ~= "playing" or not state.me then
			self:setOpen(false)
		end
		refresh()
	end)
	RunService.PreRender:Connect(function()
		local state = MatchController.current
		if not self.open or not state then
			return
		end
		local left = state.buyEnds - workspace:GetServerTimeNow()
		if left <= 0 or state.roundOver then
			self:setOpen(false) -- the buy phase is over
			return
		end
		if canBuy(state) then
			status.Text = `BUY PHASE  ·  {UI.clock(left)}`
			status.TextColor3 = UI.Muted
		else
			status.Text = if player:GetAttribute("Alive") then "BUYING IS OVER FOR THIS ROUND" else "YOU CAN'T BUY WHILE DEAD"
			status.TextColor3 = UI.Theirs
		end
	end)
end

return ShopScreen
