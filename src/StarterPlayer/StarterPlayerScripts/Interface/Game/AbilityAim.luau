-- The player's side of the abilities (AgentAbilities and AbilityService on the server decide everything).
-- Q or E takes an ability out like a gadget: the weapon goes away and an orb sits in the hand while its
-- aiming preview shows. The left button uses it (Scan: hold to charge, let go to send it), the right button,
-- the same key again or taking out a weapon puts it away. The Stim Pistol (Soothe) stays out until its darts are
-- gone (StimPistol draws it and reloads it). Flame Armor goes off on the key, and so does the Grapple (GrappleController), whose key also lets go. Fire Crackers and the Airstrike open a map instead: the left button marks spots on it, the right launches them.
-- Also: the warp of a Voltage Rift, the Dropcam (E looks through it; then F drops it, G sets it off, the mouse
-- looks around and steers it), being scanned, steering a Flame Wall (hold the button and look), Flame
-- Armor's flash and time left, the earthquake shaking our view, and what the HUD says about each key.
-- While an ability is in use the player has the local attribute UsingAbility, and GunController won't fire.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Held = require(Shared:WaitForChild("Held"))
local Config = require(Shared:WaitForChild("AbilityConfig"))
local AbilityLooks = require(Shared:WaitForChild("AbilityLooks"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local Aim = require(Shared:WaitForChild("AbilityAim"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Look = require(Shared:WaitForChild("Look"))
local Sensitivity = require(Shared:WaitForChild("Sensitivity"))
local SightWalls = require(Shared:WaitForChild("SightWalls"))
local StimBoost = require(Shared:WaitForChild("StimBoost"))
local NoiseOverlay = require(script.Parent.NoiseOverlay)
local Minimap = require(script.Parent.Minimap)
local StimPistol = require(script.Parent.StimPistol)
local ControlHints = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))

local Controllers = script.Parent.Parent.Parent:WaitForChild("Controllers")
local BodyViewController = require(Controllers:WaitForChild("BodyViewController"))
local MouseController = require(Controllers:WaitForChild("MouseController"))
local ViewmodelController = require(Controllers:WaitForChild("ViewmodelController"))
local GrappleController = require(Controllers:WaitForChild("GrappleController"))
local RoundController = require(Controllers:WaitForChild("RoundController"))

local player = Players.LocalPlayer

local NAMES = {
	Rift = "VOLTAGE RIFT",
	Shock = "SHOCK",
	FlameArmor = "FLAME ARMOR",
	WaterWall = "WATER WALL",
	Soothe = "STIM PISTOL",
	Crackers = "FIRE CRACKERS",
	Airstrike = "AIRSTRIKE",
	Dropcam = "DROPCAM",
	Mud = "MUD PUDDLE",
	Scan = "SCAN",
	FlameWall = "FLAME WALL",
	Breach = "BREACH",
	Grapple = "GRAPPLE",
	Graverob = "GRAVEROB",
	Coffin = "COFFIN",
	Eye = "EYE",
	Experience = "EXPERIENCE",
	Shroud = "SHROUD",
	Fog = "GROUND FOG",
}
local INSTANT = { FlameArmor = true, Graverob = true, Experience = true } -- go off on the key, no orb
local OLD = { Breach = true } -- one use a charge; aimed only by where you look
local ORB_COLORS = {
	Rift = Color3.fromHex("00D9FF"),
	Shock = Color3.fromHex("FFE23D"),
	WaterWall = Color3.fromHex("33E6FF"),
	Crackers = Color3.fromHex("FF7829"),
	Airstrike = Color3.fromHex("FF3B30"),
	Shroud = Color3.fromHex("9A9CA3"),
	Dropcam = Color3.fromHex("36E4FF"),
	Mud = Color3.fromHex("8C7560"),
	Scan = Color3.fromHex("A9825A"),
	FlameWall = Color3.fromHex("FF7A1A"),
}
local GUIDE = Color3.fromRGB(232, 236, 240) -- every preview: a faded white
local GUIDE_SEE = 0.55 -- how see-through they are
local LINE = 0.12 -- studs across their lines
local BAD = Color3.fromRGB(255, 70, 70)
local CRACK = GUIDE
local MAPPED: { [string]: any } = { Crackers = Config.Crackers, Airstrike = Config.Airstrike, Shroud = Config.Shroud } -- placed from a map seen from above, not aimed at the world
local MAP_WIDE = 2.3 -- the map is this many times as wide as what is placed on it reaches, with us in the middle
local MAP_FOV = 8 -- narrow and far away, so there is next to no perspective
local MAP_CEILING = 9 -- on the map, what starts this far above the floor is left out: roofs
local MAP_RISE = 14 -- and what counts as on top of it, a catwalk or a crate, goes up this far
local ARMOR = Color3.fromHex("FFAD21")
local ARMOR_DEEP = Color3.fromHex("FF5A16")
local WATER = Color3.fromHex("33E6FF")
local WATER_DEEP = Color3.fromHex("1673D6")
local ARMOR_RELIT = Color3.fromHex("FFC47A") -- an orb shot: a bright, light orange flash
local QUAKE_ANGLE = 0.8 -- degrees the earthquake shakes our view by
local SCAN_OUTLINE = Color3.fromHex("FF6045")
local SCAN_SEEN = Color3.fromHex("FFE14D") -- the outline on someone our scan caught
local HELD = CFrame.new(0.45, -0.85, -2) * CFrame.Angles(math.rad(12), math.rad(3), math.rad(-3)) -- the orb, in camera space
-- The Voltage Rift is aimed through a triangle of the hands held up in front of the face: fingertips together at the
-- top, thumbs together at the bottom, the backs of the hands to us. Nothing is held.
-- The hands lean in at 42 degrees, one each side of the screen, framing the middle.
local RIFT_HELD = CFrame.new(0, 0.05, -1.4)
local RIFT_TILT = math.rad(42)
local HANDS = {} -- (in one table: a script can only have so many locals)
HANDS.RiftRight = ViewmodelController.gripPose(
	Vector3.new(1.15, -0.1, 0),
	Vector3.new(math.sin(RIFT_TILT), -math.cos(RIFT_TILT), 0.15),
	Vector3.new(-1, 0, 0)
)
HANDS.RiftLeft = ViewmodelController.gripPose(
	Vector3.new(-1.15, -0.1, 0),
	Vector3.new(-math.sin(RIFT_TILT), -math.cos(RIFT_TILT), 0.15),
	Vector3.new(1, 0, 0)
)
HANDS.Right = ViewmodelController.gripPose(Vector3.new(0.5, 0.05, 0.05), Vector3.new(0.35, -0.6, 0.8), Vector3.new(-0.2, 1, 0.5))
HANDS.Left = ViewmodelController.gripPose(Vector3.new(-0.5, 0.05, 0.05), Vector3.new(-0.35, -0.6, 0.8), Vector3.new(0.2, 1, 0.5))
-- What is held in the right hand alone: Size, this times how big it is; Face, the way it is turned; Hand, where the palm
-- is on it; At, where it is, in camera space. Look: what it is, of GadgetLooks.
type Hold = { Size: number, Face: CFrame, Hand: CFrame, At: CFrame, Look: string? }
local PALM = CFrame.new(0.5, -0.7, -1.9) * CFrame.Angles(math.rad(10), math.rad(3), 0)
local HOLDS: { [string]: Hold } = {
	Shock = { -- flat on the palm, its coil up and toward us
		Size = 0.62,
		Face = CFrame.lookAlong(Vector3.zero, Vector3.new(-0.1, 0.75, 0.65), Vector3.new(0, 0.65, -0.75)),
		Hand = ViewmodelController.gripPose(Vector3.new(0.36, -0.08, 0.12), Vector3.new(0.4, -0.5, 0.8), Vector3.new(-0.4, 0.9, 0.35)),
		At = CFrame.new(0.48, -0.75, -1.9) * CFrame.Angles(math.rad(10), math.rad(3), 0),
	},
	Dropcam = { -- by its side, its back ahead, to go on a wall
		Size = 0.6,
		Face = CFrame.Angles(math.rad(-8), math.rad(162), 0),
		Hand = ViewmodelController.gripPose(Vector3.new(0.28, -0.1, 0.05), Vector3.new(0.35, -0.55, 0.8), Vector3.new(-0.2, 1, 0.4)),
		At = CFrame.new(0.55, -0.75, -1.9) * CFrame.Angles(math.rad(10), math.rad(3), 0),
	},
	Fog = { -- stood on the palm
		Size = 0.62,
		Face = CFrame.Angles(math.rad(-6), math.rad(25), 0),
		Hand = ViewmodelController.gripPose(Vector3.new(0.34, 0.2, 0.06), Vector3.new(0.4, -0.5, 0.8), Vector3.new(-0.3, 1, 0.3)),
		At = CFrame.new(0.5, -1.05, -1.95) * CFrame.Angles(math.rad(10), math.rad(3), 0),
	},
	Rock = { -- resting in the hand (Mud and Scan)
		Size = 0.62,
		Face = CFrame.Angles(0.4, 0.8, 0),
		Hand = ViewmodelController.gripPose(Vector3.new(0.22, -0.2, 0.1), Vector3.new(0.35, -0.5, 0.85), Vector3.new(-0.6, 0.6, 0.35)),
		At = PALM,
	},
	FlameWall = {
		Size = 0.62,
		Face = CFrame.identity,
		Hand = ViewmodelController.gripPose(Vector3.new(0.24, -0.2, 0.1), Vector3.new(0.35, -0.5, 0.85), Vector3.new(-0.6, 0.6, 0.35)),
		At = PALM,
	},
}
HOLDS.Mud, HOLDS.Scan = HOLDS.Rock, HOLDS.Rock
HOLDS.Shroud = { -- a smoke grenade, stood in the hand
	Look = "Smoke",
	Size = 0.75,
	Face = CFrame.Angles(math.rad(-6), math.rad(20), math.rad(4)),
	Hand = ViewmodelController.gripPose(Vector3.new(0.22, -0.02, 0.06), Vector3.new(0.4, -0.5, 0.8), Vector3.new(-0.3, 1, 0.3)),
	At = CFrame.new(0.5, -0.85, -1.9) * CFrame.Angles(math.rad(10), math.rad(3), 0),
}
HOLDS.Airstrike = { -- the radio it is called in on, its screen to us
	Look = "StrikeRadio",
	Size = 0.85,
	Face = CFrame.Angles(math.rad(-8), math.rad(-14), 0),
	Hand = ViewmodelController.gripPose(Vector3.new(0.3, -0.24, -0.05), Vector3.new(0.4, -0.5, 0.8), Vector3.new(-0.2, 1, 0.3)),
	At = CFrame.new(0.42, -0.75, -1.75) * CFrame.Angles(math.rad(10), math.rad(3), 0),
}
HOLDS.Crackers = { -- the bundle, its fuse up
	Look = "FireCrackers",
	Size = 0.75,
	Face = CFrame.Angles(math.rad(-6), math.rad(25), 0),
	Hand = ViewmodelController.gripPose(Vector3.new(0.3, -0.16, 0.02), Vector3.new(0.45, -0.5, 0.75), Vector3.new(-0.3, 1, 0.3)),
	At = CFrame.new(0.5, -0.85, -1.9) * CFrame.Angles(math.rad(10), math.rad(3), 0),
}
HOLDS.Coffin = { -- a skull on the palm, looking back at us
	Look = "Skull",
	Size = 0.8,
	Face = CFrame.Angles(math.rad(-22), math.rad(166), 0),
	Hand = ViewmodelController.gripPose(Vector3.new(0.12, -0.34, 0.06), Vector3.new(0.4, -0.4, 0.85), Vector3.new(0.7, 0.7, 0.1)),
	At = CFrame.new(0.48, -0.8, -1.85) * CFrame.Angles(math.rad(10), math.rad(3), 0),
}
HOLDS.Eye = { -- the little ghost, over the palm
	Look = "GhostOrb",
	Size = 0.55,
	Face = CFrame.Angles(math.rad(-22), math.rad(160), 0),
	Hand = ViewmodelController.gripPose(Vector3.new(0.12, -0.42, 0.06), Vector3.new(0.4, -0.4, 0.85), Vector3.new(0.7, 0.7, 0.1)),
	At = CFrame.new(0.48, -0.65, -1.9) * CFrame.Angles(math.rad(10), math.rad(3), 0),
}
local STEER_EVERY = 0.05

local AbilityAim = {}

local send: (...any) -> () = function() end

-- the ability in hand
type Held = { key: string, name: string, previous: Tool?, charging: number? }
local held: Held? = nil
local orbView: any = nil
-- what is in hand comes up when taken out, sways and bobs, the same as a gun being drawn (GunConfig's Springs)
local ORB_SPRINGS = {
	Sway = { Speed = 12, Damping = 0.5 },
	Move = { Speed = 10, Damping = 0.5 },
	Jump = { Speed = 11, Damping = 0.25 },
	Walk = { Speed = 9, Damping = 0.8 },
	Equip = { Speed = 14, Damping = 0.6 },
}
local orbMotion: any = nil
local shockHold: boolean? = nil -- Shock: held down to throw (false, left) or lob (true, right); it goes on letting go
local shockSince = 0 -- when it was pressed: the arm draws back (overhand to throw, underhand to lob)
local shockRelease: number? = nil -- when it was let go: the arm swings through, and it leaves the hand at the end
local orbSpark: BasePart? = nil -- the Shock's electricity on the gadget in our hand, in the world (none shows in the viewmodel)
local SHOCK_WIND, SHOCK_SWING = 0.18, 0.12
local SHOCK_FIRST = 0.12 -- its particles, this times the Shock's size, in front of the camera
local MUD_FIRST = 0.4 -- the rock's dust and pebbles, this times as made, in front of the camera
local THROWN = { Shock = true, Mud = true } -- held down to wind up, thrown on letting go
local SWING = {} -- (in one table: a script can only have so many locals)
SWING.OverBack = CFrame.new(0.2, 0.6, 0.55) * CFrame.Angles(math.rad(40), 0, math.rad(-12))
SWING.OverOut = CFrame.new(-0.15, -0.25, -0.7) * CFrame.Angles(math.rad(-45), 0, math.rad(8))
SWING.UnderBack = CFrame.new(0.15, -0.55, 0.5) * CFrame.Angles(math.rad(-40), 0, 0)
SWING.UnderOut = CFrame.new(-0.05, 0.3, -0.7) * CFrame.Angles(math.rad(35), 0, 0)
-- the Flame Wall's ball going out of our hand: rolled like a bowling ball, back and down, then forward low along
-- the floor, let go of near the bottom
local TOSS_TIME = 0.45
local tossView: any = nil
local tossStart = 0
-- after a Flame Wall, the weapon it was out instead of comes back once the flame has run out (FlameWallOut)
local wallTool: Tool? = nil
local wallSince = 0
local wallFree = false -- let go of the button: the weapon comes back once the toss is done, not with the flame
local wallWait = TOSS_TIME -- seconds after the toss the weapon comes back, once free
-- the Scan's rock is lobbed underhand onto the ground in front instead, and the weapon only comes back
-- once it has cracked
local SCAN_BACK = 0.75
local tossSlam = false
local tossSpark: BasePart? = nil -- the rock in front of the camera, going with the hand until let go
local target: { any }? = nil -- what using it now would send, if it may go there
local preview: Folder? = nil
local waitRelease = false -- the button that used it is still down
local warpingUntil = 0
local riftTool: Tool? = nil -- the weapon put away for a Voltage Rift, and when it comes back out
local riftBack = 0
local nudged: { [string]: number } = {} -- a key pressed while it can't be used: the HUD shows why, for a moment
local using = false
local useContext: InputContext

-- Dropcam
local cam: BasePart? = nil
local camMode: string? = nil
local camEnds: number? = nil
local viewing = false
local viewPrevious: Tool? = nil
local lensYaw = 0
local lookYaw, lookPitch = 0, 0
local sentYaw = 0
local nextSteer = 0
local overlay: ScreenGui? = nil
local camHint: any = nil -- ControlHints, while we aren't looking through it
local feedHint: any = nil -- and while we are
local lamps: { Frame } = {}
local viewContext: InputContext
local camWant = false -- E pressed (or it dropped) before its part reached us: look through it once it does
local nextFind = 0

-- The map Fire Crackers and the Airstrike are placed on
local mapped: any = Config.Crackers -- the one being placed: its part of AbilityConfig
local function span(): number -- studs across the map
	return mapped.Reach * MAP_WIDE
end
type Mark = {
	position: Vector3, -- where it will land
	want: Vector3, -- where it was put: further off than it reaches now, it lands as near that as it can
	span: { number }, -- the level, rise and ceiling of the map it was put on
	ok: boolean,
	why: string?,
}
type Hover = { position: Vector3, span: { number }, ok: boolean, why: string?, over: number? }
local mapGui: ScreenGui? = nil
local mapPanel: Frame? = nil
local mapCamera: Camera? = nil
local mapParts: { { part: BasePart, bottom: number, transparency: number } } = {}
local levels: { number } = {} -- the heights of the map's floors, lowest first
local clippedAt: number? = nil
local marks: { Mark } = {} -- in the order they were marked
local markFrames: { Frame } = {}
local floorRows: { TextLabel } = {}
local rowLevel: { [TextLabel]: number } = {}
local levelShift = 0 -- floors up (+) or down (-) from the one we are on
local oneLevel = false -- a floor was picked from the list: only what is on that one, not what is on top
local ALL = 0 -- the row of the floor list for everything
local hover: Hover? = nil
local mapNote = ""
local mapNoteUntil = 0
local mapHints: any = nil -- ControlHints
-- our own cursor on the map, in screen pixels: the mouse stays locked and moves this instead, so the
-- targeting circle is always right on it, and it starts in the middle (on us)
local mapCursor: Vector2? = nil
local mapView: CFrame? = nil -- the way the view faced when the map opened; it stays so
local mapIcon = true -- whether the mouse icon was showing before

-- Flame Wall: the flame we are steering, while the button stays down
type Steering = {
	key: string,
	ends: number,
	from: Vector3, -- the hand it left
	heading: Vector3, -- the way it is going, as far as we can see
	ball: BasePart?, -- the server's (invisible) ball, once it is here
	at: Vector3, -- where that was when we last looked
	run: number, -- studs it has run along the floor
	over: boolean, -- it has run out
}
local steering: Steering? = nil
local nextWallSteer = 0
local heldHint: any = nil -- ControlHints

-- Flame Armor
-- how much is left in our Water Wall and in our fog's canister (updateWater), as the server has it on us (Left, On)
type Meter = { Left: string, On: string, Supply: number, Least: number, panel: Frame? }
local meters: { [string]: Meter } = {
	WaterWall = { Left = "WaterLeft", On = "WaterUp", Supply = Config.WaterWall.Supply, Least = Config.WaterWall.Least },
	Fog = { Left = "FogLeft", On = "FogOn", Supply = Config.Fog.Supply, Least = Config.Fog.Least },
}
local armorGui: ScreenGui? = nil
local armorSeen: number? = nil -- its FlameArmorUntil, while it is on

-- the earthquake
local quakeStrength = 0 -- 0 to 1
local quakeShaken = Vector2.zero -- degrees it has the view turned by now

-- being scanned
local scannedGui: ScreenGui? = nil
local scannedUntil = 0

local function living(): (Model?, Humanoid?, BasePart?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root or not head then
		return nil
	end
	return character, humanoid, root, head
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Whether the buy phase holds `name` back. The Dropcam can always be put up, some things put down (AnyoneEarly) and by
-- defenders some more (AbilityService: it does nothing until the phase is over).
local function heldBack(name: any): boolean
	if name == "Dropcam" or not RoundController:isBuying() or (type(name) == "string" and Config.AnyoneEarly[name]) then
		return false
	end
	local team = player.Team
	return not (type(name) == "string" and Config.PlacedEarly[name] and team ~= nil and team.Name == "Defenders")
end

-- Bought (or paid for this round) and off cooldown, or free for testing (the freeabilities command). Never in
-- the buy phase, but for the Dropcam (AbilityService holds the rest back then, free ones too), and what is placed from a
-- map: that can be opened and marked, only not launched (launchMarks).
local function ready(key: string): boolean
	local name = player:GetAttribute("Ability" .. key)
	if not MAPPED[name] and heldBack(name) then
		return false
	end
	if player:GetAttribute("FreeAbilities") then
		return true
	end
	local paid = ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0 or player:GetAttribute("Owned" .. key) == true
	return paid and now() >= ((player:GetAttribute("Cooldown" .. key) or 0) :: number)
end

-- Where an ability starts from, and which way.
local function aimRay(): (Vector3, Vector3)
	local camera = workspace.CurrentCamera
	local _, _, _, head = living()
	local origin = camera.CFrame.Position
	if head and (origin - head.Position).Magnitude > 6 then
		origin = head.Position
	end
	return origin, camera.CFrame.LookVector
end

local function playSound(name: string, volume: number, pitch: number)
	Audio.play("Aiming", nil, { Sound = name, Volume = volume, Speed = pitch })
end

function AbilityAim.connect(fire: (...any) -> ())
	send = fire
end

-- For the AbilityTest screen: asks for the ability called `name` on Q or E.
function AbilityAim.choose(key: string, name: string)
	send("pick", key, name)
end

-- For the AbilityTest screen: asks for a gadget (Drone, C4...), straight into the hand.
function AbilityAim.testGadget(item: string)
	send("testGadget", item)
end

-- What an ability is called on screen.
function AbilityAim.nameOf(name: string): string
	return NAMES[name] or string.upper(name)
end

function AbilityAim.handles(name: string?): boolean
	return name ~= nil and NAMES[name] ~= nil
end

---------------------------------------------------------------------
-- The preview, drawn only for us
---------------------------------------------------------------------
-- Where the Rift would open its exit: the Portal made in Studio, see-through. It is kept between frames (the
-- preview is rebuilt each frame, and the particles would never get going), moved to the spot, and switched off
-- when there is none.
local RIFT_MARKER_FADE = 0.55 -- how much more see-through than the real one
local riftMarker: BasePart? = nil
local riftMarkerOn = false

local function fadeSequence(sequence: NumberSequence): NumberSequence
	local points = {}
	for _, point in sequence.Keypoints do
		local value = point.Value + (1 - point.Value) * RIFT_MARKER_FADE
		table.insert(points, NumberSequenceKeypoint.new(point.Time, value, point.Envelope))
	end
	return NumberSequence.new(points)
end

local function showRiftMarker(frame: CFrame?)
	if not frame then
		-- gone at once: the particles already out are cleared too, not left fading
		if riftMarker and riftMarkerOn then
			riftMarkerOn = false
			for _, item in riftMarker:GetDescendants() do
				if item:IsA("ParticleEmitter") then
					item.Enabled = false
					item:Clear()
				elseif item:IsA("Trail") then
					item.Enabled = false
					item:Clear()
				elseif item:IsA("Beam") or item:IsA("Light") then
					item.Enabled = false
				end
			end
		end
		return
	end
	if not riftMarker or not riftMarker.Parent then
		local template = AbilityLooks.get("Portal", "Portal")
		if not (template and template:IsA("BasePart")) then
			return
		end
		local made = template:Clone()
		for _, item in made:GetDescendants() do
			if item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") then
				item.Transparency = fadeSequence(item.Transparency)
				item.Color = ColorSequence.new(GUIDE)
			elseif item:IsA("Light") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
			end
		end
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
		made.Name = "RiftMarker"
		made.Parent = workspace.CurrentCamera
		riftMarker = made
		riftMarkerOn = false
	end
	local marker = riftMarker :: BasePart
	marker.CFrame = frame
	if not riftMarkerOn then
		riftMarkerOn = true
		for _, item in marker:GetDescendants() do
			if item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Light") then
				item.Enabled = true
			end
		end
	end
end

-- `keepMarker` is for the rebuild each frame: the Rift's marker is only moved, not taken away and put back.
local function clearPreview(keepMarker: boolean?)
	if not keepMarker then
		showRiftMarker(nil)
		Minimap.clearPreview()
	end
	if preview then
		preview:Destroy()
		preview = nil
	end
	target = nil
end

local function ghost(props: { [string]: any }): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	new.Color = GUIDE
	new.Transparency = GUIDE_SEE
	for key, value in props do
		(new :: any)[key] = value
	end
	new.Parent = preview
	return new
end

-- A full line from a to b, flat on its side.
local function line(a: Vector3, b: Vector3, width: number?)
	local way = b - a
	if way.Magnitude > 1e-3 then
		ghost({ Size = Vector3.new(width or LINE, 0.05, way.Magnitude), CFrame = CFrame.lookAlong((a + b) / 2, way.Unit, if math.abs(way.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis) })
	end
end

-- A gadget's own model (the Dropcam, the canister), all in the preview's white, copied each time.
local ghosts: { [string]: MeshPart } = {}
local function gadgetGhost(name: string, frame: CFrame, size: Vector3?, which: number?)
	if not ghosts[name] then
		local model = GadgetLooks.model(name)
		if not model then
			ghost({ Size = Vector3.new(0.9, 0.8, 0.7), CFrame = frame })
			return
		end
		model:ClearAllChildren()
		model.TextureID = ""
		model.Color, model.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
		model.Transparency, model.CastShadow, model.Anchored = 0.35, false, true
		ghosts[name] = model
	end
	local copy = ghosts[name]:Clone()
	if size then
		GadgetLooks.coffin(copy, frame, size, which or 1)
	else
		copy:PivotTo(frame)
	end
	copy.Parent = preview
end

local function ring(at: Vector3, radius: number, color: Color3, transparency: number?)
	local anchor = ghost({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	local adorn = Instance.new("CylinderHandleAdornment")
	adorn.Adornee = anchor
	adorn.Radius = radius
	adorn.InnerRadius = math.max(radius - math.clamp(radius * 0.08, LINE, 0.25), 0)
	adorn.Height = 0.06
	adorn.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	adorn.Color3 = color
	adorn.Transparency = transparency or GUIDE_SEE
	adorn.Parent = anchor
end

local function disc(at: Vector3, normal: Vector3, radius: number, color: Color3)
	ghost({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, radius * 2, radius * 2),
		CFrame = CFrame.lookAlong(at + normal * 0.05, normal) * CFrame.Angles(0, math.pi / 2, 0),
		Color = color,
	})
end

local function label(at: Vector3, text: string)
	local holder = ghost({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at + Vector3.yAxis * 1.5), Transparency = 1 })
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(140, 24)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	local words = Instance.new("TextLabel")
	words.Size = UDim2.fromScale(1, 1)
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.GothamBold
	words.TextScaled = true
	words.TextColor3 = BAD
	words.TextStrokeTransparency = 0.3
	words.Text = text
	words.Parent = board
	board.Parent = holder
end

-- An X on the floor where it can't go, and why not.
local function crossed(at: Vector3, why: string)
	for _, angle in { 45, -45 } do
		ghost({ Size = Vector3.new(0.25, 0.06, 2.4), CFrame = CFrame.new(at + Vector3.yAxis * 0.06) * CFrame.Angles(0, math.rad(angle), 0) })
	end
	label(at, why)
end

-- Where a flame comes out of the hand (as AgentAbilities has it).
local function flameHand(root: BasePart): Vector3
	local hand = root.Parent and root.Parent:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		return (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.35, 0)).Position
	end
	return root.Position
end

-- The line a Flame Wall will burn along: full, down off edges and round bends, with a bar across where it stops.
local function flameLine(points: { Vector3 })
	if #points < 2 then
		return
	end
	local up = Vector3.yAxis * 0.06
	local from = points[1]
	for i = 2, #points do
		-- the points in between are left out while it runs straight on
		local after = points[i + 1]
		local way = points[i] - from
		if after and way.Magnitude > 1e-3 and (after - points[i]).Magnitude > 1e-3 and way.Unit:Dot((after - points[i]).Unit) > 0.9995 then
			continue
		end
		line(from + up, points[i] + up, 0.25)
		from = points[i]
	end
	local last = points[#points]
	local along = Aim.flat(last - points[#points - 1])
	if along then
		local across = along:Cross(Vector3.yAxis).Unit * 1.2
		line(last + up - across, last + up + across, 0.25)
	end
	Minimap.preview(points[1], last, GUIDE) -- and on the map
end

local riftAt, riftSpot = 0, nil :: Vector3? -- the Rift's pick, and when it was last worked out

-- Rebuilds the preview for this frame; sets `target` when using it now would work.
local function drawPreview(name: string)
	clearPreview(true)
	local _, humanoid, root, head = living()
	if not root or not head then
		showRiftMarker(nil)
		return
	end
	local markerShown = false
	local folder = Instance.new("Folder")
	folder.Name = "AbilityPreview"
	folder.Parent = workspace.CurrentCamera
	preview = folder
	local origin, direction = aimRay()
	local feet = Aim.feet(root, humanoid)

	if name == "Rift" then
		-- the furthest one that works where they look (no need to aim at the ground); nothing is shown for a
		-- spot that wouldn't work. Worked out a few times a second, it is a lot of checks.
		if os.clock() >= riftAt then
			riftAt = os.clock() + 0.05
			riftSpot = Aim.riftBest(origin, direction, feet, head.Position)
		end
		local landing = riftSpot
		local ok = landing ~= nil
		ring(feet + Vector3.yAxis * 0.05, Config.Rift.Range, GUIDE, 0.75) -- how far it reaches
		local at = landing
		if at then
			-- the exit portal, see-through, where the server will open it (AgentAbilities: landing + 3.4 up, facing
			-- the way they look)
			local flat = Vector3.new(direction.X, 0, direction.Z)
			if flat.Magnitude < 1e-3 then
				flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			end
			showRiftMarker(CFrame.lookAlong(at + Vector3.yAxis * 3.4, flat.Unit))
			markerShown = true
			if not riftMarker then -- no Portal made in Studio: the old marker
				disc(at, Vector3.yAxis, 1.4, GUIDE)
				ghost({ Size = Vector3.new(0.12, 5, 0.12), CFrame = CFrame.new(at + Vector3.yAxis * 2.5) })
			end
		end
		target = if ok then { landing } else nil
	elseif name == "Shock" then
		-- thrown like a grenade, nothing shown (throwShock)
		target = { origin, direction }
	elseif MAPPED[name] then
		-- placed on the map; on the floor itself, for us only, where each mark and the cursor are
		for _, mark in marks do
			ring(mark.position + Vector3.yAxis * 0.05, MAPPED[name].Radius, if mark.ok then GUIDE else BAD, 0.35)
			Minimap.previewRing(mark.position, MAPPED[name].Radius, if mark.ok then GUIDE else BAD)
		end
		local spot = hover
		if spot and spot.ok and not spot.over then
			ring(spot.position + Vector3.yAxis * 0.05, MAPPED[name].Radius, GUIDE, 0.7)
			Minimap.previewRing(spot.position, MAPPED[name].Radius, GUIDE)
		end
	elseif name == "WaterWall" then
		local level = Aim.flat(direction)
		if level then
			local ground = Aim.below(feet + Vector3.yAxis * 0.5, 4)
			local base = (if ground then ground.Position else feet) + level * 1
			local length = Config.WaterWall.Length -- all of it: it comes from above, through walls
			local low = base + Vector3.yAxis * 0.06
			local across = level:Cross(Vector3.yAxis).Unit * 1.2
			line(low, low + level * length, 0.25)
			line(low + level * length - across, low + level * length + across, 0.25) -- where it stops
			Minimap.preview(base, base + level * length, GUIDE) -- and on the map
			target = { origin, direction }
		end
	elseif name == "Fog" then
		local spot = Aim.standSpot(origin, direction, Config.Fog.Reach)
		if spot then
			gadgetGhost("FogCanister", CFrame.lookAlong(spot, Aim.flat(direction) or Vector3.zAxis)) -- where it will stand
			ring(spot + Vector3.yAxis * 0.08, Config.Fog.Radius, GUIDE, 0.35) -- and how far the fog gets, here and on the map
			Minimap.preview(feet, spot, GUIDE)
			Minimap.previewRing(spot, Config.Fog.Radius, GUIDE)
			target = { origin, direction }
		end
	elseif name == "Coffin" then
		local foot, size = Aim.coffinSpot(origin, direction, root.CFrame.LookVector)
		if foot then
			for which = 1, GadgetLooks.COFFINS do
				gadgetGhost("CoffinWall", foot, size, which)
			end
			local half = foot.RightVector * size.X / 2
			Minimap.preview(foot.Position - half, foot.Position + half, GUIDE)
			target = { origin, direction }
		end
	elseif name == "Eye" then
		-- the way it floats, as far as the first wall
		local way = direction * Config.Eye.Speed * Config.Eye.Time
		local wall = workspace:Spherecast(origin, 0.6, way, Aim.params())
		local far = origin + direction * (if wall then math.max(wall.Distance - 0.2, 0) else way.Magnitude)
		line(origin + direction * 2 - Vector3.yAxis * 0.6, far, 0.08)
		gadgetGhost("GhostOrb", CFrame.lookAlong(far, direction))
		Minimap.preview(feet, far, GUIDE)
		Minimap.previewRing(far, Config.Eye.Reach, GUIDE)
		target = { origin, direction }
	elseif name == "Dropcam" then
		local hit = Aim.wall(origin, direction, Config.Dropcam.Reach)
		if hit then
			local mount = Aim.mount(hit)
			gadgetGhost("Dropcam", mount) -- the camera itself, as it will sit there
			local below = Aim.below(mount.Position, 80)
			if below then -- and where it will land, once it is dropped
				ring(below.Position + below.Normal * 0.05, 0.8, GUIDE)
				line(mount.Position - Vector3.yAxis * 0.5, below.Position, 0.06)
			end
			target = { origin, direction }
		else
			local miss = workspace:Raycast(origin, direction * Config.Dropcam.Reach, Aim.params())
			if miss then
				label(miss.Position, "NOT A WALL")
			end
		end
	elseif name == "Mud" then
		local points, floor, why = Aim.mudPath(origin, direction)
		-- one line all the way
		local from = points[math.min(2, #points)]
		for i = 4, #points + 1, 2 do
			local to = points[math.min(i, #points)]
			line(from, to)
			from = to
		end
		if floor then
			local at = floor.Position
			ring(at + Vector3.yAxis * 0.05, 0.6, GUIDE)
			Minimap.preview(feet, at, GUIDE) -- and on the map
			Minimap.previewRing(at, Config.Mud.Radius, GUIDE)
			-- the splash area, stopping at the platform's edges
			local params = Aim.params()
			local radius = Config.Mud.Radius
			for i = 1, 40 do
				local angle = (i / 40) * math.pi * 2
				local spot = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
				local under = workspace:Raycast(spot + Vector3.yAxis, Vector3.yAxis * -2, params)
				if under and math.abs(under.Position.Y - at.Y) < 1 then
					ghost({ Size = Vector3.new(0.2, 0.05, 2 * radius * math.tan(math.pi / 40)), CFrame = CFrame.lookAlong(under.Position + Vector3.yAxis * 0.05, Vector3.new(-math.sin(angle), 0, math.cos(angle))) })
				end
			end
			target = { origin, direction }
		else
			crossed(points[#points], why or "NO LANDING")
		end
	elseif name == "Scan" then
		local level = Aim.flat(direction)
		if level then
			local charging = held and held.charging
			local range = if charging then Aim.scanRange(os.clock() - charging) else Config.Scan.MinRange
			local right = level:Cross(Vector3.yAxis).Unit
			local base = feet + Vector3.yAxis * 0.08
			-- its outline, here and on the map
			local half = right * Config.Scan.Width / 2
			local corners = { base - half, base + level * range - half, base + level * range + half, base + half }
			for i, corner in corners do
				line(corner, corners[i % 4 + 1], 0.2)
			end
			Minimap.previewBox(corners, GUIDE)
			target = { origin, direction }
		end
	elseif name == "FlameWall" then
		local level = Aim.flat(direction)
		if level then
			flameLine(Aim.flamePath(flameHand(root), level, level))
			target = { origin, direction }
		end
	end
	if not markerShown then
		showRiftMarker(nil) -- no spot that works this frame
	end
end

---------------------------------------------------------------------
-- Taking it out, using it, putting it away
---------------------------------------------------------------------
local function putAway(restore: boolean)
	local was = held
	held = nil
	shockHold = nil
	shockRelease = nil
	if orbSpark then
		orbSpark:Destroy()
		orbSpark = nil
	end
	clearPreview()
	table.clear(marks)
	levelShift = 0
	oneLevel = false
	hover = nil
	mapNote = ""
	if mapGui then
		mapGui.Enabled = false
	end
	if mapCursor then
		mapCursor = nil
		mapView = nil
		UserInputService.MouseIconEnabled = mapIcon
	end
	if orbView then
		ViewmodelController:destroy(orbView)
		orbView = nil
	end
	StimPistol.hide()
	useContext.Enabled = false
	-- back to the weapon it was out instead of
	local _, humanoid = living()
	local backpack = player:FindFirstChildOfClass("Backpack")
	if restore and was and was.previous and humanoid and was.previous.Parent == backpack then
		Held.equip(player, was.previous)
	end
end

local function cancel(restore: boolean)
	if held then
		send("cast", held.key, "cancel")
	end
	putAway(restore)
end

local function takeOut(key: string, name: string, previous: Tool?)
	local character, humanoid = living()
	if not character or not humanoid then
		return
	end
	-- taken out while the weapon is away for a Rift: this one brings it back instead
	held = { key = key, name = name, previous = previous or riftTool or Held.get(player) }
	riftTool = nil
	Held.equip(player, nil)
	if name == "Soothe" then
		StimPistol.show()
		useContext.Enabled = true
		send("cast", key, "equip")
		return
	end
	-- our own orb, in front of the camera
	local tool = Instance.new("Tool")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Ball
	handle.Size = Vector3.one * 0.7
	handle.Material = Enum.Material.Neon
	handle.Color = ORB_COLORS[name] or Color3.new(1, 1, 1)
	-- the thing itself, held as HOLDS says: the Flame Wall's ball, the Shock's gadget, the Dropcam or the rock
	local hold: Hold? = nil
	local look = if name == "FlameWall" then AbilityLooks.get("FlameWall", "Ball")
		elseif name == "Shock" then GadgetLooks.model("ShockTrap")
		elseif name == "Dropcam" then GadgetLooks.model("Dropcam")
		elseif name == "Fog" then GadgetLooks.model("FogCanister")
		elseif HOLDS[name] and HOLDS[name].Look then GadgetLooks.model(HOLDS[name].Look :: string)
		elseif name == "Mud" or name == "Scan" then AbilityLooks.get("EarthquakeGround", "HandBall")
		else nil
	if look and look:IsA("BasePart") then
		local how = HOLDS[name]
		hold = how
		handle:Destroy()
		handle = look:Clone() :: any
		handle:ClearAllChildren()
		handle.Size *= how.Size
		handle.PivotOffset = how.Face:Inverse()
		handle.Name = "Handle"
	end
	handle.Parent = tool
	-- the Water Wall's drone made in Studio, small, in its place
	local grip: BasePart = handle
	local drone = if name == "WaterWall" then AbilityLooks.get("WaterWall", "Drone") else nil
	local base = drone and drone:FindFirstChild("Base")
	if drone and base and base:IsA("BasePart") then
		handle:Destroy()
		grip = base:Clone()
		grip:ClearAllChildren()
		grip.Name = "Handle"
		grip.Parent = tool
		for _, item in drone:GetDescendants() do
			if item:IsA("BasePart") and item ~= base then
				local copy = item:Clone()
				copy:ClearAllChildren()
				copy.Parent = tool
			end
		end
	end
	-- the Water Wall's drone is held in the right hand alone too
	local oneHand = hold ~= nil or name == "WaterWall"
	local rift = name == "Rift"
	if rift then
		handle.Transparency = 1 -- nothing is held
	end
	if name == "Shock" then
		orbSpark = AbilityLooks.shock(SHOCK_FIRST, 1)
	elseif name == "Mud" or name == "Scan" then
		orbSpark = AbilityLooks.particles("EarthquakeGround", "HandBall", MUD_FIRST) -- its dust: the rock is in the hand
	end
	if orbSpark then
		orbSpark.Parent = workspace.CurrentCamera
	end
	orbView = ViewmodelController:buildItem(
		tool,
		grip,
		if grip ~= handle then 0.4 else 1,
		if rift then HANDS.RiftRight elseif hold then handle.PivotOffset * hold.Hand else HANDS.Right, -- (the hand stays put as the thing is turned)
		if rift then HANDS.RiftLeft elseif oneHand then nil :: any else HANDS.Left
	)
	tool:Destroy()
	orbMotion = ViewmodelMotion.new(ORB_SPRINGS)
	useContext.Enabled = true
	send("cast", key, "equip")
end

-- Our Water Wall drone in front of the camera, after it is posed in the hand: it floats over the hand, bobbing
-- and rocking, its propellers spinning (as everyone else sees it: HoverDroneController). The hand stays put.
local function hoverDrone(view: any)
	local t = os.clock()
	local gun = view.gun :: Model
	local float = CFrame.new(0, 0.3 + math.sin(t * 3) * 0.05, 0) * CFrame.Angles(math.sin(t * 2.1) * 0.08, 0, math.sin(t * 1.7) * 0.1)
	gun:PivotTo(gun:GetPivot() * float)
	if not view.props then
		view.props = {}
		for _, item in gun:GetChildren() do
			if item:IsA("BasePart") and item.Name == "Propeller" then
				view.props[item] = view.body.CFrame:ToObjectSpace(item.CFrame)
			end
		end
	end
	for prop, rest in view.props do
		prop.CFrame = view.body.CFrame * rest * CFrame.Angles(0, t * 30, 0)
	end
end

-- The Voltage Rift: the weapon goes away as it is used and is drawn again NoFire after coming out of the portal
-- (AbilityAim.warp sets when). If no trip comes (the server said no), it comes back after a moment anyway.

local function riftReturn(tool: Tool?)
	riftTool = tool
	riftBack = os.clock() + 1.5 -- the trip starts about 0.4 after use
	task.spawn(function()
		while os.clock() < riftBack do
			task.wait()
		end
		-- free to move again (the server lets go after the trip too; this is for when no trip came)
		local _, _, root = living()
		if root then
			root:SetAttribute("Busy", nil)
		end
		player:SetAttribute("Rifting", nil)
		if riftTool ~= tool then
			return -- something newer took over
		end
		riftTool = nil
		local _, humanoid = living()
		local backpack = player:FindFirstChildOfClass("Backpack")
		if tool and humanoid and not held and tool.Parent == backpack then
			Held.equip(player, tool) -- GunController draws it, coming up from below
		end
	end)
end

-- Called by AbilityService when the server turned the Rift down: no trip is coming, so we are let go now rather
-- than after riftReturn's wait (the weapon comes back out too).
function AbilityAim.riftDenied(_self)
	if os.clock() >= warpingUntil then
		riftBack = 0
	end
end

-- Used: the weapon comes back, but doesn't fire until the button has come up.
local function finish()
	waitRelease = true
	putAway(true)
end

-- The arm with the Shock, from where it is held: drawn back while the button is down, swung through once let go.
local function shockPose(): CFrame
	if shockHold == nil then
		return CFrame.identity
	end
	local k = math.clamp((os.clock() - shockSince) / SHOCK_WIND, 0, 1)
	local wound = CFrame.identity:Lerp(if shockHold then SWING.UnderBack else SWING.OverBack, k * k * (3 - 2 * k))
	local released = shockRelease
	if not released then
		return wound
	end
	local swing = math.clamp((os.clock() - released) / SHOCK_SWING, 0, 1)
	return wound:Lerp(if shockHold then SWING.UnderOut else SWING.OverOut, swing * swing)
end

-- Shock goes like a grenade, with nothing shown first: hold left click and let go to throw it, hold right click
-- and let go to lob it (higher and nearer). If it would stick to nothing (rare, it flies a long way) it stays in hand.
local function throwShock(lob: boolean)
	local current = held
	if not current then
		return
	end
	local origin, direction = aimRay()
	local _, hit = Aim.shockPath(origin, direction, lob)
	if not hit then
		return
	end
	send("cast", current.key, "use", origin, direction, lob)
	finish()
end

-- The Mud Puddle leaves the hand: only somewhere it can land, or it stays in hand.
local function throwMud()
	local current = held
	if not current then
		return
	end
	local origin, direction = aimRay()
	local _, floor = Aim.mudPath(origin, direction)
	if not floor then
		nudged[current.key] = os.clock() + 0.8
		return
	end
	send("cast", current.key, "use", origin, direction)
	finish()
end

---------------------------------------------------------------------
-- Fire Crackers: placed from a map
---------------------------------------------------------------------
-- Taking it out opens a map seen from above, north up, following us: the big ring is where it can go, the
-- small one under the cursor what it will hit. Left-click marks a spot (up to Marks; click a mark to take it
-- away), right-click launches one to each, in order. The floor list picks which floor of a building the
-- marks go on. The map shows only the map: never anyone on it.
local function mapText(parent: Instance, name: string, size: UDim2, position: UDim2, textSize: number, color: Color3): TextLabel
	local new = Instance.new("TextLabel")
	new.Name = name
	new.AnchorPoint = Vector2.new(0.5, 0)
	new.Size = size
	new.Position = position
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.GothamBold
	new.TextSize = textSize
	new.TextColor3 = color
	new.TextStrokeTransparency = 0.4
	new.Text = ""
	new.ZIndex = 6
	new.Parent = parent
	return new
end

local function circle(parent: Instance, color: Color3, thickness: number, fill: number): Frame
	local new = Instance.new("Frame")
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.BackgroundColor3 = color
	new.BackgroundTransparency = fill
	new.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = new
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = new
	new.Parent = parent
	return new
end

local function paint(frame: Frame, color: Color3)
	frame.BackgroundColor3 = color
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color
	end
end

-- The map's floors: the tops of big flat parts, those within a few studs of the lowest taken as one. Walls have no floor
-- on them.
local function findLevels(model: Instance)
	local tops = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local half = Aim.halfHeight(item)
			table.insert(mapParts, { part = item, bottom = item.Position.Y - half, transparency = item.Transparency })
			local area = item.Size.X * item.Size.Z
			if math.abs(item.CFrame.UpVector.Y) > 0.95 and area >= 100 and item.CanCollide and not item:FindFirstAncestor("Walls") then
				table.insert(tops, { y = item.Position.Y + half, area = area })
			end
		end
	end
	table.sort(tops, function(a, b)
		return a.y < b.y
	end)
	local groups = {}
	for _, top in tops do
		local last = groups[#groups]
		if last and top.y - last.low <= 4 then
			last.area += top.area
			if top.area > last.best then
				last.best, last.y = top.area, top.y
			end
		else
			table.insert(groups, { y = top.y, low = top.y, area = top.area, best = top.area })
		end
	end
	table.clear(levels)
	for _, group in groups do
		if group.area >= 600 then
			table.insert(levels, group.y)
		end
	end
end

local function buildMapView(model: Instance)
	local panel = mapPanel
	if not panel then
		return
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "View"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	viewport.LightColor = Color3.fromRGB(120, 120, 120)
	viewport.LightDirection = Vector3.new(-0.4, -1, -0.3)
	viewport.ZIndex = 1
	local copy = model:Clone()
	copy.Parent = viewport
	findLevels(copy)
	local camera = Instance.new("Camera")
	camera.FieldOfView = MAP_FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = panel
	mapCamera = camera
end

-- Leaves out of the picture what starts above this height, so what is under it shows.
local function clipTo(height: number)
	if clippedAt and math.abs(clippedAt - height) < 0.5 then
		return
	end
	clippedAt = height
	for _, entry in mapParts do
		entry.part.Transparency = if entry.bottom > height then 1 else entry.transparency
	end
end

-- The floor the marks go on: the one we stand on, moved up or down by the floor list (only to floors in
-- reach). Returns its height, its index in `levels` and ours.
local function pickLevel(feet: Vector3): (number, number?, number?)
	if #levels == 0 then
		return feet.Y, nil, nil
	end
	local here = 1
	for i, y in levels do
		if y <= feet.Y + 2 then
			here = i
		end
	end
	local chosen = math.clamp(here + levelShift, 1, #levels)
	while chosen ~= here and math.abs(levels[chosen] - feet.Y) > mapped.Climb do
		chosen += if chosen > here then -1 else 1
	end
	levelShift = chosen - here
	return levels[chosen], chosen, here
end

-- How far above the chosen floor things count as on it, and where what is over it starts: everything there is to stand on
-- seen from above, or only up to the next floor when one was picked from the list.
local function mapSpan(level: number, chosen: number?): (number, number)
	local above = if oneLevel and chosen then levels[chosen + 1] else nil
	if above then
		return math.min(above - 1 - level, MAP_RISE), math.min(above - 3 - level, MAP_CEILING)
	end
	return MAP_RISE, MAP_CEILING
end

local function note(words: string)
	mapNote = words
	mapNoteUntil = os.clock() + 2
end

local function markFrame(i: number): Frame
	local existing = markFrames[i]
	if existing then
		return existing
	end
	local new = circle(mapPanel :: Frame, CRACK, 2, 0.7)
	new.ZIndex = 4
	local number = mapText(new, "Number", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0), 20, Color3.new(1, 1, 1))
	number.Font = Enum.Font.GothamBlack
	number.TextColor3 = Color3.new(1, 1, 1)
	mapText(new, "Why", UDim2.fromOffset(170, 16), UDim2.new(0.5, 0, 1, 3), 13, BAD)
	markFrames[i] = new
	return new
end

local function buildMap()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PlacementMap"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.Enabled = false
	-- the world dims a little behind it
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.55
	dim.BorderSizePixel = 0
	dim.Parent = gui
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.62, 0.62)
	panel.BackgroundColor3 = Color3.new(0, 0, 0)
	panel.BackgroundTransparency = 0.25
	panel.BorderSizePixel = 0
	panel.ClipsDescendants = true
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.DominantAxis = Enum.DominantAxis.Height
	square.Parent = panel
	panel.Parent = gui
	-- the HUD's hints have a bar down each side, and so does this
	for _, side in { 0, 1 } do
		local bar = Instance.new("Frame")
		bar.Name = "Side"
		bar.AnchorPoint = Vector2.new(side, 0)
		bar.Position = UDim2.fromScale(side, 0)
		bar.Size = UDim2.new(0, 3, 1, 0)
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.BorderSizePixel = 0
		bar.ZIndex = 8
		bar.Parent = panel
	end
	mapPanel = panel
	-- where it can go
	local range = circle(panel, CRACK, 2, 0.93)
	range.Name = "Range"
	range.Position = UDim2.fromScale(0.5, 0.5)
	range.Size = UDim2.fromScale(2 / MAP_WIDE, 2 / MAP_WIDE)
	range.ZIndex = 3
	-- us, pointing the way we look
	local you = mapText(panel, "You", UDim2.fromOffset(20, 20), UDim2.fromScale(0.5, 0.5), 18, Color3.new(1, 1, 1))
	you.AnchorPoint = Vector2.new(0.5, 0.5)
	you.Text = "▲"
	-- what it will hit
	local cursor = circle(panel, CRACK, 2, 0.75)
	cursor.Name = "Cursor"
	cursor.ZIndex = 5
	local cross = mapText(cursor, "Cross", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0), 26, BAD)
	cross.Text = "✕"
	mapText(cursor, "Why", UDim2.fromOffset(170, 16), UDim2.new(0.5, 0, 1, 3), 13, BAD)
	-- the cursor itself: a dot in the middle of the circle
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(8, 8)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	dot.ZIndex = 7
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(0.5, 0)
	dotCorner.Parent = dot
	local dotEdge = Instance.new("UIStroke")
	dotEdge.Thickness = 1.5
	dotEdge.Parent = dot
	dot.Parent = cursor
	-- the floor list, top right of the map
	local floors = Instance.new("Frame")
	floors.Name = "Floors"
	floors.AnchorPoint = Vector2.new(1, 0)
	floors.Position = UDim2.new(1, -8, 0, 8)
	floors.Size = UDim2.fromOffset(130, 0)
	floors.AutomaticSize = Enum.AutomaticSize.Y
	floors.BackgroundColor3 = Color3.new(0, 0, 0)
	floors.BackgroundTransparency = 0.45
	floors.ZIndex = 6
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = floors
	floors.Parent = panel
	-- above and below the map
	local title = mapText(gui, "Title", UDim2.fromOffset(700, 26), UDim2.new(0.5, 0, 0.19, -36), 22, Color3.new(1, 1, 1))
	title.Font = Enum.Font.GothamBlack
	mapHints = ControlHints.new(gui, UDim2.new(0.5, 0, 0.81, 6))
	mapHints.frame.AnchorPoint = Vector2.new(0.5, 0)
	mapText(gui, "Note", UDim2.fromOffset(700, 20), UDim2.new(0.5, 0, 0.19, -62), 16, BAD)
	gui.Parent = player:WaitForChild("PlayerGui")
	-- while the map is up the mouse moves our cursor, not the view: after Roblox's camera and the
	-- sensitivity setting have turned it, it goes back to how it was
	RunService:BindToRenderStep("PlacementMapView", Enum.RenderPriority.Camera.Value + 120, function()
		local view = mapView
		if view then
			local camera = workspace.CurrentCamera
			camera.CFrame = CFrame.new(camera.CFrame.Position) * view
		end
	end)
	mapGui = gui
	task.spawn(function()
		local model = ReplicatedStorage:WaitForChild("MinimapMap", 120)
		if model then
			buildMapView(model)
		end
	end)
end

local function floorRow(i: number): TextLabel
	local existing = floorRows[i]
	if existing then
		return existing
	end
	local row = Instance.new("TextLabel")
	row.Size = UDim2.new(1, 0, 0, 24)
	row.BackgroundColor3 = CRACK
	row.BorderSizePixel = 0
	row.Font = Enum.Font.GothamBold
	row.TextSize = 14
	row.TextColor3 = Color3.new(1, 1, 1)
	row.ZIndex = 7
	row.Parent = (mapPanel :: Frame):FindFirstChild("Floors")
	floorRows[i] = row
	return row
end

-- Every frame: the map follows us, and the cursor, marks and words keep up.
local function updateMap()
	local gui, panel = mapGui, mapPanel
	local current = held
	local open = current ~= nil and MAPPED[current.name] ~= nil
	if gui then
		gui.Enabled = open
	end
	if not open or not gui or not panel or not current then
		return
	end
	local _, humanoid, root = living()
	if not root then
		return
	end
	local camera = workspace.CurrentCamera
	local corner, size = panel.AbsolutePosition, panel.AbsoluteSize
	if not mapCursor then
		-- just opened: the cursor starts in the middle, on us
		mapCursor = corner + size / 2
		mapView = camera.CFrame.Rotation
		mapIcon = UserInputService.MouseIconEnabled
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false
	-- the map's own sensitivity (Settings): fast, so a small move crosses it
	local moved = (mapCursor :: Vector2) + Look.cursor(Sensitivity.map)
	mapCursor = Vector2.new(math.clamp(moved.X, corner.X, corner.X + size.X), math.clamp(moved.Y, corner.Y, corner.Y + size.Y))
	mapped = MAPPED[current.name]
	local info = mapped
	local across = span()
	local feet = Aim.feet(root, humanoid)
	local level, chosen, here = pickLevel(feet)
	local rise, ceiling = mapSpan(level, chosen)
	clipTo(level + ceiling)
	local center = Vector3.new(root.Position.X, level, root.Position.Z)
	if mapCamera then
		local height = across / 2 / math.tan(math.rad(MAP_FOV / 2))
		mapCamera.CFrame = CFrame.lookAt(center + Vector3.yAxis * height, center, -Vector3.zAxis)
	end
	local function onMap(position: Vector3): UDim2
		return UDim2.fromScale(
			math.clamp(0.5 + (position.X - center.X) / across, 0.03, 0.97),
			math.clamp(0.5 + (position.Z - center.Z) / across, 0.03, 0.97)
		)
	end
	local look = camera.CFrame.LookVector
	local you = panel:FindFirstChild("You") :: TextLabel
	you.Rotation = math.deg(math.atan2(look.X, -look.Z))

	-- the marks: each stays on its spot as we move, or as near it as they reach
	for i, mark in marks do
		local ok, why = Aim.mapCheck(feet, mark.want, nil, info)
		mark.position = mark.want
		if not ok then
			local floor = Aim.mapReach(feet, mark.want.X, mark.want.Z, mark.span[1], mark.span[2], mark.span[3], info)
			if floor then
				mark.position = floor.Position
				ok, why = Aim.mapCheck(feet, floor.Position, nil, info)
			end
		end
		mark.ok, mark.why = ok, why
		local frame = markFrame(i)
		frame.Visible = true
		frame.Position = onMap(mark.position)
		frame.Size = UDim2.fromScale(2 * info.Radius / across, 2 * info.Radius / across)
		paint(frame, if ok then CRACK else BAD)
		local updown = if info.NoFloors then "" elseif mark.position.Y > level + 4 then "▲" elseif mark.position.Y < level - 4 then "▼" else ""
		local number = frame:FindFirstChild("Number") :: TextLabel
		number.Text = tostring(i) .. updown
		local reason = frame:FindFirstChild("Why") :: TextLabel
		reason.Text = why or ""
	end
	for i = #marks + 1, #markFrames do
		markFrames[i].Visible = false
	end

	-- the cursor: where it would go, and whether it may
	local mouse = mapCursor :: Vector2
	local rel = (mouse - corner) / Vector2.new(math.max(size.X, 1), math.max(size.Y, 1))
	local cursor = panel:FindFirstChild("Cursor") :: Frame
	hover = nil
	if rel.X >= 0 and rel.X <= 1 and rel.Y >= 0 and rel.Y <= 1 then
		-- past its reach the circle stops at the edge; only the dot goes on, to the list of floors
		local off = (rel - Vector2.new(0.5, 0.5)) * across
		if off.Magnitude > info.Reach then
			off = off.Unit * info.Reach
		end
		local aimed = off / across + Vector2.new(0.5, 0.5)
		local x = center.X + off.X
		local z = center.Z + off.Y
		local over = nil
		for i, mark in marks do
			if Vector3.new(mark.position.X - x, 0, mark.position.Z - z).Magnitude < info.Radius * 0.6 then
				over = i
			end
		end
		local floor, why = Aim.mapReach(feet, x, z, level, rise, ceiling, info)
		local spot = if floor then floor.Position else Vector3.new(x, level, z)
		local ok = floor ~= nil
		if ok then
			ok, why = Aim.mapCheck(feet, spot, nil, info)
		end
		if ok and info.Marks > 1 and #marks >= info.Marks then -- (with only one, a click moves it)
			ok, why = false, "ALL MARKED"
		end
		hover = { position = spot, span = { level, rise, ceiling }, ok = ok, why = why, over = over }
		cursor.Visible = true
		cursor.Size = UDim2.fromScale(2 * info.Radius / across, 2 * info.Radius / across)
		cursor.Position = UDim2.fromScale(aimed.X, aimed.Y)
		local dot = cursor:FindFirstChild("Dot") :: Frame
		local apart = (rel - aimed) * across / (2 * info.Radius) -- (in widths of the circle)
		dot.Position = UDim2.fromScale(0.5 + apart.X, 0.5 + apart.Y)
		paint(cursor, if over or ok then CRACK else BAD)
		cursor.BackgroundTransparency = if over then 1 else 0.75
		local cross = cursor:FindFirstChild("Cross") :: TextLabel
		cross.Visible = not ok and not over
		local words = cursor:FindFirstChild("Why") :: TextLabel
		words.Text = if over then "CLICK TO REMOVE" elseif ok then "" else why or ""
		words.TextColor3 = if over then Color3.new(1, 1, 1) else BAD
	else
		cursor.Visible = false
	end

	-- the floor list: everything, then each one, highest first; only when there is more than one in reach (and never for
	-- what always hits the top)
	local shown = { ALL }
	if chosen and here and not info.NoFloors then
		for i = #levels, 1, -1 do
			if math.abs(levels[i] - feet.Y) <= info.Climb or i == here then
				table.insert(shown, i)
			end
		end
	end
	local floors = panel:FindFirstChild("Floors") :: Frame
	floors.Visible = #shown > 2
	table.clear(rowLevel)
	for n, i in shown do
		local row = floorRow(n)
		local on = if i == ALL then not oneLevel else oneLevel and i == chosen
		row.Visible = #shown > 2
		row.LayoutOrder = n
		row.Text = if i == ALL then "EVERYTHING" else `FLOOR {i}{if i == here then "  · YOU" else ""}`
		row.TextColor3 = if on then Color3.new(0, 0, 0) else Color3.new(1, 1, 1)
		row.BackgroundTransparency = if on then 0.1 else 1
		rowLevel[row] = i
	end
	for n = #shown + 1, #floorRows do
		floorRows[n].Visible = false
	end

	local valid = 0
	for _, mark in marks do
		if mark.ok then
			valid += 1
		end
	end
	local title = gui:FindFirstChild("Title") :: TextLabel
	title.Text = `{NAMES[current.name]}   ·   {#marks} of {info.Marks} marked`
	mapHints.set({ { if Keybinds.device() == "Touch" then "TAP" else "LMB", "MARK / REMOVE" }, { "RMB", if RoundController:isBuying() then "LAUNCH AFTER BUY TIME" else `LAUNCH {valid}` }, { current.key, "CANCEL" } })
	local noteLabel = gui:FindFirstChild("Note") :: TextLabel
	noteLabel.Text = if os.clock() < mapNoteUntil then mapNote else ""
end

-- Left-click on the map: a floor in the list, a mark to take away, or a new mark.
local function mapClick()
	local panel = mapPanel
	if not panel then
		return
	end
	local mouse = mapCursor
	if not mouse then
		return
	end
	for row, i in rowLevel do
		local at, size = row.AbsolutePosition, row.AbsoluteSize
		if row.Visible and mouse.X >= at.X and mouse.X <= at.X + size.X and mouse.Y >= at.Y and mouse.Y <= at.Y + size.Y then
			local _, humanoid, root = living()
			if root then
				local _, _, here = pickLevel(Aim.feet(root, humanoid))
				oneLevel = i ~= ALL
				levelShift = if i == ALL then 0 else i - (here or i)
			end
			return
		end
	end
	local spot = hover
	if not spot then
		return
	end
	if spot.over then
		table.remove(marks, spot.over)
		playSound("GrenadeBounce", 0.3, 1.6)
		return
	end
	if not spot.ok then
		note(spot.why or "CAN'T GO THERE")
		return
	end
	if mapped.Marks == 1 then
		table.clear(marks)
	end
	table.insert(marks, { position = spot.position, want = spot.position, span = spot.span, ok = true })
	playSound("GrenadeBounce", 0.4, 1.3)
end

-- Right-click: one to each mark, in the order they were marked.
local function launchMarks()
	local current = held
	if not current then
		return
	end
	if RoundController:isBuying() then
		note("YOU CAN'T LAUNCH UNTIL BUY TIME ENDS") -- the marks stay for when it does
		return
	end
	if not ready(current.key) then
		nudged[current.key] = os.clock() + 0.8
		cancel(true) -- sold while the map was open
		return
	end
	if #marks == 0 then
		note("MARK A SPOT FIRST")
		return
	end
	local spots = {}
	for _, mark in marks do
		if not mark.ok then
			note("NOTHING CAN LAND ON THE RED MARK: CLICK IT TO TAKE IT AWAY")
			return
		end
		table.insert(spots, mark.position)
	end
	local origin = aimRay()
	send("cast", current.key, "use", origin, spots)
	finish()
end

local function usePressed()
	local current = held
	if not current or MouseController.free then
		return
	end
	if current.name == "Soothe" and not RoundController:isBuying() then
		if StimPistol.canFire() then -- (nothing while it is being reloaded)
			local origin, direction = aimRay()
			send("cast", current.key, "use", origin, direction)
			StimPistol.fire(origin, direction)
		end
		return
	end
	if not ready(current.key) then
		-- the buy phase came while it was out: put away, nothing happens
		nudged[current.key] = os.clock() + 0.8
		cancel(true)
		return
	end
	if current.name == "Scan" then
		current.charging = os.clock() -- let go to send it
		return
	end
	if MAPPED[current.name] then
		mapClick()
		return
	end
	if current.name == "FlameWall" then
		-- it goes on the press; while the button stays down the flame turns to where we look
		local origin, direction = aimRay()
		send("cast", current.key, "use", origin, direction)
		local _, _, root = living()
		local hand = if root then flameHand(root) else origin
		steering = {
			key = current.key,
			ends = os.clock() + Aim.FLAME_TOSS_MAX + Config.FlameWall.Length / Config.FlameWall.Speed + 1.5, -- (falls take time too)
			from = hand,
			heading = Aim.flat(direction) or Vector3.zAxis,
			ball = nil,
			at = hand,
			run = 0,
			over = false,
		}
		nextWallSteer = 0
		-- the hand tosses it underhand (the server's ball takes over as it leaves)
		if tossView then
			ViewmodelController:destroy(tossView)
		end
		tossView, orbView = orbView, nil
		tossStart = os.clock()
		-- the weapon stays down until the flame has run out
		wallTool, wallSince, wallFree, wallWait, tossSlam = current.previous, os.clock(), false, TOSS_TIME, false
		waitRelease = true
		putAway(false)
		return
	end
	if THROWN[current.name] then
		if shockHold == nil then
			shockHold, shockSince = false, os.clock() -- overhand: aim while it is held; it goes on letting go
		end
		return
	end
	if OLD[current.name] then
		local origin, direction = aimRay()
		send("cast", current.key, "use", origin, direction)
		finish()
		return
	end
	drawPreview(current.name)
	local chosen = target
	if not chosen then
		return -- nowhere it can go: it stays in hand, nothing spent
	end
	send("cast", current.key, "use", chosen[1], chosen[2])
	if current.name == "Rift" then
		-- standing still from the click, so the spot the server checks is the one we aimed from
		local _, _, root = living()
		if root then
			root:SetAttribute("Busy", true)
			root.AssemblyLinearVelocity = Vector3.yAxis * root.AssemblyLinearVelocity.Y
		end
		player:SetAttribute("Rifting", true) -- no weapon can be taken out (InventoryController) until riftReturn
		waitRelease = true
		putAway(false)
		riftReturn(current.previous)
		return
	end
	finish()
end

local function useReleased()
	if shockHold == false then
		shockRelease = shockRelease or os.clock() -- the swing, then it goes (the render step)
		return
	end
	local current = held
	if not current or not current.charging then
		return
	end
	local origin, direction = aimRay()
	send("cast", current.key, "use", origin, direction, os.clock() - current.charging)
	if current.name == "Scan" and orbView then
		-- the rock is lobbed underhand onto the ground in front; the weapon comes back once it has cracked
		if tossView then
			ViewmodelController:destroy(tossView)
		end
		if tossSpark then
			tossSpark:Destroy()
		end
		tossView, orbView, tossSpark, orbSpark = orbView, nil, orbSpark, nil
		tossStart = os.clock()
		wallTool, wallSince, wallFree, wallWait, tossSlam = current.previous, os.clock(), true, SCAN_BACK, true
		waitRelease = true
		putAway(false)
		return
	end
	finish()
end

local setViewing: (boolean) -> () -- below, with the Dropcam

-- Q or E went down. Returns false when it isn't an ability, for AbilityController to deal with.
function AbilityAim.press(key: string): boolean
	local name = player:GetAttribute("Ability" .. key) :: string?
	if not name or not NAMES[name] then
		return false
	end
	if not living() then
		return true
	end
	-- the key works what is already out
	if name == "Dropcam" and player:GetAttribute("Dropcam") then
		if cam then
			setViewing(not viewing)
		else
			camWant = not camWant -- it hasn't reached us yet: we look through it when it does
		end
		return true
	end
	local meter = meters[name]
	if meter and player:GetAttribute(meter.Left) ~= nil then
		local up = player:GetAttribute(meter.On) == true
		if RoundController:isBuying() or (not up and (player:GetAttribute(meter.Left) :: number) < meter.Least) then
			nudged[key] = os.clock() + 0.8 -- it can't be raised (or turned pink) yet
		else
			send("cast", key, "toggle")
		end
		return true
	end
	if name == "Grapple" and GrappleController:cancel() then
		return true -- it was out: let go of
	end
	if held and held.key == key then
		cancel(true) -- the same key again puts it away
		return true
	end
	local _, _, standing = living()
	if
		not ready(key)
		or (name == "Graverob" and not player:GetAttribute("GraveNear")) -- no body to take from
		or ((name == "Rift" or name == "Grapple") and standing and standing:GetAttribute("Trapped")) -- not out of a bear trap
	then
		nudged[key] = os.clock() + 0.8
		return true
	end
	if name == "Grapple" then
		if held then
			cancel(true)
		end
		local origin, direction = aimRay()
		GrappleController:launch(key, origin, direction, send)
		return true
	end
	if INSTANT[name] then
		if held then
			cancel(true) -- what was out goes away first, so the server doesn't think it is still out
		end
		send("cast", key, "use", aimRay())
		return true
	end
	-- from one ability straight to the other: the weapon to go back to stays the same
	local previous = nil
	if held then
		previous = held.previous
		cancel(false)
	end
	takeOut(key, name, previous)
	return true
end

-- Nothing to do when Q or E comes up any more; kept for AbilityController.
function AbilityAim.release(_key: string) end

---------------------------------------------------------------------
-- Voltage Rift: the trip itself
---------------------------------------------------------------------
function AbilityAim.warp(_self, seconds: number, _from: Vector3, to: Vector3, look: Vector3?)
	-- we carry ourselves along the way, from where we are now to `to` (our root), facing `look`; the server
	-- only checks we got there
	local _, _, root = living()
	if root then
		local from = root.Position
		local way = Aim.flat(look or (to - from)) or Vector3.zAxis
		root:SetAttribute("Busy", true)
		local began = os.clock()
		local carry: RBXScriptConnection
		carry = RunService.PreSimulation:Connect(function()
			if not root.Parent then
				carry:Disconnect()
				return
			end
			local along = math.min((os.clock() - began) / math.max(seconds, 1e-3), 1)
			root.CFrame = CFrame.lookAlong(from:Lerp(to, along), way)
			root.AssemblyLinearVelocity = Vector3.zero
			if along >= 1 then
				carry:Disconnect()
			end
		end)
	end
	-- they come out 0.1 after the trip, and can't fire for NoFire after that
	warpingUntil = os.clock() + seconds + 0.1 + math.max(Config.Rift.NoFire, Config.Rift.Recover)
	-- the weapon comes back out then (it was put away when the Rift was used)
	riftBack = warpingUntil
	-- nothing on screen but the trip: every other ScreenGui is kept off each frame (some HUD switches itself
	-- back on), and the ones turned off here come back after
	local playerGui = player:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local hideUi = RunService.RenderStepped:Connect(function()
		for _, other in playerGui:GetChildren() do
			if other:IsA("ScreenGui") and other.Enabled then
				other.Enabled = false
				if not table.find(hidden, other) then
					table.insert(hidden, other)
				end
			end
		end
	end)
	local camera = workspace.CurrentCamera
	local normal = camera.FieldOfView
	-- the world goes dark blue and the view widens
	local tint = Instance.new("ColorCorrectionEffect")
	tint.TintColor = Color3.fromRGB(150, 175, 255)
	tint.Brightness = -0.12
	tint.Saturation = -0.4
	tint.Contrast = 0.15
	tint.Parent = camera
	TweenService:Create(camera, TweenInfo.new(math.max(seconds * 0.5, 0.1)), { FieldOfView = Config.Rift.Fov }):Play()
	task.delay(seconds + 0.1, function()
		hideUi:Disconnect()
		for _, other in hidden do
			if other.Parent then
				other.Enabled = true
			end
		end
		TweenService:Create(camera, TweenInfo.new(0.25), { FieldOfView = normal }):Play()
		local fade = TweenService:Create(tint, TweenInfo.new(0.25), { Brightness = 0, Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) })
		fade:Play()
		fade.Completed:Once(function()
			tint:Destroy()
		end)
	end)
end

---------------------------------------------------------------------
-- Dropcam: looking through it
---------------------------------------------------------------------
local function text(parent: Instance, size: UDim2, position: UDim2, font: Enum.Font, textSize: number, color: Color3, align: Enum.TextXAlignment): TextLabel
	local new = Instance.new("TextLabel")
	new.Size = size
	new.Position = position
	new.BackgroundTransparency = 1
	new.Font = font
	new.TextSize = textSize
	new.TextXAlignment = align
	new.TextColor3 = color
	new.TextStrokeTransparency = 0.5
	new.Text = ""
	new.Parent = parent
	return new
end

local function buildOverlay()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DropcamFeed"
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	local border = Instance.new("Frame")
	border.Size = UDim2.new(1, -16, 1, -16)
	border.Position = UDim2.fromOffset(8, 8)
	border.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.45
	stroke.Thickness = 3
	stroke.Parent = border
	border.Parent = gui
	NoiseOverlay.add(gui)
	-- the controls over the ability bar, and on them how much of its fuse is left, in four bars
	feedHint = ControlHints.new(gui)
	for i = 1, 4 do
		local lamp = Instance.new("Frame")
		lamp.AnchorPoint = Vector2.new(0.5, 1)
		lamp.Size = UDim2.fromOffset(44, 4)
		ControlHints.place(lamp, 0.04, (i - 2.5) * 50)
		lamp.BackgroundColor3 = Color3.new(1, 1, 1)
		lamp.BorderSizePixel = 0
		lamp.Parent = gui
		table.insert(lamps, lamp)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	overlay = gui
	-- while one is out and we aren't looking through it: how to use it
	local small = Instance.new("ScreenGui")
	small.Name = "DropcamHint"
	small.Enabled = false
	small.ResetOnSpawn = false
	small.DisplayOrder = 20
	small.IgnoreGuiInset = true
	small.Enabled = true
	camHint = ControlHints.new(small)
	small.Parent = player:WaitForChild("PlayerGui")
end

-- Our Dropcam, by the tag the server puts on it: the remote's reference to it is nil when it fires before
-- the part has streamed in to us.
local function findCam(): BasePart?
	local folder = workspace:FindFirstChild("Abilities")
	if not folder then
		return nil
	end
	for _, child in folder:GetDescendants() do
		if child:IsA("BasePart") and child:GetAttribute("DropcamOwner") == player.UserId then
			return child
		end
	end
	return nil
end

local function lookAt(cframe: CFrame): (number, number)
	local look = cframe.LookVector
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function camKey(): string?
	for _, key in { "Q", "E" } do
		if player:GetAttribute("Ability" .. key) == "Dropcam" then
			return key
		end
	end
	return nil
end

setViewing = function(on: boolean)
	if viewing == on or (on and not cam) then
		return
	end
	viewing = on
	local camera = workspace.CurrentCamera
	local character, humanoid, root = living()
	if on then
		cancel(false)
		viewPrevious = if character then Held.get(player) else nil
		BodyViewController:enter("Dropcam")
		camera.CameraType = Enum.CameraType.Scriptable
		if root then
			root:SetAttribute("Busy", true) -- the character stays where it is
		end
		-- start out looking the way the lens faces
		lensYaw = lookAt((cam :: BasePart).CFrame)
		lookYaw, lookPitch = lensYaw, 0
		sentYaw = lookYaw
	else
		camera.CameraType = Enum.CameraType.Custom
		BodyViewController:leave("Dropcam")
		if root then
			root:SetAttribute("Busy", nil)
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if humanoid and viewPrevious and viewPrevious.Parent == backpack then
			Held.equip(player, viewPrevious)
		end
		viewPrevious = nil
	end
	viewContext.Enabled = on
	if overlay then
		overlay.Enabled = on
	end
end

-- Called by AbilityService (through AbilityController): our Dropcam is `mode`, or gone with nil.
function AbilityAim.dropcam(_self, part: BasePart?, mode: string?, ends: number?)
	camMode, camEnds = mode, ends
	if not mode then
		cam = nil
		camWant = false
		setViewing(false)
		return
	end
	cam = part or (if cam and cam.Parent then cam else findCam())
	if mode == "falling" or mode == "driving" then
		-- dropped: the view goes with it
		if cam then
			setViewing(true)
		else
			camWant = true
		end
	end
end

local function updateFeed()
	local state = player:GetAttribute("Dropcam") :: string?
	if state then
		camMode = state
		if (not cam or not cam.Parent) and os.clock() >= nextFind then
			nextFind = os.clock() + 0.2
			cam = findCam()
		end
		if cam and cam.Parent and camWant and not viewing then
			camWant = false
			setViewing(true)
		end
	else
		camWant = false
	end
	local part = cam
	if camHint then
		if state == nil or viewing or held or steering then
			camHint.set(nil)
		else
			local key = camKey() or "E"
			local left = if camEnds then camEnds - now() else nil
			local words = if camWant
				then "CONNECTING..."
				elseif state == "mounted" then "VIEW DROPCAM"
				else string.format("VIEW DROPCAM  %ds", math.max(math.ceil(left or 0), 0))
			camHint.set({ { key, words } })
		end
	end
	if not viewing or not part then
		return
	end
	if not part.Parent then
		-- streamed out, or gone: look away, and back again if it turns up
		cam = nil
		camWant = state ~= nil
		setViewing(false)
		return
	end
	local camera = workspace.CurrentCamera
	part.LocalTransparencyModifier = 1
	for _, child in part:GetChildren() do
		if child:IsA("BasePart") then
			child.LocalTransparencyModifier = 1
		end
	end
	-- look around with the mouse, as normal
	if not MouseController.free then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		local mouse = Look.delta() * Sensitivity.look() * Sensitivity.PerPixel -- turns like normal
		lookYaw -= mouse.X
		lookPitch = math.clamp(lookPitch - mouse.Y, -1.35, 1.35)
	end
	if camMode == "mounted" then
		-- it can't see through the wall behind it
		local turn = (lookYaw - lensYaw + math.pi) % (2 * math.pi) - math.pi
		lookYaw = lensYaw + math.clamp(turn, -1.75, 1.75)
		camera.CFrame = CFrame.new(part.Position + part.CFrame.LookVector * 0.35) * CFrame.fromOrientation(lookPitch, lookYaw, 0)
	else
		-- it drives on by itself, turning to where we look
		camera.CFrame = CFrame.new(part.Position + Vector3.yAxis * 0.35) * CFrame.fromOrientation(lookPitch, lookYaw, 0)
		if os.clock() >= nextSteer and math.abs(lookYaw - sentYaw) > 0.005 then
			nextSteer = os.clock() + STEER_EVERY
			sentYaw = lookYaw
			send("drive", lookYaw)
		end
	end
	if overlay then
		local key = camKey() or "E"
		local left = if camEnds then camEnds - now() else nil
		feedHint.set(
			if camMode == "mounted" then { { "@CamDrop", "DROP" }, { "@CamDetonate", "DETONATE" }, { key, "EXIT" } } else { { "@CamDetonate", "DETONATE" }, { key, "EXIT" } },
			if left then string.format("DROPCAM  %.1f", math.max(left, 0)) else "DROPCAM"
		)
		for i, lamp in lamps do
			lamp.Visible = left ~= nil
			if left then
				local lit = if left > 1 then i <= math.ceil(left / (Config.Dropcam.Fuse / 4)) else i == 1 and math.floor(os.clock() * 8) % 2 == 0
				lamp.BackgroundColor3 = if left > 1 then Color3.new(1, 1, 1) else BAD
				lamp.BackgroundTransparency = if lit then 0 else 0.8
			end
		end
	end
end

---------------------------------------------------------------------
-- Scan: someone it caught, and being caught
---------------------------------------------------------------------
-- Called by AbilityService: our side's scan caught `character` moving. A live outline, through walls.
-- `highlight` (Ghost's Eye): all of them lit up, standing still too. `who`: their id, or the body itself (a dummy's).
function AbilityAim.scanned(_self, who: any, seconds: number, highlight: boolean?)
	local function find(): Model?
		return if typeof(who) == "Instance" then who else Bodies.of(who)
	end
	local character = find()
	-- behind a wall we are not sent their body until the server hears of this (VisibilityService): it is on its way
	local giveUp = os.clock() + 1
	while who and not character and os.clock() < giveUp do
		task.wait()
		character = find()
	end
	if not character or not character.Parent then
		return
	end
	local old = character:FindFirstChild("ScanOutline")
	if old then
		old:Destroy()
	end
	local outline = Instance.new("Highlight")
	outline.Name = "ScanOutline"
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- through walls
	outline.FillTransparency = if highlight then 0.45 else 1 -- (a scan: just the outline)
	outline.FillColor = Color3.fromRGB(255, 60, 60)
	outline.OutlineColor = if highlight then Color3.new(1, 1, 1) else SCAN_SEEN
	outline.OutlineTransparency = 0
	outline.Parent = character
	-- only while they are moving, and not through an ability wall
	local watch = RunService.PreRender:Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local moving = highlight or Vector3.new(velocity.X, 0, velocity.Z).Magnitude > Config.Scan.Moving or math.abs(velocity.Y) > 2
		outline.Enabled = moving and not (root and SightWalls.blocks(workspace.CurrentCamera.CFrame.Position, root.Position))
	end)
	outline.Destroying:Once(function()
		watch:Disconnect()
	end)
	-- a double ping
	playSound("BombTick", 0.7, 2.2)
	task.delay(0.12, playSound, "BombTick", 0.7, 2.6)
	task.delay(seconds, function()
		if outline.Parent then
			local fade = TweenService:Create(outline, TweenInfo.new(0.3), { OutlineTransparency = 1, FillTransparency = 1 })
			fade:Play()
			fade.Completed:Once(function()
				outline:Destroy()
			end)
		end
	end)
end

-- Called by AbilityService: an enemy scan (or Eye: `highlight`) caught us.
function AbilityAim.scannedMe(_self, seconds: number, highlight: boolean?)
	if scannedGui then
		scannedGui:SetAttribute("Word", if highlight then "HIGHLIGHTED" else nil)
	end
	scannedUntil = os.clock() + seconds
	playSound("BombTick", 0.6, 1.4)
end

local function buildScanned()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Scanned"
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	local words = text(gui, UDim2.fromOffset(300, 30), UDim2.new(0.5, -150, 0, 120), Enum.Font.GothamBlack, 26, SCAN_OUTLINE, Enum.TextXAlignment.Center)
	words.Name = "Words"
	gui.Parent = player:WaitForChild("PlayerGui")
	scannedGui = gui
end

---------------------------------------------------------------------
-- What the buttons do with the ability in hand; and the Flame Wall: steering it while the button is down
---------------------------------------------------------------------
local CANCEL = { "RMB", "CANCEL" }
local KEYS: { [string]: { { string } } } = {
	Rift = { { "LMB", "TELEPORT" }, CANCEL },
	Shock = { { "LMB", "THROW" }, { "RMB", "LOB" } },
	WaterWall = { { "LMB", "SEND" }, CANCEL },
	Soothe = { { "LMB", "FIRE" }, { "RMB", "HEAL YOURSELF" } },
	Dropcam = { { "LMB", "STICK TO WALL" }, CANCEL },
	Fog = { { "LMB", "PUT DOWN" }, CANCEL },
	Coffin = { { "LMB", "RAISE" }, CANCEL },
	Eye = { { "LMB", "SEND" }, CANCEL },
	Mud = { { "LMB", "THROW" }, CANCEL },
	Scan = { { "HOLD LMB", "CHARGE" }, CANCEL },
	FlameWall = { { "LMB", "STRAIGHT" }, { "HOLD LMB", "STEER" }, CANCEL },
}
local STEERING = { { "MOUSE", "STEER" }, { "LET GO", "RUN STRAIGHT" } }

local function buildHeldHint()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbilityHint"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	heldHint = ControlHints.new(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- While we steer it: the line from where the flame is to where it will end, turning as we look round.
local function showSteering(wall: Steering)
	if held then
		return -- something else is out, with a preview of its own
	end
	clearPreview(true)
	local want = Aim.flat(workspace.CurrentCamera.CFrame.LookVector)
	if not wall.ball then
		for _, ball in CollectionService:GetTagged("FlameBall") do
			if ball:IsA("BasePart") and ball:GetAttribute("Owner") == player.UserId then
				wall.ball, wall.at = ball, ball.Position
			end
		end
	end
	local ball = wall.ball
	if ball and not ball:IsDescendantOf(workspace) then
		wall.over = true
		return
	end
	if not want then
		return
	end
	local points
	if ball then
		local rolling = ball:GetAttribute("Rolling") == true
		local moved = Vector3.new(ball.Position.X - wall.at.X, 0, ball.Position.Z - wall.at.Z)
		if moved.Magnitude > 0.3 then
			wall.heading, wall.at = moved.Unit, ball.Position
			wall.run += if rolling then moved.Magnitude else 0
		end
		points = if rolling
			then Aim.flamePath(ball.Position - Vector3.yAxis * (ball.Size.Y / 2), wall.heading, want, Config.FlameWall.Length - wall.run)
			else Aim.flamePath(ball.Position, wall.heading, want)
	else
		points = Aim.flamePath(wall.from, wall.heading, want)
	end
	local folder = Instance.new("Folder")
	folder.Name = "AbilityPreview"
	folder.Parent = workspace.CurrentCamera
	preview = folder
	flameLine(points)
end

local function updateSteering()
	local wall = steering
	if wall then
		local down = Keybinds.held("Fire")
		if not down or wall.over or os.clock() >= wall.ends or not living() then
			steering = nil
			if not held then
				clearPreview()
			end
			send("cast", wall.key, "release") -- on straight from here
			if not down then
				wallFree = true -- the ball goes on alone, and the weapon comes back
			end
		elseif os.clock() >= nextWallSteer then
			nextWallSteer = os.clock() + STEER_EVERY
			local look = workspace.CurrentCamera.CFrame.LookVector
			send("drive", math.atan2(-look.X, -look.Z))
		end
		if steering then
			showSteering(wall)
		end
	end
	if heldHint then
		heldHint.set(if steering then STEERING elseif held then KEYS[held.name] else nil)
	end
end

---------------------------------------------------------------------
-- Flame Armor: it lights, how long is left, and it goes
---------------------------------------------------------------------
local function buildArmor()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlameArmor"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	-- the indicator: what it is, seconds left and a bar that runs down
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	ControlHints.place(panel, 0.045) -- over the hints, and in their look
	panel.Size = UDim2.fromOffset(250, 46)
	panel.BackgroundColor3 = Color3.new(0, 0, 0)
	panel.BackgroundTransparency = 0.5
	panel.BorderSizePixel = 0
	panel.Visible = false
	ControlHints.scale().Parent = panel
	for _, side in { 0, 1 } do
		local bar = Instance.new("Frame")
		bar.Name = "Side"
		bar.AnchorPoint = Vector2.new(side, 0)
		bar.Position = UDim2.fromScale(side, 0)
		bar.Size = UDim2.new(0, 3, 1, 0)
		bar.BackgroundColor3 = ARMOR
		bar.BorderSizePixel = 0
		bar.Parent = panel
	end
	local title = text(panel, UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 4), Enum.Font.RobotoCondensed, 18, Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
	title.Name = "Title"
	title.Text = "FLAME ARMOR"
	local left = text(panel, UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 4), Enum.Font.RobotoCondensed, 18, Color3.new(1, 1, 1), Enum.TextXAlignment.Right)
	left.Name = "Left"
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(14, 31)
	track.Size = UDim2.new(1, -28, 0, 5)
	track.BackgroundColor3 = Color3.new(1, 1, 1)
	track.BackgroundTransparency = 0.8
	track.BorderSizePixel = 0
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	local hot = Instance.new("UIGradient")
	hot.Color = ColorSequence.new(ARMOR_DEEP, ARMOR)
	hot.Parent = fill
	fill.Parent = track
	track.Parent = panel
	panel.Parent = gui
	-- the screen's edges, for the flash
	for _, side in {
		{ UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 0.75), -90 },
		{ UDim2.new(0.2, 0, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(0.2, 0, 1, 0), UDim2.fromScale(0.8, 0), 180 },
	} do
		local glow = Instance.new("Frame")
		glow.Size = side[1]
		glow.Position = side[2]
		glow.BorderSizePixel = 0
		glow.BackgroundColor3 = ARMOR
		glow.BackgroundTransparency = 1
		local fade = Instance.new("UIGradient")
		fade.Rotation = side[3]
		fade.Transparency = NumberSequence.new(0, 1)
		fade.Parent = glow
		glow.Parent = gui
		glow:SetAttribute("Edge", true)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	armorGui = gui
end

-- The screen's edges burn up and fade, big words, embers.
local function armorFlash(color: Color3, words: string, size: number, embers: number)
	local gui = armorGui
	if not gui then
		return
	end
	for _, glow in gui:GetChildren() do
		if glow:IsA("Frame") and glow:GetAttribute("Edge") then
			glow.BackgroundColor3 = color
			glow.BackgroundTransparency = 1
			local up = TweenService:Create(glow, TweenInfo.new(0.1), { BackgroundTransparency = if color == ARMOR_RELIT then 0 else 0.05 })
			up:Play()
			up.Completed:Once(function()
				TweenService:Create(glow, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			end)
		end
	end
	local label = text(gui, UDim2.fromOffset(600, 50), UDim2.new(0.5, -300, 0.5, 70), Enum.Font.GothamBlack, size, color, Enum.TextXAlignment.Center)
	label.Text = words
	label.Visible = words ~= ""
	label.TextStrokeColor3 = Color3.fromRGB(60, 15, 0)
	label.TextStrokeTransparency = 0.2
	local scale = Instance.new("UIScale")
	scale.Scale = 1.7
	scale.Parent = label
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.7, function()
		TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.new(0.5, -300, 0.5, 30) }):Play()
		task.delay(0.55, label.Destroy, label)
	end)
	for _ = 1, embers do
		local ember = Instance.new("Frame")
		local size = math.random(5, 11)
		ember.Size = UDim2.fromOffset(size, size)
		ember.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = math.random()
		ember.Position = UDim2.new(x, 0, 1, 10)
		ember.BorderSizePixel = 0
		ember.BackgroundColor3 = if color == ARMOR_RELIT then color:Lerp(ARMOR, math.random() * 0.7) else ARMOR:Lerp(ARMOR_DEEP, math.random())
		local roundEmber = Instance.new("UICorner")
		roundEmber.CornerRadius = UDim.new(1, 0)
		roundEmber.Parent = ember
		ember.Parent = gui
		local seconds = 0.8 + math.random() * 0.7
		TweenService:Create(ember, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(x + (math.random() - 0.5) * 0.15, 0, 0.4 + math.random() * 0.35, 0),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(seconds, ember.Destroy, ember)
	end
	-- a warm flash over the world
	local camera = workspace.CurrentCamera
	local tint = Instance.new("ColorCorrectionEffect")
	tint.TintColor = if color == ARMOR_RELIT then Color3.fromRGB(255, 212, 160) else Color3.fromRGB(255, 205, 160)
	tint.Brightness = if color == ARMOR_RELIT then 0.25 else 0.12
	tint.Parent = camera
	local back = TweenService:Create(tint, TweenInfo.new(0.7), { TintColor = Color3.new(1, 1, 1), Brightness = 0 })
	back:Play()
	back.Completed:Once(function()
		tint:Destroy()
	end)
end

local function updateArmor()
	local gui = armorGui
	if not gui then
		return
	end
	local panel = gui:FindFirstChild("Panel") :: Frame
	local character = living()
	local untilTime = character and character:GetAttribute("FlameArmorUntil")
	if character and character:GetAttribute("FlameArmor") and type(untilTime) == "number" then
		if not armorSeen or untilTime > armorSeen + 0.5 then
			armorFlash(if armorSeen then ARMOR_RELIT else ARMOR, "", 42, 22) -- lit, or lit again from an orb (brighter)
		end
		armorSeen = untilTime
		local left = math.max(untilTime - now(), 0)
		panel.Visible = true
		local seconds = panel:FindFirstChild("Left") :: TextLabel
		seconds.Text = string.format("%.1fs", left)
		local fill = (panel:FindFirstChild("Track") :: Frame):FindFirstChild("Fill") :: Frame
		fill.Size = UDim2.fromScale(math.clamp(left / Config.FlameArmor.Time, 0, 1), 1)
		-- the last two seconds it flickers
		fill.BackgroundTransparency = if left < 2 and math.floor(os.clock() * 8) % 2 == 0 then 0.8 else 0
		return
	end
	if armorSeen and character then
		-- gone: broken by a hit if there was time left, or burnt out
		if armorSeen - now() > 0.3 then
			armorFlash(ARMOR_DEEP, "ARMOR BROKEN", 30, 10)
		end
	end
	armorSeen = nil
	panel.Visible = false
end

---------------------------------------------------------------------
-- The Water Wall and the fog: how much is left in it, running down while it is raised (or pink) and filling up while it isn't
---------------------------------------------------------------------
-- The Flame Armor's panel, in blue, or in the fog's pink.
local function buildMeter(name: string, color: Color3, deep: Color3)
	local gui = armorGui
	local panel = gui and gui:FindFirstChild("Panel")
	if not gui or not panel then
		return
	end
	local copy = panel:Clone() :: Frame
	copy.Name = name
	for _, item in copy:GetDescendants() do
		if item:IsA("UIScale") then
			item:Destroy()
		elseif item.Name == "Side" and item:IsA("Frame") then
			item.BackgroundColor3 = color
		elseif item:IsA("UIGradient") then
			item.Color = ColorSequence.new(deep, color)
		end
	end
	ControlHints.scale().Parent = copy;
	(copy:FindFirstChild("Title") :: TextLabel).Text = NAMES[name]
	copy.Visible = false
	copy.Parent = gui
	meters[name].panel = copy
end

local function updateMeter(info: Meter)
	local panel = info.panel
	if not panel then
		return
	end
	local left = player:GetAttribute(info.Left)
	panel.Visible = type(left) == "number" and living() ~= nil
	if not panel.Visible then
		return
	end
	local water, up = left :: number, player:GetAttribute(info.On) == true
	local state = ""
	if up then
		state = ""
	elseif RoundController:isBuying() then
		state = "PLACED  "
	elseif water < info.Supply then
		state = "RECHARGING  "
	else
		state = "FULL  "
	end
	(panel:FindFirstChild("Left") :: TextLabel).Text = string.format("%s%.1fs", state, water)
	local fill = (panel:FindFirstChild("Track") :: Frame):FindFirstChild("Fill") :: Frame
	fill.Size = UDim2.fromScale(math.clamp(water / info.Supply, 0, 1), 1)
	-- nearly out it flickers; lowered it is faint until there is enough to raise it
	local low = if up then water < 2 and math.floor(os.clock() * 8) % 2 == 0 else water < info.Least
	fill.BackgroundTransparency = if low then 0.7 else 0
end

---------------------------------------------------------------------
-- The earthquake: our view shakes while we stand in one
---------------------------------------------------------------------
local function updateQuake(dt: number)
	local _, _, root = living()
	local shaking = root ~= nil and not viewing and ((root:GetAttribute("QuakeUntil") or 0) :: number) > now()
	quakeStrength = math.clamp(quakeStrength + (if shaking then dt * 6 else -dt * 4), 0, 1)
	local strength = quakeStrength * QUAKE_ANGLE
	local t = os.clock() * 22
	local turn = Vector2.new(math.noise(t, 3.5), math.noise(3.5, t)) * 2 * strength
	local delta = turn - quakeShaken
	quakeShaken = turn
	-- the camera keeps the turns we give it, so only the change since last frame is applied
	if not viewing and (strength > 0 or delta.Magnitude > 1e-5) then
		workspace.CurrentCamera.CFrame *= CFrame.Angles(math.rad(delta.X), math.rad(delta.Y), 0)
	end
end

-- Our own ability on that key, for the ability bar (Components/Hud/AbilityBar), and what it is doing, if there is
-- more to say than that. Nil for an ability that isn't one of these.
function AbilityAim.state(key: string): (any, string?)
	local name = player:GetAttribute("Ability" .. key) :: string?
	if not name or not NAMES[name] then
		return nil
	end
	local free = player:GetAttribute("FreeAbilities") == true
	local paid = free or ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0 or player:GetAttribute("Owned" .. key) == true
	local wait = if free then 0 else ((player:GetAttribute("Cooldown" .. key) or 0) :: number) - now()
	local doing: string? = nil
	local orb = held
	local inHand = orb ~= nil and orb.key == key
	if orb and inHand and orb.charging then
		doing = `{NAMES[name]} {math.floor(Aim.scanRange(os.clock() - orb.charging))}/{Config.Scan.MaxRange}`
	elseif meters[name] and player:GetAttribute(meters[name].Left) ~= nil then
		doing = nil -- (it has a panel of its own: updateMeter)
	elseif name == "Dropcam" and player:GetAttribute("Dropcam") then
		doing = `DROPCAM {string.upper(player:GetAttribute("Dropcam") :: string)}`
	elseif name == "Soothe" and StimBoost.left(player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?) > 0 then
		doing = string.format("STIMMED %.1fs", StimBoost.left((player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?))
	elseif name == "Soothe" and player:GetAttribute("StimDarts") then
		doing = `{NAMES[name]} {player:GetAttribute("StimDarts")}/{Config.Soothe.Shots}`
	elseif name == "Grapple" then
		doing = GrappleController:status()
	elseif name == "FlameArmor" then
		local character = player.Character
		local untilTime = character and character:GetAttribute("FlameArmorUntil")
		if character and character:GetAttribute("FlameArmor") and type(untilTime) == "number" then
			doing = `FLAME ARMOR {math.max(math.ceil(untilTime - now()), 0)}s`
		end
	end
	-- what else a Graverobber has taken, behind the one on this key
	local after = player:GetAttribute("StolenNext")
	if type(after) == "string" and player:GetAttribute("StolenKey") == key then
		local names = {}
		for _, other in string.split(after, ",") do
			table.insert(names, AbilityAim.nameOf(other))
		end
		doing = `{if doing then doing .. "  ·  " else ""}NEXT: {table.concat(names, ", ")}`
	end
	-- the buy phase holds back everything but the Dropcam, and what defenders may place (AbilityService)
	local buying = heldBack(name)
	local usable = paid and wait <= 0 and not buying and (name ~= "Graverob" or player:GetAttribute("GraveNear") ~= nil)
	-- only the signature says whether it can be used; the rest only show their cooldown
	local info = (Config :: any)[name]
	local signature = type(info) == "table" and info.Signature == true
	return {
		item = name,
		name = NAMES[name],
		key = key,
		ready = usable,
		note = if signature and buying then "NOT READY"
			elseif signature and usable then "READY"
			elseif paid and wait > 0 then `{math.ceil(wait)}s`
			else nil,
		held = inHand,
		refused = (nudged[key] or 0) > os.clock(), -- pressed while it can't be used
	}, doing
end

---------------------------------------------------------------------
local function action(context: InputContext, name: string, keys: { string | Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	for _, code in keys do
		Keybinds.binding(code, new)
	end
	new.Parent = context
	return new
end

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		putAway(false)
		setViewing(false)
	end)
	-- taking out a weapon puts the ability away; looking away from the Dropcam too
	if stopHeld then
		stopHeld()
	end
	stopHeld = Held.onChanged(function(who, child)
		if who ~= player or player.Character ~= character or not child then
			return
		end
		if held then
			cancel(false)
		end
		if viewing then
			viewPrevious = nil
			setViewing(false)
		end
	end)
end

function AbilityAim.start(_self)
	buildOverlay()
	buildScanned()
	buildHeldHint()
	buildArmor()
	buildMeter("WaterWall", WATER, WATER_DEEP)
	buildMeter("Fog", Color3.fromHex("FF60B2"), Color3.fromHex("A82A6E"))
	buildMap()

	-- with an ability in hand: the left button uses it, the right puts it away. Above the guns, and they
	-- don't get these buttons while it is out.
	useContext = Instance.new("InputContext")
	useContext.Name = "AbilityInHand"
	useContext.Priority = 2000
	useContext.Sink = true
	useContext.Enabled = false
	local use = action(useContext, "Use", { "Fire", Enum.KeyCode.ButtonR2 })
	use.Pressed:Connect(usePressed)
	use.Released:Connect(useReleased)
	local putAwayAction = action(useContext, "PutAway", { "Aim", Enum.KeyCode.ButtonL2 })
	putAwayAction.Pressed:Connect(function()
		if held and MAPPED[held.name] then
			launchMarks() -- on the map the right button launches; the key again puts it away
		elseif held and held.name == "Shock" and not MouseController.free then
			if shockHold == nil then
				shockHold, shockSince = true, os.clock() -- underhand: the right button lobs it, on letting go
			end
		elseif held and held.name == "Soothe" and not MouseController.free and not RoundController:isBuying() then
			-- a dart for ourselves (nothing while it is being reloaded); its key again puts it away
			local key = held.key
			if StimPistol.canFire() then
				StimPistol.inject(function()
					local origin, direction = aimRay()
					send("cast", key, "use", origin, direction, true)
				end)
			end
		elseif held and not MouseController.free then
			cancel(true)
		end
	end)
	putAwayAction.Released:Connect(function()
		if shockHold == true then
			shockRelease = shockRelease or os.clock()
		end
	end)
	useContext.Parent = script
	-- the shop (or anything else that needs the cursor) opened over the map: the map holds the mouse, so it goes away
	MouseController:onChanged(function(free)
		if free and held and MAPPED[held.name] then
			cancel(true)
			UserInputService.MouseIconEnabled = true
		end
	end)
	-- on a touch screen the map is tapped where it should land
	Look.onTap(function(at: Vector2)
		local panel = mapPanel
		if not panel or not held or not MAPPED[held.name] or MouseController.free or Keybinds.device() ~= "Touch" then
			return
		end
		local corner, size = panel.AbsolutePosition, panel.AbsoluteSize
		if at.X >= corner.X and at.Y >= corner.Y and at.X <= corner.X + size.X and at.Y <= corner.Y + size.Y then
			mapCursor = at
			updateMap()
			mapClick()
		end
	end)

	-- looking through the Dropcam: E leaves, F drops it, G sets it off. Above everything else, so F and G
	-- don't pick up or drop a weapon meanwhile.
	viewContext = Instance.new("InputContext")
	viewContext.Name = "DropcamView"
	viewContext.Priority = 3000
	viewContext.Sink = true
	viewContext.Enabled = false
	for key, id in { Q = "AbilityQ", E = "AbilityE" } do
		action(viewContext, "Leave" .. key, { id, Keybinds.Pad[id] }).Pressed:Connect(function()
			if camKey() == key then
				setViewing(false)
			end
		end)
	end
	action(viewContext, "Drop", { "CamDrop", Enum.KeyCode.ButtonX }).Pressed:Connect(function()
		local key = camKey()
		if key and cam and camMode == "mounted" then
			send("cast", key, "drop")
		end
	end)
	action(viewContext, "Detonate", { "CamDetonate", Enum.KeyCode.ButtonB }).Pressed:Connect(function()
		local key = camKey()
		if key and cam then
			send("cast", key, "blow")
		end
	end)
	viewContext.Parent = script

	-- a different ability put on the key in hand (the agent and ability commands): this one goes away
	player.AttributeChanged:Connect(function(attribute)
		if held and attribute == "Ability" .. held.key and player:GetAttribute(attribute) ~= held.name then
			cancel(true)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		putAway(false)
		waitRelease = false
		if steering then
			steering = nil
			clearPreview()
		end
		armorSeen = nil
		viewPrevious = nil
		setViewing(false)
		watch(character)
	end)
	if player.Character then
		task.spawn(watch, player.Character)
	end

	RunService:BindToRenderStep("AbilityAim", Enum.RenderPriority.Camera.Value + 45, function(dt: number)
		updateMap()
		local current = held
		if current then
			if not living() then
				putAway(false)
			elseif current.name == "Soothe" then
				local _, _, root = living()
				if StimPistol.step(dt, root) then -- its darts are gone: back to the weapon
					send("cast", current.key, "cancel")
					finish()
				end
			else
				drawPreview(current.name)
				-- the Shock leaves the hand at the end of the swing
				local released = shockRelease
				if THROWN[current.name] and released and os.clock() - released >= SHOCK_SWING then
					local lob = shockHold == true
					shockHold, shockRelease = nil, nil
					if current.name == "Mud" then
						throwMud()
					else
						throwShock(lob)
					end
				end
				if orbView then
					local how = HOLDS[current.name]
					local place = workspace.CurrentCamera.CFrame * (if current.name == "Rift" then RIFT_HELD elseif how then how.At else HELD)
					if orbMotion then
						local _, _, root = living()
						local lowered, moved = orbMotion:step(dt, root, 0)
						place *= lowered * moved
					end
					if THROWN[current.name] then
						place *= shockPose()
					end
					ViewmodelController:pivotTo(orbView, place)
					if orbSpark then
						orbSpark.CFrame = ViewmodelController:toWorld(orbView.body.CFrame)
					end
					if current.name == "WaterWall" then
						hoverDrone(orbView)
					end
				end
			end
		end
		if tossView then
			local t = (os.clock() - tossStart) / TOSS_TIME
			local letGo = if tossSlam then 0.75 else 0.7
			if t >= 1 or not living() then
				ViewmodelController:destroy(tossView)
				tossView = nil
				if tossSpark then
					tossSpark:Destroy()
					tossSpark = nil
				end
			else
				local pose
				if tossSlam then
					-- the Scan's rock: an underhand lob, the arm down and back, then swung forward and up
					local back = PALM * SWING.UnderBack
					local out = PALM * SWING.UnderOut
					pose = if t < 0.4 then PALM:Lerp(back, math.sin(t / 0.4 * math.pi / 2)) else back:Lerp(out, math.sin((t - 0.4) / 0.6 * math.pi / 2))
				else
					-- a bowling roll: back and down first, then a low swing forward along the floor
					local back = PALM * CFrame.new(0.1, -0.7, 0.9) * CFrame.Angles(math.rad(-55), 0, 0)
					local low = PALM * CFrame.new(0, -1.25, -1.3) * CFrame.Angles(math.rad(15), 0, 0)
					pose = if t < 0.4 then PALM:Lerp(back, math.sin(t / 0.4 * math.pi / 2)) else back:Lerp(low, math.sin((t - 0.4) / 0.6 * math.pi / 2))
				end
				if t >= letGo and tossView.body then
					tossView.body.Transparency = 1 -- let go
				end
				ViewmodelController:pivotTo(tossView, workspace.CurrentCamera.CFrame * pose)
				if tossSpark then
					if t >= letGo then
						tossSpark:Destroy() -- the thrown one takes over
						tossSpark = nil
					else
						tossSpark.CFrame = ViewmodelController:toWorld(tossView.body.CFrame)
					end
				end
			end
		end
		-- everyone else sees the orb in our hand; we see the one in front of the camera
		local character = player.Character
		local orb = character and character:FindFirstChild("AbilityOrb") :: BasePart?
		if orb then
			orb.LocalTransparencyModifier = 1
			for _, item in orb:GetDescendants() do -- the drone's propellers
				if item:IsA("BasePart") then
					item.LocalTransparencyModifier = 1
				elseif item:IsA("ParticleEmitter") then
					item.Enabled = false -- the Shock's electricity: ours is on the ball in front of the camera
				end
			end
		end
		-- the button that used it has to come up before the gun fires
		if waitRelease and not Keybinds.held("Fire") then
			waitRelease = false
		end
		-- a Flame Wall's weapon comes back once the flame has run out
		if wallTool then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local waited = os.clock() - wallSince
			if held or not humanoid or (character and Held.get(player)) then
				wallTool = nil -- something else is out now
			elseif (wallFree and waited >= wallWait) or (wallWait == TOSS_TIME and waited > 0.5 and not player:GetAttribute("FlameWallOut")) or waited > 8 then
				if wallTool.Parent == player:FindFirstChildOfClass("Backpack") then
					Held.equip(player, wallTool)
				end
				wallTool = nil
			end
		end
		local busy = held ~= nil or waitRelease or viewing or os.clock() < warpingUntil or wallTool ~= nil
		if busy ~= using then
			using = busy
			player:SetAttribute("UsingAbility", busy or nil)
		end
		if scannedGui then
			local left = scannedUntil - os.clock()
			scannedGui.Enabled = left > 0
			if left > 0 then
				(scannedGui:FindFirstChild("Words") :: TextLabel).Text = string.format("%s  %.1f", scannedGui:GetAttribute("Word") or "SCANNED", left)
			end
		end
		updateFeed()
		updateSteering()
		updateArmor()
		for _, info in meters do
			updateMeter(info)
		end
		updateQuake(dt)
	end)
end

return AbilityAim
