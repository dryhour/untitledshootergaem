-- Shared bullet raycast, used by the client (prediction) and the server (the real hit).
local CharacterCollider = require(script.Parent:WaitForChild("CharacterCollider"))
local CoverBreak = require(script.Parent:WaitForChild("CoverBreak"))

local Ballistics = {
	Arming = "ReinforcingCover", -- while someone is putting that on it
	Armored = "ReinforcedCover", -- the tag of cover a Graverobber has armored (PassiveService): no bullet goes through it
}

-- Going through walls. A gun's Penetration is how many studs of ordinary wall it gets through
-- straight on. A slanted shot has more wall to cross and also bites less, so it gets through less.
local MAX_ANGLE = 70 -- degrees from straight on; beyond this bullets never go through
local KEPT_AT_BEST, KEPT_AT_WORST = 0.9, 0.6 -- share of the damage left after a wall: thin, or nearly too thick
local KEPT_PER_PERSON = 0.75 -- and after going through somebody
local MOST_HITS = 12 -- walls and people one bullet can go into
-- How hard materials are next to ordinary wall (1): 2 stops bullets in half the thickness
local HARDNESS: { [Enum.Material]: number } = {
	[Enum.Material.Metal] = 2,
	[Enum.Material.DiamondPlate] = 2,
	[Enum.Material.CorrodedMetal] = 1.8,
	[Enum.Material.Foil] = 1.5,
	[Enum.Material.Wood] = 0.5,
	[Enum.Material.WoodPlanks] = 0.5,
	[Enum.Material.Plaster] = 0.5,
	[Enum.Material.Cardboard] = 0.2,
	[Enum.Material.Fabric] = 0.2,
	[Enum.Material.Glass] = 0.2,
}

-- Casts a bullet. Hats and held tools don't stop bullets.
function Ballistics.cast(origin: Vector3, direction: Vector3, range: number, ignore: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.CollisionGroup = CharacterCollider.BulletGroup -- hits bodies, not the cylinder they collide with
	for _ = 1, 8 do
		local result = CoverBreak.raycast(origin, direction * range, params) :: any
		if not result then
			return nil
		end
		local skip = result.Instance:FindFirstAncestorOfClass("Accessory") or result.Instance:FindFirstAncestorOfClass("Tool")
		if not skip then
			return result
		end
		params:AddToFilter(skip)
	end
	return nil
end

-- The far side of the wall a bullet hit, and the penetration it has left there; nil if it gets stuck.
-- Parts that touch or overlap behind the first one count as the same wall.
local function through(entry: RaycastResult, direction: Vector3, power: number, ignore: { Instance }): (RaycastResult?, number)
	local straightness = -direction:Dot(entry.Normal) -- 1 straight on, 0 along the surface
	if straightness < math.cos(math.rad(MAX_ANGLE)) then
		return nil, 0
	end
	local left = power * straightness
	local skip = table.clone(ignore)
	local solid = entry
	local depth, exit = 0, nil :: RaycastResult?
	for _ = 1, 8 do
		if solid.Instance:IsA("Terrain") or solid.Instance:HasTag(Ballistics.Armored) then
			return nil, 0
		end
		-- look back from as deep as the bullet could get; from inside the part this finds nothing
		local hardness = HARDNESS[solid.Material] or 1
		local reach = depth + left / hardness
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { solid.Instance }
		local back = workspace:Raycast(entry.Position + direction * reach, -direction * reach, params)
		if not back then
			return nil, 0
		end
		local backDepth = reach - back.Distance
		if backDepth > depth then
			left -= (backDepth - depth) * hardness
			depth, exit = backDepth, back
		end
		table.insert(skip, solid.Instance)
		local behind = Ballistics.cast(entry.Position - direction * 0.01, direction, depth + 0.03, skip)
		if not behind or Ballistics.humanoidFromPart(behind.Instance) then
			return exit, left / straightness
		end
		solid = behind
	end
	return nil, 0
end

-- kept: share of the damage left; walled: it went through a wall on the way
export type Hit = { result: RaycastResult, distance: number, kept: number, walled: boolean }
export type Path = { hits: { Hit }, exits: { RaycastResult }, finish: Vector3 }

-- Follows a bullet through everyone in its way and every wall it can get through, until it is stuck or runs
-- out of range. Somebody it went through is hit once, not once for each of their limbs.
function Ballistics.trace(origin: Vector3, direction: Vector3, cfg: any, ignore: { Instance }): Path
	local path: Path = { hits = {}, exits = {}, finish = origin + direction * cfg.Range }
	local full: number = cfg.Penetration
	local power, from = full, origin
	local people = 1 -- share of the damage left after the people so far
	local passed = table.clone(ignore)
	for _ = 1, MOST_HITS do
		local result = Ballistics.cast(from, direction, cfg.Range - (from - origin).Magnitude, passed)
		if not result then
			path.finish = origin + direction * cfg.Range
			return path
		end
		path.finish = result.Position
		table.insert(path.hits, {
			result = result,
			distance = (result.Position - origin).Magnitude,
			kept = people * (if #path.exits == 0 then 1 else KEPT_AT_WORST + (KEPT_AT_BEST - KEPT_AT_WORST) * power / full),
			walled = #path.exits > 0,
		})
		local _, body = Ballistics.humanoidFromPart(result.Instance)
		if body then
			table.insert(passed, body)
			people *= KEPT_PER_PERSON
			from = result.Position
			continue
		end
		if power <= 0 then
			return path
		end
		local exit, left = through(result, direction, power, passed)
		if not exit then
			return path
		end
		table.insert(path.exits, exit)
		power, from = left, exit.Position + direction * 0.005
	end
	return path
end

-- The directions one shot sends bullets in: just `direction`, or a shotgun's pellets spread around it.
-- The pattern is worked out from the direction itself, so the client and the server get the same one.
function Ballistics.pellets(direction: Vector3, cfg: any): { Vector3 }
	if not cfg.Pellets then
		return { direction }
	end
	local seed = math.floor((direction.X * 7919 + direction.Y * 104729 + direction.Z * 1299709) * 1000) % 2 ^ 31
	local rng = Random.new(seed)
	local aim = CFrame.lookAlong(Vector3.zero, direction)
	local edge = math.tan(math.rad(cfg.PelletSpread))
	local list = { direction } -- one down the middle, the rest in a loose ring
	for i = 2, cfg.Pellets do
		local angle = (i + rng:NextNumber(-0.4, 0.4)) / (cfg.Pellets - 1) * math.pi * 2
		local radius = edge * math.sqrt(rng:NextNumber(0.15, 1))
		table.insert(list, (direction + aim.RightVector * math.cos(angle) * radius + aim.UpVector * math.sin(angle) * radius).Unit)
	end
	return list
end

-- How much of its damage a bullet keeps after `distance` studs.
function Ballistics.falloff(distance: number, cfg: any): number
	local falloff = cfg.Falloff
	if not falloff then
		return 1
	end
	local past = math.clamp((distance - falloff.Start) / (falloff.End - falloff.Start), 0, 1)
	return 1 + (falloff.Min - 1) * past
end

function Ballistics.humanoidFromPart(part: Instance): (Humanoid?, Model?)
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			return humanoid, model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

-- Where a hit landed: "Head", "Legs" (legs and feet) or "Body" (torso, arms and hands).
-- Works for R6 and R15 part names.
function Ballistics.zone(part: Instance): string
	local name = part.Name
	if name == "Head" then
		return "Head"
	end
	if name:find("Leg") or name:find("Foot") then
		return "Legs"
	end
	return "Body"
end

return Ballistics
