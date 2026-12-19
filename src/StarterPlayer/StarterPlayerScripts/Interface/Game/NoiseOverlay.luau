-- Film grain over a camera view (the Dropcam feed and the drone): a full-screen image that flips between the
-- frames of Shared/Utils/Noise a few times a second. It only moves while the ScreenGui it is in is switched on.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local Noise = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Noise"))

local FPS = 14 -- frames a second; grain that changes slower than the picture looks like dirt
local DEFAULT_TRANSPARENCY = 0.86

local NoiseOverlay = {}

local labels: { ImageLabel } = {}
local rng = Random.new()
local last = 0
local clock = 0
local connection: RBXScriptConnection? = nil

local hiss: Sound? = nil -- Assets.Sounds.VHSNoise, looping while any grain is on screen

local function setHiss(on: boolean)
	if on and not hiss then
		local sounds = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Sounds")
		local source = sounds and sounds:FindFirstChild("VHSNoise")
		if not source or not source:IsA("Sound") then
			return
		end
		local sound = source:Clone()
		sound.Looped = true
		sound.SoundGroup = Volume.group()
		sound.Parent = SoundService
		sound:Play()
		hiss = sound
	elseif not on and hiss then
		hiss:Destroy()
		hiss = nil
	end
end

local function step(dt: number)
	local any = false
	for _, label in labels do
		local gui = label:FindFirstAncestorWhichIsA("ScreenGui")
		if gui and gui.Enabled and label.Visible then
			any = true
			break
		end
	end
	setHiss(any)
	clock += dt
	if clock < 1 / FPS then
		return
	end
	clock = 0
	-- a different frame each time, never the same twice running
	local frame = rng:NextInteger(1, #Noise - 1)
	if frame >= last then
		frame += 1
	end
	last = frame
	for i = #labels, 1, -1 do
		local label = labels[i]
		local gui = label:FindFirstAncestorWhichIsA("ScreenGui")
		if not gui then
			table.remove(labels, i) -- it was destroyed
		elseif gui.Enabled then
			label.Image = Noise[frame]
			label.Rotation = rng:NextInteger(0, 3) * 90 -- turned too, so it never settles into a pattern
		end
	end
end

-- Puts grain over everything already in `parent` (a ScreenGui, usually), under whatever is added after.
function NoiseOverlay.add(parent: Instance, transparency: number?): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = "Noise"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1.5, 1.5) -- bigger than the screen, so the turning never shows a corner
	label.BackgroundTransparency = 1
	label.Image = Noise[1]
	label.ScaleType = Enum.ScaleType.Stretch
	label.ImageTransparency = transparency or DEFAULT_TRANSPARENCY
	label.Active = false
	label.Interactable = false
	label.ZIndex = 0
	label.Parent = parent
	table.insert(labels, label)
	if not connection then
		task.spawn(ContentProvider.PreloadAsync, ContentProvider, Noise)
		connection = RunService.RenderStepped:Connect(step)
	end
	return label
end

return NoiseOverlay
