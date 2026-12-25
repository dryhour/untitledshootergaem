-- Graverobber: takes the abilities off dead enemies. Every death leaves a body that knows which abilities its owner had
-- (`died`); one press of Graverob beside one takes them all, as black smoke that streams from the body into the hand
-- (GraverobberController). They go in a stack on the other key, in the order they were taken: the front one is on the key,
-- can be used once, and is gone after that; the next comes up AbilityConfig.Graverob.Between seconds after the last was
-- used. Whose kill it was doesn't matter, a teammate's body gives nothing, and each body can be robbed once. The stack is
-- emptied at the end of the round.
-- AbilityService asks here first when an ability on a thief's key is used up (spend, used, owns).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared.Bodies)
local CharacterPose = require(Shared.CharacterPose)
local Config = require(Shared.AbilityConfig)
local FLAGS = require(Shared.FLAGS)
local Roster = require(script.Parent.Roster)
local AgentAbilities = require(script.Parent.AgentAbilities)
local ReaperAbility = require(script.Parent.ReaperAbility)

local TeamService = require(script.Parent.Parent:WaitForChild("Services").TeamService)

local ABILITY = "Graverob"
local EMPTY = "Stolen" -- what is on the key with nothing in the stack
local LOOK_EVERY = 0.15 -- seconds between looking for bodies in reach
local DONE = 0.7 -- seconds after it is used up before the next one may come: the last of it still has to get here
local REACH_TIME = 0.8 -- how long the arm is held out to the body
local SAMPLES = { "Shock", "FlameWall", "Mud", "WaterWall", "Soothe", "Crackers", "Scan", "Grapple", "Airstrike", "Shroud", "Rift" } -- a dummy's, in the ability test

type Corpse = { character: Model, owner: any, names: { string }, position: Vector3, robbed: boolean, ends: number }
type Stack = { key: string, list: { string }, usedAt: number? } -- usedAt: os.clock() when the front one was used up

local GraverobberAbility = {}

local networker: any
local put: (any, string, string) -> () -- puts an ability on a key (AbilityService)
local cast: (any, string, string) -> () -- does what a press of the key does (AbilityService), for bots
local corpses: { Corpse } = {}
local stacks: { [any]: Stack } = {}
local nextLook = 0
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootOf(who: any): BasePart?
	local character = who.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

-- The key someone's Graverob is on, if they have it, and the other one, where what they take goes.
local function keysOf(who: any): (string?, string?)
	if who:GetAttribute("AbilityE") == ABILITY then
		return "E", "Q"
	elseif who:GetAttribute("AbilityQ") == ABILITY then
		return "Q", "E"
	end
	return nil, nil
end

-- The one on that key, if it is a stolen one.
local function frontOf(who: any, key: string): (string?, Stack?)
	local stack = stacks[who]
	if stack and stack.key == key then
		return stack.list[1], stack
	end
	return nil, nil
end

