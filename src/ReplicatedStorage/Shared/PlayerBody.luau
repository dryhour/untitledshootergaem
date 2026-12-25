-- The new bodies, with FLAGS.PLAYER_BODIES: a uniformed man or woman drawn in place of the StarterCharacter's own limbs.
-- Only looks, and only on clients: the limbs are all still there, moved, hit and bumped into as ever, but unseen. What is
-- drawn is skinned to bones that hang in them, so it bends with whatever moves them and nothing here runs every frame.
-- Shared/AgentLooks puts it on (dress) and takes it off: everything of it carries the same mark as the agent's looks.
--
-- Assets.Characters.PlayerBodies.Male and .Female have a small part for every limb, with the bones that go in that limb
-- and the meshes that go along with it (their "At": where on it); .MalePieces and .FemalePieces are the same bodies cut
-- up, a mesh or two for each limb. They are put there by art/character/store_bodies.luau. .Robot and .RobotPieces are
-- Ace's, on the man's bones (art/ace/store_ace.luau): worn whether everyone else has a new body or not.
--
-- Where there is no body with joints to hang it on (our own arms and legs, the shop's picture), a drawing of it is moved by
-- hand instead: PlayerBody.arms, .legs and .still make one, and .pose puts it where its limbs are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(script.Parent:WaitForChild("Agents"))
local BodyGrips = require(script.Parent:WaitForChild("BodyGrips"))
local FLAGS = require(script.Parent:WaitForChild("FLAGS"))
local GunConfig = require(script.Parent:WaitForChild("GunConfig"))
local HandPose = require(script.Parent:WaitForChild("HandPose"))
local Held = require(script.Parent:WaitForChild("Held"))

local PlayerBody = {
	Attribute = "PlayerBody", -- on a body: which of the new ones it wears
}

local WORN = "AgentLook" -- AgentLooks' mark on everything put on a body
local WEARS = "AgentLookOf" -- its mark on the body: whose looks it has
local FEMALE = { Anchor1 = true, Scanner1 = true, Anchor2 = true } -- Pigeon, Zemlya and Graverobber; everyone else has the man's
local OWN = { Striker1 = "Robot", Fragger1 = "Jumper", Anchor1 = "Pigeon", Scanner1 = "Zemlya", Smokes1 = "Sailor", Fragger2 = "Recruit", Anchor2 = "Graverobber", Smokes2 = "Reaper", Scanner2 = "Ghost" } -- every agent has a body of their own: theirs alone, with FLAGS.PLAYER_BODIES or without; colors of their own
local FORWARD: { [string]: number } = {} -- studs further out from the face than on the old one (nobody's, now)
local TINT = 0.35 -- how far the uniform goes toward the agent's color
local TINTED = { PlayerBase_Shirt = true, PlayerBase_Trousers = true }
local SAME = 0.05 -- studs: a limb this much another size is not the StarterCharacter's

-- How each hand closes on a "Long" gun, a "Pistol", a "Knife" or another "Item", for whatever Shared/BodyGrips (everyone
-- else's bodies) and Shared/HandGrips (first person) say nothing about.
local V = Vector3.new
-- (all four fingers alike, but the index one `first` as much)
local function grip(fingers: { number }, first: number, thumb: number, move: Vector3): HandPose.Pose
	local index = { fingers[1] * first, fingers[2] * first, fingers[3] * first }
	return HandPose.pose(index, fingers, fingers, fingers, { 0, thumb, thumb }, move)
end
local OPEN = HandPose.Poses.Relaxed
local RIGHT: { [string]: HandPose.Pose } = {
	Long = grip({ 45, 60, 40 }, 0.5, 15, V(0.145, -0.015, -0.084)),
	Pistol = grip({ 45, 60, 40 }, 0.5, 15, V(0.14, -0.04, -0.04)),
	Item = grip({ 45, 55, 35 }, 1, 15, V(0, 0, 0)),
	Knife = grip({ 45, 75, 55 }, 1, 30, V(0.1, -0.015, -0.03)),
}
local LEFT: { [string]: HandPose.Pose } = {
	Long = grip({ 35, 57, 42 }, 1, 5, V(0, 0, 0)),
	Pistol = grip({ 35, 57, 42 }, 1, 5, V(-0.066, 0.026, 0.018)), -- (clear of the right)
	Fist = HandPose.Poses.Fist,
}
local TIGHT = grip({ 60, 80, 55 }, 0.6, 15, V(0.145, -0.015, -0.084)) -- the right hand's in first person, where hands are bigger next to the gun
local LEGS = { "PlayerBase_Trousers", "PlayerBase_Belt", "PlayerBase_Boots" }
local INSIDE = Vector3.new(0.96, 1, 0.94) -- how much smaller what fills the trousers is
local ARMS = { "PlayerBase_Shirt", "PlayerBase_Hands" }
local SKIN = "^PlayerBase_" -- what the names of its meshes start with

local function sourceOf(name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local characters = assets and assets:FindFirstChild("Characters")
	local bodies = characters and characters:FindFirstChild("PlayerBodies")
	return bodies and bodies:FindFirstChild(name)
end

-- Which new body `agent` (nil: nobody's) has now, or nil for the old one.
function PlayerBody.of(agent: string?): string?
	local own = agent and OWN[agent]
	if own and sourceOf(own) then
		return own
	end
	if not FLAGS.PLAYER_BODIES then
		return nil
	end
	local name = if agent and FEMALE[agent] then "Female" else "Male"
	return if sourceOf(name) then name else nil
end

-- Whether `item` (from an agent's model in Assets.Characters) still goes on the new body: hair, a mask, but not the eyes and
-- lips the old one needed.
function PlayerBody.keeps(item: Instance): boolean
	return item:IsA("BasePart") and item.Name ~= "eye"
end

-- How far what `agent` wears moves on the new body, in the limb.
function PlayerBody.shift(agent: string?): CFrame
	return CFrame.new(0, 0, -(agent and FORWARD[agent] or 0))
end

local function tintOf(agent: string?): Color3?
	local info = if agent and not OWN[agent] then Agents.All[agent] else nil
	return if info and info.Color then Color3.new(1, 1, 1):Lerp(info.Color, TINT) else nil
end

-- What a hand closes on: a "Long" gun, a "Pistol", a "Knife", another "Item" or "", nothing.
local function kindOf(held: Instance?): string
	local gun = held and held:GetAttribute("GunType")
	local cfg = if gun then GunConfig[gun] else nil
	return if cfg then (if cfg.BodyHold.Stance == 0 then "Pistol" else "Long") elseif held then (if held:FindFirstChild("Blade") then "Knife" else "Item") else ""
end

-- Bends a hand's fingers and moves its palm. `bones` are its fifteen finger bones in HandPose's order, each with how it is
-- at rest. `lean`: 1 for the right hand, -1 for the left. Returns how far the palm moves, on a hand `scale` times the size.
type Finger = { bone: Bone, rest: CFrame }
local function bend(bones: { Finger }, lean: number, pose: HandPose.Pose, scale: number): CFrame
	for i, each in bones do
		local finger, joint = (i - 1) // 3 * 4, (i - 1) % 3
		local turn = CFrame.Angles(math.rad(-pose[finger + joint + 1]), 0, 0)
		if joint == 0 then
			turn = CFrame.Angles(0, 0, math.rad(pose[finger + 4]) * lean) * turn
		end
		each.bone.CFrame = each.rest * turn
	end
	return CFrame.new(Vector3.new(pose[21], pose[22], pose[23]) * scale)
end

local SIDES = { Right = "_r", Left = "_l" }

-- The hands of a body that has a new one on, while it does.
type Hands = { [string]: { bones: { Finger }, hand: Finger, lean: number, own: HandPose.Pose, shown: HandPose.Pose? } }
local handsOf: { [Instance]: Hands } = setmetatable({}, { __mode = "k" }) :: any

local function show(hand: any, pose: HandPose.Pose)
	if hand.shown ~= pose then
		hand.shown = pose
		hand.hand.bone.CFrame = bend(hand.bones, hand.lean, pose, 1) * hand.hand.rest
	end
end

-- Bends the fingers of a hand ("Right" or "Left") of a body in the world as `pose` has them; nil: closed on whatever it
-- holds again. Nothing without a new body on.
function PlayerBody.bend(body: Instance, side: string, pose: HandPose.Pose?)
	local hands = handsOf[body]
	local hand = hands and hands[side]
	if hand then
		show(hand, pose or hand.own)
	end
end

-- How a body's hand is closed on what it holds; nil without a new body on.
function PlayerBody.grip(body: Instance, side: string): HandPose.Pose?
	local hands = handsOf[body]
	return hands and hands[side].own
end

-- Closes the hands on whatever `body` holds, now and from now on.
local function follow(body: Model, bones: { [string]: Bone })
	local hands: Hands = {}
	for side, letter in SIDES do
		local fingers: { Finger } = {}
		for _, finger in HandPose.Fingers do
			for joint = 1, 3 do
				local bone = bones[`{finger}_0{joint}{letter}`]
				if not bone then
					return
				end
				table.insert(fingers, { bone = bone, rest = bone.CFrame })
			end
		end
		local hand = bones["hand" .. letter]
		hands[side] = { bones = fingers, hand = { bone = hand, rest = hand.CFrame }, lean = if side == "Right" then 1 else -1, own = OPEN, shown = nil }
	end
	handsOf[body] = hands
	local function close()
		local held = Held.look(body)
		local kind, fitted = kindOf(held), BodyGrips.of(held)
		hands.Right.own = fitted and fitted.Right or RIGHT[kind] or OPEN
		hands.Left.own = fitted and fitted.Left or LEFT[kind] or OPEN
		show(hands.Right, hands.Right.own)
		show(hands.Left, hands.Left.own)
	end
	close()
	local hand = bones.hand_r
	local added, removed
	local function changed(child: Instance)
		if not hand.Parent then -- taken off
			added:Disconnect()
			removed:Disconnect()
		elseif child.Name == Held.LOOK then
			close()
		end
	end
	added = body.ChildAdded:Connect(changed)
	removed = body.ChildRemoved:Connect(changed)
end

-- Puts the new body called `name` on `body` (nil: shows the old limbs again), in `agent`'s color. What it wore must be off
-- already. Returns whether it has a new one on: a body that isn't the StarterCharacter's keeps its own looks.
function PlayerBody.wear(body: Model, name: string?, agent: string?): boolean
	local source = if name then sourceOf(name) else nil
	local had = body:GetAttribute(PlayerBody.Attribute) ~= nil
	body:SetAttribute(PlayerBody.Attribute, name)
	if not source then
		if had then
			for _, from in (sourceOf("Male") :: Instance):GetChildren() do
				local limb = body:FindFirstChild(from.Name)
				if limb and limb:IsA("BasePart") then
					limb.Transparency = 0
				end
			end
		end
		return false
	end
	for _, from in source:GetChildren() do
		local limb = body:FindFirstChild(from.Name)
		local size = from:GetAttribute("Limb")
		if not limb or not limb:IsA("BasePart") or (limb.Size - size).Magnitude > SAME then
			return false
		end
	end
	local color = tintOf(agent)
	local bones: { [string]: Bone } = {}
	for _, from in source:GetChildren() do
		local limb = body:FindFirstChild(from.Name) :: BasePart
		limb.Transparency = 1
		for _, item in from:GetChildren() do
			local copy = item:Clone()
			copy:SetAttribute(WORN, true)
			if copy:IsA("MeshPart") then
				local at = item:GetAttribute("At") :: CFrame
				copy.Anchored = false
				copy.LocalTransparencyModifier = limb.LocalTransparencyModifier -- as hidden as the limb is
				copy.CFrame = limb.CFrame * at
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0 = limb, copy, at
				weld.Parent = copy
				local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
				if surface and color and TINTED[copy.Name] then
					surface.Color = color
				end
			elseif copy:IsA("Bone") then
				bones[copy.Name] = copy
				for _, bone in copy:GetDescendants() do
					if bone:IsA("Bone") then
						bones[bone.Name] = bone
					end
				end
			end
			copy.Parent = limb
		end
	end
	follow(body, bones)
	return true
end

-- Takes the new body's meshes and bones off `body`, but not the agent's looks.
local function strip(body: Instance)
	for _, item in body:GetDescendants() do
		if item:IsA("Bone") or (item:IsA("MeshPart") and item.Name:match(SKIN)) then
			item:Destroy()
		end
	end
end

-- Whether `part` is one of the new body's meshes.
function PlayerBody.isSkin(part: Instance): boolean
	return part.Name:match(SKIN) ~= nil
end

-- Makes a limp copy of a body come apart where its limbs do, for an explosion: the same body, but a mesh for each limb.
function PlayerBody.cut(body: Model)
	local name = body:GetAttribute(PlayerBody.Attribute)
	local source = if name then sourceOf(name .. "Pieces") else nil
	if not source then
		return
	end
	strip(body)
	local color = tintOf(body:GetAttribute(WEARS))
	for _, from in source:GetChildren() do
		local limb = body:FindFirstChild(from.Name)
		if not limb or not limb:IsA("BasePart") then
			continue
		end
		for _, item in from:GetChildren() do
			local copy = item:Clone() :: MeshPart
			local at = item:GetAttribute("At") :: CFrame
			copy:SetAttribute(WORN, true)
			copy.Anchored = false
			copy.CFrame = limb.CFrame * at
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = limb, copy, at
			weld.Parent = copy
			local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
			if surface and color and from.Name ~= "Head" and not from.Name:find("Hand") then
				surface.Color = color
			end
			copy.Parent = limb
		end
	end
end

-- A drawing: meshes with bones of their own. `limbs` are the (unseen) parts it goes by; the limbs that aren't there hang
-- as they do at rest from the one the mesh goes along with.
type Drawing = {
	meshes: { { mesh: MeshPart, limb: string, at: CFrame, tops: { { limb: string, bone: Bone, at: CFrame } } } },
	limbs: { [string]: BasePart },
	shoulders: { { part: BasePart, at: Vector3, from: Vector3 } }?, -- the arms' alone, which have no chest to go by
	scale: number,
	hands: { [string]: any }, -- (handOf)
}

local function draw(parent: Instance, name: string, agent: string?, wanted: { string }?, limbs: { [string]: BasePart }, scale: number): Drawing
	local source = sourceOf(name) :: Instance
	local color = tintOf(agent)
	local drawing: Drawing = { meshes = {}, limbs = limbs, scale = scale, hands = {} }
	for _, from in source:GetChildren() do
		for _, item in from:GetChildren() do
			if not item:IsA("MeshPart") or (wanted and not table.find(wanted, item.Name)) then
				continue
			end
			local mesh = item:Clone()
			local at = item:GetAttribute("At") :: CFrame
			local rest = (from:GetAttribute("Rest") :: CFrame) * at -- the mesh, on a body at rest
			local tops = {}
			for _, holder in source:GetChildren() do
				for _, root in holder:GetChildren() do
					if not root:IsA("Bone") then
						continue
					end
					local bone = root:Clone()
					for _, child in bone:GetDescendants() do
						if child:IsA("Bone") then
							child.Position *= scale
						end
					end
					local hangs = rest:ToObjectSpace((holder:GetAttribute("Rest") :: CFrame) * root.CFrame)
					bone.CFrame = hangs.Rotation + hangs.Position * scale
					bone.Parent = mesh
					if holder ~= from and limbs[holder.Name] then
						table.insert(tops, { limb = holder.Name, bone = bone, at = root.CFrame.Rotation + root.CFrame.Position * scale })
					end
				end
			end
			mesh.Size *= scale
			mesh.Anchored, mesh.CastShadow = true, false
			local surface = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if surface and color and TINTED[mesh.Name] then
				surface.Color = color
			end
			mesh.Parent = parent
			table.insert(drawing.meshes, { mesh = mesh, limb = from.Name, at = at.Rotation + at.Position * scale, tops = tops })
		end
	end
	return drawing
end

-- A drawing's hand: its finger bones, and where the arm's end has the bone they hang from.
type DrawnHand = { bones: { Finger }, tops: { { at: CFrame } }, rest: CFrame, lean: number, shown: HandPose.Pose? }

local function handOf(drawing: Drawing, side: string): DrawnHand?
	if drawing.hands[side] then
		return drawing.hands[side]
	end
	local letter = SIDES[side]
	local source = sourceOf("Male") -- (hers has the same bones)
	local holder = source and source:FindFirstChild(side .. "Hand")
	local rested = holder and holder:FindFirstChild("hand" .. letter)
	if not rested or not rested:IsA("Bone") then
		return nil
	end
	local scale = drawing.scale
	local function scaled(at: CFrame): CFrame
		return at.Rotation + at.Position * scale
	end
	local hand: DrawnHand = { bones = {}, tops = {}, rest = scaled(rested.CFrame), lean = if side == "Right" then 1 else -1 }
	for _, drawn in drawing.meshes do
		if drawn.mesh.Name ~= "PlayerBase_Hands" then
			continue
		end
		for _, finger in HandPose.Fingers do
			for joint = 1, 3 do
				local name = `{finger}_0{joint}{letter}`
				local bone, from = drawn.mesh:FindFirstChild(name, true), rested:FindFirstChild(name, true)
				if not bone or not from then
					return nil
				end
				table.insert(hand.bones, { bone = bone :: Bone, rest = scaled((from :: Bone).CFrame) })
			end
		end
		for _, top in drawn.tops do
			if top.limb == side .. "Hand" then
				table.insert(hand.tops, top)
			end
		end
	end
	drawing.hands[side] = hand
	return hand
end

-- Bends the fingers of a drawing's hand ("Right" or "Left") as `pose` has them: from the next PlayerBody.pose on.
function PlayerBody.fingers(drawing: Drawing, side: string, pose: HandPose.Pose)
	local hand = handOf(drawing, side)
	if not hand or hand.shown == pose then
		return
	end
	hand.shown = pose
	local at = bend(hand.bones, hand.lean, pose, drawing.scale) * hand.rest
	for _, top in hand.tops do
		top.at = at
	end
end

-- Closes a drawing's hands on `held` (a tool, or nil: nothing).
function PlayerBody.hold(drawing: Drawing, held: Instance?)
	local kind = kindOf(held)
	if drawing.shoulders and not drawing.limbs.RightHand then
		kind = "Fist" -- our left arm alone: the Grapple's
	end
	local right, left = RIGHT[kind], LEFT[kind]
	if drawing.shoulders then
		right = if kind == "Long" or kind == "Pistol" then TIGHT else right
		left = if kind == "Item" then LEFT.Long else left
	else -- a whole body
		local fitted = BodyGrips.of(held)
		if fitted then
			right, left = fitted.Right, fitted.Left or left
		end
	end
	PlayerBody.fingers(drawing, "Right", right or OPEN)
	PlayerBody.fingers(drawing, "Left", left or OPEN)
end

-- Puts a drawing where its limbs are now. `facing`, for arms alone: the way the eye looks.
function PlayerBody.pose(drawing: Drawing, facing: CFrame?)
	local limbs = drawing.limbs
	if drawing.shoulders and facing then
		local turn = facing.Rotation
		local sum = Vector3.zero
		for _, shoulder in drawing.shoulders do
			sum += shoulder.part.CFrame * shoulder.at - turn * shoulder.from
		end
		limbs.UpperTorso.CFrame = turn + sum / #drawing.shoulders
	end
	for _, drawn in drawing.meshes do
		local at = limbs[drawn.limb].CFrame * drawn.at
		drawn.mesh.CFrame = at
		local back = at:Inverse()
		for _, top in drawn.tops do
			top.bone.CFrame = back * limbs[top.limb].CFrame * top.at
		end
	end
end

function PlayerBody.remove(drawing: Drawing)
	for _, drawn in drawing.meshes do
		drawn.mesh:Destroy()
	end
end

-- The new arms for a first-person view of `character` holding `held`, over `arms` (ViewmodelController's copies of the old
-- ones, `scale` times their size, which are hidden and only lead it). Nil when everyone has the old body. The chest comes
-- along, below the eye and out of sight, and with it an arm that isn't there.
function PlayerBody.arms(parent: Instance, character: Model, arms: { any }, scale: number, held: Instance?): Drawing?
	local agent = character:GetAttribute(WEARS)
	local name = PlayerBody.of(agent)
	local source = if name then sourceOf(name) else nil
	if not name or not source or #arms == 0 then
		return nil
	end
	local chest = Instance.new("Part")
	chest.Name = "Chest"
	chest.Size = Vector3.one * 0.05
	chest.Transparency = 1
	chest.Anchored, chest.CanCollide, chest.CanQuery, chest.CanTouch, chest.CastShadow = true, false, false, false, false
	chest.Parent = parent
	local function restOf(limb: string): CFrame
		return (source :: any)[limb]:GetAttribute("Rest")
	end
	local limbs: { [string]: BasePart } = { UpperTorso = chest }
	local shoulders = {}
	for _, arm in arms do
		for _, part in arm.parts do
			strip(part)
			part.Transparency = 1
			limbs[part.Name] = part
		end
		local from = restOf("UpperTorso"):ToObjectSpace(restOf(arm.upper.Name)) * (arm.shoulderA / scale)
		table.insert(shoulders, { part = arm.upper, at = arm.shoulderA, from = from * scale })
	end
	local drawing = draw(parent, name, agent, ARMS, limbs, scale)
	drawing.shoulders = shoulders
	PlayerBody.hold(drawing, held)
	return drawing
end

-- The new legs for looking down at our own, going by `limbs` (copies of the old ones, by name, which are hidden). Nil when
-- `character` has the old body.
function PlayerBody.legs(parent: Instance, character: Model, limbs: { [string]: BasePart }): Drawing?
	local name = character:GetAttribute(PlayerBody.Attribute)
	if not name or not sourceOf(name) or not limbs.LowerTorso then
		return nil
	end
	for _, limb in limbs do
		limb.Transparency = 1
	end
	local agent = character:GetAttribute(WEARS)
	local drawing = draw(parent, name, agent, LEGS, limbs, 1)
	-- the trousers are open at the waist, where we look in from above: the cut-up body's hips, which are closed, fill them
	local pieces = sourceOf(name .. "Pieces")
	local hips = pieces and pieces:FindFirstChild("LowerTorso")
	local piece = hips and hips:FindFirstChildOfClass("MeshPart")
	if piece and not (agent and OWN[agent] == name) then -- (those are closed)
		local mesh = piece:Clone()
		mesh.Size *= INSIDE
		mesh.Anchored, mesh.CastShadow = true, false
		local surface, color = mesh:FindFirstChildOfClass("SurfaceAppearance"), tintOf(agent)
		if surface and color then
			surface.Color = color
		end
		mesh.Parent = parent
		table.insert(drawing.meshes, { mesh = mesh, limb = "LowerTorso", at = piece:GetAttribute("At") :: CFrame, tops = {} })
	end
	return drawing
end

-- Keeps the legs `character` really has out of sight, while .legs are drawn for them.
function PlayerBody.hideLegs(character: Model)
	local hips = character:FindFirstChild("LowerTorso")
	for _, name in LEGS do
		local mesh = hips and hips:FindFirstChild(name)
		if mesh then
			mesh.LocalTransparencyModifier = 1
		end
	end
end

-- For a copy of `character` without joints, whose parts are moved by hand: swaps the new body on it for a drawing of it.
-- Nil when it has the old one.
function PlayerBody.still(copy: Instance, character: Model): Drawing?
	local name = character:GetAttribute(PlayerBody.Attribute)
	local source = if name then sourceOf(name) else nil
	if not name or not source then
		return nil
	end
	local limbs: { [string]: BasePart } = {}
	for _, from in source:GetChildren() do
		local limb = copy:FindFirstChild(from.Name)
		if not limb or not limb:IsA("BasePart") then
			return nil
		end
		limbs[from.Name] = limb
	end
	strip(copy)
	local drawing = draw(copy, name, character:GetAttribute(WEARS), nil, limbs, 1)
	PlayerBody.hold(drawing, nil)
	return drawing
end

return PlayerBody
