-- What the server and the clients have to agree on about the bomb: its looks and where it can go.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoverBreak = require(Shared:WaitForChild("CoverBreak"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))

local GROUND_REACH = 4.5 -- studs under the middle of the body; further and they are in the air
local SITE_HEIGHT = 14 -- how far above a site still counts, for standing on its boxes

local Bomb = {}

Bomb.SINK = 0.14 -- studs its stakes go into the floor when planted

-- The bomb: the Spike in Assets.Models.Gadgets, standing up, its panel to its back (-Z is ahead of whoever holds it).
-- Without the model, a plain block.
function Bomb.part(): BasePart
	local model = GadgetLooks.model("Spike")
	if model then
		model.Name = "Bomb"
		return model
	end
	local part = Instance.new("Part")
	part.Name = "Bomb"
	part.Size = Vector3.new(1.6, 0.7, 1.1)
	part.Color = Color3.fromRGB(150, 45, 40)
	part.Material = Enum.Material.Metal
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part
end

-- The ground under a point, if there is any within `reach`.
function Bomb.ground(position: Vector3, reach: number): Vector3?
	local hit = CoverBreak.raycast(position, Vector3.new(0, -reach, 0), GrenadeFlight.params())
	return hit and hit.Position
end

-- Standing at `position` (the root part's), where would the bomb be planted?
-- Nil off the sites and in the air. Sites are the parts in Map.Floor with names ending in "Site".
function Bomb.plantSpot(position: Vector3): Vector3?
	local map = CurrentMap.get()
	local floor = map and map:FindFirstChild("Floor")
	for _, site in if floor then floor:GetChildren() else {} do
		if site:IsA("BasePart") and site.Name:match("Site$") then
			local at = site.CFrame:PointToObjectSpace(position)
			if math.abs(at.X) < site.Size.X / 2 and math.abs(at.Z) < site.Size.Z / 2 and at.Y > 0 and at.Y < SITE_HEIGHT then
				local ground = Bomb.ground(position, GROUND_REACH)
				if ground then
					return ground
				end
			end
		end
	end
	return nil
end

return Bomb
