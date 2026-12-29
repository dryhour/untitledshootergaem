-- Checks how accurate players say their shots are. The server watches how everyone moves, jumps and aims, works out
-- the spread that gives (GunSpread) and compares. The random part isn't up to the client either: it comes from a seed
-- the server gave them and the number of the shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared.Held)
local CharacterCollider = require(Shared.CharacterCollider)
local CharacterPose = require(Shared.CharacterPose)
local FLAGS = require(Shared.FLAGS)
local GunSpread = require(Shared.GunSpread)
local GunStats = require(Shared.GunStats)
local Movement = require(Shared.MovementConfig)

local CheatFlags = require(script.Parent.CheatFlags)

local LOOK_BACK = 0.25 -- seconds: they get the best spread they could have had lately, so lag is never held against them
local LOOK_AHEAD = 0.2 -- seconds, and their ping: a shot can get here before the body that has stopped does
local KEEP = 1 -- seconds of samples
local SHARE, MARGIN = 0.85, 0.2 -- they may say this share of what we worked out, less this many degrees
local DISTRUST = 30 -- seconds after a false one in which others are corrected without waiting
local AIM_LEAD = 0.12 -- seconds they may be further into aiming than we have heard
local NEAR_FLOOR = 1.5 -- studs above the floor that still count as standing on it
local WASTED, WASTED_WITHIN = 15, 10 -- refused shots in this many seconds that lag doesn't explain
local CROUCH_SLIDE = 0.8 -- seconds after crouching in which they can still be going fast

type Sample = { at: number, aim: number, lead: number, speed: number, landed: number, crouched: boolean }
type Watch = {
	character: Model?,
	samples: { Sample },
	aim: number,
	offFloor: number, -- os.clock() when last in the air
	crouchedAt: number?,
	seed: number,
	said: number, -- the number the client gave its last shot
	rolls: number, -- the shots we have counted
	bloom: number, -- shots in this spray
	lastShot: number,
	distrust: number, -- until when
	wasted: { number }, -- when shots were refused
}
local watches: { [Player]: Watch } = {}

local SpreadCheck = {}

local function watchOf(player: Player): Watch
	local watch = watches[player]
	if not watch then
		local seed = math.random(1, 2 ^ 20)
		player:SetAttribute("SpreadSeed", seed)
		watch = {
			character = nil,
			samples = {},
			aim = 0,
			offFloor = -math.huge,
			crouchedAt = nil,
			seed = seed,
			said = 0,
			rolls = 0,
			bloom = 0,
			lastShot = -math.huge,
			distrust = 0,
			wasted = {},
		}
		watches[player] = watch
	end
	return watch
end

