-- How the defuse kit (the Defuser in Assets.Models.Gadgets) is held and typed on: in the left hand, the right index finger
-- going from key to key. The same for our own hands (BombController) and for how other people see it (CharacterPose
-- poses them, DefuserController draws it). A hand's place is that of its grip, on the kit.
local HandPose = require(script.Parent:WaitForChild("HandPose"))

local DefusePose = {}

local TAPS = 3.1 -- a second
local LIFT = 0.1 -- studs the fingertip comes up between two keys
local WRIST, THUMB = Vector3.new(0.4, 0.62, 0.65), Vector3.new(-1, 0.15, 0) -- the ways the typing hand's point
local FINGERTIP = Vector3.new(-0.26, -0.367, -0.141) -- of its index finger, from the hand's grip, with HandPose's Point,
local TIP_SCALE = 1.15 -- on arms drawn this big (ViewmodelController's ITEM_ARMS)
local BAR = 0.62 -- studs long, how far along it is
local BAR_AT = Vector3.new(0, 0.058, -0.07) -- in the slot on its screen
local BLUE, WHITE = Color3.fromRGB(90, 160, 255), Color3.new(1, 1, 1)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- (as ViewmodelController.gripPose)
local function grip(position: Vector3, wrist: Vector3, thumb: Vector3): CFrame
	local up = wrist.Unit
	local back = -(thumb - up * thumb:Dot(up)).Unit
	return CFrame.fromMatrix(position, up:Cross(back), up, back)
end

-- the left hand on its side, measured on the model: the fingers flat under it and the thumb over its frame, off the keys
DefusePose.Left = grip(Vector3.new(-0.42, -0.06, 0.08), Vector3.new(-0.75, -0.1, 0.65), Vector3.new(-0.3, 0.6, -0.7))
	* HandPose.place({ -0.009, 0.137, -0.084, -23.9, 11.5, -54.8 })
DefusePose.LeftFingers = HandPose.pose({ 3, 27, 23, -4 }, { 33, 11, 10, -3 }, { 42, 2, 9, 1 }, { 37, 8, 10, -1 }, { 14, -8, 3, 7 })
DefusePose.RightFingers = HandPose.Poses.Point

-- Where the kit's keys are on it: the middle of each one's top. 0 to 7, in two rows.
local function keyAt(index: number): Vector3
	return Vector3.new(-0.27 + (index % 4) * 0.18, 0.083, 0.08 + (index // 4) * 0.13)
end

-- The right hand `time` seconds into typing, for hands `scale` times the usual size, and how many keys it has pressed.
function DefusePose.typing(time: number, scale: number): (CFrame, number)
	local beat = time * TAPS
	local key, along = math.floor(beat), beat % 1
	-- over to the next key (all eight in turn), and down on it
	local spot = keyAt((key - 1) * 5 % 8):Lerp(keyAt(key * 5 % 8), smooth(along / 0.35))
	local push = math.sin(math.pi * math.clamp((along - 0.3) / 0.4, 0, 1))
	spot += Vector3.new(0, LIFT * (1 - push), 0)
	local hand = grip(Vector3.zero, WRIST, THUMB)
	return hand + (spot - hand * (FINGERTIP * scale / TIP_SCALE)), if along > 0.5 then key + 1 else key
end

-- The bar on its screen, for a kit at the origin.
function DefusePose.newBar(): BasePart
	local bar = Instance.new("Part")
	bar.Name = "Bar"
	bar.Size = Vector3.new(BAR, 0.02, 0.05)
	bar.CFrame = CFrame.new(BAR_AT)
	bar.Color = BLUE
	bar.Material = Enum.Material.Neon
	return bar
end

-- Shows `progress` (0 to 1) on it. Returns where it goes on the kit.
function DefusePose.fill(bar: BasePart, progress: number, time: number): CFrame
	local long = math.max(BAR * progress, 0.02)
	bar.Size = Vector3.new(long, bar.Size.Y, bar.Size.Z)
	bar.Color = if math.floor(time * 6) % 2 == 0 or progress < 0.85 then BLUE else WHITE
	return CFrame.new(BAR_AT + Vector3.new((long - BAR) / 2, 0, 0))
end

return DefusePose
