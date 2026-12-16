-- Field of view, the Valorant way: 103 degrees across on any 16:9 or wider window.
-- Roblox's FieldOfView is the vertical angle, so it is worked out from the window's shape.
local camera = workspace.CurrentCamera

local HORIZONTAL_FOV = 103
local DESIGN_ASPECT = 16 / 9

local CameraController = {}

local function tanHalf(degrees: number): number
	return math.tan(math.rad(degrees / 2))
end

-- The normal vertical field of view at 16:9 (about 70.5). Aim FOVs are tuned against this.
CameraController.BaseFov = math.deg(2 * math.atan(tanHalf(HORIZONTAL_FOV) / DESIGN_ASPECT))

local current = CameraController.BaseFov

-- Sets the field of view, given as the vertical angle at 16:9. Wider windows see no further to the
-- sides; narrower ones (phones held upright, say) keep the height.
function CameraController.setFov(_self, fov: number)
	current = fov
	local size = camera.ViewportSize
	local aspect = math.max(size.X / math.max(size.Y, 1), DESIGN_ASPECT)
	camera.FieldOfView = math.deg(2 * math.atan(tanHalf(fov) * DESIGN_ASPECT / aspect))
end

-- The field of view before it was narrowed for a wide window. The gun in hand is drawn with this one,
-- so it is framed the same on every screen.
function CameraController.viewmodelFov(_self): number
	return current
end

function CameraController.start(self)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		self:setFov(current)
	end)
	self:setFov(current)
end

return CameraController
