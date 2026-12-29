-- Each player's own body is made and moved on their own computer (SelfController); their real body is the server's,
-- out of every client's sight in the server's Camera (Modules/Spawner). Their client says where it is about 30 times
-- a second and the real body is put there, if it could have got there: no faster than anyone can move (with room for
-- a bad connection) and not through walls or floors. A report that couldn't be is refused: they are put back where
-- the server last had them, and it counts against them (CheatFlags). With FLAGS.SERVER_AUTHORITY off, none is refused.
--
-- When the server moves someone itself (a spawn, a Rift), their client is told to put them there too ("place"), and
-- what it says until it has done so is ignored. Every "place" is numbered and every report says the last it has seen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage.Shared
local CharacterCollider = require(Shared.CharacterCollider)
local FLAGS = require(Shared.FLAGS)
local Config = require(Shared.MovementConfig)
local Held = require(Shared.Held)

local CheatFlags = require(script.Parent.Parent.Modules.CheatFlags)
local ServerCover = require(script.Parent.Parent.Modules.ServerCover)
local Spawner = require(script.Parent.Parent.Modules.Spawner)

local ACROSS = Config.MaxAirSpeed * 1.25 + 6 -- studs/second along the ground anyone could keep up
local UP = 45 -- studs/second up (a jump leaves at about 27)
local BANKED = 1.2 -- seconds of that which may come at once (reports held up, then arriving together)
local SLACK = 3 -- studs over, for rounding and steps
local RESPAWN = 5 -- seconds, where nothing else brings them back (no rounds, no kill cam)

type Self = {
	body: Model,
	root: BasePart,
	seq: number, -- the latest "place"
	set: CFrame, -- where we put the root last
	across: number, -- studs it may still go along the ground
	up: number,
	heard: number,
	boost: number, -- studs/second they may go meanwhile (SelfService.boost), until boostEnds
	boostEnds: number,
}

local SelfService = {}

local selves: { [Player]: Self } = {}
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.CollisionGroup = CharacterCollider.Group

-- What someone can go through without it being a wall: bodies, and cover that has been broken (not what is left of
-- it, which is in with the bodies).
local function passable(): { Instance }
	local list = ServerCover.forPlayers()
	local pieces = ServerCover.folder()
	for _, item in Spawner.folder():GetChildren() do
		if item ~= pieces then
			table.insert(list, item)
		end
	end
	return list
end

local function attributes(instance: Instance): { [string]: any }
	return instance:GetAttributes()
end

-- Puts `player` at `cframe` (moving `velocity`) on the server and on their own screen.
function SelfService.place(self, player: Player, cframe: CFrame, velocity: Vector3?)
	local s = selves[player]
	if not s then
		return
	end
	s.seq += 1
	s.root.CFrame = cframe
	s.set = s.root.CFrame
	s.across, s.up, s.heard = ACROSS * BANKED, UP * BANKED, os.clock()
	self.networker:fire(player, "place", s.seq, cframe, velocity or Vector3.zero)
end

-- Sets how fast `player` is going, on their own screen (where they are moved).
function SelfService.push(self, player: Player, velocity: Vector3)
	if selves[player] then
		self.networker:fire(player, "push", velocity)
	end
end

-- Lets `player` go as fast as `speed`, any way, for `seconds`: an ability is pulling them (GrappleAbility). Walls still
-- stop them.
function SelfService.boost(_self, player: Player, speed: number, seconds: number)
	local s = selves[player]
	if s then
		s.boost, s.boostEnds = speed * 1.25 + 6, os.clock() + seconds
	end
end

function SelfService.sendSpawned(self, player: Player)
	local s = selves[player]
	if not s or player.Character ~= s.body then
		return
	end
	local humanoid = s.body:FindFirstChildOfClass("Humanoid")
	self.networker:fire(player, "spawned", s.seq, s.root.CFrame, {
		attrs = attributes(s.body),
		rootAttrs = attributes(s.root),
		health = if humanoid then humanoid.Health else 100,
		maxHealth = if humanoid then humanoid.MaxHealth else 100,
		held = Held.get(player),
	})
end

-- Called by SelfController once it is listening.
function SelfService.ready(self, player: Player)
	self:sendSpawned(player)
end