-- Puts the front of the stack on its key, and what is behind it where the HUD reads it.
local function show(who: any, stack: Stack)
	local front = stack.list[1]
	put(who, stack.key, front or EMPTY)
	who:SetAttribute("Charges" .. stack.key, if front and not stack.usedAt then 1 else 0)
	who:SetAttribute("Owned" .. stack.key, nil)
	who:SetAttribute("StolenNext", if #stack.list > 1 then table.concat(stack.list, ",", 2) else nil)
end

---------------------------------------------------------------------
-- What AbilityService asks
---------------------------------------------------------------------
-- Whether what is on that key is a stolen one.
function GraverobberAbility.owns(who: any, key: string): boolean
	return (frontOf(who, key)) ~= nil
end

-- Whether it has been used already, and is only there until it is over.
function GraverobberAbility.used(who: any, key: string): boolean
	local front, stack = frontOf(who, key)
	return front ~= nil and stack ~= nil and stack.usedAt ~= nil
end

-- It was used. True: that was the one time (nothing else is to be taken for it). One with Shots only is with the last.
function GraverobberAbility.spend(who: any, key: string, last: boolean?): boolean
	local front, stack = frontOf(who, key)
	if not front or not stack then
		return false
	end
	local info = (Config :: any)[front]
	if type(info) == "table" and info.Shots and not last then
		return false
	end
	stack.usedAt = os.clock()
	who:SetAttribute("Charges" .. key, 0)
	who:SetAttribute("Owned" .. key, nil)
	return true
end

---------------------------------------------------------------------
-- The bodies
---------------------------------------------------------------------
-- Called for every death. `victim` is nil for a dummy, which has something to take only in the ability test.
function GraverobberAbility.died(victim: any?, character: Model?)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local names = {}
	if victim then
		local own, other = keysOf(victim)
		for _, key in { "Q", "E" } do
			local name = victim:GetAttribute("Ability" .. key)
			if type(name) == "string" and AgentAbilities.handlers[name] and key ~= own and key ~= other then
				table.insert(names, name)
			end
		end
	elseif FLAGS.testing() then
		for _ = 1, 2 do
			table.insert(names, SAMPLES[rng:NextInteger(1, #SAMPLES)])
		end
	end
	if #names > 0 then
		table.insert(corpses, {
			character = character,
			owner = victim,
			names = names,
			position = root.Position,
			robbed = false,
			ends = os.clock() + (if victim then math.huge else 10),
		})
	end
end

-- The nearest body `who` can rob from where they are.
local function inReach(who: any, root: BasePart): Corpse?
	local best: Corpse?, nearest = nil, Config.Graverob.Reach
	for _, corpse in corpses do
		local distance = (corpse.position - root.Position).Magnitude
		if distance < nearest and not corpse.robbed and corpse.owner ~= who and not (corpse.owner and TeamService:areTeammates(who, corpse.owner)) then
			best, nearest = corpse, distance
		end
	end
	return best
end

AgentAbilities.handlers[ABILITY] = function(phase: string, cast: AgentAbilities.Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local who = cast.player
	local corpse = inReach(who, cast.root)
	local _, other = keysOf(who)
	if not corpse or not other then
		return
	end
	corpse.robbed = true
	cast.spend(Config.Graverob.Cooldown)
	local stack = stacks[who]
	if not stack or stack.key ~= other then
		stack = { key = other, list = {}, usedAt = nil }
		stacks[who] = stack
	end
	for _, name in corpse.names do
		table.insert(stack.list, name)
	end
	show(who, stack)
	who:SetAttribute("GraveNear", nil)
	-- the black smoke, on every screen, and the arm held out to it
	networker:fireAll("fx", "graverob", Bodies.idOf(who), corpse.position, #corpse.names)
	local character = who.Character
	if character then
		CharacterPose.reach(character, corpse.position)
		task.delay(REACH_TIME, CharacterPose.reach, character, nil)
	end
end

---------------------------------------------------------------------
-- Every frame, and a new round
---------------------------------------------------------------------
local function look()
	for index = #corpses, 1, -1 do
		local corpse = corpses[index]
		local gone = corpse.owner and corpse.owner.Character ~= corpse.character -- they are up again
		if corpse.robbed or gone or not corpse.character.Parent or os.clock() > corpse.ends then
			table.remove(corpses, index)
		end
	end
	for _, who in Roster.all() do
		local own = keysOf(who)
		if not own then
			continue
		end
		local root = rootOf(who)
		local corpse = if root then inReach(who, root) else nil
		who:SetAttribute("GraveNear", if corpse then table.concat(corpse.names, ",") else nil)
		if corpse and Roster.isBot(who) then
			cast(who, own, "use")
		end
	end
end

function GraverobberAbility.update()
	for who, stack in stacks do
		local _, other = keysOf(who)
		if other ~= stack.key then
			stacks[who] = nil -- another agent now
			who:SetAttribute("StolenNext", nil)
			continue
		end
		if stack.usedAt and os.clock() - stack.usedAt >= DONE and not AgentAbilities.busy(who) and not ReaperAbility.has(who) then
			local ready = now() + Config.Graverob.Between - (os.clock() - stack.usedAt)
			table.remove(stack.list, 1)
			stack.usedAt = nil
			show(who, stack)
			who:SetAttribute("Cooldown" .. stack.key, if who:GetAttribute("FreeAbilities") then nil else ready)
		elseif who:GetAttribute("Ability" .. stack.key) ~= (stack.list[1] or EMPTY) then
			show(who, stack) -- up again with their agent's own things (MatchService): what they had stolen is still theirs
		end
	end
	if os.clock() >= nextLook then
		nextLook = os.clock() + LOOK_EVERY
		look()
	end
end

-- The round is over: nobody has anything stolen any more.
function GraverobberAbility.reset()
	table.clear(corpses)
	for who, stack in stacks do
		table.clear(stack.list)
		stack.usedAt = nil
		show(who, stack)
		who:SetAttribute("Cooldown" .. stack.key, nil)
	end
	table.clear(stacks)
	for _, who in Roster.all() do
		who:SetAttribute("GraveNear", nil)
	end
end

function GraverobberAbility.forget(who: any)
	stacks[who] = nil
end

function GraverobberAbility.init(given: any, putOn: typeof(put), press: typeof(cast))
	networker, put, cast = given, putOn, press
	AgentAbilities.borrowed = GraverobberAbility.owns
end

return GraverobberAbility
