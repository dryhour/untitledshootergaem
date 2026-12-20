-- Shows how much buy time is left until the TeamWalls drop, with FLAGS.TEAMS_ENABLED. RoundService
-- runs the rounds.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))
local SoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundConfig"))
local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local BuyTimer = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("BuyTimer"))

local buyEnds = 0 -- workspace:GetServerTimeNow(); the walls drop then too
local refusedUntil = 0 -- os.clock()

local RoundController = { networker = nil :: any, onEnded = nil :: (() -> ())? }

-- Called by RoundService when a round starts, and when we join.
function RoundController.buying(_self, ends: number)
	buyEnds = ends
end

-- Called by RoundService when a round starts, not when we join.
function RoundController.started(_self)
	local source = ReplicatedStorage.Assets.Sounds:FindFirstChild("Suspense") :: Sound?
	if not source then
		return
	end
	local sound = source:Clone()
	sound.SoundGroup = Volume.group()
	sound.Parent = SoundService
	SoundService:PlayLocalSound(sound) -- only we hear it, from nowhere in particular
	Debris:AddItem(sound, sound.TimeLength + 1)
end

-- Whether what this player does can't be heard yet: they are on the other team, with the walls still up.
function RoundController.isMuted(_self, other: Player?): boolean
	local own = Players.LocalPlayer.Team
	return other ~= nil and own ~= nil and other.Team ~= own and workspace:GetServerTimeNow() < buyEnds
end

-- Whether the round is still in its buy phase: only the Dropcam can be put up until it ends (AbilityService).
function RoundController.isBuying(_self): boolean
	return workspace:GetServerTimeNow() < buyEnds
end

-- Whether it is too early to throw anything. If so, the player is told why nothing happened.
function RoundController.refuseThrow(_self): boolean
	if workspace:GetServerTimeNow() >= buyEnds then
		return false
	end
	refusedUntil = os.clock() + 1.5
	return true
end

-- For SpectateController: we are watching this player now.
function RoundController.watch(self, other: Player)
	self.networker:fire("watch", other)
end

-- Called by RoundService when a round is over (also the last one of a half, or of the game). SpectateController
-- sets `onEnded` to stop looking down on the bomb.
function RoundController.ended(self)
	if self.onEnded then
		self.onEnded()
	end
end

-- For SpectateController: we are watching the planted bomb now.
function RoundController.watchBomb(self)
	self.networker:fire("watchBomb")
end

-- The barriers hum while they are up (TeslaLoop) and buzz as they go (TeslaEnd): each sound is a child of the
-- barrier part itself, so it is heard from wherever that part is.
local walls: { BasePart } = {}
local wallsOf: Instance? = nil -- the map `walls` was listed for
local hums: { Sound } = {}
local humming = false

local function listWalls()
	local map = CurrentMap.get()
	if map == wallsOf then
		return
	end
	wallsOf = map
	walls = {}
	local folder = map and map:FindFirstChild("TeamWalls")
	for _, part in if folder then folder:GetDescendants() else {} do
		if part:IsA("BasePart") then
			table.insert(walls, part)
		end
	end
end

local function newSound(name: string, config: any, parent: Instance): Sound?
	local source = ReplicatedStorage.Assets.Sounds:FindFirstChild(name) :: Sound?
	if not source then
		return nil
	end
	local sound = source:Clone()
	sound.SoundGroup = Volume.group()
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = config.Near
	sound.RollOffMaxDistance = config.Far
	sound.Volume *= config.Volume
	sound.Parent = parent
	return sound
end

local function startHums()
	for _, wall in walls do
		local sound = newSound("TeslaLoop", SoundConfig.TeslaLoop, wall)
		if sound then
			sound.Looped = true
			sound:Play()
			table.insert(hums, sound)
		end
	end
end

local function stopHums()
	for _, sound in hums do
		sound:Destroy()
	end
	table.clear(hums)
	for _, wall in walls do
		local sound = newSound("TeslaEnd", SoundConfig.TeslaEnd, wall)
		if sound then
			sound:Play()
			game:GetService("Debris"):AddItem(sound, 8)
		end
	end
end

local function updateBarrierSound(now: number)
	listWalls()
	local up = now < buyEnds and #walls > 0
	if up and not humming then
		humming = true
		startHums()
	elseif not up and humming then
		humming = false
		stopHums()
	end
end

local function update()
	local now = workspace:GetServerTimeNow()
	updateBarrierSound(now)
	if now >= buyEnds then
		BuyTimer.set(nil)
	elseif os.clock() < refusedUntil then
		BuyTimer.set("NO THROWABLES UNTIL BUY TIME ENDS")
	else
		BuyTimer.set("BUY TIME")
	end
end

function RoundController.init(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker = Networker.client.new("RoundService", self)
end

function RoundController.start(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker:fire("ready")
	RunService.PreRender:Connect(update)
end

return RoundController
