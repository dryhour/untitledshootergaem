-- The whiplash of a Grapple taking us, on our own screen only: the rope snaps tight, the head is thrown back and swings
-- forward past where it was, the gun is left behind for a moment, and the view pinches, then widens with the speed. The
-- aim ends up where it was. GrappleController says when; CameraController:place turns the view through `jolt`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("AbilityConfig")).Grapple
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))

local CameraController = require(script.Parent:WaitForChild("CameraController"))
local ViewmodelController = require(script.Parent:WaitForChild("ViewmodelController"))

local HEAD_BACK = 190 -- degrees a second the head starts back at: about 7 degrees at the furthest
local HEAD_ROLL = 130 -- and over to the side, pulled sideways
local LAG = 13 -- studs a second the eyes are left behind at: about half a stud
local PINCH = 110 -- degrees a second the view starts to narrow at
local SURGE = 17 -- degrees wider at full speed
local GUN_BACK = Vector3.new(0, -4, 9) -- studs a second the gun is left behind at, in camera space
local GUN_TIP = 420 -- degrees a second its muzzle comes up at
local FORGET = 0.25 -- seconds without a frame of our own eyes, after which it is all over

local GrappleWhipController = {}

local pitch = Springs.new(0, 17, 0.38)
local roll = Springs.new(0, 15, 0.42)
local lag = Springs.new(Vector3.zero, 15, 0.6)
local fov = Springs.new(0, 12, 0.7)
local gun = Springs.new(Vector3.zero, 15, 0.42)
local tip = Springs.new(0, 15, 0.42)

local on = false -- something is still moving
local pulling = false
local turned = 0 -- degrees the view is tilted by now: the camera keeps it, so only the change is added
local last = 0

local function settle()
	for _, spring in { pitch, roll, fov, tip } do
		spring:reset(0)
	end
	lag:reset(Vector3.zero)
	gun:reset(Vector3.zero)
	on, turned = false, 0
	CameraController:setSurge(0)
	ViewmodelController.jolt = CFrame.identity
end

-- The rope has us, pulling along `way`.
function GrappleWhipController.snap(_self, way: Vector3)
	local seen = workspace.CurrentCamera.CFrame:VectorToObjectSpace(way.Unit)
	local ahead = math.clamp(-seen.Z, 0.35, 1)
	if not on then
		last = os.clock()
	end
	on, pulling = true, true
	pitch:kick(HEAD_BACK * ahead)
	roll:kick(-HEAD_ROLL * seen.X)
	lag:kick(-way.Unit * LAG)
	fov:kick(-PINCH)
	gun:kick(GUN_BACK * ahead - Vector3.new(seen.X * 6, 0, 0))
	tip:kick(GUN_TIP * ahead)
end

function GrappleWhipController.stop(_self)
	pulling = false
end

-- CameraController: the view as it should be this frame.
local function jolt(at: CFrame, root: BasePart): CFrame
	if not on then
		return at
	end
	local now = os.clock()
	if now - last > FORGET then
		settle() -- we were dead or looking through something else
		pulling = false
		return at
	end
	local dt = now - last
	last = now
	fov.target = if pulling then SURGE * math.clamp(root.AssemblyLinearVelocity.Magnitude / Config.Pull, 0, 1) else 0
	local tilt = pitch:step(dt)
	local lean, behind = roll:step(dt), lag:step(dt)
	local back, up = gun:step(dt), tip:step(dt)
	CameraController:setSurge(fov:step(dt))
	ViewmodelController.jolt = CFrame.new(back) * CFrame.Angles(math.rad(up), 0, 0)
	-- never past straight up or down, where the view would flip
	local looking = math.deg(math.asin(math.clamp(at.LookVector.Y, -1, 1)))
	local change = math.clamp(looking + tilt - turned, -78, 78) - looking
	if math.abs(looking) > 78 then
		change = 0
	end
	turned += change
	if not pulling and math.abs(tilt) + math.abs(fov.value) + math.abs(lean) + behind.Magnitude + math.abs(pitch.velocity) * 0.05 < 0.05 then
		change -= turned
		settle()
	end
	return at * CFrame.Angles(math.rad(change), 0, math.rad(lean)) + behind
end

function GrappleWhipController.init(_self)
	CameraController.jolt = jolt
end

return GrappleWhipController
