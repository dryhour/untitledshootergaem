-- The bear trap, Graverobber's gadget. She sets it on the floor right under her (its jaws take a moment to open) and it waits
-- there until an enemy steps on it: it snaps shut on their leg, hurts them, and they are stuck until they have pulled it off,
-- which takes Pry seconds of holding the Use key. It can be shot, which sets it off with nobody in it.
-- Here are where it is, who it catches and how far along they are; every screen draws the trap itself, from the attributes of
-- the unseen part this leaves at its place (BearTrapController):
--   State     "opening", "open", "shut" (nobody in it or someone), "pry" (being pulled off), "free" (off, falling open)
--   StateAt   workspace:GetServerTimeNow() when it got there
--   OwnerId   whose it is; VictimId: who is in it
-- Someone in one has Trapped on their root, and Frozen, which keeps them where they are (MovementSimulation, SelfService).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared.Agents)
local Aim = require(Shared.AbilityAim)
local Bodies = require(Shared.Bodies)
local CharacterPose = require(Shared.CharacterPose)
local Config = require(Shared.AbilityConfig).BearTrap

local Services = script.Parent.Parent:WaitForChild("Services")
local GrenadeService = require(Services.GrenadeService)
local SelfService = require(Services.SelfService)
local Roster = require(script.Parent.Roster)
local AgentAbilities = require(script.Parent.AgentAbilities)

local TAG = "BearTrap"
local SIZE = Vector3.new(3, 0.6, 1.8) -- what bullets hit
local HANDS = 0.45 -- studs over the floor the hands work at
local BOT_WAIT = 0.6 -- seconds before a bot starts to pull it off
local PRY_EARLY = 0.1 -- seconds sooner than Pry it may be off, for the network

type Trap = {
	owner: any,
	body: BasePart, -- unseen: where it is, and what every screen draws it from
	target: BasePart?, -- what is shot
	state: string,
	opens: number, -- os.clock()
	victim: any?,
	root: BasePart?, -- the victim's
	humanoid: Humanoid?,
	caught: number,
	pryFrom: number?,
}

local BearTrap = {}

local kit: any
local traps: { Trap } = {}

local function become(trap: Trap, state: string)
	trap.state = state
	trap.body:SetAttribute("StateAt", workspace:GetServerTimeNow())
	trap.body:SetAttribute("State", state)
end

local function remove(trap: Trap, after: number)
	local index = table.find(traps, trap)
	if index then
		table.remove(traps, index)
	end
	task.delay(after, trap.body.Destroy, trap.body)
end

local function unshootable(trap: Trap)
	if trap.target then
		trap.target:Destroy()
		trap.target = nil
	end
end

-- Crouched over the trap with both hands on it, or up again (CharacterPose).
local function crouch(who: any, at: Vector3?)
	if who.Character then
		who.Character:SetAttribute(CharacterPose.BombCrouchAttribute, if at then at + Vector3.yAxis * HANDS else nil)
	end
end

-- Lets go of whoever is in it.
local function free(trap: Trap)
	local root = trap.root
	if root then
		root:SetAttribute("Frozen", nil)
		root:SetAttribute("Trapped", nil)
		root:SetAttribute("PryFrom", nil)
	end
	if trap.victim then
		crouch(trap.victim, nil)
	end
	trap.victim, trap.root, trap.humanoid, trap.pryFrom = nil, nil, nil, nil
end

-- Called by AbilityService: puts one on the floor right under `player`, who looks along `direction`. Whether there is any.
function BearTrap.place(player: any, root: BasePart, direction: Vector3): boolean
	local spot, facing = Aim.trapSpot(root.Position, direction, root.CFrame.LookVector)
	if not spot then
		return false
	end
	local up = spot.Normal
	local ahead = (facing - up * facing:Dot(up)).Unit
	local frame = CFrame.lookAlong(spot.Position, ahead, up)
	local body = Instance.new("Part")
	body.Name = "BearTrap"
	body.Size = Vector3.one * 0.2
	body.CFrame = frame
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide, body.CanTouch, body.CanQuery, body.CastShadow = false, false, false, false
	body:SetAttribute("OwnerId", Bodies.idOf(player))
	local trap: Trap = { owner = player, body = body, target = nil, state = "opening", opens = os.clock() + Config.Open, victim = nil, root = nil, humanoid = nil, caught = 0, pryFrom = nil }
	become(trap, "opening")
	body.Parent = kit.folder()
	CollectionService:AddTag(body, TAG)
	local target = kit.device(player, frame * CFrame.new(0, SIZE.Y / 2, 0), SIZE, Color3.new(0.2, 0.2, 0.2), 1, function()
		-- shot: it snaps shut on nothing, and is no use any more
		trap.target = nil
		become(trap, "shut")
		remove(trap, Config.Fade)
	end)
	target.Transparency = 1
	target:SetAttribute("MapMark", "BearTrap")
	local seen = kit.devices[target]
	if seen then
		seen.sees = false
	end
	trap.target = target
	table.insert(traps, trap)
	kit.pickUp(target, player, "BearTrap", nil, function()
		unshootable(trap)
		remove(trap, 0)
	end)
	kit.pickable(target, false) -- (once it is open)
	crouch(player, frame.Position)
	task.delay(Config.Open, crouch, player, nil)
	return true
