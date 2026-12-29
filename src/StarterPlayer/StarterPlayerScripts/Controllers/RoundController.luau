-- Shows how much buy time is left until the TeamWalls drop, with FLAGS.TEAMS_ENABLED. RoundService
-- runs the rounds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))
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
	Audio.play("Suspense") -- only we hear it, from nowhere in particular
end

-- Whether what this player does can't be heard yet: they are on the other team, with the walls still up.
function RoundController.isMuted(_self, other: Player?): boolean
	local own = Players.LocalPlayer.Team
	return other ~= nil and own ~= nil and other.Team ~= own and workspace:GetServerTimeNow() < buyEnds
end

-- Whether the round is still in its buy phase: only the Dropcam can be put up until it ends (AbilityService).
function RoundController.isBuying(_self): boolean
	if Players.LocalPlayer:GetAttribute("InTutorial") then
		return false
	end
	return workspace:GetServerTimeNow() < buyEnds
end

-- Whether it is too early to throw anything. If so, the player is told why nothing happened.
function RoundController.refuseThrow(_self): boolean
	if Players.LocalPlayer:GetAttribute("InTutorial") or workspace:GetServerTimeNow() >= buyEnds then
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

-- The barriers hum while they are up (BarrierHum) and buzz as they go (BarrierEnd): each sound is a child of the
-- barrier part itself, so it is heard from wherever that part is. Their hexagons (the Textures on them) scroll upward,
-- and glow in the color of whose barrier it is: a soft red for the attackers', the same shade of blue for the defenders'. So does the border
-- around each barrier, which stays put.
local LIST_EVERY = 0.5 -- seconds between looks for them: the map streams in and out around us
local SCROLL = 1.6 -- studs a second the hexagons climb, unless the Texture has its own Scroll attribute
local COLORS = { Attacker = Color3.fromRGB(255, 115, 115), Defender = Color3.fromRGB(115, 195, 255) } -- by the folder it is in
local SOFTER = 0.45 -- times the glow: colors this light turn white at full strength
-- The pictures, and which of them gives off light (EmissiveMaskContent), are saved on the Textures in the place: a running
-- game can't set that. art/barriers/install.luau puts them on; run it again after adding a map.
local GLOW = 4 -- how strongly they glow, unless the Texture has its own Glow attribute
local PANE = 0.45 -- how bright the pane inside is next to them
local walls: { BasePart } = {}
local pictures: { [Texture]: number } = {} -- and how fast each climbs
local listAt = 0
local hums: { [BasePart]: AudioPlayer } = {}
local humming = false

local function paint(item: Instance)
	local side = if item:FindFirstAncestor("Attacker") then "Attacker" elseif item:FindFirstAncestor("Defender") then "Defender" else nil
	if not side then
		return
	end
	local color = COLORS[side]
	if item:IsA("Texture") then
		item.Color3 = color
		item.EmissiveTint = color
		item.EmissiveStrength = ((item:GetAttribute("Glow") or GLOW) :: number) * SOFTER
	elseif item:IsA("BasePart") then
		item.Color = Color3.new(color.R * PANE, color.G * PANE, color.B * PANE)
	end
end

local function listWalls()
	if os.clock() < listAt then
		return
	end
	listAt = os.clock() + LIST_EVERY
	walls, pictures = {}, {}
	local map = CurrentMap.get()
	local folder = map and map:FindFirstChild("TeamWalls")
	for _, item in if folder then folder:GetDescendants() else {} do
		paint(item)
		if item:IsA("Texture") then
			pictures[item] = (item:GetAttribute("Scroll") or SCROLL) :: number
		elseif item:IsA("BasePart") and not (item.Parent :: Instance):IsA("BasePart") then -- (not the pane inside one)
			table.insert(walls, item)
		end
	end
end

local function startHums()
	for wall, sound in hums do
		if not sound.Parent or not wall:IsDescendantOf(workspace) then
			hums[wall] = nil -- streamed out
		end
	end
	for _, wall in walls do
		if not hums[wall] then
			hums[wall] = Audio.play("BarrierHum", wall, { Loop = true }) :: any
		end
	end
end

local function stopHums()
	for _, sound in hums do
		sound:Destroy()
	end
	table.clear(hums)
	for _, wall in walls do
		Audio.play("BarrierEnd", wall)
	end
end

local function updateBarrierSound(now: number)
	listWalls()
	local up = (now < buyEnds or FLAGS.MODE == "tutorial") and #walls > 0 -- (the tutorial's stay up: TutorialService)
	if up then
		humming = true
		startHums()
		for picture, speed in pictures do
			picture.OffsetStudsV = -(now * speed) % picture.StudsPerTileV
		end
	elseif humming then
		humming = false
		stopHums()
	end
end

local function update()
	local now = workspace:GetServerTimeNow()
	updateBarrierSound(now)
	-- (CanBuy: quickplay's, until we leave our spawn)
	local canBuy = (now < buyEnds or Players.LocalPlayer:GetAttribute("CanBuy") == true) and Players.LocalPlayer:GetAttribute("Alive") ~= false
	if not canBuy or Players.LocalPlayer:GetAttribute("InTutorial") then
		BuyTimer.set(nil)
	elseif now < buyEnds and os.clock() < refusedUntil then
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
		if FLAGS.MODE == "tutorial" then
			RunService.PreRender:Connect(function()
				updateBarrierSound(workspace:GetServerTimeNow())
			end)
		end
		return
	end
	self.networker:fire("ready")
	RunService.PreRender:Connect(update)
end

return RoundController
