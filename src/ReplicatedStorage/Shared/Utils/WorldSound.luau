-- Client: plays one of Assets.Sounds at a place in the world.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))

local rng = Random.new()

local WorldSound = {}

-- Its pitch is off by up to `vary` either way. Full volume up to `near` studs, silent past `far`.
function WorldSound.play(name: string, position: Vector3, vary: number, near: number, far: number)
	local source = ReplicatedStorage.Assets.Sounds:FindFirstChild(name) :: Sound?
	if not source then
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
	sound.PlaybackSpeed *= 1 + rng:NextNumber(-vary, vary)
	sound.Parent = at
	sound:Play()
	Debris:AddItem(at, 8)
end

return WorldSound
