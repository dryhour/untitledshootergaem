-- Rooms, halls, streets and walls shape what is heard: Roblox's acoustic simulation muffles a sound behind a wall, bends
-- it round corners and echoes it off what is near. This says which sounds it is for, and what in the world counts.
-- What it takes in is every part with AudioCanCollide, which is all of them unless told otherwise. Only the solid map
-- should: not bodies and guns (the camera is inside one), nor effects, debris and barriers.
local SoundService = game:GetService("SoundService")

local Acoustics = {}

local BARRIERS = "TeamWalls" -- a map's folder of them: walls of light, which come and go
-- The folders of a map that are its real shape (CurrentMap). Much of that is invisible, under meshes that are only for
-- show; anywhere else, something invisible is not a wall.
local SHAPE = { "Floor", "Walls", "Cover", "Ramps" }

function Acoustics.emitter(emitter: AudioEmitter, on: boolean)
	emitter.AcousticSimulationEnabled = on
end

function Acoustics.listener(listener: AudioListener)
	listener.AcousticSimulationEnabled = true
end

local function isSolid(part: BasePart): boolean
	if not part.Anchored or not part.CanCollide then
		return false
	end
	for _, folder in SHAPE do
		if part:FindFirstAncestor(folder) then
			return true
		end
	end
	if part.Transparency >= 0.95 then
		return false
	end
	local model = part:FindFirstAncestorWhichIsA("Model")
	while model and model ~= workspace do
		if model:FindFirstChildOfClass("Humanoid") then
			return false
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return part:FindFirstAncestor(BARRIERS) == nil
end

local function look(item: Instance)
	if item:IsA("BasePart") and item.AudioCanCollide and not isSolid(item) then
		item.AudioCanCollide = false
	end
end

-- Client: turns it on. `CoverController` sees to cover that is broken and mended.
function Acoustics.start()
	SoundService.AcousticSimulationEnabled = true
	workspace.DescendantAdded:Connect(look)
	for _, item in workspace:GetDescendants() do
		look(item)
	end
end

return Acoustics
