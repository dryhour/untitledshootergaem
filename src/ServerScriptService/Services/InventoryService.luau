-- Things on the ground. G drops what you hold, F picks something up, and the dead drop their gun.
-- Pickups are real parts in Workspace.Pickups, so everyone sees them in the same place; InventoryController
-- shows the prompt and asks. One main weapon and one sidearm: taking another drops the old one.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attachments = require(Shared.Attachments)
local Items = require(Shared.Items)
local Ragdoll = require(Shared.Utils.Ragdoll)
local Networker = require(ReplicatedStorage.Packages.Networker)

local BombService = require(script.Parent.BombService)
local DeathService = require(script.Parent.DeathService)
local LoadoutService = require(script.Parent.LoadoutService)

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
	for _, name in { "GunType", "Ammo", "Reserve", "Kind" } do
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
	main.AssemblyLinearVelocity = velocity
	main:SetNetworkOwner(nil)
	if not Players.CharacterAutoLoads then
		return -- rounds clear them
	end
	task.delay(LIFETIME, model.Destroy, model)
end

local function inHand(tool: Tool, root: BasePart): CFrame
	local main = (tool:FindFirstChild("gun") or tool:FindFirstChild("Handle")) :: any
	return if main and tool.Parent ~= nil and tool.Parent:IsA("Model") then main.CFrame else root.CFrame * CFrame.new(0, 0, -2)
end

local function drop(tool: Tool, root: BasePart, forward: number)
	local cframe = inHand(tool, root)
	if not (tool.Parent and tool.Parent:IsA("Model")) then
		tool.Parent = folder -- into the world (not the character, which would equip it)
		cframe = root.CFrame * CFrame.new(0, 0.5, -2)
		for _, item in tool:GetChildren() do
			if item:IsA("BasePart") and (item.Name == "gun" or item.Name == "Handle") then
				item.CFrame = cframe
			end
		end
	end
	makePickup(tool, cframe, root.CFrame.LookVector * forward + Vector3.new(0, forward * 0.4, 0) + root.AssemblyLinearVelocity)
end

-- Called by InventoryController (G).
function InventoryService.drop(_self, player: Player)
	local character, _, root = living(player)
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not character or not root or not tool then
		return
	end
	if CollectionService:HasTag(tool, "Bomb") then
		BombService:dropBy(player)
		return
	end
	drop(tool, root, 18)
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

-- Takes away everything on the ground.
function InventoryService.clear(_self)
	folder:ClearAllChildren()
end

function InventoryService.init(self)
	folder = Instance.new("Folder")
	folder.Name = "Pickups"
	folder.Parent = workspace
	self.networker = Networker.server.new("InventoryService", self, { self.drop, self.pickup })
	-- the dying drop the gun in hand, or else their best one
	DeathService.onDie = function(character: Model)
		local player = Players:GetPlayerFromCharacter(character)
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
