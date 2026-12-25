-- Ghost's two abilities.
-- Eye (E): a white orb floats off the way he looks for a second and hangs there a moment. As it gets to the end of its way
-- it scans, once: every enemy within reach that it can see, not through walls or smoke, is highlighted for his team.
-- Experience (Q): he leaves his body where it stands and goes on ahead as a ghost (AbilityService.haunt walks it, as it does a
-- drone). Both can be shot.
-- Every screen draws the orb and the ghost itself (GhostController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aim = require(Shared.AbilityAim)
local Config = require(Shared.AbilityConfig)
local CoverBreak = require(Shared.CoverBreak)

local GrenadeService = require(script.Parent.Parent:WaitForChild("Services").GrenadeService)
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
	local scanned = false
	local began = os.clock()
	while round == this and os.clock() - began < seconds + info.Stay do
		local time = os.clock() - began
		eyes[id] = { owner = player, position = from:Lerp(to, math.clamp(time / math.max(seconds, 0.01), 0, 1)) }
		if time >= seconds and not scanned then
			scanned = true
			for _, target in AgentAbilities.bodies() do
				local character, root = target.character, target.root
				if not AgentAbilities.isFoe(player, target) or character:GetAttribute("Phased") or (root.Position - to).Magnitude > info.Reach then
					continue
				end
				local head = character:FindFirstChild("Head")
				if sees(to, root.Position) or (head and head:IsA("BasePart") and sees(to, head.Position)) then
					AgentAbilities.reveal(player, target, info.Reveal, true)
				end
			end
		end
		task.wait(if scanned then LOOK_EVERY else math.clamp(seconds - time, 0, LOOK_EVERY))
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
