-- The player's side of the knife: holding it in first person and swinging it with the left button, over and over
-- while it is held down, or with the right one for its heavy attack. The server (KnifeService) decides what a swing hits.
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
local KnifeArc = require(Shared:WaitForChild("KnifeArc"))
local KnifeSwing = require(Shared:WaitForChild("KnifeSwing"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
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
	[KnifeSwing.Styles.Stab] = { handle = Vector3.new(0.1382, 0.0121, -0.1446), thumb = Vector3.new(0.2143, 0.9765, -0.0245), wrist = Vector3.new(0.9766, -0.2147, -0.0129) },
	-- its short handle, right under the guard; the wrist turned so that all four fingers go round it
	[KnifeSwing.Styles.Hack] = { handle = Vector3.new(0.09, -0.021, 0.02), thumb = -Vector3.xAxis, wrist = Vector3.new(0.484, 0.867, -0.116) },
	-- both its handles in the fist
	[KnifeSwing.Styles.Flip] = { handle = Vector3.new(0.0432, -0.0931, -0.1238), thumb = Vector3.new(-0.8435, 0.5073, -0.1767), wrist = Vector3.new(0.5347, 0.7617, -0.3658) },
	-- (the karambit's hand is fixed on it: KnifeSwing's Hold)
}
GRIPS[KnifeSwing.Styles.Uppercut] = GRIPS[KnifeSwing.Styles.Stab]
GRIPS[KnifeSwing.Styles.Plunge] = GRIPS[KnifeSwing.Styles.Hack]
GRIPS[KnifeSwing.Styles.Spike] = GRIPS[KnifeSwing.Styles.Flip]
local KNIFE_GRIP: Grip = { handle = HANDLE, thumb = -Vector3.xAxis }
-- in a closed fist: the handle across the palm on the slant, all four fingers round it, and the thumb along it to the guard
local FIST_GRIP: Grip = {
	handle = Vector3.new(0.2019, -0.0134, -0.1295),
	thumb = Vector3.new(-0.7433, 0.5042, -0.4396),
	wrist = Vector3.new(0.6237, 0.76, -0.1828),
}
GRIPS[KnifeSwing.Styles.Wide], GRIPS[KnifeSwing.Styles.Heavy] = FIST_GRIP, FIST_GRIP
-- the Skeleton's: the same fist, for its flat handle: all four fingers round it and the thumb closed over them
local SIDE_GRIP: Grip = { handle = Vector3.new(0.0585, -0.0472, -0.1234), thumb = Vector3.new(-0.9235, 0.3016, -0.2369), wrist = Vector3.new(0.3625, 0.8883, -0.2822) }
GRIPS[KnifeSwing.Styles.Side], GRIPS[KnifeSwing.Styles.Jab] = SIDE_GRIP, SIDE_GRIP

-- Which way the forearm leaves the hand at rest, as the knife sees it.
local function restWrist(style: KnifeSwing.Style): Vector3
	local rest = KnifeSwing.blade(style.Rest, style)
	return rest:VectorToObjectSpace((ELBOW - rest.Position).Unit)
end

-- The empty left hand of such a style (KnifeSwing: Loose): its fingers, hanging loose and bent in, and how it gets out
-- of sight, with the seconds that takes.
local LOOSE_FINGERS: HandPose.Pose = { 4, 14, 10, 4, 14, 20, 14, 0, 22, 26, 16, -2, 28, 30, 18, -6, -4, 4, 10, 4, 0, 0, 0 }
local LOOSE_CURLED: HandPose.Pose = { 26, 40, 26, 2, 50, 62, 38, 0, 58, 68, 42, 0, 62, 70, 42, -2, 4, 20, 24, 0, 0, 0, 0 }
local LOOSE_DOWN, LOOSE_UP = Vector3.new(-0.75, -0.95, 0.15), 0.42
local LOOSE_WAITS = 0.42 -- and seconds after the knife is taken out before it comes up

-- That hand at such a place (KnifeSwing: Loose), in camera space.
local function leftAt(at: KnifeSwing.Pose): CFrame
	local turned = CFrame.new(at[1], at[2], at[3]) * CFrame.fromEulerAnglesYXZ(math.rad(at[4]), math.rad(at[5]), math.rad(at[6]))
	return CFrame.fromMatrix(turned.Position, -turned.YVector, turned.ZVector, -turned.XVector)
end

-- Where that hand is, in camera space, and how far its fingers are bent in. `down`: 0 there, 1 out of sight.
local function looseHand(swinging: KnifeSwing.Swinger, down: number): (CFrame, number)
	local at = KnifeSwing.loose(swinging)
	down = down * down * (3 - 2 * down)
	return leftAt(at) + LOOSE_DOWN * down, at[7]
end

-- What the right hand does with a knife, for the left one: how it holds it, the other way round through the flat of the
-- blade, and how its fingers are (where they have the hand is the other way round).
local function mirrored(hand: CFrame): CFrame
	local function flat(axis: Vector3): Vector3
		return axis * Vector3.new(1, 1, -1)
	end
	return CFrame.fromMatrix(flat(hand.Position), -flat(hand.XVector), flat(hand.YVector), flat(hand.ZVector))
end
local function mirroredFingers(pose: HandPose.Pose): HandPose.Pose
	local result = table.clone(pose)
	for _, i in { 21, 24, 28, 29 } do
		result[i] = if result[i] then -result[i] else nil
	end
	return result
end

-- The arm of a hand that is there (camera space), as a body has it: the shoulder stays where it is and the elbow hangs
-- below and outside, going only some of the way to being straight behind the hand (FOLLOWS), so that it never swings up
-- or across the chest. `lean`: how far the forearm is over to the little finger's side, as it is with a handle across
-- the palm. `along`: how far the body goes forward with it.
local SHOULDERS = { Right = Vector3.new(1.05, -1.25, 0.3), Left = Vector3.new(-1.05, -1.25, 0.3) }
local OUTWARD = { Right = Vector3.new(0.6, -0.8, 0), Left = Vector3.new(-0.6, -0.8, 0) }
local TOGETHER, TUCKED = 0.2, Vector3.new(0.2, 0.3, 0) -- with both hands on it the shoulders come this far in, and the elbows
local FOLLOWS = 0.6
local function follow(arm: any, hold: CFrame, lean: number, along: number, on: number)
	local inward = if arm.side == "Right" then -1 else 1
	local hand = hold * CFrame.new(-arm.gripC)
	local behind = hand * arm.wristC + (hand.YVector + hand.ZVector * lean).Unit * arm.lowerLength
	arm.shoulder = SHOULDERS[arm.side] + Vector3.new(inward * TOGETHER * on, 0, -along)
	arm.pole = OUTWARD[arm.side] + Vector3.new(inward * TUCKED.X, -TUCKED.Y, 0) * on + (behind - arm.shoulder) * FOLLOWS
end

-- That hand closed round the right fist, for a swing with both of them (KnifeSwing: Both): where it is as the right hand
-- sees it, and its fingers.
local BOTH_AT = CFrame.fromMatrix(Vector3.new(-0.1945, -0.1205, 0.1083), Vector3.new(0.6918, 0.6212, -0.3682), Vector3.new(-0.7219, 0.5827, -0.3733))
local BOTH_LIFT = 0.6 -- and it comes onto it, and off it, from outside
local BOTH_FINGERS: HandPose.Pose = { 39, 49, 19, 4, 32, 68, 18, 6, 52, 96, 24, 6, 73, 77, 36, -1, -30, 12, 60, -15, 0, 0, 0 }
-- How far it is there by now, 0 to 1; the same for anything else a hand does at some moments of a swing (Thrust).
type Span = { from: number, on: number, off: number, back: number }
local function during(swinging: KnifeSwing.Swinger, span: Span?): number
	local since = os.clock() - swinging.swungAt - (swinging.held or 0)
	if not span or since <= span.from or since >= span.back then
		return 0
	end
	local x = math.clamp(math.min((since - span.from) / (span.on - span.from), (span.back - since) / (span.back - span.off)), 0, 1)
	return x * x * (3 - 2 * x)
end
local tipAt: Vector3? = nil -- where the tip of our blade is now, as seen from the eyes (for the cut it leaves in the air)
local LUNGES = 1 -- and how far out (studs) the hands go before the body goes along with them
local REACH = 2 -- the same for a style with only the one arm (KnifeSwing: Follows)

-- The arms of such a style, once the right hand is on the knife: both go the way the hands do. `away`: the empty hand is
-- to go out of sight, as it is while the knife is being taken out. `busy`: or what it is doing instead, and how much of that.
type Busy = { hold: CFrame, fingers: HandPose.Pose, much: number }
local function arms(shown: any, swinging: KnifeSwing.Swinger, _pose: KnifeSwing.Pose, knife: CFrame, away: boolean?, busy: Busy?)
	local grip = shown.body:FindFirstChild("RightGrip")
	if not grip then
		return
	elseif not swinging.style.Loose then
		if swinging.style.Follows then
			local hold = knife * grip.CFrame
			for _, arm in shown.arms do
				if arm.side == "Right" then
					follow(arm, hold, 0.3, math.max(-hold.Z - REACH, 0), 0)
				end
			end
		end
		return
	end
	local on = during(swinging, swinging.style.Both)
	local along = on * math.max(-(knife * grip.CFrame).Z - LUNGES, 0)
	for _, arm in shown.arms do
		if arm.side == "Right" then
			follow(arm, knife * grip.CFrame, 0.3, along, on)
		else
			local now = os.clock()
			local to = if away or (swinging.drawnAt and now - swinging.drawnAt < LOOSE_WAITS) then 1 else 0
			local step = (now - (shown.looseAt or now)) / LOOSE_UP
			local style = swinging.style
			local down = shown.looseDown or (if style.Draw or style.Lands then to else 1) -- (a knife that spins out has no Draw)
			shown.looseDown, shown.looseAt = down + math.clamp(to - down, -step, step), now
			local hold, curl = looseHand(swinging, shown.looseDown)
			local fingers = HandPose.lerp(LOOSE_FINGERS, LOOSE_CURLED, curl)
			if busy then
				hold, fingers = hold:Lerp(busy.hold, busy.much), HandPose.lerp(fingers, busy.fingers, busy.much)
			end
			if on > 0 then
				hold = hold:Lerp(knife * grip.CFrame * BOTH_AT * CFrame.new(-BOTH_LIFT * (1 - on), 0, 0), math.min(on * 2.5, 1))
				fingers = HandPose.lerp(fingers, BOTH_FINGERS, math.min(on * 2.5, 1))
			end
			shown.left, shown.fingers.Left = knife:Inverse() * hold, fingers
			follow(arm, hold, 0, along, on)
		end
	end
end

-- The style a knife is swung in in first person (KnifeConfig), and what buildItem needs for its left arm.
local function swingOf(chosen: any): string
	return chosen.Swing or chosen.Style
end
local function leftOf(tool: Instance): CFrame?
	local style = KnifeSwing.style(swingOf(Config.skin(tool:GetAttribute(Config.SkinAttribute))))
	return if style.Loose then CFrame.identity else nil
end

local WRIST_GIVES = 0.38 -- how much of the way a spinning knife whips the hand round a wrist like that really goes (KnifeSwing.spin)
local OVER_AT, OVER_CLEAR = Vector3.new(0.0145, 0.0302, 0), 0.15 -- where on it a knife is turned over in the hand, and how far off the palm
local OVER_SEAT = Vector3.new(0, 0, -0.05) -- and how it is then laid in it
-- Where a pose has the knife in camera space, and the hand on it. The hand keeps its hold on the handle; only the wrist
-- gives a little, half the way to where the forearm is (not in a fist: KnifeSwing's Rigid).
-- `style` is the knife's (the plain slashes' without it).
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
	if chosen.Rigid then
		local hand = ViewmodelController.gripPose(grip.handle, grip.wrist :: Vector3, grip.thumb)
		local over = pose[7] or 0
		if over > 0 then -- turned over in the open hand, to point down out of the fist (KnifeSwing: Pose)
			local at, seat = chosen.Over or OVER_AT, if chosen.Over then Vector3.zero else OVER_SEAT
			local clear = hand.XVector * -OVER_CLEAR * math.sin(math.pi * math.min(over, 1)) + seat * over
			local turn = CFrame.new(at + clear) * CFrame.Angles(0, 0, math.pi * over) * CFrame.new(-at)
			return knife * turn, turn:Inverse() * hand
		end
		return knife, hand
	end
	local forearm = knife:VectorToObjectSpace((ELBOW - knife.Position).Unit)
	return knife, ViewmodelController.gripPose(grip.handle, (grip.wrist :: Vector3) + forearm, grip.thumb)
end
local _, RIGHT_HAND = place(KnifeSwing.Rest)

-- Where the knife goes as it moves with us (ViewmodelMotion): about the way the blade points, as it is for guns. An empty
-- hand goes as far on the screen as the one that holds it, and tips as much. Fixed to the knife it was swung round it,
-- and went up twice as far when we jumped.
local ON_IT, OFF_IT = 0.45, 0.75 -- studs from the knife: this near a hand holds it and goes with it, this far it is empty
local STILL = 0.001
local NEAREST = 0.5 -- how far in front of the eyes a hand counts as at least
local function empty(hand: CFrame): number
	local x = math.clamp((hand.Position.Magnitude - ON_IT) / (OFF_IT - ON_IT), 0, 1)
	return x * x * (3 - 2 * x)
end
local function carry(shown: any, knife: CFrame, lowered: CFrame, moved: CFrame): CFrame
	local to = knife * FORWARD:Inverse() * lowered * moved * FORWARD
	local grip, left = shown.body:FindFirstChild("RightGrip"), shown.left
	local tipped = to.Rotation * knife.Rotation:Inverse()
	local far = (to.Position - knife.Position).Magnitude + (tipped.XVector - Vector3.xAxis).Magnitude + (tipped.YVector - Vector3.yAxis).Magnitude
	if not grip or not left or far < STILL then
		return to
	end
	-- `hand` going as the other does, which was at `was` and is at `now` (all as the knife sees them)
	local function along(hand: CFrame, was: CFrame, now: CFrame, much: number): CFrame
		if much <= 0 then
			return hand
		end
		local from, before, after = knife * hand, (knife * was).Position, (to * now).Position
		local deep, deepBefore, deepAfter = math.max(-from.Z, NEAREST), math.max(-before.Z, NEAREST), math.max(-after.Z, NEAREST)
		local deeper = deep * deepAfter / deepBefore
		local went = (after / deepAfter - before / deepBefore) * deeper + from.Position / deep * (deeper - deep)
		local at = from.Position + Vector3.new(went.X, went.Y, deep - deeper)
		return hand:Lerp(to:Inverse() * (CFrame.new(at) * tipped * from.Rotation), much)
	end
	local right = grip.CFrame
	grip.CFrame = along(right, left, left, empty(right) * (1 - empty(left)))
	shown.left = along(left, right, grip.CFrame, empty(left))
	return to
end

-- The new hands' fingers (HandPose), for the knife in hand: how they hold it, half let go of it ("Loose"), and with only
-- the index finger in its ring ("Hook"), or one handle between the thumb and the first fingers while the other swings
-- round ("Pinch").
local HOOK_INDEX = { 66, 62, 38 } -- how that one bends round the ring of a knife held in the fist (KnifeConfig: Hook)
local HOOK_AT = Vector3.new(-0.123, -0.254, -0.147) -- and where its ring is then, from where the hand holds it, on a hand of the usual size
local THREAD = 0.18 -- how far (studs) it lifts off the hand as the finger goes into the ring, and out
local HAND_SCALE = 1.15 -- how big the arms are drawn (ViewmodelController's ITEM_ARMS)
local GRIP_IN = 0.42 -- of the time taking a knife out takes: the fingers are round it
-- (one that hangs on the finger by a hole: the others open for its handle to come into, and as its turn ends it slides off
-- the end of that finger and on into the palm; the finger lets it go, and they all close on it as it gets there)
local OPENS, OPEN_BY = 0.48, 0.79
local SLIDES, SEATED = 0.45, 0.97
local LETS, LET_BY = 0.76, 0.9
local SHUTS = 0.74
local SLIP, ALONG = 0.135, 0.04 -- how far (studs) it comes away from the palm on that way, and toward the end of the finger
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
	local poses = {
		grip = grip,
		Loose = toward("Open", 0.38),
		Hook = HandPose.hooked(grip, if knife.Hook then HOOK_INDEX else nil),
		Tight = toward("Fist", 0.22),
		Pinch = pinch,
	}
	for name, pose in grips do
		poses[name] = pose
	end
	return poses
end

local LANDS = { Slash = 0.17, Stab = 0.12, Hook = 0.17 } -- seconds into a swing the blade reaches what it cuts
local HEAVY_SOUND = { Speed = 0.82, Volume = 1.25 } -- the heavy attack through the air, next to the others
local DRAW_DROP = 0.5 -- how far below where it is held a spinning knife comes up from
local LEAN_PEAK = 0.2 -- when it is furthest
local LEAN_TIME = 0.5
local LEAN_LANDS = 0.16 -- how long before that a heavy attack lands is when it starts
local KICK = Vector3.new(-0.8, 0.5, 1.4) -- how far the view jerks as the blade hits someone (degrees, as KnifeSwing's Lean)
local KICK_PEAK, KICK_TIME = 0.03, 0.24
local DEEP_KICK = 1.7 -- times that for a kill, or from behind
local CUT_TILT = math.rad(22) -- how far the cut across them is off the blade's way, to show apart from the swing's own
local BLOOD, HOT = Color3.fromRGB(255, 45, 45), Color3.fromRGB(255, 205, 110) -- the cut across them, with Enable Blood on and off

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
-- the heavy attack's button: apart, for the knives that have one
local heavyContext = Instance.new("InputContext")
heavyContext.Name = "KnifeHeavyContext"
heavyContext.Enabled = false
local heavyAction = action("Heavy", "Aim", Enum.KeyCode.ButtonL2)
heavyAction.Parent = heavyContext
heavyContext.Parent = script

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
local wantedHeavy = false -- and the heavy attack's
local pause = Config.Interval -- seconds from the last swing to the next
local hitAt, hitPower = -math.huge, 0 -- when the blade last hit someone, and how hard the view jerks with it
local stopUntil = -math.huge -- the blade hangs in them until then

local KnifeController = { networker = nil :: any }

-- How it is held, for the kill cam: `Place` gives the knife and the hand on it for a KnifeSwing pose.
-- `Arms` then does the rest of the arms, `LeftOf` is the left hand to build it with, and `SwingOf` how it is swung.
KnifeController.Held = { Scale = HELD_SCALE, Right = RIGHT_HAND, Place = place, Carry = carry, Arms = arms, LeftOf = leftOf, SwingOf = swingOf }

local function refreshInput()
	context.Enabled = held ~= nil and not MouseController.free
	heavyContext.Enabled = context.Enabled and skin.Heavy ~= nil
	if not context.Enabled then
		wanted = false
	end
	if not heavyContext.Enabled then
		wantedHeavy = false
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
	viewmodel = ViewmodelController:buildItem(tool, handle, HELD_SCALE, RIGHT_HAND, leftOf(tool))
	skin = Config.skin(tool:GetAttribute(Config.SkinAttribute))
	swinger = KnifeSwing.new(swingOf(skin))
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

-- A place on the viewmodel, where it has to be in the world to show up there on the screen.
local function onScreen(at: Vector3): Vector3
	return ViewmodelController:toWorld(CFrame.new(at)).Position
end

-- Seconds into a swing of that style that the blade is there.
local function landsAt(name: string, which: number): number
	local style = KnifeSwing.style(name)
	return style.Lands or (style.Strikes and style.Strikes[which]) or LANDS[KnifeSwing.mark(name, which)] or LANDS.Slash
end

-- The sound of one through the air, as the blade gets going.
local function swish(name: string, position: Vector3)
	local lands = KnifeSwing.style(name).Lands
	local function play()
		Audio.play("KnifeSwing", position, if lands then HEAVY_SOUND else nil)
		Audio.play("KnifeEdge", position, if lands then HEAVY_SOUND else nil)
	end
	if lands then
		task.delay(math.max(lands - LANDS.Slash, 0), play)
	else
		play()
	end
end

local function swing(heavy: boolean)
	local name = if heavy then skin.Heavy else swingOf(skin)
	KnifeSwing.swing(swinger, name)
	InspectPose.stop(inspector)
	pause = if heavy then Config.HeavyInterval else Config.Interval
	KnifeController.networker:fire("swing", camera.CFrame.Position, camera.CFrame.LookVector, heavy)
	swish(name, camera.CFrame.Position)
	KnifeArc.play(name, swinger.which, function()
		return if viewmodel and not ReplayLog.active then camera.CFrame else nil
	end, onScreen, if swinger.style.Cut then function()
		return tipAt
	end else nil)
	CharacterPose.swingKnife(player.Character, if heavy then name else skin.Style)
	-- what it leaves on a wall, where we are looking as it lands
	local style, backhand, character = KnifeSwing.mark(name, swinger.which), swinger.backhand, player.Character
	local way = if swinger.style.Cut then KnifeArc.way(name, swinger.which) else nil
	local tool, swungAt = held, swinger.swungAt
	task.delay(landsAt(name, swinger.which), function()
		if heavy then -- it hits only now, where we look now
			if held ~= tool or swinger.swungAt ~= swungAt then
				return
			end
			KnifeController.networker:fire("land", camera.CFrame.Position, camera.CFrame.LookVector)
		end
		if held and character and character.Parent then
			EffectsController:slash(camera.CFrame.Position, camera.CFrame.LookVector, style, backhand, character, way)
		end
	end)
end

-- Called by KnifeService: someone else swung theirs, in that style (KnifeSwing.Styles), from `position` along `direction`.
function KnifeController.swung(_self, position: Vector3, id: number, style: any, direction: Vector3?)
	local body = Bodies.of(id)
	local name = if type(style) == "string" then style else "Slash"
	CharacterPose.swingKnife(body, name)
	swish(name, position)
	local head = body and body:FindFirstChild("Head") :: BasePart?
	if head and direction and not EffectsController.muted and not ReplayLog.ignoring() then
		KnifeArc.play(name, 1, function()
			return if head.Parent then CFrame.lookAlong(head.Position, direction) else nil
		end)
	end
	if direction then
		task.delay(landsAt(name, 1), EffectsController.slash, EffectsController, position, direction, KnifeSwing.mark(name, 1), math.random() < 0.5, body)
	end
end

-- Called by KnifeService: a swing of `id`'s, in that style, hit someone there. `deep`: it killed them, or was from behind.
function KnifeController.struck(_self, id: number, style: any, ref: any, position: Vector3, normal: Vector3, direction: Vector3, deep: boolean)
	local name = if type(style) == "string" then style else "Slash"
	local mine = id == player.UserId
	if mine and name == skin.Style then
		name = swingOf(skin)
	end
	local which, swungAt = if mine then swinger.which else 1, swinger.swungAt
	-- as the blade gets there: the server can be quicker than the arm (but it waits for a heavy attack to land)
	local lands = if KnifeSwing.style(name).Lands then 0 else landsAt(name, which)
	task.delay(if mine then math.max(lands - (os.clock() - swungAt), 0) else lands, function()
		local part = Bodies.partFrom(ref)
		if part and not EffectsController.muted and not ReplayLog.ignoring() then
			EffectsController:knifeHit(part, position, normal, deep)
			local along = CFrame.lookAlong(Vector3.zero, direction) * CFrame.Angles(0, 0, CUT_TILT) * KnifeArc.way(name, which)
			KnifeArc.cut(position - direction * 0.6, along, if ComfortSettings.blood then BLOOD else HOT)
		end
		if mine and viewmodel and swinger.swungAt == swungAt then
			hitAt, hitPower = os.clock(), if deep then DEEP_KICK else 1
			stopUntil = hitAt + if deep then Config.DeepStop else Config.HitStop
		end
	end)
end

-- The view goes a little way with the swing and comes back. The camera keeps the turns it is given, so only the change
-- since last frame is applied; roll it drops by itself every frame.
local function lean(elapsed: number)
	local amount = 0
	elapsed = math.max(elapsed - math.max((swinger.style.Lands or 0) - LEAN_LANDS, 0), 0) -- (a heavy one: as it lands)
	if elapsed < LEAN_PEAK then
		amount = math.sin(elapsed / LEAN_PEAK * math.pi / 2) ^ 2
	elseif elapsed < LEAN_TIME then
		amount = math.cos((elapsed - LEAN_PEAK) / (LEAN_TIME - LEAN_PEAK) * math.pi / 2) ^ 2
	end
	local side = if swinger.backhand then -1 else 1
	local lean = swinger.style.Lean
	local goal = Vector3.new(lean.X, lean.Y * side, lean.Z * side) * amount
	local since = os.clock() - hitAt
	if since < KICK_TIME then -- it hit someone
		local jerk = if since < KICK_PEAK then since / KICK_PEAK else (1 - (since - KICK_PEAK) / (KICK_TIME - KICK_PEAK)) ^ 2
		goal += Vector3.new(KICK.X, KICK.Y * side, KICK.Z * side) * jerk * hitPower
	end
	local change = goal - leaned
	leaned = goal
	if goal ~= Vector3.zero or change ~= Vector3.zero then
		camera.CFrame *= CFrame.Angles(math.rad(change.X), math.rad(change.Y), math.rad(goal.Z))
	end
end

local function eased(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- What the fingers do now. `spinning`: how far into a spin it is (0 to 1), or nil.
local function fingersNow(spinning: number?): HandPose.Pose?
	local hand = own
	if not hand then
		return nil
	end
	if spinning and spinning < 1 then -- it flies round the finger, and the others take it back
		if hand.Caught then
			local ready = HandPose.lerp(hand.Hook, hand.Caught, eased((spinning - OPENS) / (OPEN_BY - OPENS)))
			local open = HandPose.lerp(ready, hand.Open, eased((spinning - LETS) / (LET_BY - LETS)))
			return HandPose.roll(open, hand.grip, (spinning - SHUTS) / (1 - SHUTS))
		end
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
	local over, thrust = swinger.pose[7] or 0, during(swinger, swinger.style.Thrust)
	if thrust > 0 and hand.Thrust then
		return HandPose.lerp(hand.grip, hand.Thrust, thrust)
	elseif over > 0 then -- it lets go of it to turn it over
		local holding = hand.grip
		if hand.Reverse then
			holding = HandPose.lerp(holding, hand.Reverse, math.clamp(over * 2 - 0.5, 0, 1))
		end
		local open = HandPose.Poses.Open
		if hand.ReverseOpen then
			open = HandPose.lerp(hand.Open, hand.ReverseOpen, math.clamp(over * 2 - 0.5, 0, 1))
		end
		return HandPose.lerp(holding, open, math.clamp(math.sin(math.pi * over) * 3.5, 0, 1))
	elseif swinging < 1 then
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
	if (wanted or wantedHeavy) and os.clock() - drawnAt >= KnifeSwing.DrawTime and os.clock() - swinger.swungAt >= pause then
		swing(wantedHeavy)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lowered, moved = motion:step(dt, root, 0)
	if os.clock() < stopUntil then
		swinger.held = (swinger.held or 0) + dt
	end
	local again = if swinger.style.Lands then wantedHeavy else wanted and not wantedHeavy
	local swung = KnifeSwing.step(swinger, again)
	local pose = swung
	lean(os.clock() - swinger.swungAt)
	if again then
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
			pose[i] += offset[i] or 0
		end
	end
	local knife, hand = place(pose, swinger.style)
	local both, left, much = InspectPose.hands(inspector, swinger.style) -- looked over in both hands
	if both then
		knife = knife:Lerp(KnifeSwing.blade(both, swinger.style), much)
	end
	local grip = viewmodel.body:FindFirstChild("RightGrip")
	local spinning: number? = nil
	local hooked = InspectPose.hooked(inspector)
	if skin.Spin then
		-- taken out with a spin about the finger at its pivot, which the hand drives (KnifeSwing.spin)
		local x, angle, turn = KnifeSwing.spin(os.clock() - drawnAt, skin.Spin)
		local since = (os.clock() - drawnAt) / KnifeSwing.DrawTime
		if since < 1 then
			spinning = since
			hooked = 1 - eased((since - SLIDES) / (SEATED - SLIDES))
		end
		local whipAt = inspector.look.WhipAt
		if offset and whipAt and inspected > whipAt and not inspector.stoppedAt then
			local _, again, turnAgain = KnifeSwing.spin(inspected - whipAt, skin.Spin) -- and once more, looking it over
			angle, turn = again, turnAgain
		end
		if swinger.style.Rigid then
			angle, turn = angle - turn * (1 - WRIST_GIVES), turn * WRIST_GIVES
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
		local off = knife.ZVector * THREAD -- (over the end of it)
		if spinning then
			off = knife.ZVector * SLIP - (knife * hand).YVector * ALONG
		end
		local moved = knife + (finger - ring) * hooked + off * math.sin(math.pi * hooked)
		knife, hand = moved, moved:Inverse() * knife * hand
	end
	viewmodel.fingers.Right = fingersNow(spinning)
	local busy: Busy? = nil
	if both then
		local _, inHand = place(swinger.style.Rest, swinger.style)
		local inLeft = mirrored(inHand):Inverse()
		local passed = InspectPose.passed(inspector, HELD_SCALE, function(byLeft, at)
			local right, other = InspectPose.hands(inspector, swinger.style, at)
			return if byLeft then leftAt(other) * inLeft else KnifeSwing.blade(right :: any, swinger.style)
		end)
		if passed then
			local moved = knife:Lerp(passed, much)
			knife, hand = moved, moved:Inverse() * knife * hand
		end
		local bent = mirroredFingers(own and InspectPose.others(inspector, own) or LOOSE_FINGERS)
		busy = { hold = leftAt(left), fingers = bent, much = much }
	end
	if grip then
		grip.CFrame = hand
	end
	-- (looking it over, the empty hand goes as the knife is raised, and is back by the end)
	local away = offset ~= nil and not both and inspected > 0.2 and inspected < inspector.look.Path[#inspector.look.Path].at - 0.6
	arms(viewmodel, swinger, swung, knife, away, busy)
	local shown = carry(viewmodel, knife, lowered, moved)
	local cut = swinger.style.Cut
	tipAt = if cut then shown * Vector3.new(-cut.tip, -(cut.drop or 0), 0) else nil
	ViewmodelController:pivotTo(viewmodel, camera.CFrame * shown)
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
	heavyAction.Pressed:Connect(function()
		wantedHeavy = held ~= nil and skin.Heavy ~= nil and not MouseController.free
	end)
	heavyAction.Released:Connect(function()
		wantedHeavy = false
	end)
	inspectAction.Pressed:Connect(function()
		-- not while it is being drawn or swung
		local now = os.clock()
		if viewmodel and now - drawnAt >= KnifeSwing.DrawTime and now - swinger.swungAt >= pause then
			InspectPose.start(inspector)
		end
	end)
	Audio.keep({ "KnifeFlick", "KnifeCatch", "KnifeSwing", "KnifeEdge", "KnifeFlesh", "KnifeDeep" }) -- they go with the hand: not a moment late
	Audio.keep({ "KnifeToss", "KnifeWhirl", "KnifePalm", "KnifeGrip", "KnifeSleeve" })
	MouseController:onChanged(refreshInput)
	RunService:BindToRenderStep("KnifeController", Enum.RenderPriority.Camera.Value + 3, update)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

return KnifeController
