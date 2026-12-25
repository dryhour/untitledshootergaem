-- The server's side of the Grapple. The player who fires it is pulled on their own computer, like all their movement
-- (GrappleController); this checks the shot with the same rules (Shared/GrappleRules), takes the charge, lets
-- SelfService accept the extra speed for only as long as the rope is out, and tells every screen what to draw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterPose = require(Shared.CharacterPose)
local Config = require(Shared.AbilityConfig).Grapple
local Rules = require(Shared.GrappleRules)

local SelfService = require(script.Parent.Parent:WaitForChild("Services").SelfService)

local EYE = 8 -- studs from the head the shot may start

type Rope = { serial: number, character: Model, root: BasePart, humanoid: Humanoid, ends: number }

local GrappleAbility = {}

local networker: any
local ropes: { [Player]: Rope } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Lets go. What speed they have carries them on for a moment, and the landing after it doesn't hurt.
function GrappleAbility.stop(player: Player)
	local rope = ropes[player]
	if not rope then
		return
	end
	ropes[player] = nil
	SelfService:boost(player, Config.Pull, Config.Tail)
	rope.root:SetAttribute("NoFallUntil", now() + Config.SoftLanding)
	CharacterPose.reach(rope.character, nil)
	networker:fireAll("fx", "grappleOff", player.UserId, rope.serial)
end

-- Whether their rope is out.
function GrappleAbility.has(player: Player): boolean
	return ropes[player] ~= nil
end

-- "use" with where they looked from and which way, and their own number for this shot; "release" with that number.
function GrappleAbility.handle(phase: string, cast: any)
	local player: Player = cast.player
	if phase == "release" then
		local rope = ropes[player]
		if rope and rope.serial == cast.a then
			GrappleAbility.stop(player)
		end
		return
	elseif phase ~= "use" then
		return
	end
	local origin, direction, serial = cast.a, cast.b, cast.c
	if type(serial) ~= "number" or serial ~= serial then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root: BasePart = cast.root
	if
		not character
		or not humanoid
		or not cast.ready()
		or typeof(origin) ~= "Vector3"
		or typeof(direction) ~= "Vector3"
		or not (math.abs(direction.Magnitude - 1) < 0.01)
		or not ((origin - cast.head.Position).Magnitude < EYE)
		or root:GetAttribute("Busy")
		or root:GetAttribute("Trapped") -- in a bear trap
		or character:GetAttribute("Phased")
	then
		networker:fire(player, "fx", "grappleOff", player.UserId, serial) -- theirs has already left the hand: back with it
		return
	end
	GrappleAbility.stop(player)
	local shot = Rules.trace(origin, direction, character)
	cast.spend(if shot.holds then Config.Cooldown else Config.MissCooldown)
	networker:fireAll("fx", "grapple", player.UserId, serial, shot)
	if not shot.holds then
		return
	end
	local distance = (shot.at - origin).Magnitude
	local seconds = Rules.flight(distance) + Rules.longest(distance)
	ropes[player] = { serial = serial, character = character, root = root, humanoid = humanoid, ends = now() + seconds + 0.5 }
	SelfService:boost(player, Config.Pull, seconds + 0.5)
	root:SetAttribute("NoFallUntil", now() + seconds + Config.SoftLanding)
	CharacterPose.reach(character, shot.at)
end

function GrappleAbility.update()
	for player, rope in table.clone(ropes) do
		if
			player.Character ~= rope.character
			or rope.humanoid.Health <= 0
			or now() > rope.ends
			or rope.root:GetAttribute("Busy")
			or rope.character:GetAttribute("Phased")
		then
			GrappleAbility.stop(player)
		end
	end
end

function GrappleAbility.reset()
	for player in table.clone(ropes) do
		GrappleAbility.stop(player)
	end
end

function GrappleAbility.init(given: any)
	networker = given
end

return GrappleAbility
