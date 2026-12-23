-- What each agent wears: whatever their model in Assets.Characters (Agents.All[id].Character) has on its limbs, a head
-- or hair or eyes or a decal, exactly where it is there. Everyone's body is the same StarterCharacter, so everyone is as
-- easy to hit: only the looks are put on it, only on clients, and nothing can hit, touch or bump into them. Bullets go
-- through to the limb underneath.
-- They go straight into the limb they are worn on, so that whatever hides, copies or drops the limb takes them too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(script.Parent:WaitForChild("Agents"))
local Bodies = require(script.Parent:WaitForChild("Bodies"))
local PlayerBody = require(script.Parent:WaitForChild("PlayerBody"))

local AgentLooks = {}

local WORN = "AgentLook" -- on everything we put on a body
local WEARS = "AgentLookOf" -- on the body: whose looks it has

local function templateOf(agent: string): Instance?
	local info = Agents.All[agent]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local characters = assets and assets:FindFirstChild("Characters")
	return if info and info.Character and characters then characters:FindFirstChild(info.Character) else nil
end

-- A copy of one part with only what it looks like, fixed to `limb` where it is on `from`, moved by `shift`.
local function wear(part: BasePart, from: BasePart, limb: BasePart, gone: number, shift: CFrame)
	local copy = part:Clone()
	for _, item in copy:GetDescendants() do
		if item:IsA("Decal") then -- (and Textures)
			item.LocalTransparencyModifier = gone
		elseif not (item:IsA("DataModelMesh") or item:IsA("SurfaceAppearance")) then
			item:Destroy() -- joints, scripts, touches; parts in it get a copy of their own
		end
	end
	copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.Massless = false, false, false, false, true
	copy.LocalTransparencyModifier = gone
	copy:SetAttribute(WORN, true)
	local at = shift * from.CFrame:ToObjectSpace(part.CFrame)
	copy.CFrame = limb.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = limb, copy, at
	weld.Parent = copy
	copy.Parent = limb
end

-- The agent of whoever has this id (Shared/Bodies), or nil.
function AgentLooks.agentOf(id: number): string?
	local owner = Bodies.ownerById(id)
	local agent = owner and owner:GetAttribute("Agent")
	return if type(agent) == "string" then agent else nil
end

-- The agent of the player or bot called `name`, or nil.
function AgentLooks.agentNamed(name: string): string?
	local bots = ReplicatedStorage:FindFirstChild("Bots")
	local owner = Players:FindFirstChild(name) or (bots and bots:FindFirstChild(name))
	local agent = owner and owner:GetAttribute("Agent")
	return if type(agent) == "string" then agent else nil
end

-- Puts `agent`'s looks on `body` in place of those it has (nil: none), over the new body if everyone has those
-- (Shared/PlayerBody). Returns whether anything changed.
function AgentLooks.dress(body: Model, agent: string?): boolean
	local new = PlayerBody.of(agent)
	if body:GetAttribute(WEARS) == agent and body:GetAttribute(PlayerBody.Attribute) == new then
		return false
	end
	local template = if agent then templateOf(agent) else nil
	if agent and Agents.All[agent] and Agents.All[agent].Character and not template then
		return false -- not here yet: asked again
	end
	for _, item in body:GetDescendants() do
		if item:GetAttribute(WORN) then
			item:Destroy()
		end
	end
	body:SetAttribute(WEARS, agent)
	local isNew = PlayerBody.wear(body, new, agent)
	if not template then
		return true
	end
	local shift = if isNew then PlayerBody.shift(agent) else CFrame.identity
	for _, from in template:GetChildren() do
		local limb = body:FindFirstChild(from.Name)
		if not from:IsA("BasePart") or not limb or not limb:IsA("BasePart") then
			continue
		end
		local gone = limb.LocalTransparencyModifier -- as hidden as the limb is
		for _, item in from:GetDescendants() do
			if isNew and not PlayerBody.keeps(item) then
				continue
			end
			if item:IsA("BasePart") then
				wear(item, from, limb, gone, shift)
			elseif item:IsA("Decal") and item.Parent == from then
				local copy = item:Clone()
				copy.LocalTransparencyModifier = gone
				copy:SetAttribute(WORN, true)
				copy.Parent = limb
			end
		end
	end
	return true
end

return AgentLooks
