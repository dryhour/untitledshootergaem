-- Makes an R15 rig go limp, and stiffens it again. Joints are switched off, never broken: ball
-- sockets and hinges hold the body together meanwhile. Works with Motor6D and AnimationConstraint
-- rigs, players and NPCs, dead or alive. Call it on the client for a rig that is only there (as
-- DeathController does), which is smoothest, or on the server for a real character.
--
--	Ragdoll.start(character)
--	Ragdoll.push(character, character.Head, direction * 20)
--	Ragdoll.stop(character)
local RunService = game:GetService("RunService")

local Ragdoll = {}

Ragdoll.CollisionGroup = "Ragdoll" -- limp bodies and dropped guns (set up in CharacterCollider.registerGroups)

local ATTRIBUTE = "Ragdolled"
local FOLDER = "RagdollJoints"
local FRICTION = 10 -- stiffness of the ball sockets, so limbs don't flap about

-- How far each joint goes, in degrees. Cone: away from straight, any way. Twist: either way.
-- Hinge: from and to, about the joint's sideways axis; below 0 bends back, above 0 forward.
local LIMITS: { [string]: { Cone: number?, Twist: number?, Hinge: NumberRange? } } = {
	Neck = { Cone = 35, Twist = 40 },
	Waist = { Cone = 25, Twist = 20 },
	Shoulder = { Cone = 100, Twist = 50 },
	Elbow = { Hinge = NumberRange.new(0, 130) },
	Wrist = { Cone = 30, Twist = 15 },
	Hip = { Cone = 70, Twist = 20 },
	Knee = { Hinge = NumberRange.new(-130, 0) },
	Ankle = { Cone = 25, Twist = 10 },
}
-- A ball socket's cone is around its X axis, so that is turned to run down the limb
local DOWN_LIMB = CFrame.Angles(0, 0, -math.pi / 2)

type Link = { joint: any, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame }

local function findLinks(rig: Model): { [string]: Link }
	local links: { [string]: Link } = {}
	for _, joint in rig:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
			links[joint.Name] = { joint = joint, part0 = joint.Part0, part1 = joint.Part1, c0 = joint.C0, c1 = joint.C1 }
		elseif joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
			local a0, a1 = joint.Attachment0, joint.Attachment1
			links[joint.Name] =
				{ joint = joint, part0 = a0.Parent :: BasePart, part1 = a1.Parent :: BasePart, c0 = a0.CFrame, c1 = a1.CFrame }
		end
	end
	return links
end

-- The body itself: not hats, tools or helper parts like the collider
local function limbs(rig: Model, links: { [string]: Link }): { BasePart }
	local list, seen = {}, {}
	for _, link in links do
		for _, part in { link.part0, link.part1 } do
			if part.Parent == rig and not seen[part] then
				seen[part] = true
				table.insert(list, part)
			end
		end
	end
	return list
end

local function hold(link: Link, limit: any, folder: Folder)
	local function attach(part: BasePart, cframe: CFrame): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = FOLDER
		attachment.CFrame = cframe
		attachment.Parent = part
		return attachment
	end
	local turn = if limit.Hinge then CFrame.identity else DOWN_LIMB
	local a0, a1 = attach(link.part0, link.c0 * turn), attach(link.part1, link.c1 * turn)
	if limit.Hinge then
		local hinge = Instance.new("HingeConstraint")
		hinge.Attachment0, hinge.Attachment1 = a0, a1
		hinge.LimitsEnabled = true
		hinge.LowerAngle, hinge.UpperAngle = limit.Hinge.Min, limit.Hinge.Max
		hinge.Name = link.part1.Name
		hinge.Parent = folder
	else
		local socket = Instance.new("BallSocketConstraint")
		socket.Attachment0, socket.Attachment1 = a0, a1
		socket.LimitsEnabled = true
		socket.UpperAngle = limit.Cone
		socket.TwistLimitsEnabled = true
		socket.TwistLowerAngle, socket.TwistUpperAngle = -limit.Twist, limit.Twist
		socket.MaxFrictionTorque = FRICTION
		socket.Name = link.part1.Name -- so sever can find it
		socket.Parent = folder
	end
