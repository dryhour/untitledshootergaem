-- The ability looks made in Studio: a folder for each ability (FlameWall, WaterWall...) in
-- ReplicatedStorage.Assets.Effects. While they are worked on they can be in Workspace.AbilityVFX instead, which
-- the server moves to ReplicatedStorage.Assets.AbilityVFX as it starts so they don't stand in the world.
-- Whatever is missing falls back to the looks made in code.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AbilityLooks = {}

local function folder(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return (assets and assets:FindFirstChild("AbilityVFX")) or workspace:FindFirstChild("AbilityVFX") or (assets and assets:FindFirstChild("Effects"))
end

-- `name` in `ability`'s folder, e.g. ("FlameWall", "Ball").
function AbilityLooks.get(ability: string, name: string): Instance?
	local looks = folder()
	local kind = looks and looks:FindFirstChild(ability)
	return kind and kind:FindFirstChild(name)
end

-- A part made in Studio (AbilityVFX.<ability>.<name>), copied with its particles as made, or `scale` times
-- their size. Unseen itself, anchored, touching nothing; any parts inside it are welded to it, so moving it
-- moves them. Nil if none was made.
function AbilityLooks.particles(ability: string, name: string, scale: number?, seen: boolean?): BasePart?
	local template = AbilityLooks.get(ability, name)
	if template and template:IsA("Model") then -- a model: its part
		template = template.PrimaryPart or template:FindFirstChildWhichIsA("BasePart", true)
	end
	if not template or not template:IsA("BasePart") then
		return nil
	end
	local made = template:Clone()
	if seen then
		made.Size *= scale or 1 -- the part shows as made (`seen`), as big as its particles
	else
		made.Transparency = 1
	end
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
	for _, item in made:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency = 1
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow, item.Massless = false, false, false, false, false, true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = made, item
			weld.Parent = item
		elseif item:IsA("ParticleEmitter") and scale and scale ~= 1 then
			local points = {}
			for i, point in item.Size.Keypoints do
				points[i] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
			end
			item.Size = NumberSequence.new(points)
		end
	end
	return made
end

-- The Shock's electricity (the part in the Shock folder, made in Studio), copied: its particles `scale` times the
-- size and `rate` times as many. Unseen itself, anchored, touching nothing. Nil if none was made.
function AbilityLooks.shock(scale: number, rate: number): BasePart?
	local looks = folder()
	local kind = looks and looks:FindFirstChild("Shock")
	local template = kind and kind:FindFirstChildWhichIsA("BasePart")
	if not template then
		return nil
	end
	local made = template:Clone()
	made.Transparency = 1
	made.Size = template.Size * math.max(scale, 0.05)
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
	for _, item in made:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			if scale ~= 1 then
				local points = {}
				for i, point in item.Size.Keypoints do
					points[i] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
				end
				item.Size = NumberSequence.new(points)
				item.Speed = NumberRange.new(item.Speed.Min * scale, item.Speed.Max * scale)
			end
			item.Rate *= rate
		elseif item:IsA("BasePart") then
			item.Transparency = 1
		end
	end
	return made
end

-- Server, once as it starts: Workspace.AbilityVFX goes into ReplicatedStorage.Assets (unless one is there already).
function AbilityLooks.store()
	local working = workspace:FindFirstChild("AbilityVFX")
	if not working then
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	if assets:FindFirstChild("AbilityVFX") then
		working.Parent = ServerStorage -- out of the world all the same
	else
		working.Parent = assets
	end
end

return AbilityLooks
