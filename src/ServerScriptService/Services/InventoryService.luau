-- Things on the ground. G drops what you hold, F picks something up, and the dead drop their gun.
-- Pickups are real parts in Workspace.Pickups, so everyone sees them in the same place; InventoryController
-- shows the prompt and asks. One main weapon and one sidearm: taking another drops the old one.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attachments = require(Shared.Attachments)
local Items = require(Shared.Items)
local FLAGS = require(Shared.FLAGS)
local Ragdoll = require(Shared.Utils.Ragdoll)
local Networker = require(ReplicatedStorage.Packages.Networker)

local BombService = require(script.Parent.BombService)
local DeathService = require(script.Parent.DeathService)
local LoadoutService = require(script.Parent.LoadoutService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local REACH = 9 -- studs from the body to what it picks up
local LIFETIME = 60 -- seconds, without rounds to clear them away

local folder: Folder
local InventoryService = {
	onChanged = nil :: ((Player) -> ())?, -- MatchService: their things changed
}

local function living(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return character, humanoid, root
end

local function changed(player: Player)
	if InventoryService.onChanged then
		InventoryService.onChanged(player)
	end
end

-- "Gun", "Grenade", "SmokeGrenade" or "Gadget", if this tool can lie on the ground.
local function kindOf(tool: Instance): string?
	for _, tag in { "Gun", "Grenade", "SmokeGrenade", "Gadget" } do
		if CollectionService:HasTag(tool, tag) then
			return tag
		end
	end
	return nil
end

-- Turns a tool into a pickup at its place, moving at `velocity`, and destroys the tool.
local function makePickup(tool: Tool, fallback: CFrame, velocity: Vector3)
	local kind = kindOf(tool)
	if not kind or tool:GetAttribute("Thrown") then
		return
	end
	local copy = tool:Clone()
	local main = (copy:FindFirstChild("gun") or copy:FindFirstChild("Handle")) :: BasePart?
	if not main then
		copy:Destroy()
		return
	end
	local model = Instance.new("Model")
	model.Name = tool.Name
	for _, child in copy:GetChildren() do
		child.Parent = model
	end
	copy:Destroy()
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = item == main
			item.CanTouch = item == main
			item.Massless = item ~= main
			item.CollisionGroup = Ragdoll.CollisionGroup
		end
	end
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Label", if kind == "Gun" then tool:GetAttribute("GunType") else tool.Name)
	for _, name in { "GunType", "Ammo", "Reserve", "Kind", "Origin" } do
		if tool:GetAttribute(name) ~= nil then
			model:SetAttribute(if name == "Kind" then "Gadget" else name, tool:GetAttribute(name))
		end
	end
	for _, slot in Attachments.Slots do
		model:SetAttribute(Attachments.attribute(slot), tool:GetAttribute(Attachments.attribute(slot)))
	end
	model.PrimaryPart = main
	if not main:IsDescendantOf(workspace) and main.Position.Magnitude < 1 then
		model:PivotTo(fallback) -- it was in a backpack, so it isn't anywhere
	end
	tool:Destroy()
	model.Parent = folder
	-- it lands with a thud: no bounce, and it stops quickly instead of sliding on
	main.CustomPhysicalProperties = PhysicalProperties.new(1.5, 1, 0, 100, 100)
	main.AssemblyLinearVelocity = velocity
	main:SetNetworkOwner(nil)
	local landed = false
	local touch: RBXScriptConnection
	touch = main.Touched:Connect(function(other)
		if landed or other:IsDescendantOf(model) or other.CollisionGroup == Ragdoll.CollisionGroup then
			return
		end
		landed = true
		touch:Disconnect()
		local now = main.AssemblyLinearVelocity
		main.AssemblyLinearVelocity = Vector3.new(now.X * 0.3, math.min(now.Y, 0), now.Z * 0.3)
		main.AssemblyAngularVelocity *= 0.2
	end)
	if not Players.CharacterAutoLoads then
		return -- rounds clear them
	end
	task.delay(LIFETIME, model.Destroy, model)
end

local function inHand(tool: Tool, root: BasePart): CFrame
	local main = (tool:FindFirstChild("gun") or tool:FindFirstChild("Handle")) :: any
	return if main and tool.Parent ~= nil and tool.Parent:IsA("Model") then main.CFrame else root.CFrame * CFrame.new(0, 0, -2)
end

local THROW_SPEED = 40 -- studs/second a dropped gun leaves the hand at

local function drop(tool: Tool, root: BasePart, forward: number, velocity: Vector3?)
	local cframe = inHand(tool, root)
	-- which squad it first belonged to; a gun taken from the other team isn't kept for the next round
	local dropper = Roster.fromCharacter(root.Parent :: any)
	if dropper and tool:GetAttribute("Origin") == nil then
		tool:SetAttribute("Origin", dropper:GetAttribute("Squad"))
	end
	if not (tool.Parent and tool.Parent:IsA("Model")) then
		tool.Parent = folder -- into the world (not the character, which would equip it)
		cframe = root.CFrame * CFrame.new(0, 0.5, -2)
		for _, item in tool:GetChildren() do
			if item:IsA("BasePart") and (item.Name == "gun" or item.Name == "Handle") then
				item.CFrame = cframe
			end
		end
	end
	makePickup(tool, cframe, velocity or (root.CFrame.LookVector * forward + Vector3.new(0, forward * 0.4, 0) + root.AssemblyLinearVelocity))
end

-- Puts a gun of theirs on the ground in front of them (a kept gun that a bought one replaces).
function InventoryService.dropTool(_self, player: Player, tool: Tool)
	local _, _, root = living(player)
	if root and tool.Parent then
		drop(tool, root, 6)
		changed(player)
	end
end

-- Called by InventoryController (G).
function InventoryService.drop(_self, player: Player, look: any)
	if not FLAGS.GUN_THROWING then
		return
	end
	local character, _, root = living(player)
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not character or not root or not tool then
		return
	end
	if CollectionService:HasTag(tool, "Bomb") then
		BombService:dropBy(player)
		return
	end
	-- thrown the way the camera faces, in an arc
	local aim = if typeof(look) == "Vector3" and look.Magnitude > 0.1 then look.Unit else root.CFrame.LookVector
	drop(tool, root, 18, (aim + Vector3.yAxis * 0.3).Unit * THROW_SPEED + root.AssemblyLinearVelocity)
	changed(player)
end

-- Called by InventoryController (F).
function InventoryService.pickup(_self, player: Player, model: any)
	local character, humanoid, root = living(player)
	if not character or not humanoid or not root then
		return
	end
	if typeof(model) ~= "Instance" or not model:IsA("Model") or model.Parent ~= folder then
		return
	end
	local main = model.PrimaryPart
	if not main or (main.Position - root.Position).Magnitude > REACH then
		return
	end
	local kind = model:GetAttribute("Kind")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	-- what is in the slot it goes in
	local slot = if kind == "Gun" then nil else 4
	if kind == "Gun" then
		local cfg = require(Shared.GunConfig)[model:GetAttribute("GunType")]
		slot = if cfg.Slot == "Sidearm" then 2 else 1
	end
	for _, place in { backpack, character } :: { Instance } do
		for _, tool in place:GetChildren() do
			local same = if kind == "Gun" then Items.slotOf(tool) == slot else tool.Name == model.Name -- one of each gadget
			if tool:IsA("Tool") and same and not CollectionService:HasTag(tool, "Bomb") then
				drop(tool, root, 6)
			end
		end
	end

	local tool: Tool? = nil
	if kind == "Gun" then
		tool = LoadoutService:give(player, model:GetAttribute("GunType") :: any)
		if tool then
			tool:SetAttribute("Ammo", model:GetAttribute("Ammo"))
			tool:SetAttribute("Reserve", model:GetAttribute("Reserve"))
			tool:SetAttribute("Origin", model:GetAttribute("Origin"))
			for _, name in Attachments.Slots do
				tool:SetAttribute(Attachments.attribute(name), model:GetAttribute(Attachments.attribute(name)))
			end
		end
	else
		-- rebuilt from its parts
		local made = Instance.new("Tool")
		made.Name = model.Name
		made.CanBeDropped = false
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				child.CanCollide = false
				child.Massless = true
			end
			child.Parent = made
		end
		made:SetAttribute("Kind", model:GetAttribute("Gadget"))
		CollectionService:AddTag(made, kind)
		made.Parent = backpack
		tool = made
	end
	model:Destroy()
	if tool then
		humanoid:EquipTool(tool)
	end
	changed(player)
end

-- For BotService: what is lying on the ground to pick up, and from how near.
function InventoryService.onGround(_self): ({ Instance }, number)
	return folder:GetChildren(), REACH
end

-- Takes away everything on the ground.
function InventoryService.clear(_self)
	folder:ClearAllChildren()
end

-- What each of them carries, as attributes anyone can read (LoadoutView: the name in each of the 7 slots, joined
-- by "|"; LoadoutActive: the slot in hand, or 0), so someone watching them can see their loadout.
local function publishLoadouts()
	for _, who in Roster.all() do
		local character = who.Character
		local tools: { Instance } = {}
		for _, place in { character, who:FindFirstChildOfClass("Backpack") } :: { any } do
			for _, tool in if place then place:GetChildren() else {} do
				table.insert(tools, tool)
			end
		end
		local held = character and character:FindFirstChildOfClass("Tool")
		local names, active = {}, 0
		for slot, list in Items.layout(tools) do
			local parts = {}
			for _, tool in list do
				table.insert(parts, tool:GetAttribute("GunType") or tool.Name)
				if tool == held then
					active = slot
				end
			end
			names[slot] = table.concat(parts, " + ")
		end
		local view = table.concat(names, "|")
		if who:GetAttribute("LoadoutView") ~= view then
			who:SetAttribute("LoadoutView", view)
		end
		if who:GetAttribute("LoadoutActive") ~= active then
			who:SetAttribute("LoadoutActive", active)
		end
	end
end

function InventoryService.init(self)
	task.spawn(function()
		while true do
			task.wait(0.25)
			publishLoadouts()
		end
	end)
	folder = Instance.new("Folder")
	folder.Name = "Pickups"
	folder.Parent = workspace
	self.networker = Networker.server.new("InventoryService", self, { self.drop, self.pickup })
	-- the dying drop the gun in hand, or else their best one
	DeathService.onDie = function(character: Model)
		if not FLAGS.GUNS_DROP then
			return
		end
		local player = Roster.fromCharacter(character)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not player or not root then
			return
		end
		local best: Tool? = character:FindFirstChildOfClass("Tool")
		if not best or not CollectionService:HasTag(best, "Gun") then
			best = nil
			local backpack = player:FindFirstChildOfClass("Backpack")
			for _, tool in if backpack then backpack:GetChildren() else {} do
				if CollectionService:HasTag(tool, "Gun") and (not best or Items.slotOf(tool) == 1) then
					best = tool :: Tool
				end
			end
		end
		if best then
			drop(best, root, 4)
		end
	end
end

return InventoryService
