-- Our left arm in front of the camera while the Grapple is out: it comes off the gun, throws, holds the rope as it
-- pulls us, and goes back. What is held loses its own left hand meanwhile (ViewmodelController.leftAway).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ViewmodelController = require(script.Parent:WaitForChild("ViewmodelController"))

local player = Players.LocalPlayer

local HAND = ViewmodelController.gripPose(Vector3.zero, Vector3.new(-0.2, -0.45, 1), Vector3.new(0.55, 1, 0.2)) -- a fist, thumb up
-- where it is, in camera space
local DOWN = CFrame.new(-0.95, -1.7, -0.7) * CFrame.Angles(math.rad(-35), 0, 0)
local BACK = CFrame.new(-0.95, -0.95, -0.75) * CFrame.Angles(math.rad(35), 0, math.rad(12))
local OUT = CFrame.new(-0.42, -0.32, -2.15) * CFrame.Angles(math.rad(-14), math.rad(-6), 0)
local HOLD = CFrame.new(-0.55, -0.52, -1.75)
local WIND, THROW, SETTLE, LOWER = 0.09, 0.09, 0.18, 0.22 -- seconds of each
local OFF, ON = 14, 7 -- how quickly the gun's hand lets go of it and takes it again

local GrappleArmController = {}

local view: any = nil
local target = Vector3.zero -- where the hook went
local started = 0
local letGoAt: number? = nil
local snapped: number? = nil -- when the rope snapped tight
local place = DOWN -- this frame's
local away = 0

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function clear()
	if view then
		ViewmodelController:destroy(view)
		view = nil
	end
end

function GrappleArmController.launch(_self, at: Vector3)
	clear()
	local tool = Instance.new("Tool")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.1
	handle.Transparency = 1 -- the hand alone: the rope and hook are beams, out in the world
	handle.Parent = tool
	view = ViewmodelController:buildItem(tool, handle, 1, nil :: any, HAND)
	tool:Destroy()
	view.loneLeft = true
	target, started, letGoAt, snapped, place = at, os.clock(), nil, nil, DOWN
end

-- The rope snaps tight: the arm is yanked straight, and springs back into the pull.
function GrappleArmController.snap(_self)
	snapped = os.clock()
end

function GrappleArmController.release(_self)
	letGoAt = letGoAt or os.clock()
end

-- Where the rope leaves our hand, in the world; nil when the arm isn't there.
function GrappleArmController.hand(_self): Vector3?
	if not view then
		return nil
	end
	return ViewmodelController:toWorld(workspace.CurrentCamera.CFrame * place * CFrame.new(0.02, 0.05, -0.15)).Position
end

local function pose(): CFrame
	local t = os.clock() - started
	if t < WIND then
		return DOWN:Lerp(BACK, smooth(t / WIND))
	elseif t < WIND + THROW then
		return BACK:Lerp(OUT, math.sin(math.clamp((t - WIND) / THROW, 0, 1) * math.pi / 2)) -- a snap, not an ease
	end
	-- on the rope: it leans to where the hook is, and trembles as it takes our weight
	local toHook = workspace.CurrentCamera.CFrame:PointToObjectSpace(target)
	local lean = if toHook.Magnitude > 1 then toHook.Unit else -Vector3.zAxis
	local shiver = math.sin(t * 38) * 0.006
	local hold = HOLD
		* CFrame.new(math.clamp(lean.X, -0.7, 0.7) * 0.5, math.clamp(lean.Y, -0.6, 0.6) * 0.5 + shiver, 0)
		* CFrame.Angles(math.clamp(lean.Y, -0.6, 0.6) * 0.7, -math.clamp(lean.X, -0.7, 0.7) * 0.6, 0)
	if snapped then
		local since = os.clock() - snapped
		local yank = math.exp(-since * 7) * math.cos(since * 17) * math.min(since / 0.03, 1)
		hold *= CFrame.new(0.05 * yank, 0.12 * yank, -0.6 * yank) * CFrame.Angles(math.rad(-16) * yank, 0, 0)
	end
	return OUT:Lerp(hold, smooth((t - WIND - THROW) / SETTLE))
end

local function update(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if view and (not humanoid or humanoid.Health <= 0) then
		clear()
	end
	local wanted = if view and not letGoAt then 1 else 0
	if away ~= wanted then
		away = math.clamp(away + (if wanted == 1 then OFF else -ON) * dt, 0, 1)
		ViewmodelController.leftAway = smooth(away)
	end
	if not view then
		return
	end
	if letGoAt then
		local u = (os.clock() - letGoAt) / LOWER
		if u >= 1 then
			clear()
			return
		end
		place = place:Lerp(DOWN, smooth(u))
	else
		place = pose()
	end
	ViewmodelController:pivotTo(view, workspace.CurrentCamera.CFrame * place)
end

function GrappleArmController.start(_self)
	RunService:BindToRenderStep("GrappleArm", Enum.RenderPriority.Camera.Value + 46, update)
end

return GrappleArmController
