-- The player's side of the knife: holding it in first person and swinging it with the left button, over and over
-- while it is held down. The server (KnifeService) decides what a swing hits.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Held = require(Shared:WaitForChild("Held"))
local Config = require(Shared:WaitForChild("KnifeConfig"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local HandGrips = require(Shared:WaitForChild("HandGrips"))
local HandPose = require(Shared:WaitForChild("HandPose"))
local InspectPose = require(Shared:WaitForChild("InspectPose"))
local KnifeSwing = require(Shared:WaitForChild("KnifeSwing"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Audio = require(Shared:WaitForChild("Audio"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GunHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("GunHud"))
local EffectsController = require(script.Parent.EffectsController)
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FORWARD = CFrame.Angles(0, -math.pi / 2, 0) -- the models' blades point along -X
local HELD_SCALE = 0.95 -- how big it is drawn, next to the one in the world
local ELBOW = Vector3.new(1.2, -1.25, -0.2) -- about where the forearm comes from, in camera space
local HANDLE = Vector3.new(0.14, -0.021, 0) -- where on the knife the hand is

-- How each style is held (KnifeSwing.Styles): where on the knife the hand is, and which way the thumb points, as the
-- knife sees it. A knife is held by the handle with the thumb toward the blade; the T-dagger in the fist by its bar,
-- the blade out between the fingers.
type Grip = { handle: Vector3, thumb: Vector3, wrist: Vector3? }
local GRIPS: { [any]: Grip } = {
	[KnifeSwing.Styles.Stab] = { handle = Vector3.new(0.19, 0, 0), thumb = Vector3.yAxis },
	-- its short handle, right under the guard; the wrist turned so that all four fingers go round it
	[KnifeSwing.Styles.Combat] = { handle = Vector3.new(0.09, -0.021, 0.02), thumb = -Vector3.xAxis, wrist = Vector3.new(0.484, 0.867, -0.116) },
	[KnifeSwing.Styles.Butterfly] = { handle = Vector3.new(0.078, 0.036, 0), thumb = -Vector3.xAxis }, -- both its handles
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

-- The new hands' fingers (HandPose), for the knife in hand: how they hold it, half let go of it ("Loose"), and with only
-- the index finger in its ring ("Hook"), or one handle between the thumb and the first fingers while the other swings
-- round ("Pinch").
local HOOK_INDEX = { 66, 62, 38 } -- how that one bends round the ring of a knife held in the fist (KnifeConfig: Hook)
local HOOK_AT = Vector3.new(0.014, -0.158, -0.136) -- and where its ring is then, from where the hand holds it, on a hand of the usual size
local HAND_SCALE = 1.15 -- how big the arms are drawn (ViewmodelController's ITEM_ARMS)
local GRIP_IN = 0.42 -- of the time taking a knife out takes: the fingers are round it
local LET_GO, CATCH = 0.62, 0.9 -- of the time one takes to spin out: they start closing again, and have it
local SQUEEZE = 0.16 -- seconds into a swing the fist is tightest
local own: { [string]: HandPose.Pose }? = nil

local function gripsOf(knife: any): { [string]: HandPose.Pose }?
	local grips = HandGrips[knife.Name]
	if not grips then
		return nil
	end
	local grip = grips.Right
	local function toward(name: string, alpha: number): HandPose.Pose
		local pose = HandPose.lerp(grip, HandPose.Poses[name], alpha)
		for i = 21, 23 do
			pose[i] = grip[i] -- the palm stays on it
		end
		return pose
	end
	local pinch = toward("Open", 0.75)
	for i, bend in { 40, 50, 30, 2 } do -- the index finger, and the thumb on the other side
		pinch[i] = bend
	end
	for i = 17, 20 do
		pinch[i] = grip[i]
	end
	return {
		grip = grip,
		Loose = toward("Open", 0.38),
		Hook = HandPose.hooked(grip, if knife.Hook then HOOK_INDEX else nil),
		Tight = toward("Fist", 0.22),
		Pinch = pinch,
	}
end

local LANDS = { Slash = 0.17, Stab = 0.12, Hook = 0.17 } -- seconds into a swing the blade reaches what it cuts
local DRAW_DROP = 0.5 -- how far below where it is held a spinning knife comes up from
local LEAN_PEAK = 0.2 -- when it is furthest
local LEAN_TIME = 0.5

local context = Instance.new("InputContext")
context.Name = "KnifeContext"
context.Enabled = false
local function action(actionName: string, keyboard: string, gamepad: Enum.KeyCode): InputAction
	local made = Instance.new("InputAction")
	made.Name = actionName
	Keybinds.binding(keyboard, made)
	Keybinds.binding(gamepad, made)
	made.Parent = context
	return made
end
local swingAction = action("Swing", "Fire", Enum.KeyCode.ButtonR2)
local inspectAction = action("Inspect", "Inspect", Enum.KeyCode.DPadLeft)
context.Parent = script

local held: Tool? = nil
local viewmodel: any = nil
local motion: any = nil
local swinger = KnifeSwing.new() -- how it is being swung
local inspector = InspectPose.new("Default") -- and looked over
local drawer: InspectPose.Inspector? = nil -- what it does while it is taken out, for one that does something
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
	if GunHud:hidePlain() then
		UserInputService.MouseIconEnabled = true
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
	inspector = InspectPose.new(skin.Name)
	drawer = InspectPose.draw(skin.Name)
	own = gripsOf(skin)
	drawnAt = os.clock()
	Audio.play("KnifeDraw")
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
	Audio.play("KnifeSwing", camera.CFrame.Position)
	CharacterPose.swingKnife(player.Character, skin.Style)
	-- what it leaves on a wall, where we are looking as it lands
	local style, backhand, character = KnifeSwing.mark(skin.Style, swinger.which), swinger.backhand, player.Character
	task.delay(LANDS[style] or LANDS.Slash, function()
		if held and character and character.Parent then
			EffectsController:slash(camera.CFrame.Position, camera.CFrame.LookVector, style, backhand, character)
		end
	end)
end

-- Called by KnifeService: someone else swung theirs, in that style (KnifeSwing.Styles), from `position` along `direction`.
function KnifeController.swung(_self, position: Vector3, id: number, style: any, direction: Vector3?)
	local body = Bodies.of(id)
	local name = if type(style) == "string" then style else "Slash"
	CharacterPose.swingKnife(body, name)
	Audio.play("KnifeSwing", position)
	name = KnifeSwing.mark(name, 1)
	if direction then
		task.delay(LANDS[name] or LANDS.Slash, EffectsController.slash, EffectsController, position, direction, name, math.random() < 0.5, body)
	end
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

-- What the fingers do now. `spinning`: how far into a spin it is (0 to 1), or nil.
local function fingersNow(spinning: number?): HandPose.Pose?
	local hand = own
	if not hand then
		return nil
	end
	if spinning and spinning < 1 then -- it flies round the finger, and the others take it back
		return HandPose.roll(hand.Hook, hand.grip, (spinning - LET_GO) / (CATCH - LET_GO))
	end
	local now = os.clock()
	local drawing = (now - drawnAt) / KnifeSwing.DrawTime
	local drawn = drawer and InspectPose.fingers(drawer, hand)
	if drawn then
		return drawn
	elseif drawing < GRIP_IN then
		return HandPose.roll(hand.Loose, hand.grip, drawing / GRIP_IN)
	end
	local swinging = (now - swinger.swungAt) / (SQUEEZE * 2)
	if swinging < 1 then
		return HandPose.lerp(hand.grip, hand.Tight, math.sin(swinging * math.pi))
	end
	return InspectPose.fingers(inspector, hand) or hand.grip
end

local function update(dt: number)
	if not viewmodel then
		leaned = Vector3.zero
		return
	end
	if not ReplayLog.active then -- (the kill cam has the screen otherwise)
		GunHud:plain() -- the crosshair stays, in place of the mouse's cursor, as with a gun
		UserInputService.MouseIconEnabled = MouseController.free
	end
	-- not until it has been drawn, as guns can't fire until then (KnifeService checks it too)
	if wanted and os.clock() - drawnAt >= KnifeSwing.DrawTime and os.clock() - swinger.swungAt >= Config.Interval then
		swing()
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lowered, moved = motion:step(dt, root, 0)
	local pose = KnifeSwing.step(swinger, wanted)
	lean(os.clock() - swinger.swungAt)
	if wanted then
		InspectPose.stop(inspector)
	end
	for _, busy in { inspector, drawer :: any } do
		for _, sound in InspectPose.listen(busy) do
			Audio.play(sound.name, nil, { Volume = sound.volume, Speed = sound.speed })
		end
	end
	local offset, inspected = InspectPose.step(inspector)
	if offset then
		pose = table.clone(pose) -- the swinger's own
		for i in pose do
			pose[i] += offset[i]
		end
	end
	local knife, hand = place(pose, swinger.style)
	local grip = viewmodel.body:FindFirstChild("RightGrip")
	local spinning: number? = nil
	local hooked = InspectPose.hooked(inspector)
	if skin.Spin then
		-- taken out with a spin about the finger at its pivot, which the hand drives (KnifeSwing.spin)
		local x, angle, turn = KnifeSwing.spin(os.clock() - drawnAt, skin.Spin)
		local since = (os.clock() - drawnAt) / KnifeSwing.DrawTime
		if since < 1 then
			spinning = since
			hooked = 1 - math.clamp((since - LET_GO) / (CATCH - LET_GO), 0, 1)
			hooked *= hooked * (3 - 2 * hooked)
		end
		local whipAt = inspector.look.WhipAt
		if offset and whipAt and inspected > whipAt and not inspector.stoppedAt then
			local _, again, turnAgain = KnifeSwing.spin(inspected - whipAt, skin.Spin) -- and once more, looking it over
			angle, turn = again, turnAgain
		end
		local pivot = skin.Pivot * HELD_SCALE
		local function about(by: number): CFrame
			return CFrame.new(pivot) * CFrame.Angles(0, 0, by) * CFrame.new(-pivot)
		end
		local push = math.sin(math.pi * math.clamp(x * 1.6, 0, 1)) * 0.12 -- the hand thrown forward with the whip
		knife = CFrame.new(0, (x - 1) * DRAW_DROP + push * 0.5, -push) * knife * about(angle)
		hand = about(angle):Inverse() * about(turn) * hand
	end
	knife, hand = InspectPose.trick(inspector, knife, hand, HELD_SCALE)
	if drawer then
		knife, hand = InspectPose.trick(drawer, knife, hand, HELD_SCALE)
	end
	if skin.Folds then
		local blade, bite = InspectPose.folded(inspector)
		if drawer then
			local opening, following = InspectPose.folded(drawer)
			blade, bite = blade + opening, bite + following
		end
		viewmodel.turned = InspectPose.foldedParts(skin.Folds, blade, bite, HELD_SCALE)
	end
	if skin.Hook and own and hooked > 0 then
		-- out of the fist, to hang by its hole on the index finger: it moves, the hand doesn't
		local ring = knife * (skin.Pivot * HELD_SCALE)
		local finger = knife * hand * (HOOK_AT * HAND_SCALE)
		local moved = knife + (finger - ring) * hooked
		knife, hand = moved, moved:Inverse() * knife * hand
	end
	viewmodel.fingers.Right = fingersNow(spinning)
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
	inspectAction.Pressed:Connect(function()
		-- not while it is being drawn or swung
		local now = os.clock()
		if viewmodel and now - drawnAt >= KnifeSwing.DrawTime and now - swinger.swungAt >= Config.Interval then
			InspectPose.start(inspector)
		end
	end)
	Audio.keep({ "KnifeFlick", "KnifeCatch" }) -- they go with the hand: not a moment late
	MouseController:onChanged(refreshInput)
	RunService:BindToRenderStep("KnifeController", Enum.RenderPriority.Camera.Value + 3, update)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

return KnifeController