local function onBody(self, player: Player, body: Model)
	local root = body:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or player.Character ~= body then
		return
	end
	local s: Self = {
		body = body,
		root = root,
		seq = 1,
		set = root.CFrame,
		across = ACROSS * BANKED,
		up = UP * BANKED,
		heard = os.clock(),
		boost = 0,
		boostEnds = 0,
	}
	selves[player] = s
	-- moved by the server (SpawnService, abilities): their client follows
	root:GetPropertyChangedSignal("CFrame"):Connect(function()
		if selves[player] == s and root.CFrame ~= s.set then
			self:place(player, root.CFrame)
		end
	end)
	body.AncestryChanged:Connect(function()
		if not body:IsDescendantOf(workspace) and selves[player] == s then
			selves[player] = nil
			self.networker:fire(player, "gone")
		end
	end)
	task.defer(self.sendSpawned, self, player)
end

local function refuse(self, player: Player, s: Self, kind: string, detail: string)
	CheatFlags.raise(player, kind, detail)
	self:place(player, s.set)
end

local function report(self, player: Player, seq: any, position: any, velocity: any, yaw: any)
	local s = selves[player]
	if not s or player.Character ~= s.body or seq ~= s.seq then
		return -- not the body they have, or they haven't been put where we last put them yet
	end
	if typeof(position) ~= "Vector3" or typeof(velocity) ~= "Vector3" or type(yaw) ~= "number" then
		return
	end
	if position ~= position or velocity ~= velocity or yaw ~= yaw or position.Magnitude > 1e5 then
		return -- not a number
	end
	local humanoid = s.body:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	local passed = math.min(now - s.heard, BANKED)
	s.heard = now
	local boost = if now < s.boostEnds then s.boost else 0
	local acrossMost, upMost = math.max(ACROSS, boost), math.max(UP, boost)
	s.across = math.min(s.across + acrossMost * passed, acrossMost * BANKED)
	s.up = math.min(s.up + upMost * passed, upMost * BANKED)
	local from = s.set.Position
	local moved = position - from
	if s.root:GetAttribute("Frozen") then -- their own client holds them still; one that doesn't is put back
		if Vector3.new(moved.X, 0, moved.Z).Magnitude > SLACK then
			self:place(player, s.set)
			return
		end
		position = Vector3.new(from.X, position.Y, from.Z)
		moved = position - from
	end
	-- inside a Rift they are carried, through walls and fast (AgentAbilities.warp)
	-- and someone who has just stopped flying may fall through the barriers over the roofs (FlyService)
	local carried = s.body:GetAttribute("Phased") or s.root:GetAttribute("Busy") or s.root:GetAttribute("SoftLanding")
	if not carried and FLAGS.SERVER_AUTHORITY and not CheatFlags.isExempt(player) then
		local across = Vector3.new(moved.X, 0, moved.Z).Magnitude
		local up = math.max(moved.Y, 0)
		if across > s.across + SLACK or up > s.up + SLACK then
			refuse(self, player, s, "speed", string.format("%.0f studs in %.2fs", moved.Magnitude, passed))
			return
		end
		s.across -= across
		s.up -= up
		if moved.Magnitude > 0.05 then
			wallParams.FilterDescendantsInstances = passable()
			local hit = workspace:Raycast(from, moved, wallParams)
			if hit then
				refuse(self, player, s, "through wall", hit.Instance.Name)
				return
			end
		end
	end
	s.root.CFrame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	s.set = s.root.CFrame
	s.root.AssemblyLinearVelocity = velocity
end

function SelfService.init(self)
	self.networker = Networker.server.new("SelfService", self, { self.ready })
	local remote = Instance.new("UnreliableRemoteEvent")
	remote.Name = "SelfReport"
	remote.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(function(player, ...)
		report(self, player, ...)
	end)

	Spawner.start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(body)
			onBody(self, player, body)
		end)
		if player.Character then
			task.spawn(onBody, self, player, player.Character)
		end
		if FLAGS.TEAMS_ENABLED then
			return -- rounds bring them in (RoundService)
		end
		task.defer(Spawner.spawn, player)
		if not FLAGS.KILL_CAM then -- (it brings them back itself: ReplayService)
			player.CharacterAdded:Connect(function(body)
				local humanoid = body:WaitForChild("Humanoid", 10) :: Humanoid?
				if humanoid then
					humanoid.Died:Once(function()
						task.wait(RESPAWN)
						if player.Parent and player.Character == body then
							Spawner.spawn(player)
						end
					end)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		selves[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		for player, s in selves do
			if not s.body.Parent then
				selves[player] = nil
			end
		end
	end)
end

return SelfService
