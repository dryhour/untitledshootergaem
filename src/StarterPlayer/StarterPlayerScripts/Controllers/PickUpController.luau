-- Taking back what we have put down (Modules/PickUps): a trap, a charge, a camera on its wall, the mist's canister, a coffin.
-- InventoryController, which has the pick up key, asks here whether there is something of ours to take and what to call it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("AbilityConfig")).PickUp
local Keybinds = require(Shared:WaitForChild("Keybinds"))

local TAG = "PickUp"
local CLOSE = 4 -- studs away it needn't be looked at
local AHEAD = 0.55 -- and further off, how nearly we have to look at it (1 is right at it)
local GADGETS = { BearTrap = "BEAR TRAP", C4 = "C4" }
local ABILITIES = { Dropcam = "DROPCAM", Fog = "MIST", Coffin = "COFFIN", Shock = "SHOCK", WaterWall = "WATER WALL" }

local player = Players.LocalPlayer

local PickUpController = {}

local send: (...any) -> () = function() end -- to AbilityService

-- Called by AbilityController, whose service this is part of.
function PickUpController.connect(fire: (...any) -> ())
	send = fire
end

-- Whether we carry a gadget we could still use: we can't have two.
local function carrying(): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, tool in if backpack then backpack:GetChildren() else {} do
		if
			tool:IsA("Tool")
			and not tool:GetAttribute("Thrown")
			and (CollectionService:HasTag(tool, "Gadget") or CollectionService:HasTag(tool, "Grenade") or CollectionService:HasTag(tool, "SmokeGrenade"))
		then
			return true
		end
	end
	return false
end

-- The nearest thing of ours within reach that we are looking at.
local function nearest(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") or player:GetAttribute("UsingAbility") then
		return nil
	end
	local eye = workspace.CurrentCamera.CFrame
	local best: BasePart?, least = nil, Config.Reach
	for _, part in CollectionService:GetTagged(TAG) do
		if not part:IsA("BasePart") or part:GetAttribute("PickOwner") ~= player.UserId then
			continue
		end
		local half = part.Size / 2
		local at = part.CFrame:PointToObjectSpace(root.Position)
		local point = part.CFrame * at:Max(-half):Min(half)
		local distance = (point - root.Position).Magnitude
		local way = part.CFrame * part.CFrame:PointToObjectSpace(eye.Position):Max(-half):Min(half) - eye.Position
		local seen = distance <= CLOSE or way.Magnitude < 0.1 or way.Unit:Dot(eye.LookVector) >= AHEAD
		if distance < least and seen and not (GADGETS[part:GetAttribute("PickName") :: string] and carrying()) then
			best, least = part, distance
		end
	end
	return best
end

-- What the pick up key would take back, for its prompt; nil if nothing.
function PickUpController.offering(_self): string?
	local part = nearest()
	if not part then
		return nil
	end
	local name = part:GetAttribute("PickName") :: string
	return `{Keybinds.label("PickUp")}  PICK UP {GADGETS[name] or ABILITIES[name] or string.upper(name)}`
end

-- Takes it. Whether there was something.
function PickUpController.take(_self): boolean
	local part = nearest()
	if part then
		send("takeBack", part)
	end
	return part ~= nil
end

return PickUpController
