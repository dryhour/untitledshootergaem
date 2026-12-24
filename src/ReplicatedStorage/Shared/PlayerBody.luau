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
local FLAGS = require(script.Parent:WaitForChild("FLAGS"))
local GunConfig = require(script.Parent:WaitForChild("GunConfig"))
local Held = require(script.Parent:WaitForChild("Held"))

local PlayerBody = {
	Attribute = "PlayerBody", -- on a body: which of the new ones it wears
}

local WORN = "AgentLook" -- AgentLooks' mark on everything put on a body
local WEARS = "AgentLookOf" -- its mark on the body: whose looks it has
local FEMALE = { Anchor1 = true, Scanner1 = true } -- Pigeon and Zemlya; everyone else has the man's
local OWN = { Striker1 = "Robot", Fragger1 = "Jumper", Anchor1 = "Pigeon", Scanner1 = "Zemlya", Smokes1 = "Sailor", Fragger2 = "Recruit" } -- every agent has a body of their own: theirs alone, with FLAGS.PLAYER_BODIES or without; colors of their own
local FORWARD: { [string]: number } = {} -- studs further out from the face than on the old one (nobody's, now)
local TINT = 0.35 -- how far the uniform goes toward the agent's color
local TINTED = { PlayerBase_Shirt = true, PlayerBase_Trousers = true }
local SAME = 0.05 -- studs: a limb this much another size is not the StarterCharacter's

-- How far the three joints of each finger bend (degrees), the first finger's share of that, the thumb's, and how far the
-- hand moves in the limb so that its palm is on what it holds.
type Grip = { Fingers: { number }, First: number, Thumb: number, Move: Vector3 }
local OPEN: Grip = { Fingers = { 12, 15, 10 }, First = 1, Thumb = 5, Move = Vector3.zero }
local RIGHT: { [string]: Grip } = {
	Long = { Fingers = { 45, 60, 40 }, First = 0.5, Thumb = 15, Move = Vector3.new(0.145, -0.015, -0.084) },
	Pistol = { Fingers = { 45, 60, 40 }, First = 0.5, Thumb = 15, Move = Vector3.new(0.14, -0.04, -0.04) },
	Item = { Fingers = { 45, 55, 35 }, First = 1, Thumb = 15, Move = Vector3.zero },
	Knife = { Fingers = { 45, 75, 55 }, First = 1, Thumb = 30, Move = Vector3.new(0.1, -0.015, -0.03) },
}
local LEFT: { [string]: Grip } = {
	Long = { Fingers = { 35, 57, 42 }, First = 1, Thumb = 5, Move = Vector3.zero },
	Pistol = { Fingers = { 35, 57, 42 }, First = 1, Thumb = 5, Move = Vector3.new(-0.066, 0.026, 0.018) }, -- (clear of the right)
	Fist = { Fingers = { 70, 90, 60 }, First = 1, Thumb = 35, Move = Vector3.zero },
}
local TIGHT = { Fingers = { 60, 80, 55 }, First = 0.6 } -- the right hand's in first person, where hands are bigger next to the gun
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

local function bend(bones: { [string]: Bone }, rest: { [Bone]: CFrame }, side: string, grip: Grip)
	local function turn(name: string, degrees: number)
		local bone = bones[name .. side]
		if bone then
			bone.CFrame = rest[bone] * CFrame.Angles(math.rad(-degrees), 0, 0)
		end
	end
	for _, finger in { "index", "middle", "ring", "pinky" } do
		for joint, degrees in grip.Fingers do
			turn(`{finger}_0{joint}`, degrees * (if finger == "index" then grip.First else 1))
		end
	end
	turn("thumb_02", grip.Thumb)
	turn("thumb_03", grip.Thumb)
	local hand = bones["hand" .. side]
	if hand then
		hand.CFrame = CFrame.new(grip.Move) * rest[hand]
	end
end

-- Closes the hands on whatever `body` holds, now and from now on.
local function follow(body: Model, bones: { [string]: Bone })
	local rest: { [Bone]: CFrame } = {}
	for _, bone in bones do
		rest[bone] = bone.CFrame
	end
	local function close()
		local kind = kindOf(Held.look(body))
		bend(bones, rest, "_r", RIGHT[kind] or OPEN)
		bend(bones, rest, "_l", LEFT[kind] or OPEN)
	end
	close()
	local hand = bones.hand_r
	local added, removed
	local function changed(child: Instance)
		if not hand or not hand.Parent then -- taken off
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
}

local function draw(parent: Instance, name: string, agent: string?, wanted: { string }?, limbs: { [string]: BasePart }, scale: number): Drawing
	local source = sourceOf(name) :: Instance
	local color = tintOf(agent)
	local drawing: Drawing = { meshes = {}, limbs = limbs, scale = scale }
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

-- Closes a drawing's hands on `held` (a tool, or nil: nothing).
function PlayerBody.hold(drawing: Drawing, held: Instance?)
	local source = sourceOf("Male")
	local kind = kindOf(held)
	if drawing.shoulders and not drawing.limbs.RightHand then
		kind = "Fist" -- our left arm alone: the Grapple's
	end
	for _, side in { "Right", "Left" } do
		local letter = if side == "Right" then "_r" else "_l"
		local grip = (if side == "Right" then RIGHT else LEFT)[kind] or (if drawing.shoulders and kind == "Item" then LEFT.Long else OPEN)
		if drawing.shoulders and side == "Right" and (kind == "Long" or kind == "Pistol") then
			grip = { Fingers = TIGHT.Fingers, First = TIGHT.First, Thumb = grip.Thumb, Move = grip.Move }
		end
		local holder = source and source:FindFirstChild(side .. "Hand")
		local rested = holder and holder:FindFirstChild("hand" .. letter)
		if not rested then
			continue
		end
		for _, drawn in drawing.meshes do
			if drawn.mesh.Name ~= "PlayerBase_Hands" then
				continue
			end
			local bones: { [string]: Bone }, rest: { [Bone]: CFrame } = {}, {}
			for _, bone in drawn.mesh:GetDescendants() do
				local from = bone:IsA("Bone") and rested:FindFirstChild(bone.Name, true)
				if from then
					bones[bone.Name] = bone
					rest[bone] = from.CFrame.Rotation + from.CFrame.Position * drawing.scale
				end
			end
			bend(bones, rest, letter, grip)
			for _, top in drawn.tops do
				if top.limb == side .. "Hand" then
					top.at = CFrame.new(grip.Move * drawing.scale) * (rested.CFrame.Rotation + rested.CFrame.Position * drawing.scale)
				end
			end
		end
	end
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
