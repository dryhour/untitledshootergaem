-- Gives characters one upright cylinder to collide with instead of their body parts, so they slide
-- round corners and along walls the same whichever way they face. It reaches from the hips to the
-- top of the head; like Roblox's own, it stays off the floor so stairs and slopes still work.
-- Bullets pass through it and hit the body parts.
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")

local Config = require(script.Parent:WaitForChild("MovementConfig"))
local Ragdoll = require(script.Parent:WaitForChild("Utils"):WaitForChild("Ragdoll"))
local Bots = require(script.Parent:WaitForChild("Bots"))

local NAME = "Collider"
local GROUP = "CharacterCollider"
local BODY = "CharacterBody" -- players' own parts, so that rubble can leave them alone

local CharacterCollider = {}

CharacterCollider.Group = GROUP
CharacterCollider.BodyGroup = BODY
CharacterCollider.BulletGroup = "Bullets" -- collision group for raycasts that ignore the cylinder
CharacterCollider.CutCoverGroup = "CutCover" -- the server's leftovers of broken cover: only the cylinder meets them

-- Server, once, before anything is cast.
function CharacterCollider.registerGroups()
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:RegisterCollisionGroup(CharacterCollider.BulletGroup)
	PhysicsService:CollisionGroupSetCollidable(GROUP, CharacterCollider.BulletGroup, false)

	-- limp bodies fall on the world, but don't trip people up, stop bullets or catch on themselves
	PhysicsService:RegisterCollisionGroup(Ragdoll.CollisionGroup)
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.CollisionGroup, GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.CollisionGroup, CharacterCollider.BulletGroup, false)
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.CollisionGroup, Ragdoll.CollisionGroup, false)

	-- grenades and rubble bounce off the world, but not off people or bullets
	PhysicsService:RegisterCollisionGroup("Debris")
	PhysicsService:RegisterCollisionGroup(BODY)
	for _, other in { GROUP, BODY, CharacterCollider.BulletGroup, Ragdoll.CollisionGroup } do
		PhysicsService:CollisionGroupSetCollidable("Debris", other, false)
	end
	-- what is left of broken cover on the server (ServerCover) is only there for people to walk into
	PhysicsService:RegisterCollisionGroup(CharacterCollider.CutCoverGroup)
	for _, other in { "Default", "Debris", BODY, CharacterCollider.BulletGroup, Ragdoll.CollisionGroup } do
		PhysicsService:CollisionGroupSetCollidable(CharacterCollider.CutCoverGroup, other, false)
	end
	-- and dropped guns (in the Ragdoll group) never push anyone about: not the cylinder above, nor the body parts
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.CollisionGroup, BODY, false)
end

local function asBody(item: Instance)
	if item:IsA("BasePart") and item.Name ~= NAME and item.CollisionGroup == "Default" then
		item.CollisionGroup = BODY
	end
end

-- Server: the map's RoofBarriers (invisible parts over its roofs) are only there for people: bullets, grenades, drones and
-- every other ray go through them. So are its Ledges: what stops people at things lower than their hips, where the cylinder
-- begins, like the edge of a bomb site or a crate (art/smalltown/ledges.luau).
function CharacterCollider.fitMap(map: Instance?)
	for _, name in { "RoofBarriers", "Ledges" } do
		local barriers = map and map:FindFirstChild(name)
		for _, part in if barriers then barriers:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.CollisionGroup = CharacterCollider.CutCoverGroup
				part.CanCollide = true
			end
		end
	end
end

-- Server: adds the cylinder to a character, or fits it again if the body has changed size.
function CharacterCollider.fit(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local head = character:WaitForChild("Head", 10) :: BasePart?
	if not root or not head then
		return
	end
	local bottom = -root.Size.Y / 2
	local top = root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2
	local height = math.max(top - bottom, 1)

	local part = character:FindFirstChild(NAME) :: Part?
	local collider = part or Instance.new("Part")
	collider.Shape = Enum.PartType.Cylinder
	collider.Size = Vector3.new(height, Config.ColliderRadius * 2, Config.ColliderRadius * 2)
	local weld = collider:FindFirstChildOfClass("Weld") or Instance.new("Weld")
	weld.C0 = CFrame.new(0, (top + bottom) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's length is its X
	if part then
		return
	end
	for _, item in character:GetDescendants() do
		asBody(item)
	end
	character.DescendantAdded:Connect(asBody) -- accessories and tools arrive later
	collider.Name = NAME
	collider.Transparency = 1
	collider.CanTouch = false
	collider.Massless = true
	collider.CollisionGroup = GROUP
	collider.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1) -- no friction, so walls don't grip
	weld.Part0 = root
	weld.Part1 = collider
	weld.Parent = collider
	collider.CFrame = root.CFrame * weld.C0
	collider.Parent = character
end

-- A character's cylinder, if it has one.
function CharacterCollider.of(character: Model): BasePart?
	return character:FindFirstChild(NAME) :: BasePart?
end

-- Lets a flier through the map's RoofBarriers (MovementSimulation), or, once they aren't inside one, makes them solid to
-- them again: any sooner and they would be thrown out of it.
function CharacterCollider.passBarriers(character: Model, pass: boolean)
	local collider = character:FindFirstChild(NAME) :: BasePart?
	if not collider or (collider.CollisionGroup == BODY) == pass then
		return
	end
	if not pass then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		params.CollisionGroup = CharacterCollider.CutCoverGroup
		params.RespectCanCollide = true
		for _, part in workspace:GetPartsInPart(collider, params) do
			if part.CollisionGroup == CharacterCollider.CutCoverGroup then
				return
			end
		end
	end
	collider.CollisionGroup = if pass then BODY else GROUP
end

-- Server and every client: humanoids keep turning collision back on for the body, so it is turned
-- off again before each physics step. Limp bodies keep theirs, to land on.
function CharacterCollider.start()
	RunService.PreSimulation:Connect(function()
		for _, character in Bots.allCharacters() do
			local collider = character:FindFirstChild(NAME) :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not character or not collider or not humanoid then
				continue
			end
			local limp = humanoid.Health <= 0 or Ragdoll.isRagdolled(character)
			collider.CanCollide = not limp
			if limp then
				continue
			end
			for _, part in character:GetChildren() do
				if part:IsA("BasePart") and part ~= collider and part.CanCollide then
					part.CanCollide = false
				end
			end
		end
	end)
end

return CharacterCollider
