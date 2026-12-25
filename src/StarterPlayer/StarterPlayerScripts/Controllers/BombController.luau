-- The player's side of the bomb, with FLAGS.TEAMS_ENABLED. 4 takes it out; hold 4 on a site to plant it
-- (the mouse does nothing), and hold 4 next to it to defuse it. Planting, we type the code in and drive it into the
-- floor, our view turned to where it goes; defusing, what we hold goes down and a little defuse kit comes up. Shows who has it and how long is left,
-- but not where: that takes looking, or listening for the ticking. It ticks on after the round is over, until the next
-- one. BombService decides what really happens.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Audio = require(Shared:WaitForChild("Audio"))
local Bomb = require(Shared:WaitForChild("Bomb"))
local BombFx = require(Shared:WaitForChild("BombFx"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local Config = require(Shared:WaitForChild("BombConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local HandPose = require(Shared:WaitForChild("HandPose"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GrenadeController = require(script.Parent.GrenadeController)
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local BombHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("BombHud"))
local RoundResult = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("RoundResult"))
local SiteOutline = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("SiteOutline"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local HELD = CFrame.new(0.4, -0.95, -2.2) * CFrame.Angles(math.rad(15), math.rad(3), math.rad(-3)) -- the bomb in hand, in camera space
local HELD_SCALE = 0.6 -- and how big it is drawn there
-- One hand round each of its side handles
local RIGHT_HAND = ViewmodelController.gripPose(Vector3.new(0.43, -0.1, 0.02), Vector3.new(0.35, -0.35, 0.9), Vector3.new(-0.1, 1, 0.3))
local LEFT_HAND = ViewmodelController.gripPose(Vector3.new(-0.43, -0.1, 0.02), Vector3.new(-0.35, -0.35, 0.9), Vector3.new(0.1, 1, 0.3))
local NOTICE_TIME = 5

-- Planting, in shares of PlantTime: it comes up close, the right hand types on its panel, then both drive it down.
local CODE_FROM, CODE_TO = 0.14, 0.68
local CODE_KEYS = 6
local CODE_AT = CFrame.new(0.1, -0.72, -1.75) * CFrame.Angles(math.rad(-4), math.rad(8), 0)
local LIFTED_AT = CFrame.new(0.1, -0.45, -2) * CFrame.Angles(math.rad(12), 0, 0) -- before it goes down
local FLOOR_AT = CFrame.new(0.05, -2.35, -2.3) * CFrame.Angles(math.rad(-22), 0, 0)
local PANEL = Vector3.new(0.06, 0.14, 0.42) -- where the hand hovers over the panel, on the bomb as it is drawn
local PRESS = 0.1 -- studs in to a key
local GLANCE_IN, GLANCE_OUT = 0.45, 0.25 -- seconds the view takes to turn to where it goes, and back
local GLANCE_PITCH = math.rad(75) -- as far down as it looks

-- Defusing: the kit in the left hand, the right one working on it.
local KIT_AT = CFrame.new(-0.08, -0.78, -1.75) * CFrame.Angles(math.rad(48), math.rad(6), 0)
local KIT_UP = 0.28 -- seconds it takes to come up, and to go
-- the left hand on its side, measured on the model: the fingers flat under it and the thumb over its frame, off the keys
local KIT_LEFT = ViewmodelController.gripPose(Vector3.new(-0.42, -0.06, 0.08), Vector3.new(-0.75, -0.1, 0.65), Vector3.new(-0.3, 0.6, -0.7))
	* HandPose.place({ -0.009, 0.137, -0.084, -23.9, 11.5, -54.8 })
local KIT_FINGERS = HandPose.pose({ 3, 27, 23, -4 }, { 33, 11, 10, -3 }, { 42, 2, 9, 1 }, { 37, 8, 10, -1 }, { 14, -8, 3, 7 })
local KIT_BAR = 0.62 -- studs long, how far along it is
local KIT_BAR_AT = Vector3.new(0, 0.058, -0.07) -- in the slot on its screen
local KIT_TAPS = 3.1 -- a second
local KIT_LIFT = 0.1 -- studs the fingertip comes up between two keys
local TYPING_WRIST, TYPING_THUMB = Vector3.new(0.4, 0.62, 0.65), Vector3.new(-1, 0.15, 0) -- the ways those point, on the kit
local FINGERTIP = Vector3.new(-0.26, -0.367, -0.141) -- of the index finger, from the hand's grip, with HandPose's Point

local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 80, 80)
local BLUE = Color3.fromRGB(90, 160, 255)

type Snapshot = {
	phase: string,
	position: Vector3,
	over: boolean, -- the round is
	result: string, -- and how
	ends: number, -- workspace:GetServerTimeNow() when it explodes
	carrierId: number?,
	carrier: string?,
	waiting: boolean?, -- dropped where it starts the round
}
local bomb: Snapshot? = nil
local endsAt = 0 -- os.clock() when it explodes
local nextTick = 0

type Using = { kind: "plant" | "defuse", since: number, root: BasePart, input: InputAction }
local using: Using? = nil

-- The defuse kit, while it is up: `up` is how far, 0 to 1
type Kit = { viewmodel: any, bar: BasePart?, up: number, taps: number }
local kit: Kit? = nil
local typed = 0 -- keys pressed of the code so far

-- Our view while planting: which way it looked before, how far it has been turned from there, and once we stop, since when
-- it goes back and how much of that is left to undo.
type Glance = { root: BasePart, since: number, yaw: number, pitch: number, turned: number, tilted: number, back: number?, left: number }
local glance: Glance? = nil

local heldTool: Tool? = nil -- the bomb in our own hand
local viewmodel: any = nil -- from ViewmodelController
local motion: any = nil -- how it sways, from ViewmodelMotion
local notice, noticeColor, noticeUntil = "", WHITE, 0

-- Dropped ones on the ground (tagged DroppedBomb by BombService): where the server put them, and the outline
-- attackers see them by through walls. `base` is where it hovers, nil while it is falling; then it rises there from
-- `lying`, since `landed` (os.clock()).
type Floating = { base: CFrame?, lying: CFrame?, landed: number, thud: boolean, highlight: Highlight }
local floating: { [BasePart]: Floating } = {}


local BombController = {
	networker = nil :: any,
	other = nil :: { text: string, part: number? }?, -- what to say in the middle instead, and how far along it is (BearTrapController)
}

local function isOn(side: string): boolean
	return player.Team ~= nil and player.Team.Name == side
end

local function notify(text: string, color: Color3)
	notice, noticeColor, noticeUntil = text, color, os.clock() + NOTICE_TIME
end

local function livingRoot(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function findBombTool(): Tool?
	for _, place in { player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, item in if place then place:GetChildren() else {} do
			if item:IsA("Tool") and CollectionService:HasTag(item, "Bomb") then
				return item
			end
		end
	end
	return nil
end

---------------------------------------------------------------------
-- Planting and defusing
---------------------------------------------------------------------
-- What holding E would do here.
local function available(root: BasePart?): ("plant" | "defuse")?
	local now = bomb
	if not now or not root or now.over or root:GetAttribute("Trapped") then
		return nil
	end
	if now.phase == "carried" and now.carrierId == player.UserId and Bomb.plantSpot(root.Position) then
		return "plant"
	end
	if now.phase == "planted" and isOn("Defenders") and (root.Position - now.position).Magnitude < Config.DefuseRange then
		return "defuse"
	end
	return nil
end

-- Whether we are an attacker standing beside a dropped one, so F picks it up (InventoryController asks).
function BombController.canPickUp(_self): boolean
	local now = bomb
	local root = livingRoot()
	if not now or now.phase ~= "dropped" or not root or not isOn("Attackers") then
		return false
	end
	for _, info in floating do
		if not info.base then
			return false -- not until it has landed
		end
	end
	return (root.Position - now.position).Magnitude < Config.PressRange
end

-- Called by InventoryController when F is pressed with nothing else on offer.
function BombController.pickUp(self)
	if self:canPickUp() then
		self.networker:fire("pickUp")
	end
end

-- Whether pressing 4 here plants or defuses, or takes a bear trap off (so InventoryController leaves it to us).
function BombController.claims(_self): boolean
	local root = livingRoot()
	return available(root) ~= nil or (root ~= nil and root:GetAttribute("Trapped") ~= nil)
end

-- Stops what we were doing here. The server is told by whoever calls this, if it doesn't know.
local function release()
	if using then
		using.root:SetAttribute("Busy", nil)
		using.root:SetAttribute("KeepCrouch", nil)
		using = nil
	end
end

local function letGo()
	if using then
		release()
		BombController.networker:fire("stopUse")
	end
end

local function begin(input: InputAction)
	local root = livingRoot()
	local kind = available(root)
	if using or not root or not kind or MouseController.free then
		return
	end
	local tool = findBombTool()
	local humanoid = (root.Parent :: Model):FindFirstChildOfClass("Humanoid")
	if kind == "plant" and tool and humanoid and not heldTool then
		Held.equip(player, tool)
	end
	root:SetAttribute("Busy", true) -- MovementSimulation stands still
	root:SetAttribute("KeepCrouch", true) -- and crouches over it
	typed = 0
	using = { kind = kind, since = os.clock(), root = root, input = input }
	BombController.networker:fire("startUse")
end

local function watchUse()
	local now = using
	if not now then
		return
	end
	if livingRoot() ~= now.root or (now.kind == "plant" and not heldTool and os.clock() - now.since > 0.2) then
		letGo() -- died, or put the bomb away
	end
end

-- Called by BombService: it is over, or never started.
function BombController.stopped(_self)
	release()
end

---------------------------------------------------------------------
-- The bomb
---------------------------------------------------------------------
-- Called by BombService whenever something happens to it.
function BombController.changed(_self, now: Snapshot)
	local before = bomb
	bomb = now
	release()
	local was = before and before.phase
	if now.phase == "carried" and not now.over then
		if now.carrierId == player.UserId then
			notify("YOU HAVE THE BOMB  ·  PLANT IT ON A SITE", RED)
			if before and was ~= "carried" then
				Audio.play("BombTaken")
			end
		elseif isOn("Attackers") then
			notify(`{now.carrier} HAS THE BOMB`, WHITE)
		end
	elseif now.phase == "dropped" and not now.over then
		if was == "carried" then
			Audio.play("BombDropped", now.position)
		end
		if isOn("Attackers") and was ~= "dropped" then -- (told again once it has landed)
			notify(if now.waiting then `THE BOMB IS AT SPAWN  ·  PRESS {Keybinds.label("PickUp")} BESIDE IT TO PICK IT UP` else `THE BOMB WAS DROPPED  ·  PRESS {Keybinds.label("PickUp")} BESIDE IT TO PICK IT UP`, RED)
		end
	elseif now.phase == "planted" then
		endsAt = os.clock() + now.ends - workspace:GetServerTimeNow()
		if was ~= "planted" then
			nextTick = 0
		end
		if before and was ~= "planted" then -- not for whoever has just joined
			Audio.play("BombPlanted", now.position)
			Audio.play("BombSet", now.position)
			BombFx.planted(now.position)
		end
	elseif now.phase == "defused" and before and was ~= "defused" then
		Audio.play("BombDefused", now.position)
		BombFx.defused(now.position)
	elseif now.phase == "exploded" and was == "planted" then -- (even with the round over)
		GrenadeController:bombExploded(now.position)
	end
	if now.over and before and not before.over then -- not for whoever has just joined
		local winner = "Attackers" -- who won the round; the line says it from our side
		local reason = "BOMB EXPLODED"
		if now.result == "defused" then
			winner, reason = "Defenders", "BOMB DEFUSED"
		elseif now.result == "attackersDead" then
			winner, reason = "Defenders", "ATTACKERS ELIMINATED"
		elseif now.result == "defendersDead" then
			reason = "DEFENDERS ELIMINATED"
		elseif now.result == "timeUp" then
			winner, reason = "Defenders", "TIME UP"
		end
		if now.result == "restart" then
			notify("BOTH TEAMS ARE HERE  ·  NEW ROUND STARTING", WHITE)
		else
			notice = "" -- the result has the screen to itself
			noticeUntil = 0
			if player.Team == nil then
				RoundResult.show(nil, `{winner:upper()} WIN`, reason)
			else
				local won = isOn(winner)
				RoundResult.show(won, if won then "ROUND WON" else "ROUND LOST", reason)
			end
		end
	elseif not now.over then
		RoundResult.hide() -- the next one has begun
	end
end

-- Where the bomb is while it is planted, for SpectateController.
function BombController.plantedAt(_self): Vector3?
	return if bomb and bomb.phase == "planted" then bomb.position else nil
end

-- Called by BombService: the carrier has started planting it. The beeps of its keys, for whoever is near; the whole map only
-- hears it once it is planted (changed).
function BombController.planting(_self, position: Vector3)
	Audio.play("BombPlanting", position)
end

-- Called by BombService: a defender has started on it.
function BombController.defusing(_self, position: Vector3)
	Audio.play("BombDefuse", position)
	BombFx.defusing(position)
end

---------------------------------------------------------------------
-- The bomb in our own hand
---------------------------------------------------------------------
local function putAway()
	heldTool = nil
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
end

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	putAway()
	release()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(putAway)
	if stopHeld then
		stopHeld()
	end
	-- what we hold (Shared/Held): tools stay in the Backpack
	stopHeld = Held.onChanged(function(who, child, was)
		if who ~= player or player.Character ~= character then
			return
		end
		if was and was == heldTool then
			putAway()
		end
		if not child or humanoid.Health <= 0 or not CollectionService:HasTag(child, "Bomb") then
			return
		end
		putAway()
		heldTool = child
		local handle = child:WaitForChild("Handle", 5) :: BasePart?
		if not handle or heldTool ~= child then
			return
		end
		viewmodel = ViewmodelController:buildItem(child, handle, HELD_SCALE, RIGHT_HAND, LEFT_HAND)
		motion = ViewmodelMotion.new(GunConfig.Base.Springs)
	end)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Where the bomb is in our hands `progress` (0 to 1) of the way through planting it, and the right hand on it while
-- that types (nil while it holds on). `floorAt`: where it ends up, in camera space.
local function plantPose(progress: number, floorAt: CFrame): (CFrame, CFrame?)
	if progress < CODE_TO then
		local near = smooth(progress / CODE_FROM)
		local place = HELD:Lerp(CODE_AT, near)
		local along = (progress - CODE_FROM) / (CODE_TO - CODE_FROM) * CODE_KEYS
		-- the hand comes over to the panel, and goes back to its handle at the end
		local over = smooth(along * 2) * smooth((CODE_KEYS - along) * 2)
		if over <= 0 then
			return place, nil
		end
		local key = math.floor(along)
		local push = math.sin(math.pi * math.clamp((along % 1 - 0.35) / 0.45, 0, 1)) -- once for each key
		if along % 1 > 0.55 and typed <= key then
			typed = key + 1
			Audio.play("BombKey")
		end
		local spot = PANEL + Vector3.new(((key * 5) % 3 - 1) * 0.09, ((key * 7) % 4 - 1.5) * 0.06, -PRESS * push)
		local hand = ViewmodelController.gripPose(spot, Vector3.new(0.45, -0.55, 0.9), Vector3.new(-0.7, 0.6, 0))
		return place * CFrame.new(0, 0, -0.03 * push), RIGHT_HAND:Lerp(hand, over)
	end
	-- lifted a little, then driven into the floor
	local down = (progress - CODE_TO) / (1 - CODE_TO)
	if down < 0.35 then
		return CODE_AT:Lerp(LIFTED_AT, smooth(down / 0.35)), nil
	end
	local fall = math.clamp((down - 0.35) / 0.5, 0, 1)
	return LIFTED_AT:Lerp(floorAt, fall * fall), nil
end

-- Where the server has us planting it: the point on the floor. Nil until it has said so.
local function plantingAt(root: BasePart): Vector3?
	local over = root.Parent and root.Parent:GetAttribute(CharacterPose.BombCrouchAttribute)
	return if typeof(over) == "Vector3" then over - Vector3.yAxis * 0.5 else nil
end

local function anglesOf(cframe: CFrame): (number, number)
	local look = cframe.LookVector
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function turnView(yaw: number, pitch: number)
	camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.fromOrientation(math.clamp(pitch, -math.rad(80), math.rad(80)), yaw, 0)
end

-- Turns our view to the bomb's place while we plant it, or to our root's LookAt (a bear trap we set down or pull off: the
-- mouse doesn't, meanwhile), and back afterwards, on top of
-- whatever the mouse does by then. Only our own first person view.
local function updateGlance(time: number)
	local root = livingRoot()
	local humanoid = root and (root.Parent :: Model):FindFirstChildOfClass("Humanoid")
	if not root or camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid or (glance and glance.root ~= root) then
		glance = nil
		return
	end
	local other = root:GetAttribute("LookAt")
	local spot = if using and using.kind == "plant" then plantingAt(root) elseif typeof(other) == "Vector3" then other else nil
	if spot then
		local now = glance
		if not now or now.back then
			local yaw, pitch = anglesOf(camera.CFrame)
			now = { root = root, since = time, yaw = yaw, pitch = pitch, turned = 0, tilted = 0, back = nil, left = 0 }
			glance = now
		end
		local current = now :: Glance
		local to = spot + Vector3.yAxis * 0.5 - camera.CFrame.Position
		local flat = math.sqrt(to.X * to.X + to.Z * to.Z)
		local part = smooth((time - current.since) / GLANCE_IN)
		local pitch = math.max(math.atan2(to.Y, flat), -GLANCE_PITCH)
		local yaw = if flat > 0.6 then math.atan2(-to.X, -to.Z) else current.yaw -- (right under us: only down)
		current.turned = ((yaw - current.yaw + math.pi) % (2 * math.pi) - math.pi) * part
		current.tilted = (pitch - current.pitch) * part
		turnView(current.yaw + current.turned, current.pitch + current.tilted)
		return
	end
	local now = glance
	if not now then
		return
	end
	if using and not now.back then -- (planted, but we haven't been told)
		turnView(now.yaw + now.turned, now.pitch + now.tilted)
		return
	end
	if not now.back then
		now.back, now.left = time, 1
	end
	local left = 1 - smooth((time - (now.back :: number)) / GLANCE_OUT)
	local yaw, pitch = anglesOf(camera.CFrame)
	turnView(yaw + now.turned * (left - now.left), pitch + now.tilted * (left - now.left))
	now.left = left
	if left <= 0 then
		glance = nil
	end
end

-- Where the planted bomb will be, in camera space, as big as the one in our hands is drawn.
local function floorPose(root: BasePart): CFrame?
	local spot = plantingAt(root)
	local handle = heldTool and heldTool:FindFirstChild("Handle") :: BasePart?
	if not spot or not handle then
		return nil
	end
	local yaw = anglesOf(camera.CFrame)
	local planted = CFrame.new(spot + Vector3.yAxis * (handle.Size.Y / 2 - Bomb.SINK)) * CFrame.Angles(0, yaw, 0)
	local seen = camera.CFrame:ToObjectSpace(planted)
	return seen.Rotation + seen.Position * HELD_SCALE
end

-- Where the kit's keys are on it: the middle of each one's top. 0 to 7, in two rows.
local function keyAt(index: number): Vector3
	return Vector3.new(-0.27 + (index % 4) * 0.18, 0.083, 0.08 + (index // 4) * 0.13)
end

-- The right hand with its fingertip at `spot` on the kit.
local function typingAt(spot: Vector3): CFrame
	local hand = ViewmodelController.gripPose(Vector3.zero, TYPING_WRIST, TYPING_THUMB)
	return hand + (spot - hand * FINGERTIP)
end

-- The Defuser in Assets.Models.Gadgets, with a bar on its screen for how far along it is. Its pivot is the middle of its case,
-- which is where the unseen part it is held by goes. Nil without the model.
local function buildKit(): Kit?
	local case = GadgetLooks.model("Defuser")
	if not case then
		return nil
	end
	local model = Instance.new("Model")
	case:PivotTo(CFrame.identity)
	case.Parent = model
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.1
	handle.Transparency = 1
	handle.CFrame = CFrame.identity
	handle.Parent = model
	local bar = Instance.new("Part")
	bar.Name = "Bar"
	bar.Size = Vector3.new(KIT_BAR, 0.02, 0.05)
	bar.CFrame = CFrame.new(KIT_BAR_AT)
	bar.Color = BLUE
	bar.Material = Enum.Material.Neon
	bar.Parent = model
	local viewmodel: any = ViewmodelController:buildItem(model :: any, handle, 1, typingAt(keyAt(0)), KIT_LEFT)
	local surface, drawn = case:FindFirstChildOfClass("SurfaceAppearance"), viewmodel and viewmodel.gun:FindFirstChild("Defuser")
	if surface and drawn then
		surface:Clone().Parent = drawn -- (buildItem leaves out what is in a part)
	end
	model:Destroy()
	if not viewmodel then
		return nil
	end
	viewmodel.staysUp = true -- while what we hold goes down
	viewmodel.grips = { Right = HandPose.Poses.Point, Left = KIT_FINGERS }
	viewmodel.fingers.Right = HandPose.Poses.Point -- (it has no trigger)
	return { viewmodel = viewmodel, bar = viewmodel.gun:FindFirstChild("Bar"), up = 0, taps = 0 }
end

local function updateKit(dt: number, time: number)
	local current = using
	local working = current ~= nil and current.kind == "defuse"
	if working and not kit then
		kit = buildKit()
	end
	local now = kit
	if not now then
		return
	end
	now.up = math.clamp(now.up + (if working then dt else -dt) / KIT_UP, 0, 1)
	local up = smooth(now.up)
	ViewmodelController.putDown = up
	if now.up <= 0 and not working then
		ViewmodelController:destroy(now.viewmodel)
		kit = nil
		return
	end
	local progress = if current then math.clamp((time - current.since) / Config.DefuseTime, 0, 1) else 0
	local beat = time * KIT_TAPS
	local push = math.sin(math.pi * math.clamp((beat % 1 - 0.3) / 0.4, 0, 1))
	local key = math.floor(beat)
	if working and beat % 1 > 0.5 and now.taps ~= key then
		now.taps = key
		Audio.play("DefuseKey")
	end
	-- over to the next key (all eight in turn), and down on it
	local spot = keyAt((key - 1) * 5 % 8):Lerp(keyAt(key * 5 % 8), smooth(beat % 1 / 0.35))
	now.viewmodel.right = typingAt(spot + Vector3.new(0, KIT_LIFT * (1 - push), 0))
	local sway = CFrame.new(math.sin(time * 1.7) * 0.012, math.sin(time * 2.3) * 0.01 - 1.5 * (1 - up), 0.3 * (1 - up))
	ViewmodelController:pivotTo(now.viewmodel, camera.CFrame * sway * KIT_AT)
	local bar = now.bar
	if bar then
		local long = math.max(KIT_BAR * progress, 0.02)
		bar.Size = Vector3.new(long, bar.Size.Y, bar.Size.Z)
		bar.CFrame = now.viewmodel.body.CFrame * CFrame.new(KIT_BAR_AT + Vector3.new((long - KIT_BAR) / 2, 0, 0))
		bar.Color = if math.floor(time * 6) % 2 == 0 or progress < 0.85 then BLUE else WHITE
	end
end

---------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------
local function updateTick(now: Snapshot?, time: number)
	if not now or now.phase ~= "planted" or time < nextTick or time >= endsAt then
		return
	end
	local rush = math.clamp((endsAt - time) / Config.RushTime, 0, 1)
	nextTick = time + Config.FastestTick + (Config.TickTime - Config.FastestTick) * rush
	Audio.play("BombTick", now.position)
	BombFx.tick(now.position, 1 - rush)
end

-- A dropped one floats, bobbing and turning, and attackers see it through walls.
local function addFloating(part: Instance)
	if not part:IsA("BasePart") or floating[part] then
		return
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "SeeBomb"
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillTransparency = 1 -- just the outline
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.OutlineTransparency = 0
	highlight.Enabled = isOn("Attackers")
	highlight.Parent = part
	floating[part] = {
		base = part:GetAttribute("Hover") :: CFrame?,
		landed = 0,
		thud = part:GetAttribute("Hit") == true, -- (streamed in after it hit the floor: not heard)
		highlight = highlight,
	}
end

local function updateFloating(time: number)
	local attacker = isOn("Attackers")
	for part, info in floating do
		if not part.Parent then
			floating[part] = nil
			continue
		end
		info.highlight.Enabled = attacker
		if not info.thud and part:GetAttribute("Hit") then
			info.thud = true
			GunSounds.playDrop(part)
		end
		if not info.base then
			info.base = part:GetAttribute("Hover") :: CFrame?
			if not info.base then
				info.lying = part.CFrame -- still falling: the server moves it
				continue
			end
			info.landed = time
		end
		local bob = math.sin(time * 2.2) * Config.Bob
		local hover = (info.base :: CFrame) * CFrame.new(0, bob, 0) * CFrame.Angles(0, (time * Config.Spin) % (2 * math.pi), 0)
		local risen = if info.lying then math.clamp((time - info.landed) / Config.Rise, 0, 1) else 1
		part.CFrame = if risen < 1 then (info.lying :: CFrame):Lerp(hover, risen * risen * (3 - 2 * risen)) else hover
	end
end

local function update(dt: number)
	local time = os.clock()
	local now = bomb
	watchUse()
	updateTick(now, time)
	updateFloating(time)
	SiteOutline.update(dt, heldTool ~= nil) -- where it can be planted, while we hold it
	updateGlance(time)

	if viewmodel then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lowered, moved = motion:step(dt, root, 0)
		local place = HELD
		viewmodel.right = nil
		if using and using.kind == "plant" then
			local progress = (time - using.since) / Config.PlantTime
			local floorAt = floorPose(using.root)
			place, viewmodel.right = plantPose(progress, floorAt or FLOOR_AT)
			if floorAt then -- out of the side of the view, so it goes in right where it will be
				viewmodel.aim = smooth((progress - CODE_TO) / (1 - CODE_TO) / 0.35)
			end
		else
			viewmodel.aim = nil
		end
		ViewmodelController:pivotTo(viewmodel, camera.CFrame * place * lowered * moved)
	end
	updateKit(dt, time)

	-- the bomb's time left goes in the clock at the top (TopBar); the banner is for what just happened
	local planted = now ~= nil and now.phase == "planted"
	BombHud.left = if planted then math.max(endsAt - time, 0) else nil
	BombHud.banner(if time < noticeUntil then notice else nil, noticeColor)

	-- in the middle: what holding the button does, and how far along it is
	local current = using
	local kind = if current then current.kind else available(livingRoot())
	local other = BombController.other
	if other then
		BombHud.prompt(other.text)
		BombHud.progress(other.part)
	elseif current then
		local total = if current.kind == "plant" then Config.PlantTime else Config.DefuseTime
		BombHud.prompt(if current.kind == "plant" then "PLANTING" else "DEFUSING")
		BombHud.progress(math.clamp((time - current.since) / total, 0, 1))
	else
		BombHud.prompt(if kind == "plant" then `HOLD {Keybinds.label("Use")} TO PLANT THE BOMB` elseif kind then `HOLD {Keybinds.label("Use")} TO DEFUSE THE BOMB` else nil)
		BombHud.progress(nil)
	end
end

---------------------------------------------------------------------

local function action(context: InputContext, name: string, keys: { string | Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	for _, key in keys do
		Keybinds.binding(key, new)
	end
	new.Parent = context
	new.Pressed:Connect(function()
		begin(new)
	end)
	new.Released:Connect(function()
		if using and using.input == new then
			letGo()
		end
	end)
	return new
end

local function welcome()
	if isOn("Attackers") then
		notify("ATTACKERS  ·  PLANT THE BOMB ON A SITE", RED)
	elseif isOn("Defenders") then
		notify("DEFENDERS  ·  PROTECT THE SITES", BLUE)
	end
end

function BombController.init(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker = Networker.client.new("BombService", self)
end

function BombController.start(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	Audio.keep({ "BombPlanted" }) -- not a moment late
	local context = Instance.new("InputContext")
	context.Name = "BombContext"
	action(context, "Use", { "Use", Enum.KeyCode.DPadUp })
	context.Parent = script
	MouseController:onChanged(function(free)
		if free then
			letGo()
		end
	end)

	CollectionService:GetInstanceAddedSignal("DroppedBomb"):Connect(addFloating)
	for _, part in CollectionService:GetTagged("DroppedBomb") do
		addFloating(part)
	end

	welcome()
	player:GetPropertyChangedSignal("Team"):Connect(welcome)
	self.networker:fire("ready")
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
	RunService:BindToRenderStep("BombController", Enum.RenderPriority.Camera.Value + 5, update)
end

return BombController
