-- Ghost's two abilities.
-- Eye (E): a white orb floats off the way he looks for a second and hangs there a moment. Whichever enemy it can see on the
-- way, not through walls or smoke, is pinged and highlighted for his team, once each.
-- Experience (Q): he leaves his body where it stands and goes on ahead as a ghost (AbilityService.haunt walks it, as it does a
-- drone). Both can be shot.
-- Every screen draws the orb and the ghost itself (GhostController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aim = require(Shared.AbilityAim)
local Config = require(Shared.AbilityConfig)
local CoverBreak = require(Shared.CoverBreak)

local GrenadeService = require(script.Parent.Parent:WaitForChild("Services").GrenadeService)
local PingService = require(script.Parent.Parent.Services.PingService)
local AgentAbilities = require(script.Parent.AgentAbilities)

local MAX_ORIGIN_DISTANCE = 8
local SIZE = 0.6 -- the orb's radius, for what it stops at
local LOOK_EVERY = 0.1

local GhostAbility = {}

local kit: any
local round = 0
local count = 0
local eyes: { [string]: { owner: any, position: Vector3 } } = {} -- those out now, for the minimap

local function aimed(cast: AgentAbilities.Cast): (Vector3?, Vector3?)
	local origin, direction = cast.a, cast.b
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or not (math.abs(direction.Magnitude - 1) < 0.01) then
		return nil, nil
	end
	if not ((origin - cast.head.Position).Magnitude < MAX_ORIGIN_DISTANCE) then
		return nil, nil
	end
	return origin, direction
end

-- Whether it sees `to` from `from`.
local function sees(from: Vector3, to: Vector3): boolean
	return CoverBreak.raycast(from, to - from, Aim.params()) == nil and not GrenadeService:smokeBetween(from, to) and not kit.blocksSight(from, to)
end

local function eye(id: string, player: any, from: Vector3, to: Vector3, seconds: number)
	local info = Config.Eye
	local this = round
	local caught: { [Model]: boolean } = {}
	local began = os.clock()
	while round == this and os.clock() - began < seconds + info.Stay do
		local at = from:Lerp(to, math.clamp((os.clock() - began) / math.max(seconds, 0.01), 0, 1))
		eyes[id] = { owner = player, position = at }
		for _, target in AgentAbilities.bodies() do
			local character, root = target.character, target.root
			if caught[character] or not AgentAbilities.isFoe(player, target) or character:GetAttribute("Phased") or (root.Position - at).Magnitude > info.Reach then
				continue
			end
			local head = character:FindFirstChild("Head")
			if sees(at, root.Position) or (head and head:IsA("BasePart") and sees(at, head.Position)) then
				caught[character] = true
				AgentAbilities.reveal(player, target, info.Reveal, true)
				PingService:mark(player, root.Position)
			end
		end
		task.wait(LOOK_EVERY)
	end
	eyes[id] = nil
end

-- For the minimap (AgentAbilities.mapMarks).
function GhostAbility.mapMarks(list: { any })
	for id, found in eyes do
		table.insert(list, { id = "eye" .. id, kind = "Eye", owner = found.owner, position = found.position, radius = Config.Eye.Reach })
	end
end

AgentAbilities.handlers.Eye = function(phase: string, cast: AgentAbilities.Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local origin, direction = aimed(cast)
	if not origin or not direction then
		return
	end
	local info = Config.Eye
	cast.spend(info.Cooldown)
	local way = direction * info.Speed * info.Time
	local wall = CoverBreak.spherecast(origin, SIZE, way, Aim.params())
	local far = if wall then math.max(wall.Distance - 0.2, 0) else way.Magnitude
	local to = origin + direction * far
	local seconds = far / info.Speed
	count += 1
	kit.networker:fireAll("fx", "ghostEye", tostring(count), origin, to, seconds, info.Stay)
	task.spawn(eye, tostring(count), cast.player, origin, to, seconds)
end

AgentAbilities.handlers.Experience = function(phase: string, cast: AgentAbilities.Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local _, direction = aimed(cast)
	cast.spend(nil)
	kit.haunt(cast.player, cast.root, direction or cast.root.CFrame.LookVector)
end

function GhostAbility.reset()
	round += 1
end

function GhostAbility.init(given: any)
	kit = given
end

return GhostAbility