local function nearFloor(character: Model, humanoid: Humanoid, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = CharacterCollider.Group
	local width = Movement.ColliderRadius * 2
	local reach = root.Size.Y / 2 + humanoid.HipHeight + NEAR_FLOOR
	return workspace:Blockcast(CFrame.new(root.Position), Vector3.new(width, 0.2, width), Vector3.new(0, -reach, 0), params) ~= nil
end

local function look(dt: number)
	local now = os.clock()
	for player, watch in watches do
		local character = player.Character
		if character ~= watch.character then
			watch.character, watch.aim, watch.crouchedAt = character, 0, nil
			table.clear(watch.samples)
		end
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tool = character and Held.get(player)
		local cfg = tool and GunStats.of(tool)
		if not character or not humanoid or not root or not cfg then
			continue
		end
		local aiming = character:GetAttribute("Aiming") == true
		watch.aim = GunSpread.aiming(watch.aim, aiming, dt, cfg)
		if not nearFloor(character, humanoid, root) then
			watch.offFloor = now
		end
		local velocity = root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		-- crouching is only their word: it has to slow them down too, unless they are in the air
		local crouched = character:GetAttribute(CharacterPose.CrouchAttribute) == true
		watch.crouchedAt = if crouched then watch.crouchedAt or now else nil
		if crouched and speed > Movement.CrouchSpeed * 1.6 and now - watch.offFloor > 0.5 then
			crouched = now - (watch.crouchedAt or now) < CROUCH_SLIDE
		end
		table.insert(watch.samples, {
			at = now,
			aim = watch.aim,
			lead = if aiming then GunSpread.aiming(watch.aim, true, AIM_LEAD, cfg) else watch.aim,
			speed = speed,
			landed = now - watch.offFloor,
			crouched = crouched,
		})
		while watch.samples[1].at < now - KEEP do
			table.remove(watch.samples, 1)
		end
	end
end

-- The least spread they can have had between two times, or nil if we weren't watching.
local function least(watch: Watch, cfg: any, bloom: number, from: number, to: number): number?
	local best = nil
	for _, sample in watch.samples do
		if sample.at < from or sample.at > to then
			continue
		end
		for _, aim in { sample.aim, sample.lead } do
			local spread = GunSpread.amount(cfg, {
				aim = aim,
				speed = sample.speed,
				landed = sample.landed,
				bloom = bloom,
				crouched = sample.crouched,
			})
			best = math.min(best or math.huge, spread)
		end
	end
	return best
end

local function isFalse(said: number, worked: number?): boolean
	return worked ~= nil and said < worked * SHARE - MARGIN
end

-- Counts a shot, whether or not it may be fired. `shot` is the number the client gave it: they go up by one, so
-- nobody can skip to one that happens to go straight. Returns our own number for it, and what was wrong with theirs.
function SpreadCheck.count(player: Player, shot: any): (number, string?)
	local watch = watchOf(player)
	watch.rolls += 1
	local skipped = if shot ~= watch.said + 1 then `shot {tostring(shot)} after {watch.said}` else nil
	if type(shot) == "number" and shot == shot then
		watch.said = shot
	end
	return watch.rolls, skipped
end

-- A shot was counted but may not be fired (no gun, empty, too soon). Each uses up a number, so a script could send
-- them until the next one goes straight.
function SpreadCheck.wasted(player: Player)
	local now = os.clock()
	local list = watchOf(player).wasted
	table.insert(list, now)
	while list[1] < now - WASTED_WITHIN do
		table.remove(list, 1)
	end
	if #list >= WASTED then
		CheatFlags.raise(player, "skipped roll", `{#list} refused shots in {WASTED_WITHIN} s`)
		table.clear(list)
	end
end

-- Which way a shot really goes. `said` is the spread the client says it had.
function SpreadCheck.direction(player: Player, cfg: any, aim: Vector3, said: any, roll: number): Vector3
	local watch = watchOf(player)
	local now = os.clock()
	-- the bloom of a spray; a little quick to forget it, as shots can arrive closer together than they were fired
	if now - watch.lastShot > cfg.Recoil.ResetTime * 0.7 then
		watch.bloom = 0
	end
	local bloom = math.max(watch.bloom - 1, 0)
	watch.bloom += 1
	watch.lastShot = now

	local claimed = if type(said) == "number" and said == said then math.clamp(said, 0, 60) else 0
	local worked = least(watch, cfg, bloom, now - LOOK_BACK, now)
	if not worked or not isFalse(claimed, worked) then
		return GunSpread.direction(aim, claimed, watch.seed, roll)
	end

	-- It doesn't fit. Perhaps they have only just stopped and we don't know yet: see in a moment.
	local character = watch.character
	local ahead = LOOK_AHEAD + math.clamp(player:GetNetworkPing(), 0, 0.4)
	task.delay(ahead, function()
		if watches[player] ~= watch or watch.character ~= character then
			return
		end
		local after = least(watch, cfg, bloom, now - LOOK_BACK, now + ahead)
		if after and isFalse(claimed, after) then
			watch.distrust = os.clock() + DISTRUST
			CheatFlags.raise(player, "false spread", string.format("said %.2f, was %.2f", claimed, after))
		else
			CheatFlags.count(player, "spread cleared later")
		end
	end)
	if FLAGS.CORRECT_SPREAD and now < watch.distrust and not CheatFlags.isExempt(player) then
		CheatFlags.count(player, "corrected")
		return GunSpread.direction(aim, worked, watch.seed, roll)
	end
	return GunSpread.direction(aim, claimed, watch.seed, roll)
end

function SpreadCheck.start()
	Players.PlayerAdded:Connect(function(player)
		watchOf(player)
	end)
	for _, player in Players:GetPlayers() do
		watchOf(player)
	end
	RunService.Heartbeat:Connect(look)
end

function SpreadCheck.forget(player: Player)
	watches[player] = nil
end

return SpreadCheck