end

function Ragdoll.isRagdolled(rig: Model): boolean
	return rig:GetAttribute(ATTRIBUTE) == true
end

-- Lets every limb land on things. `start` does this, but a rig that was outside the workspace then needs
-- it again once it is in: a humanoid turns its limbs' collision off as it enters.
function Ragdoll.makeSolid(rig: Model)
	for _, part in limbs(rig, findLinks(rig)) do
		part.CanCollide = part.Name ~= "HumanoidRootPart"
	end
end

-- Does nothing for a rig that is limp already, or that isn't R15.
function Ragdoll.start(rig: Model)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local links = findLinks(rig)
	if not humanoid or not root or not links.Waist or Ragdoll.isRagdolled(rig) then
		return
	end
	rig:SetAttribute(ATTRIBUTE, true)
	humanoid.RequiresNeck = false -- or switching off the neck would kill
	humanoid.BreakJointsOnDeath = false
	humanoid.PlatformStand = true

	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for name, link in links do
		local limit = LIMITS[(name:gsub("^Left", ""):gsub("^Right", ""))]
		if limit then -- all but Root, which keeps the root part on the hips
			hold(link, limit, folder)
			link.joint.Enabled = false
		end
	end
	folder.Parent = rig

	for _, part in limbs(rig, links) do
		part:SetAttribute("OldCanCollide", part.CanCollide)
		part:SetAttribute("OldGroup", part.CollisionGroup)
		part.Anchored = false
		part.CollisionGroup = Ragdoll.CollisionGroup
	end
	Ragdoll.makeSolid(rig)
	for _, part in limbs(rig, links) do
		if RunService:IsServer() and part:IsDescendantOf(workspace) and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(nil) -- the server moves it, or pushes would be lost
		end
	end
end

-- Puts a limp rig back on its feet.
function Ragdoll.stop(rig: Model)
	if not Ragdoll.isRagdolled(rig) then
		return
	end
	local links = findLinks(rig)
	for _, link in links do
		link.joint.Enabled = true
	end
	local folder = rig:FindFirstChild(FOLDER)
	if folder then
		folder:Destroy()
	end
	for _, part in limbs(rig, links) do
		part.CanCollide = part:GetAttribute("OldCanCollide") == true
		part.CollisionGroup = part:GetAttribute("OldGroup") or "Default"
		part:SetAttribute("OldCanCollide", nil)
		part:SetAttribute("OldGroup", nil)
		for _, child in part:GetChildren() do
			if child:IsA("Attachment") and child.Name == FOLDER then
				child:Destroy()
			end
		end
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
		humanoid.RequiresNeck = true
		if humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
	local player = game:GetService("Players"):GetPlayerFromCharacter(rig)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if RunService:IsServer() and player and root and root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(player)
	end
	rig:SetAttribute(ATTRIBUTE, nil)
end

-- Takes a limp rig apart above `name` (say "LeftLowerArm"): it and everything past it come away.
-- For copies only, as the joint is gone for good. Returns the parts that came off.
function Ragdoll.sever(rig: Model, name: string): { BasePart }
	local links = findLinks(rig)
	local off: { BasePart } = {}
	for _, link in links do
		if link.part1.Name == name then
			link.joint:Destroy()
			table.insert(off, link.part1)
		end
	end
	local folder = rig:FindFirstChild(FOLDER)
	local constraint = folder and folder:FindFirstChild(name)
	if constraint then
		constraint:Destroy()
	end
	-- whatever still hangs off those goes with them
	local i = 1
	while off[i] do
		for _, link in links do
			if link.part0 == off[i] and link.joint.Parent then
				table.insert(off, link.part1)
			end
		end
		i += 1
	end
	return off
end

-- Knocks a limp rig: `part` (what was hit) by `velocity` in studs/second, the rest by `share` of it.
function Ragdoll.push(rig: Model, part: BasePart?, velocity: Vector3, share: number?)
	for _, limb in limbs(rig, findLinks(rig)) do
		limb.AssemblyLinearVelocity += velocity * (if limb == part then 1 else share or 0.4)
	end
end

return Ragdoll
