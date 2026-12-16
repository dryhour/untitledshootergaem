-- Drops a copy of a gun's model that nobody can use, from where the gun is now. Call it on the
-- client: the copy is only on that screen, so it falls smoothly.
local Debris = game:GetService("Debris")

local Ragdoll = require(script.Parent:WaitForChild("Utils"):WaitForChild("Ragdoll"))

local LIFETIME = 15 -- seconds on the floor

local GunDrop = {}

function GunDrop.drop(tool: Tool, velocity: Vector3): Model?
	local copy = tool:Clone()
	local box = copy:FindFirstChild("gun") :: BasePart?
	if not box then
		copy:Destroy()
		return nil
	end
	local model = Instance.new("Model")
	model.Name = tool.Name
	for _, child in copy:GetChildren() do
		child.Parent = model
	end
	copy:Destroy()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 0 -- our own gun is hidden while we hold it
		end
	end

	-- the unseen body is a box around the whole gun, so it does the colliding
	box.CanCollide = true
	box.Massless = false
	box.CollisionGroup = Ragdoll.CollisionGroup
	model.PrimaryPart = box
	model.Parent = workspace
	box.AssemblyLinearVelocity = velocity
	local rng = Random.new()
	box.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
	Debris:AddItem(model, LIFETIME)
	return model
end

return GunDrop
