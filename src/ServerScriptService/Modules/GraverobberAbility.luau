-- Graverobber: takes the abilities off dead enemies. Every death leaves a body that knows which abilities its owner had
-- (`died`); one press of Graverob beside one takes them all, as black smoke that streams from the body into the hand
-- (GraverobberController). They take Graverob's own place on the key, in the order they were taken: the front one is on it,
-- can be used once, and is gone after that; the next comes up AbilityConfig.Graverob.Between seconds after the last was
-- used. With the last of them used Graverob is back, and only then can she rob another body: they don't pile up. Whose kill
-- it was doesn't matter, a teammate's body gives nothing, and each body can be robbed once. What is left goes at the end of
-- the round.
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

-- The key someone's Graverob is on, if they have it: not while there is something stolen in its place.
local function keyOf(who: any): string?
	for _, key in { "E", "Q" } do
		if who:GetAttribute("Ability" .. key) == ABILITY then
			return key
		end
	end
	return nil
end

-- The one on that key, if it is a stolen one.
local function frontOf(who: any, key: string): (string?, Stack?)
	local stack = stacks[who]
	if stack and stack.key == key then
		return stack.list[1], stack
	end
	return nil, nil
end

-- Puts the front of the stack on its key (with nothing in it, Graverob), and what is behind it where the HUD reads it.
-- It never counts as a charge: Graverob's own was used to get here, and a charge is what is kept for the next round.
local function show(who: any, stack: Stack)
	put(who, stack.key, stack.list[1] or ABILITY)
	who:SetAttribute("Charges" .. stack.key, 0)
	who:SetAttribute("Owned" .. stack.key, if stack.usedAt then nil else true)
	who:SetAttribute("StolenKey", if stack.list[1] then stack.key else nil)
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
	who:SetAttribute("Owned" .. key, nil)
	return true
end

-- One they had used and have taken back (PickUps) is theirs to use again. Whether it could be.
function GraverobberAbility.giveBack(who: any, key: string, name: string): boolean
	local stack = stacks[who]
	if stack and stack.key == key then
		if stack.usedAt and stack.list[1] == name then
			stack.usedAt = nil
		else
			table.insert(stack.list, if stack.usedAt then 2 else 1, name)
		end
	elseif who:GetAttribute("Ability" .. key) == ABILITY then
		stack = { key = key, list = { name }, usedAt = nil }
		stacks[who] = stack
	else
		return false
	end
	show(who, stack :: Stack)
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
		for _, key in { "Q", "E" } do
			local name = victim:GetAttribute("Ability" .. key)
			-- (from another thief, neither Graverob nor what they have stolen)
			if type(name) == "string" and AgentAbilities.handlers[name] and name ~= ABILITY and not frontOf(victim, key) then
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
	local own = keyOf(who)
	if not corpse or not own then
		return
	end
	corpse.robbed = true
	cast.spend(Config.Graverob.Cooldown)
	local stack: Stack = { key = own, list = table.clone(corpse.names), usedAt = nil }
	stacks[who] = stack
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
		local own = keyOf(who)
		if not own then
			if who:GetAttribute("GraveNear") then
				who:SetAttribute("GraveNear", nil)
			end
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
		local at = who:GetAttribute("Ability" .. stack.key)
		if at == ABILITY then
			show(who, stack) -- up again with their agent's own things (MatchService): what they had stolen is still theirs
		elseif at ~= stack.list[1] then
			stacks[who] = nil -- another agent now
			who:SetAttribute("StolenNext", nil)
			who:SetAttribute("StolenKey", nil)
			continue
		end
		if stack.usedAt and os.clock() - stack.usedAt >= DONE and not AgentAbilities.busy(who) and not ReaperAbility.has(who) then
			local info = Config.Graverob
			table.remove(stack.list, 1)
			local wait = if #stack.list > 0 then info.Between - (os.clock() - stack.usedAt) else info.Cooldown
			stack.usedAt = nil
			show(who, stack)
			who:SetAttribute("Cooldown" .. stack.key, if who:GetAttribute("FreeAbilities") then nil else now() + wait)
			if #stack.list == 0 then
				stacks[who] = nil -- Graverob is back
			end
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
		if who:GetAttribute("Ability" .. stack.key) == stack.list[1] then
			put(who, stack.key, ABILITY)
			who:SetAttribute("Owned" .. stack.key, nil)
			who:SetAttribute("Cooldown" .. stack.key, nil)
		end
		who:SetAttribute("StolenNext", nil)
		who:SetAttribute("StolenKey", nil)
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
