-- A picture of a gun as it comes, from the side: the game's own model (Assets.Models.Guns).
--   GunPicture.new(spec) -> { frame, set(the model's name) }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)

local GunPicture = {}

local FIELD = 15 -- degrees the camera sees: little, so that the gun looks flat to the side
local ROOM = 1.08 -- how much more than the gun fits in the picture
local STEEL, PALER = Color3.fromRGB(158, 161, 166), 0.38 -- a picture like this doesn't have their surfaces, so their colors
-- are too strong and too dark in it: how far they go to this grey
local TURN = CFrame.Angles(math.rad(-8), math.rad(14), 0)

local function find(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = assets and assets:FindFirstChild("Models")
	local guns = models and models:FindFirstChild("Guns")
	local gun = guns and guns:FindFirstChild(name, true)
	return if gun and gun:IsA("Model") then gun else nil
end

function GunPicture.new(spec: { [any]: any })
	local camera = New "Camera" { FieldOfView = FIELD }
	spec.Name = "Gun"
	spec.BackgroundTransparency = 1
	spec.Ambient = Color3.fromRGB(175, 175, 180)
	spec.LightColor = Color3.new(1, 1, 1)
	spec.LightDirection = Vector3.new(-0.4, -1, -0.8)
	spec.CurrentCamera = camera
	table.insert(spec, camera)
	local frame: ViewportFrame = New "ViewportFrame" (spec)
	local picture = { frame = frame }
	local model: Model? = nil
	local shown: string? = nil

	local function aim()
		local size = frame.AbsoluteSize
		if not model or size.X <= 0 or size.Y <= 0 then
			return
		end
		local middle, wide = model:GetBoundingBox()
		local half = math.max(wide.Y, wide.X * size.Y / size.X) / 2 * ROOM
		camera.CFrame = CFrame.new(middle.Position) * TURN * CFrame.new(0, 0, half / math.tan(math.rad(FIELD / 2)) + wide.Z / 2)
	end
	function picture.set(name: string?)
		if name == shown then
			return
		end
		shown = name
		if model then
			model:Destroy()
			model = nil
		end
		local gun = name and find(name)
		if gun then
			local copy = gun:Clone()
			for _, part in copy:GetDescendants() do
				if part:IsA("BasePart") then
					part.Color = part.Color:Lerp(STEEL, PALER)
				end
			end
			copy.Parent = frame
			model = copy
			aim()
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(aim)
	return picture
end

return GunPicture
