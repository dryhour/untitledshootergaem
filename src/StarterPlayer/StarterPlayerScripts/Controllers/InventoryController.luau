-- The inventory, in place of Roblox's hotbar: 1 main weapon, 2 sidearm, 3 knife, then 4, 5, 6 and 7 for
-- the bomb and gadgets, one each (so the slots 5 to 7 only exist when something is in them).
-- The number keys and the scroll wheel switch, G drops what is in hand and F picks up what is at your feet
-- (InventoryService). Off while there is no match being played, so nothing can be taken out in agent select.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local Items = require(Shared:WaitForChild("Items"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local BombController = require(script.Parent.BombController)
local MatchController = require(script.Parent.MatchController)
local MouseController = require(script.Parent.MouseController)

local SpectateController = require(script.Parent.SpectateController)

local Hud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Hud"))
local InventoryHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("InventoryHud"))

local LAST_SLOT = 7
local REACH = 8 -- a little under the server's, so what is offered can be taken

local player = Players.LocalPlayer

local InventoryController = { networker = nil :: any }

local offered: Model? = nil -- the pickup the prompt is about

local function living(): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character, humanoid
end

-- Whether there is an inventory to use at all right now.
local function usable(): boolean
	if player:GetAttribute("Rifting") then
		return false -- through a Voltage Rift: the weapon comes back by itself after (AbilityAim)
	end
	if not FLAGS.MATCHES_ENABLED or not FLAGS.TEAMS_ENABLED then
		return true
	end
	local state = MatchController.current
	return state ~= nil and state.phase == "playing"
end

-- Their tools in each slot: guns in 1 and 2, the knife in 3, then the bomb and gadgets one to a slot from 4 (Items.layout).
local function slots(): { { Tool } }
	local tools: { Instance } = {}
	for _, place in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, tool in if place then place:GetChildren() else {} do
			table.insert(tools, tool)
		end
	end
	return Items.layout(tools)
end

local function held(): Tool?
	local character = living()
	return if character then Held.get(player) else nil
end

-- Takes out what is in `slot`; again, the next thing in it.
function InventoryController.select(_self, slot: number)
	local character, humanoid = living()
	if not character or not humanoid or not usable() or character:GetAttribute("Rifting") then
		return
	end
	local tools = slots()[slot]
	if #tools == 0 then
		return
	end
	local current = held()
	local index = current and table.find(tools, current)
	local tool = tools[if index then index % #tools + 1 else 1]
	if tool ~= current then
		Held.equip(player, tool)
	end
end

-- The next tool along, in slot order, wrapping around.
function InventoryController.cycle(_self, step: number)
	local character, humanoid = living()
	if not character or not humanoid or not usable() or character:GetAttribute("Rifting") then
		return
	end
	local all = {}
	for _, tools in slots() do
		for _, tool in tools do
			table.insert(all, tool)
		end
	end
	if #all == 0 then
		return
	end
	local current = held()
	local index = current and table.find(all, current)
	local nextIndex = if index then (index - 1 + step) % #all + 1 elseif step > 0 then 1 else #all
	if all[nextIndex] ~= current then
		Held.equip(player, all[nextIndex])
	end
end

local function nearest(): Model?
	local character = living()
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local folder = workspace:FindFirstChild("Pickups")
	if not root or not folder then
		return nil
	end
	local best, bestDistance = nil, REACH
	for _, model in folder:GetChildren() do
		local main = model:IsA("Model") and model.PrimaryPart
		local distance = main and (main.Position - root.Position).Magnitude
		if distance and distance < bestDistance then
			best, bestDistance = model :: Model, distance
		end
	end
	return best
end

-- The loadout of whoever we are watching: the server keeps what each one carries in attributes (InventoryService).
local function watchedSlots(who: Instance): { { name: string, active: boolean } }
	local names = string.split((who:GetAttribute("LoadoutView") or "") :: string, "|")
	local active = (who:GetAttribute("LoadoutActive") or 0) :: number
	local shown = {}
	for slot = 1, LAST_SLOT do
		shown[slot] = { name = names[slot] or "", active = slot == active }
	end
	return shown
end

local function update()
	local watching = SpectateController:watching()
	if watching then
		offered = nil
		InventoryHud.set(watchedSlots(watching), nil)
		return
	end
	local character, humanoid = living()
	local on = usable()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	if humanoid and not on and held() then
		Held.equip(player, nil)
	end
	if not character or not on then
		offered = nil
		InventoryHud.set(nil, nil)
		return
	end
	local current = held()
	local shown = {}
	for slot, tools in slots() do
		local names, active = {}, false
		for _, tool in tools do
			table.insert(names, tool:GetAttribute("GunType") or tool.Name)
			active = active or tool == current
		end
		shown[slot] = { name = table.concat(names, " + "), active = active }
	end
	offered = if MouseController.free then nil else nearest()
	local prompt = if offered then `F  PICK UP {string.upper(tostring(offered:GetAttribute("Label") or offered.Name))}` else nil
	if not prompt and not MouseController.free and BombController:canPickUp() then
		prompt = "F  PICK UP BOMB" -- a dropped bomb, for an attacker (BombController)
	end
	InventoryHud.set(shown, prompt)
end

local function action(context: InputContext, name: string, keys: { Enum.KeyCode }, pressed: () -> ())
	local new = Instance.new("InputAction")
	new.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = new
	end
	new.Parent = context
	new.Pressed:Connect(function()
		if not MouseController.free and not Hud.covered then -- not in the shop
			pressed()
		end
	end)
end

function InventoryController.init(self)
	self.networker = Networker.client.new("InventoryService", self)
	-- what we take out is ours at once, and the server hears of it (Shared/Held)
	Held.send = function(who, tool)
		if who == player then
			self.networker:fire("equip", tool)
		end
	end
end

-- Called by InventoryService: the server put this in our hand (a pickup, a new gun, a gadget), or emptied it.
function InventoryController.hold(_self, tool: Tool?)
	if tool == nil or (typeof(tool) == "Instance" and tool:IsA("Tool")) then
		Held.set(player, tool)
	end
end

function InventoryController.start(self)
	local context = Instance.new("InputContext")
	context.Name = "InventoryContext"
	local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven }
	for slot, key in keys do
		action(context, `Slot{slot}`, { key }, function()
			-- on a site with the bomb, or beside it, 4 is for planting and defusing (BombController)
			if slot ~= 4 or not BombController:claims() then
				self:select(slot)
			end
		end)
	end
	action(context, "Drop", { Enum.KeyCode.G }, function()
		if usable() and held() then
			local camera = workspace.CurrentCamera
			self.networker:fire("drop", if camera then camera.CFrame.LookVector else nil)
		end
	end)
	action(context, "PickUp", { Enum.KeyCode.F }, function()
		if usable() and offered then
			self.networker:fire("pickup", offered)
		elseif usable() then
			BombController:pickUp()
		end
	end)
	local scroll = Instance.new("InputAction")
	scroll.Name = "Scroll"
	scroll.Type = Enum.InputActionType.Direction1D
	local wheel = Instance.new("InputBinding")
	wheel.Name = "WheelBinding"
	wheel.KeyCode = Enum.KeyCode.MouseWheel
	wheel.Parent = scroll
	scroll.Parent = context
	scroll.StateChanged:Connect(function(amount: number)
		if amount ~= 0 and ComfortSettings.scrollswap and not MouseController.free and not Hud.covered then
			self:cycle(if amount < 0 then 1 else -1) -- down is the next tool, up the previous one
		end
	end)
	context.Parent = script

	-- a gun hitting the floor
	local folder = workspace:WaitForChild("Pickups")
	folder.ChildAdded:Connect(function(model)
		if model:IsA("Model") and model:GetAttribute("Kind") == "Gun" then
			task.delay(0.35, function()
				local main = model.PrimaryPart
				if main and model.Parent then
					GunSounds.playDrop(main)
				end
			end)
		end
	end)
	-- a new life starts with the main weapon out
	local function onCharacter(character: Model)
		local backpack = player:WaitForChild("Backpack", 10)
		local ends = os.clock() + 3
		while backpack and player.Character == character and os.clock() < ends and not held() do
			task.wait(0.2)
			local list = slots()
			if list[1][1] or (list[2][1] and os.clock() > ends - 1.5) then
				self:select(if list[1][1] then 1 else 2)
				break
			end
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	RunService.PreRender:Connect(update)
end

return InventoryController