end

-- Turns it round their leg so a jaw is to each side of them, the way they stand now.
local function straddle(trap: Trap, root: BasePart, at: Vector3)
	local was = trap.body.CFrame
	local side = root.CFrame.RightVector
	side = side - was.UpVector * side:Dot(was.UpVector)
	trap.body.CFrame = CFrame.lookAlong(at, if side.Magnitude > 0.1 then side.Unit else was.LookVector, was.UpVector)
end

-- The jaws close on them.
local function catch(trap: Trap, target: any, feet: Vector3)
	unshootable(trap)
	straddle(trap, target.root, Vector3.new(feet.X, trap.body.Position.Y, feet.Z))
	become(trap, "shut")
	local who, root = target.player, target.root :: BasePart
	local at = root.Position
	-- the cry, heard around them; in their agent's voice
	local agent = who and who:GetAttribute("Agent")
	local info: any = agent and Agents.All[agent]
	kit.networker:fireAll("fx", "sound", at, if info and info.Voice == "Female" then "PlayerSounds/Hurt/FemaleHurt" else "PlayerSounds/Hurt/Hurt", 1.6, nil, 90)
	AgentAbilities.hurt(target, Config.Damage, trap.body.Position, trap.owner, "BEAR TRAP")
	if not who or target.humanoid.Health <= 0 then
		remove(trap, Config.Fade)
		return
	end
	trap.victim, trap.root, trap.humanoid, trap.caught = who, root, target.humanoid, os.clock()
	trap.body:SetAttribute("VictimId", Bodies.idOf(who))
	root:SetAttribute("Trapped", workspace:GetServerTimeNow())
	root:SetAttribute("Frozen", true)
	if not Roster.isBot(who) then
		SelfService:push(who, Vector3.yAxis * math.min(root.AssemblyLinearVelocity.Y, 0)) -- they stop dead
	end
end

-- Called by AbilityService: whoever is in one has started pulling it off, or stopped.
function BearTrap.pry(player: any, on: boolean)
	for _, trap in traps do
		if trap.victim == player and trap.root and (trap.pryFrom ~= nil) ~= on then
			if on then
				straddle(trap, trap.root, trap.body.Position) -- (they may have turned since: a hand goes on each jaw)
			end
			trap.pryFrom = if on then os.clock() else nil
			trap.root:SetAttribute("PryFrom", if on then workspace:GetServerTimeNow() else nil)
			crouch(player, if on then trap.body.Position else nil)
			become(trap, if on then "pry" else "shut")
		end
	end
end

local function updateCaught(trap: Trap)
	local who, humanoid, root = trap.victim, trap.humanoid, trap.root
	if not root or not humanoid or who.Character ~= root.Parent or humanoid.Health <= 0 then
		free(trap) -- they died in it, or left
		if trap.state == "pry" then
			become(trap, "shut")
		end
		remove(trap, Config.Fade)
		return
	end
	if Roster.isBot(who) and not trap.pryFrom and os.clock() - trap.caught > BOT_WAIT then
		BearTrap.pry(who, true)
	end
	if trap.pryFrom and os.clock() - trap.pryFrom >= Config.Pry - PRY_EARLY then
		free(trap)
		become(trap, "free")
		remove(trap, 1.5)
	end
end

function BearTrap.update()
	local everyone: { any }? = nil
	for _, trap in table.clone(traps) do
		if trap.victim then
			updateCaught(trap)
			continue
		end
		if trap.state == "opening" and os.clock() >= trap.opens then
			become(trap, "open")
			if trap.target then
				kit.pickable(trap.target, true)
			end
		end
		if trap.state ~= "open" or GrenadeService:isLocked(trap.owner) then
			continue -- (set in the buy phase, it only works once that is over)
		end
		local frame = trap.body.CFrame
		everyone = everyone or AgentAbilities.bodies()
		for _, target in everyone :: { any } do
			if AgentAbilities.isFoe(trap.owner, target) and not target.character:GetAttribute("Phased") and not target.root:GetAttribute("Trapped") then
				local feet = Aim.feet(target.root, target.humanoid)
				local at = frame:PointToObjectSpace(feet)
				if math.abs(at.X) < Config.Wide and math.abs(at.Z) < Config.Deep and at.Y > -1.5 and at.Y < Config.High then
					catch(trap, target, feet)
					break
				end
			end
		end
	end
end

-- A new round: all of them go.
function BearTrap.reset()
	for _, trap in traps do
		free(trap)
		trap.body:Destroy()
	end
	table.clear(traps)
end

-- Someone left: theirs go, and nobody is held by them.
function BearTrap.forget(player: any)
	for _, trap in table.clone(traps) do
		if trap.owner == player or trap.victim == player then
			unshootable(trap)
			free(trap)
			remove(trap, 0)
		end
	end
end

function BearTrap.init(given: any)
	kit = given
end

return BearTrap
