-- Field of view, the Valorant way: 103 degrees across on any 16:9 or wider window.
-- Roblox's FieldOfView is the vertical angle, so it is worked out from the window's shape.
local Players = game:GetService("Players")

local camera = workspace.CurrentCamera
local EYE_OFFSET = Vector3.new(0, 1.5, 0) -- from the middle of the root part
local EYE_FORWARD = 0.3 -- studs in front of that, the way we face
local FIRST_PERSON = 4 -- Roblox's camera is this close to the root part or nearer

local HORIZONTAL_FOV = 103
local DESIGN_ASPECT = 16 / 9

local CameraController = {}

local function tanHalf(degrees: number): number
	return math.tan(math.rad(degrees / 2))
end

-- The normal vertical field of view at 16:9 (about 70.5). Aim FOVs are tuned against this.
CameraController.BaseFov = math.deg(2 * math.atan(tanHalf(HORIZONTAL_FOV) / DESIGN_ASPECT))

-- Turns our own view for what is drawn, after everything else has placed it (GrappleWhipController): given it and the
-- root part, it returns what it should be.
CameraController.jolt = nil :: ((CFrame, BasePart) -> CFrame)?

local current = CameraController.BaseFov
local surge = 0 -- degrees wider for a moment, on top of that (setSurge): all of `surges`
local surges: { [string]: number } = {}

-- Sets the field of view, given as the vertical angle at 16:9. Wider windows see no further to the
-- sides; narrower ones (phones held upright, say) keep the height.
function CameraController.setFov(_self, fov: number)
	current = fov
	local size = camera.ViewportSize
	local aspect = math.max(size.X / math.max(size.Y, 1), DESIGN_ASPECT)
	camera.FieldOfView = math.deg(2 * math.atan(tanHalf(fov + surge) * DESIGN_ASPECT / aspect))
end

-- Widens the view of the world by `degrees`, whatever else sets it, but not the gun in hand's; 0 when it is over.
-- `from`: what does it, so that two at once (the Grapple and a stim) add up instead of undoing each other.
function CameraController.setSurge(self, degrees: number, from: string?)
	surges[from or "Grapple"] = degrees
	surge = 0
	for _, wider in surges do
		surge += wider
	end
	self:setFov(current)
end

-- The field of view before it was narrowed for a wide window. The gun in hand is drawn with this one,
-- so it is framed the same on every screen.
function CameraController.viewmodelFov(_self): number
	return current
end

-- Called by SensitivityController after it has turned the view, so that goes first. Puts the camera at the root part plus EYE_OFFSET, whatever height Roblox worked out. Only our own eyes: not a death camera, spectating, a drone or a Dropcam.
function CameraController.place(_self)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local at = camera.CFrame
	if camera.CameraSubject ~= humanoid or (at.Position - root.Position).Magnitude > FIRST_PERSON then
		return
	end
	local flat = at.LookVector * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	-- the body faces where the camera does, on every frame, whatever Roblox's own turning would have done
	humanoid.AutoRotate = false
	if flat.Magnitude > 1e-3 then
		root.CFrame = CFrame.lookAlong(root.Position, flat)
	end
	local placed = at.Rotation + root.Position + EYE_OFFSET + flat * EYE_FORWARD
	local jolt = CameraController.jolt
	camera.CFrame = if jolt then jolt(placed, root) else placed
end

function CameraController.start(self)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		self:setFov(current)
	end)
	self:setFov(current)
end

return CameraController
