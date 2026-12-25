-- Global illumination from TPGI, the module in ReplicatedFirst (TPGI_FE). Only when
-- the GI (Experimental) setting is on (Shared/ComfortSettings): then light probes around the camera pick up the map's
-- light and spread it. Its quality (Shared/GlobalIllumSettings) sets how many probes there are and how often they update.
-- Its own autorun script is switched off, so nothing starts it but this.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local GlobalIllumSettings = require(Shared:WaitForChild("GlobalIllumSettings"))

local TPGIController = {}

-- per level: the probe grid (their count is the product of its sides) and the frames it takes to update them all
local LEVELS = {
	[1] = { resolution = Vector3.new(6, 3, 6), differed = 128 },
	[2] = { resolution = Vector3.new(9, 4, 9), differed = 96 },
	[3] = { resolution = Vector3.new(12, 6, 12), differed = 64 },
}

local Public = nil -- TPGI's public part, once it is started: only ever once
local Private = nil -- and its private part, for its config
local Probes = nil -- the probes' public part, made the first time it is turned on
local ProbeParts = nil -- their model, taken out of the workspace while it is off
local madeAt = nil -- the level they were made at: another level makes them again

-- on or off, and at which level. The probes are kept while off (only paused and taken out of the workspace).
local function turn(on: boolean, level: number)
	if not on and not Public then
		return -- never started: nothing to pause
	end
	if not Public then
		local TPGI = require(ReplicatedFirst:WaitForChild("TPGI_FE"))
		Public, Private = TPGI.Initialize(false)
	end
	local set = LEVELS[level]
	Private.Config.Probes.Resolution = set.resolution
	Private.Config.Update.DifferedFrames = set.differed
	if Probes and madeAt ~= level then
		Probes.AutomaticUpdate = false
		ProbeParts:Destroy()
		Probes, ProbeParts = nil, nil
	end
	if on then
		if not Probes then
			local probePublic, probePrivate = Public.SpawnProbes()
			Probes = probePublic
			ProbeParts = probePrivate.Probes
			madeAt = level
		end
		ProbeParts.Parent = workspace:WaitForChild("Camera")
		Probes.AutomaticUpdate = true
	elseif Probes then
		Probes.AutomaticUpdate = false
		ProbeParts.Parent = nil
	end
end

function TPGIController.start(_self)
	local on = false
	local level = nil
	while true do
		local wantOn = ComfortSettings.globalillum == true
		local wantLevel = math.clamp(math.round(GlobalIllumSettings.quality), 1, 3)
		if wantOn ~= on or wantLevel ~= level then
			on, level = wantOn, wantLevel
			local ok, err = pcall(turn, on, level)
			if not ok then
				warn("GI (Experimental): " .. tostring(err))
			end
		end
		task.wait(0.5)
	end
end

return TPGIController
