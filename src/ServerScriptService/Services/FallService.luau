-- Falling from high up hurts. Movement runs on each player's own computer, so this watches where every body (players'
-- and bots') really goes: while it is off the ground it remembers the highest point, and when it lands, a drop of
-- more than MovementConfig.FallSafe studs takes MovementConfig.FallDamage health for each stud beyond that.
-- A body moved further in one step than it could move by itself (a spawn, a teleport) starts over from where it is,
-- and so does one inside a Voltage Rift, or pulled by a Grapple until a moment after it (NoFallUntil), or flying, until
-- it next stands on something (FlyService).
-- On a map in the sea (its attribute SeaLevel, a height) whoever falls below that drowns at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bots = require(Shared.Bots)
local Config = require(Shared.MovementConfig)
local CurrentMap = require(Shared.CurrentMap)
local byInstance = require(Shared.Utils.byInstance)

local DamageService = require(script.Parent.DamageService)

local FEET_MARGIN = 1.5 -- studs below the feet that still count as standing
local FOOTPRINT = Vector3.new(1.6, 0.4, 1.6) -- what is swept down to find the floor, so an edge still counts
local JUMPED_TOO_FAR = 30 -- studs in one step: moved there, not fallen

type Track = { peak: number, grounded: boolean, last: Vector3 }

local FallService = {}

local tracks: { [Model]: Track } = byInstance()
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local function onGround(root: BasePart, humanoid: Humanoid): boolean
	local reach = humanoid.HipHeight + root.Size.Y / 2 + FEET_MARGIN
	return workspace:Blockcast(root.CFrame, FOOTPRINT, Vector3.new(0, -reach, 0), params) ~= nil
end

local function landed(humanoid: Humanoid, drop: number)
	local beyond = drop - Config.FallSafe
	if beyond > 0 then
		DamageService:damage(humanoid, math.round(beyond * Config.FallDamage), nil, { weapon = "FALL", source = "FALL" })
	end
end

local function step()
	local characters = Bots.allCharacters()
	params.FilterDescendantsInstances = characters
	local map = CurrentMap.get()
	local sea = map and map:GetAttribute("SeaLevel")
	for _, character in characters do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 then
			tracks[character] = nil
			continue
		end
		local at = root.Position
		if type(sea) == "number" and at.Y < sea and not character:GetAttribute("Phased") then
			DamageService:note(character, humanoid.Health, nil, { weapon = "FALL", source = "FALL" })
			humanoid.Health = 0
			continue
		end
		local track = tracks[character]
		local spared = workspace:GetServerTimeNow() < ((root:GetAttribute("NoFallUntil") or 0) :: number)
		if root:GetAttribute("Flying") then
			spared = true
		elseif root:GetAttribute("SoftLanding") then
			spared = true
			if onGround(root, humanoid) then
				root:SetAttribute("SoftLanding", nil)
			end
		end
		if not track or spared or (at - track.last).Magnitude > JUMPED_TOO_FAR or character:GetAttribute("Phased") then
			tracks[character] = { peak = at.Y, grounded = true, last = at }
			continue
		end
		track.last = at
		local grounded = onGround(root, humanoid)
		if grounded then
			if not track.grounded then
				landed(humanoid, track.peak - at.Y)
			end
			track.peak = at.Y
		else
			track.peak = math.max(track.peak, at.Y)
		end
		track.grounded = grounded
	end
end

function FallService.init(_self)
	RunService.Heartbeat:Connect(step)
end

return FallService
