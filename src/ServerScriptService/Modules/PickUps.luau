-- Taking back what someone has put down: a bear trap, a C4, a Dropcam still on its wall, Reaper's canister, a coffin, a Water
-- Wall that is lowered, a Shock that hasn't started to charge. Its owner stands by it and presses the pick up key
-- (PickUpController shows what for, from the part's PickOwner and PickName and the tag PickUp).
-- A gadget is back in the hand. An ability is there to be used again: at once in the buy phase, later only after
-- AbilityConfig.PickUp.Cooldown seconds.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared.Bodies)
local Config = require(Shared.AbilityConfig).PickUp

local GrenadeService = require(script.Parent.Parent:WaitForChild("Services").GrenadeService)
local GraverobberAbility = require(script.Parent.GraverobberAbility)

local TAG = "PickUp"
local SLACK = 3 -- studs further than Reach it still counts, for the network

type Thing = { owner: any, name: string, key: string?, stolen: boolean, take: () -> () }

local PickUps = {}

local things: { [BasePart]: Thing } = {}
local networker: any
local giveGadget: (any, string) -> ()

-- `part` can be taken back by `owner`. `name` is the ability on `key`, or without a key the gadget; `take` removes it.
function PickUps.add(part: BasePart, owner: any, name: string, key: string?, take: () -> ())
	things[part] = { owner = owner, name = name, key = key, stolen = key ~= nil and GraverobberAbility.owns(owner, key), take = take }
	part:SetAttribute("PickOwner", Bodies.idOf(owner))
	part:SetAttribute("PickName", name)
	part:AddTag(TAG)
	part.Destroying:Once(function()
		things[part] = nil
	end)
end

-- Whether it can be taken now (a Dropcam only until it has been dropped, say).
function PickUps.set(part: BasePart, on: boolean)
	if things[part] and part:HasTag(TAG) ~= on then
		if on then
			part:AddTag(TAG)
		else
			part:RemoveTag(TAG)
		end
	end
end

-- Whether they carry a gadget they could still use: nobody has two.
local function carries(who: any): boolean
	for _, holder in { who:FindFirstChildOfClass("Backpack") or false, who.Character or false } :: { any } do
		for _, tool in if holder then holder:GetChildren() else {} do
			if
				tool:IsA("Tool")
				and not tool:GetAttribute("Thrown")
				and (CollectionService:HasTag(tool, "Gadget") or CollectionService:HasTag(tool, "Grenade") or CollectionService:HasTag(tool, "SmokeGrenade"))
			then
				return true
			end
		end
	end
	return false
end

-- How far `point` is from the nearest side of `part`.
local function distanceTo(part: BasePart, point: Vector3): number
	local at, half = part.CFrame:PointToObjectSpace(point), part.Size / 2
	return (at - at:Max(-half):Min(half)).Magnitude
end

-- Called by AbilityService: they press the key beside `part`.
function PickUps.take(who: any, part: any)
	local thing = if typeof(part) == "Instance" then things[part :: BasePart] else nil
	local character = who.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not thing or thing.owner ~= who or not part:HasTag(TAG) or not humanoid or humanoid.Health <= 0 or not root then
		return
	end
	if distanceTo(part, root.Position) > Config.Reach + SLACK then
		return
	end
	local name, key = thing.name, thing.key
	if not key then
		if carries(who) then
			return
		end
	elseif not thing.stolen and who:GetAttribute("Ability" .. key) ~= name then
		return -- (another agent now)
	end
	local at = part.Position
	things[part] = nil
	thing.take()
	networker:fireAll("fx", "sound", at, "GrenadeBounce", 0.6, 1.3, 40)
	if not key then
		giveGadget(who, name)
		return
	end
	if who:GetAttribute("FreeAbilities") then
		return
	end
	if not thing.stolen then
		if not who:GetAttribute("Owned" .. key) then -- (a signature ability is theirs all round: only its cooldown counts)
			who:SetAttribute("Charges" .. key, ((who:GetAttribute("Charges" .. key) or 0) :: number) + 1)
		end
	elseif not GraverobberAbility.giveBack(who, key, name) then
		return
	end
	who:SetAttribute("Cooldown" .. key, if GrenadeService:isLocked(who) then nil else workspace:GetServerTimeNow() + Config.Cooldown)
end

function PickUps.init(given: any, give: typeof(giveGadget))
	networker, giveGadget = given, give
end

return PickUps
