-- The player's side of the knife: holding it in first person and swinging it with the left button, over and over
-- while it is held down. The server (KnifeService) decides what a swing hits.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Held = require(Shared:WaitForChild("Held"))
local Config = require(Shared:WaitForChild("KnifeConfig"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local KnifeSwing = require(Shared:WaitForChild("KnifeSwing"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FORWARD = CFrame.Angles(0, -math.pi / 2, 0) -- the models' blades point along -X
local HELD_SCALE = 0.95 -- how big it is drawn, next to the one in the world
local ELBOW = Vector3.new(1.2, -1.25, -0.2) -- about where the forearm comes from, in camera space
local HANDLE = Vector3.new(0.2, -0.03, 0) -- where on the knife the hand is

-- How each style is held (KnifeSwing.Styles): where on the knife the hand is, and which way the thumb points, as the
-- knife sees it. A knife is held by the handle with the thumb toward the blade; the T-dagger in the fist by its bar,
-- the blade out between the fingers.
type Grip = { handle: Vector3, thumb: Vector3, wrist: Vector3? }
local GRIPS: { [any]: Grip } = {
	[KnifeSwing.Styles.Stab] = { handle = Vector3.new(0.24, 0, 0), thumb = Vector3.yAxis },
	-- (the karambit's hand is fixed on it: KnifeSwing's Hold)
}
local KNIFE_GRIP: Grip = { handle = HANDLE, thumb = -Vector3.xAxis }

-- Which way the forearm leaves the hand at rest, as the knife sees it.
local function restWrist(style: KnifeSwing.Style): Vector3
	local rest = KnifeSwing.blade(style.Rest, style)
	return rest:VectorToObjectSpace((ELBOW - rest.Position).Unit)
end

-- Where a pose has the knife in camera space, and the hand on it. The hand keeps its hold on the handle; only the wrist
-- gives a little, half the way to where the forearm is. `style` is the knife's (the plain slashes' without it).
local function place(pose: KnifeSwing.Pose, style: KnifeSwing.Style?): (CFrame, CFrame)
	local chosen = style or KnifeSwing.Styles.Slash
	local knife = KnifeSwing.blade(pose, chosen)
	if chosen.Hold then -- the fist's pose: the hand fixed on it, drawn HELD_SCALE times the size
		return knife, chosen.Hold + chosen.Hold.Position * (HELD_SCALE - 1)
	end
	local grip = GRIPS[chosen] or KNIFE_GRIP
	if not grip.wrist then
		grip.wrist = restWrist(chosen)
	end
	local forearm = knife:VectorToObjectSpace((ELBOW - knife.Position).Unit)
	return knife, ViewmodelController.gripPose(grip.handle, (grip.wrist :: Vector3) + forearm, grip.thumb)
end
local _, RIGHT_HAND = place(KnifeSwing.Rest)

local DRAW_DROP = 0.5 -- how far below where it is held a spinning knife comes up from
local LEAN_PEAK = 0.2 -- when it is furthest
local LEAN_TIME = 0.5

local context = Instance.new("InputContext")
context.Name = "KnifeContext"
context.Enabled = false
local swingAction = Instance.new("InputAction")
swingAction.Name = "Swing"
for name, keyCode in { KeyboardBinding = Enum.KeyCode.MouseLeftButton, GamepadBinding = Enum.KeyCode.ButtonR2 } do
	local binding = Instance.new("InputBinding")
	binding.Name = name
	binding.KeyCode = keyCode
	binding.Parent = swingAction
end
swingAction.Parent = context
context.Parent = script

local held: Tool? = nil
local viewmodel: any = nil
local motion: any = nil
local swinger = KnifeSwing.new() -- how it is being swung
local skin: any = Config.Skins[1] -- of the one in hand
local drawnAt = -math.huge -- os.clock() it was taken out
local leaned = Vector3.zero -- how far the view is leaning by now
local wanted = false -- the button is down

local KnifeController = { networker = nil :: any }

-- How it is held, for the kill cam: `Place` gives the knife and the hand on it for a KnifeSwing pose.
KnifeController.Held = { Scale = HELD_SCALE, Right = RIGHT_HAND, Place = place, Forward = FORWARD }

local function refreshInput()
	context.Enabled = held ~= nil and not MouseController.free
	if not context.Enabled then
		wanted = false
	end
end

local function putAway()
	held = nil
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
	refreshInput()
end

local function takeOut(tool: Tool)
	putAway()
	held = tool
	local handle = tool:WaitForChild("Handle", 5) :: BasePart?
	if not handle or not tool:WaitForChild("Blade", 5) or held ~= tool then
		return
	end
	viewmodel = ViewmodelController:buildItem(tool, handle, HELD_SCALE, RIGHT_HAND)
	skin = Config.skin(tool:GetAttribute(Config.SkinAttribute))
	swinger = KnifeSwing.new(skin.Style)
	drawnAt = os.clock()
	if not skin.Spin then
		KnifeSwing.draw(swinger)
	end
	motion = ViewmodelMotion.new(GunConfig.Base.Springs)
	refreshInput()
end

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	putAway()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	if stopHeld then
		stopHeld()
	end
	-- what we hold (Shared/Held): tools stay in the Backpack
	stopHeld = Held.onChanged(function(who, child, was)
		if who ~= player or player.Character ~= character then
			return
		end
		if was and was == held then
			putAway()
		end
		if child and humanoid.Health > 0 and CollectionService:HasTag(child, "Knife") then
			takeOut(child)
		end
	end)
	humanoid.Died:Connect(putAway)
end

local function swing()
	KnifeSwing.swing(swinger)
	KnifeController.networker:fire("swing", camera.CFrame.Position, camera.CFrame.LookVector)
	WorldSound.play(Config.SwingSound, camera.CFrame.Position, 0.08, Config.SoundNear, Config.SoundFar, 0.7)
	CharacterPose.swingKnife(player.Character, skin.Style)
end

-- Called by KnifeService: someone else swung theirs, in that style (KnifeSwing.Styles).
function KnifeController.swung(_self, position: Vector3, id: number, style: any)
	CharacterPose.swingKnife(Bodies.of(id), if type(style) == "string" then style else nil)
	WorldSound.play(Config.SwingSound, position, 0.08, Config.SoundNear, Config.SoundFar, 0.7)
end

-- The view goes a little way with the swing and comes back. The camera keeps the turns it is given, so only the change
-- since last frame is applied; roll it drops by itself every frame.
local function lean(elapsed: number)
	local amount = 0
	if elapsed < LEAN_PEAK then
		amount = math.sin(elapsed / LEAN_PEAK * math.pi / 2) ^ 2
	elseif elapsed < LEAN_TIME then
		amount = math.cos((elapsed - LEAN_PEAK) / (LEAN_TIME - LEAN_PEAK) * math.pi / 2) ^ 2
	end
	local side = if swinger.backhand then -1 else 1
	local lean = swinger.style.Lean
	local goal = Vector3.new(lean.X, lean.Y * side, lean.Z * side) * amount
	local change = goal - leaned
	leaned = goal
	if goal ~= Vector3.zero or change ~= Vector3.zero then
		camera.CFrame *= CFrame.Angles(math.rad(change.X), math.rad(change.Y), math.rad(goal.Z))
	end
end

local function update(dt: number)
	if not viewmodel then
		leaned = Vector3.zero
		return
	end
	-- not until it has been drawn, as guns can't fire until then (KnifeService checks it too)
	if wanted and os.clock() - drawnAt >= KnifeSwing.DrawTime and os.clock() - swinger.swungAt >= Config.Interval then
		swing()
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lowered, moved = motion:step(dt, root, 0)
	local pose = KnifeSwing.step(swinger, wanted)
	lean(os.clock() - swinger.swungAt)
	local knife, hand = place(pose, swinger.style)
	local grip = viewmodel.body:FindFirstChild("RightGrip")
	if skin.Spin then
		-- taken out with a spin about the finger at its pivot, which the hand drives (KnifeSwing.spin)
		local x, angle, turn = KnifeSwing.spin(os.clock() - drawnAt, skin.Spin)
		local pivot = skin.Pivot * HELD_SCALE
		local function about(by: number): CFrame
			return CFrame.new(pivot) * CFrame.Angles(0, 0, by) * CFrame.new(-pivot)
		end
		local push = math.sin(math.pi * math.clamp(x * 1.6, 0, 1)) * 0.12 -- the hand thrown forward with the whip
		knife = CFrame.new(0, (x - 1) * DRAW_DROP + push * 0.5, -push) * knife * about(angle)
		hand = about(angle):Inverse() * about(turn) * hand
	end
	if grip then
		grip.CFrame = hand
	end
	-- the sway is about the way the blade points, as it is for guns
	ViewmodelController:pivotTo(viewmodel, camera.CFrame * knife * FORWARD:Inverse() * lowered * moved * FORWARD)
end

function KnifeController.init(self)
	self.networker = Networker.client.new("KnifeService", self)
end

function KnifeController.start(_self)
	swingAction.Pressed:Connect(function()
		wanted = held ~= nil and not MouseController.free
	end)
	swingAction.Released:Connect(function()
		wanted = false
	end)
	MouseController:onChanged(refreshInput)
	RunService:BindToRenderStep("KnifeController", Enum.RenderPriority.Camera.Value + 3, update)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

return KnifeController
