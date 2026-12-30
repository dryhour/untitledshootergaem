-- The passives (Shared/Passives) that someone presses a key for. The others are where what they change is: AgentAbilities (a
-- Recruit's orbs, Zemlya's scan, electricity on Ace), SmokeController and GunService (a Reaper in smoke).
-- Graverobber armors cover: PassiveController says when they begin and stop holding the key, and the time is kept here. What
-- the armor does is up to GrenadeService, which looks after cover.
-- Ace blows up where they fell, after charging up for a moment, if they press fire within a few seconds of dying; a bot does so with an enemy beside it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.AbilityConfig)
local Ballistics = require(Shared.Ballistics)
local CharacterPose = require(Shared.CharacterPose)
local CoverBreak = require(Shared.CoverBreak)
local CurrentMap = require(Shared.CurrentMap)
local GrenadeConfig = require(Shared.GrenadeConfig)
local Passives = require(Shared.Passives)
local Networker = require(ReplicatedStorage.Packages.Networker)

local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local SLACK = 0.35 -- seconds and
local REACH_SLACK = 4 -- studs a client can be behind

local PassiveService = {}

local holding: { [Player]: { block: BasePart, character: Model } } = {} -- armoring this now
local used: { [Player]: number } = {} -- times this round
local fallen: { [any]: { at: number, position: Vector3 } } = {} -- can still blow up
local charging: { [any]: {} } = {} -- about to

local function rootOf(player: any): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

---------------------------------------------------------------------
-- Reinforce
---------------------------------------------------------------------
local function canReinforce(player: Player, block: any): boolean
	local map = CurrentMap.get()
	local cover = map and map:FindFirstChild("Cover")
	local root = rootOf(player)
	if not root or not cover or typeof(block) ~= "Instance" or not block:IsA("BasePart") or not block:IsDescendantOf(cover) then
		return false
	end
	local half = block.Size / 2
	local at = block.CFrame:PointToObjectSpace(root.Position)
	return Passives.has(player, "Reinforce")
		and (used[player] or 0) < Config.Reinforce.Max
		and (at - at:Max(-half):Min(half)).Magnitude <= Config.Reinforce.Reach + REACH_SLACK
		and CoverBreak.isWhole(block)
		and not block:HasTag(Ballistics.Armored)
end

-- Everyone sees them begin (ReinforceController): the cover is tagged, with where on it they are at, and so is their body.
local function begin(player: Player, block: BasePart, character: Model)
	local head = character:FindFirstChild("Head") :: BasePart? or rootOf(player) :: BasePart
	local half = block.Size / 2
	local at = block.CFrame:PointToObjectSpace(head.Position)
	local near = block.CFrame * at:Max(-half):Min(half)
	local now = workspace:GetServerTimeNow()
	block:SetAttribute("ArmingAt", now)
	block:SetAttribute("ArmingNear", near)
	block:SetAttribute("ArmingFrom", head.Position:Lerp(near, 0.3))
	block:AddTag(Ballistics.Arming)
	character:SetAttribute("ReinforcingAt", now)
	character:SetAttribute(CharacterPose.WallAttribute, near)
end

-- They are not at it any more, done or not.
local function letGo(player: Player)
	local was = holding[player]
	holding[player] = nil
	if not was then
		return
	end
	was.character:SetAttribute(CharacterPose.WallAttribute, nil)
	for _, other in holding do
		if other.block == was.block then
			return -- someone else is
		end
	end
	was.block:RemoveTag(Ballistics.Arming)
end

-- Called by PassiveController: the key went down at this cover.
function PassiveService.reinforce(self, player: Player, block: any)
	if not canReinforce(player, block) then
		return
	end
	letGo(player)
	local mine = { block = block :: BasePart, character = player.Character :: Model }
	holding[player] = mine
	begin(player, mine.block, mine.character)
	task.wait(Config.Reinforce.Hold - 0.1) -- (their stop would take as long to get here as their start did)
	if holding[player] ~= mine then
		return
	end
	if canReinforce(player, block) then
		used[player] = (used[player] or 0) + 1
		player:SetAttribute("Reinforced", used[player])
		GrenadeService:reinforce(block)
	end
	letGo(player)
end

-- Called by PassiveController: they let go, or looked away.
function PassiveService.stop(_self, player: Player)
	letGo(player)
end

---------------------------------------------------------------------
-- Self-destruct
---------------------------------------------------------------------
local function explode(self, who: any)
	local fell = fallen[who]
	fallen[who] = nil
	if not fell or os.clock() - fell.at > Config.SelfDestruct.Time + SLACK then
		return
	end
	-- first it charges up, where everyone can see it and get away
	local charge = {}
	charging[who] = charge
	self.networker:fireAll("charge", who.UserId, fell.position, Config.SelfDestruct.Windup)
	task.wait(Config.SelfDestruct.Windup)
	if charging[who] ~= charge then
		return -- a new round, or they left
	end
	charging[who] = nil
	self.networker:fireAll("burst", who.UserId, {
		limbs = GrenadeService:blownLimbs(),
		from = fell.position - Vector3.yAxis * 2,
		speed = GrenadeConfig.LimbSpeed,
	})
	GrenadeService:explodeAt(fell.position, who, Config.SelfDestruct.Damage, "SELF-DESTRUCT")
end

-- Called by PassiveController: they pressed fire, dead.
function PassiveService.selfDestruct(self, player: Player)
	explode(self, player)
end

local function enemyNear(who: any, position: Vector3): boolean
	for _, other in Roster.all() do
		local root = other ~= who and not TeamService:areTeammates(who, other) and rootOf(other)
		if root and (root.Position - position).Magnitude < Config.SelfDestruct.Near then
			return true
		end
	end
	return false
end

local function onKilled(self, victim: any, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not victim or not root or not Passives.has(victim, "SelfDestruct") then
		return
	end
	local fell = { at = os.clock(), position = root.Position }
	fallen[victim] = fell
	if not Roster.isBot(victim) then
		self.networker:fire(victim, "canExplode", Config.SelfDestruct.Time)
		return
	end
	-- a bot takes a moment to think of it, and then waits for someone to come near
	task.wait(0.7)
	while fallen[victim] == fell and os.clock() - fell.at < Config.SelfDestruct.Time do
		if enemyNear(victim, fell.position) then
			explode(self, victim)
			return
		end
		task.wait(0.2)
	end
end

function PassiveService.init(self)
	self.networker = Networker.server.new("PassiveService", self, { self.reinforce, self.stop, self.selfDestruct })
	KillFeedService:onKilled(function(victim: any, _killer: any, character: Model)
		onKilled(self, victim, character)
	end)
	GrenadeService.onReset = function() -- a new round
		for player in table.clone(holding) do
			letGo(player)
		end
		table.clear(used)
		table.clear(fallen)
		table.clear(charging)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Reinforced", nil)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		letGo(player)
		used[player], fallen[player], charging[player] = nil, nil, nil
	end)
end

return PassiveService
