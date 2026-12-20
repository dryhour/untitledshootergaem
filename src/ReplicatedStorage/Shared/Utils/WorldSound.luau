-- Client: plays one of Assets.Sounds at a place in the world.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))

local ReplayLog = require(ReplicatedStorage.Shared:WaitForChild("ReplayLog"))

local rng = Random.new()

local WorldSound = {}

-- Its pitch is off by up to `vary` either way. Full volume up to `near` studs, silent past `far`; `volume`
-- (default 1) multiplies how loud it is.
function WorldSound.play(name: string, position: Vector3, vary: number, near: number, far: number, volume: number?)
	-- a name can go into folders of Assets.Sounds: "Cover/WoodHit"
	local source: Instance? = ReplicatedStorage.Assets.Sounds
	for _, part in string.split(name, "/") do
		source = source and source:FindFirstChild(part)
	end
	if not source or not source:IsA("Sound") then
		return
	end
	local at = Instance.new("Attachment")
	at.Position = position
	at.Parent = workspace.Terrain
	local sound = source:Clone()
	sound.SoundGroup = Volume.group()
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = near
	sound.RollOffMaxDistance = far
	sound.Volume *= volume or 1
	sound.PlaybackSpeed *= 1 + rng:NextNumber(-vary, vary)
	sound.Parent = at
	sound:Play()
	ReplayLog.sound(sound, position)
	Debris:AddItem(at, 8)
end

return WorldSound
