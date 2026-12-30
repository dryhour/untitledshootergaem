-- The leaderstats (kills, deaths, assists and ping), with FLAGS.HEAL_ON_KILL full health for the killer, and with FLAGS.KILL_CAM (1v1s) the kill cam: the last moments of everyone's movement are
-- remembered, and when someone is killed they are sent the killer's side of it to replay (KillCamController).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local CharacterPose = require(ReplicatedStorage:WaitForChild("Shared").CharacterPose)
local RackPose = require(ReplicatedStorage.Shared.RackPose)
local Held = require(ReplicatedStorage.Shared.Held)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Roster = require(script.Parent.Parent.Modules.Roster)
local BotMover = require(script.Parent.Parent.Modules.BotMover)
local Spawner = require(script.Parent.Parent.Modules.Spawner)
local DamageService = require(script.Parent.DamageService)
local KillFeedService = require(script.Parent.KillFeedService)
local GunService = require(script.Parent.GunService)

local STEP = 0.05 -- seconds between the frames that are kept
local KEEP = 4 -- seconds of them
local REPLAY = 3.5 -- seconds the killed player is shown
local PLAY_TIME = REPLAY + 3 + 2 -- most that we wait for a kill cam (the replay, KillCamController's FALL_TIME and HOLD, and some slack) before respawning
local RESPAWN = 5 -- seconds from dying to the next life, with no kill cam

local STATS = { "Kills", "Deaths", "Assists", "Ping" } -- in the order the player list shows them
local ASSIST_DAMAGE = 25 -- least you must have hurt someone, in the life they were killed in, for an assist
local PING_TIME = 2 -- seconds between looks at everyone's ping

local ReplayService = {}

-- [player] = frames, oldest first: { time, x, y, z, yaw, pitch, gun (an id, 0 for none), aiming (1/0), reloading (1/0), empty (1/0), how far crouched down (studs), in the air (1/0), how far through being drawn the gun is (0 to 1) }
local VALUES = 13 -- in each
local tracks: { [any]: { { number } } } = {}
-- [player] = the hitmarkers they got lately: { time, head (1 or 0), killed (1 or 0) }
local marks: { [any]: { { number } } } = {}
-- [player] = the shots they fired lately: { time, gun id }
local shots: { [any]: { { number } } } = {}
-- [player] = { [gun id] = a copy of it }, made while it is in their hand: the gun itself may be gone by the time they
-- kill someone (dropped, swapped, thrown). ids come from `ids`
type Kept = { tool: Instance, body: Instance?, copy: Instance }
local owned: { [any]: { [number]: Kept } } = {}
local ids: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local nextId = 0
local replaying: { [any]: boolean } = {} -- sent a kill cam that is not over yet
local acc = 0

local function idOf(player: any, tool: Instance): number
	local id = ids[tool]
	if not id then
		nextId += 1
		id = nextId
		ids[tool] = id
	end
	local mine = owned[player]
	if not mine then
		mine = {}
		owned[player] = mine
	end
	local kept = mine[id]
	local body = tool:FindFirstChild("gun") -- another one after its attachments have changed
	if not kept or (body and kept.body ~= body) then
		local copy = tool:Clone()
		-- only to be looked at, so nothing may take it for the real thing
		for _, tag in copy:GetTags() do
			copy:RemoveTag(tag)
		end
		copy:SetAttribute("Knife", tool:HasTag("Knife") or nil)
		copy.Name = tostring(id)
		mine[id] = { tool = tool, body = body, copy = copy }
		-- what they haven't held lately is not needed any more
		local lately = { [id] = true }
		for _, frame in (tracks[player] or {}) :: { { number } } do
			lately[frame[7]] = true
		end
		for old, entry in mine do
			if not lately[old] then
				entry.copy:Destroy()
				mine[old] = nil
			end
		end
	end
	return id
end

-- bots are moved by BotMover, which keeps their humanoid from ever seeing the floor
local function inAir(character: Model, humanoid: Humanoid): boolean
	if Roster.fromCharacter(character) and Roster.isBot(Roster.fromCharacter(character) :: any) then
		return not BotMover.grounded(character)
	end
	return humanoid.FloorMaterial == Enum.Material.Air
end

local function heldTool(character: Model): Instance?
	local who = Roster.fromCharacter(character)
	local tool = who and Held.get(who)
	-- (a gun needs its body, to be shown)
	return if tool and (tool:FindFirstChild("gun") or tool:FindFirstChild("Handle")) then tool else nil
end

-- How far crouching has lowered them. Only whoever moves a body knows it exactly, which may be their own client.
local function dropOf(player: any, character: Model, root: BasePart): number
	local known = root:GetAttribute("Drop")
	if type(known) == "number" then
		return known
	end
	-- (bots only come down over the bomb: BotMover)
	local crouched = if Roster.isBot(player)
		then character:GetAttribute(CharacterPose.BombCrouchAttribute) ~= nil
		else character:GetAttribute(CharacterPose.CrouchAttribute) == true
	return if crouched then MovementConfig.CrouchDrop else 0
end

local function record()
	local now = os.clock()
	for _, player in Roster.all() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local frames = tracks[player]
			if not frames then
				frames = {}
				tracks[player] = frames
			end
			local look = root.CFrame.LookVector
			local pitch = (character :: Model):GetAttribute(CharacterPose.Attribute) or 0
			local tool = heldTool(character :: Model)
			table.insert(frames, {
				now,
				root.Position.X,
				root.Position.Y,
				root.Position.Z,
				math.atan2(-look.X, -look.Z),
				pitch,
				if tool then idOf(player, tool) else 0,
				if (character :: Model):GetAttribute("Aiming") == true then 1 else 0,
				if tool and tool:GetAttribute("Reloading") == true then 1 else 0,
				if tool and tool:GetAttribute("Ammo") == 0 then 1 else 0,
				dropOf(player, character :: Model, root),
				if inAir(character :: Model, humanoid) then 1 else 0,
				RackPose.progress(tool) or 1, -- how far through being drawn the gun is
			})
			while #frames > 0 and now - frames[1][1] > KEEP do
				table.remove(frames, 1)
			end
		end
	end
end

-- The frames of the last REPLAY seconds, with their times counted back from now (0 is now).
local function recent(player: any, now: number): { { number } }
	local out = {}
	local frames: { { number } } = tracks[player] or {}
	for _, frame in frames do
		if now - frame[1] <= REPLAY then
			local copy = table.clone(frame)
			copy[1] = frame[1] - now
			table.insert(out, copy)
		end
	end
	return out
end

-- The same for someone who is only to be seen in the replay, packed small (KillCamController.unpackFrames): every other
-- frame.
local function pack(frames: { { number } }): buffer
	local kept = {}
	for index = #frames, 1, -2 do
		table.insert(kept, 1, frames[index])
	end
	local packed = buffer.create(#kept * VALUES * 4)
	for index, frame in kept do
		for place = 1, VALUES do
			buffer.writef32(packed, ((index - 1) * VALUES + place - 1) * 4, frame[place])
		end
	end
	return packed
end

-- Everyone else who was alive in the last REPLAY seconds: their names and frames, which go in `seen` too.
local function recentOthers(killer: any, victim: any, now: number, seen: { [any]: { { number } } }): { { name: string, frames: buffer } }
	local out = {}
	for _, other in Roster.all() do
		if other ~= killer and other ~= victim then
			local frames = recent(other, now)
			if #frames > 0 then
				seen[other] = frames
				table.insert(out, { name = other.Name, frames = pack(frames) })
			end
		end
	end
	return out
end

-- The shooter's hitmarkers of the last REPLAY seconds, with times counted back from now.
local function recentMarks(player: any, now: number): { { number } }
	local out = {}
	local list: { { number } } = marks[player] or {}
	for _, mark in list do
		if now - mark[1] <= REPLAY then
			table.insert(out, { mark[1] - now, mark[2], mark[3] })
		end
	end
	return out
end

-- The shots they fired in the last REPLAY seconds, with times counted back from now.
local function recentShots(player: any, now: number): { { number } }
	local out = {}
	local list: { { number } } = shots[player] or {}
	for _, shot in list do
		if now - shot[1] <= REPLAY then
			table.insert(out, { shot[1] - now, shot[2], shot[3] })
		end
	end
	return out
end

local shared = 0
-- Copies of what everyone in `seen` held in the frames there (named by id), in a folder the clients can see. Returns
-- its name, which no other kill cam's has.
local function shareGuns(seen: { [any]: { { number } } }): string
	shared += 1
	local folder = Instance.new("Folder")
	folder.Name = `KillCamGuns{shared}`
	for player, frames in seen do
		local mine = owned[player] or {}
		local done: { [number]: boolean } = {}
		for _, frame in frames do
			local id = frame[7]
			if id and id > 0 and not done[id] and mine[id] then
				done[id] = true
				mine[id].copy:Clone().Parent = folder
			end
		end
	end
	folder.Parent = ReplicatedStorage
	Debris:AddItem(folder, 15)
	return folder.Name
end

local function added(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in STATS do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
end

-- Counted as attributes too, which bots have as well (the Tab leaderboard reads those: Interface/Game/Leaderboard).
local function count(who: any, name: string)
	if not who or not who.Parent then
		return
	end
	who:SetAttribute(name, ((who:GetAttribute(name) or 0) :: number) + 1)
	local stats = who:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	if value and value:IsA("IntValue") then
		value.Value += 1
	end
end

-- Keeps everyone's Ping up to date, in milliseconds there and back.
local function watchPing()
	while true do
		for _, player in Players:GetPlayers() do
			local stats = player:FindFirstChild("leaderstats")
			local ping = stats and stats:FindFirstChild("Ping")
			if ping and ping:IsA("IntValue") then
				ping.Value = math.round(player:GetNetworkPing() * 1000)
			end
		end
		task.wait(PING_TIME)
	end
end

-- The dummies' model, put where clients can get it (ServerStorage.Dummies is the server's): the kill cam draws it.
local function shareDummy()
	local dummies = ServerStorage:FindFirstChild("Dummies")
	local source = dummies and dummies:FindFirstChildWhichIsA("Model")
	if not source then
		warn("ReplayService: no dummy in ServerStorage.Dummies for the kill cam")
		return
	end
	local copy = source:Clone()
	copy.Name = "KillCamDummy"
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("Tool") then
			item:Destroy()
		end
	end
	copy:RemoveTag("Dummy")
	copy:PivotTo(CFrame.new(0, -5000, 0))
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
		end
	end
	copy.Parent = ReplicatedStorage
end

-- Called by the client when its kill cam is over (or skipped): the next life can start.
function ReplayService.done(_self, player: Player)
	replaying[player] = nil
end

-- With the kill cam nobody comes back before it is over: Players.RespawnTime is long, and this is the respawn.
local function respawnAfter(player: Player, character: Model)
	task.delay(0.25, function()
		local limit = os.clock() + (if replaying[player] then PLAY_TIME else RESPAWN)
		if replaying[player] then
			while replaying[player] and os.clock() < limit and player.Parent do
				task.wait(0.1)
			end
		else
			task.wait(limit - os.clock())
		end
		replaying[player] = nil
		if player.Parent and (player.Character == character or player.Character == nil) then
			pcall(Spawner.spawn, player)
		end
	end)
end

local function watchDeaths(player: Player)
	local function track(character: Model)
		local gone = false
		local function over()
			if not gone then
				gone = true
				respawnAfter(player, character)
			end
		end
		-- falling out of the map can take the body away without it ever dying
		character.AncestryChanged:Connect(function()
			if not character.Parent then
				over()
			end
		end)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Once(over)
		end
	end
	player.CharacterAdded:Connect(track)
	if player.Character then
		task.spawn(track, player.Character)
	end
end

function ReplayService.init(self)
	if FLAGS.KILL_CAM then
		shareDummy()
		Players.RespawnTime = 60 -- see respawnAfter
	end
	self.networker = Networker.server.new("ReplayService", self, { self.done })
	task.spawn(watchPing)
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	if FLAGS.KILL_CAM then
		Players.PlayerAdded:Connect(watchDeaths)
		for _, player in Players:GetPlayers() do
			watchDeaths(player)
		end
		GunService.onFire = function(player: any, tool: Instance, heavy: boolean?)
			local list = shots[player]
			if not list then
				list = {}
				shots[player] = list
			end
			table.insert(list, { os.clock(), idOf(player, tool), if heavy then 1 else 0 }) -- (a knife's heavy attack)
			while #list > 0 and os.clock() - list[1][1] > KEEP do
				table.remove(list, 1)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, entry in (owned[player] or {}) :: { [number]: Kept } do
			entry.copy:Destroy()
		end
		tracks[player] = nil
		marks[player] = nil
		shots[player] = nil
		owned[player] = nil
		replaying[player] = nil
	end)
	if FLAGS.KILL_CAM then
		GunService.onHit = function(player: any, head: boolean, killed: boolean)
			local list = marks[player]
			if not list then
				list = {}
				marks[player] = list
			end
			table.insert(list, { os.clock(), if head then 1 else 0, if killed then 1 else 0 })
			while #list > 0 and os.clock() - list[1][1] > KEEP do
				table.remove(list, 1)
			end
		end
	end
	if FLAGS.KILL_CAM then
		RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc >= STEP then
				acc = 0
				record()
			end
		end)
	end
	KillFeedService:onKilled(function(victim: any, killer: any, body: Model)
		count(victim, "Deaths")
		if not killer or killer == victim then
			return
		end
		count(killer, "Kills")
		for _, helper in DamageService:hurtBy(body, ASSIST_DAMAGE) do
			if helper ~= killer and helper ~= victim then
				count(helper, "Assists")
			end
		end
		if FLAGS.HEAL_ON_KILL then
			local humanoid = killer.Character and killer.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				humanoid.Health = humanoid.MaxHealth
			end
		end
		if FLAGS.KILL_CAM and victim and not Roster.isBot(victim) then
			-- a moment later, so the shot that killed is in the hitmarkers (GunService notes them after the damage)
			local name = killer.DisplayName
			local account = killer.Name
			replaying[victim] = true
			task.delay(0.1, function()
				local later = os.clock()
				if victim.Parent then
					local theirs = recent(killer, later)
					local ours = recent(victim, later)
					local seen: { [any]: { { number } } } = { [killer] = theirs, [victim] = ours }
					local others = recentOthers(killer, victim, later, seen)
					self.networker:fire(victim, "play", name, theirs, ours, recentMarks(killer, later), recentShots(killer, later), shareGuns(seen), account, others)
				end
			end)
		end
	end)
end

return ReplayService
