-- Tuning for every gun. A Tool picks its entry with the "GunType" attribute.
-- Angles are in degrees, times in seconds, distances in studs.
-- A gun is a model in Assets.Models.Guns. It starts from Base, then takes what its category (the folder
-- it is in) changes, then what Overrides changes for that one gun.
local GunModels = require(script.Parent:WaitForChild("GunModels"))
local merge = require(script.Parent:WaitForChild("Utils"):WaitForChild("merge"))

-- Damage ranges are written in metres. A gun does full damage up to its range, then tapers to
-- `keep` of it by twice that far.
local STUDS_PER_METER = 3.57
local function falloff(meters: number, keep: number?): any
	return { Start = meters * STUDS_PER_METER, End = meters * 2 * STUDS_PER_METER, Min = keep or 0.75 }
end
-- What a category does with a suppressor on (GunStats puts it on top)
local function suppressed(head: number, body: number, legs: number, meters: number): any
	return { Damage = { Head = head, Body = body, Legs = legs }, Falloff = falloff(meters) }
end

-- What every gun starts from
local Base: { [string]: any } = {
	-- Names of sounds in ReplicatedStorage.Assets.Sounds
	Sounds = {
		Fire = "Default Fire",
		Reload = "AR Reload",
		-- ReloadTactical: instead of Reload when there are still rounds in the gun
		-- Shell: each shell going in, for guns loaded one at a time
		-- Cycle: working the lever after a shot
		-- Rack: pulling the bolt or slide back when it is drawn
		Equip = "Equip Secondary",
		Rack = "Default Reload",
	},
	Slot = "Main", -- or "Sidearm": with RANDOM_GUNS_ENABLED you spawn with one of each
	Loudness = 1, -- of shots, and how far off others hear them
	Flash = true, -- at the muzzle
	FirePitch = 0.06, -- each shot sounds up to this much higher or lower (0.06 = 6%); 0 for always the same

	-- Firing
	FireInterval = 0.085, -- ~700 rounds per minute
	MagSize = 30,
	Magazines = 3, -- spare magazines carried, on top of the one in the gun
	ReloadTime = 2.2,
	RackTime = 0.9, -- pulling the bolt or slide back when it is drawn, before it can fire (guns with a Rack in GunModels)
	Range = 600,
	Penetration = 2.5, -- studs of wall a bullet goes through straight on; less at an angle (see Ballistics)
	Tracers = true,
	TracerEvery = 3, -- one round in three is a tracer, and so are the last three in the magazine

	-- Damage per hit, by where it lands. Players and dummies have 100 health, so a head shot
	-- kills outright, a body shot takes a third (three to kill; arms count as body) and a leg
	-- shot hardly anything.
	Damage = {
		Head = 100,
		Body = 34,
		Legs = 10,
	},

	-- Accuracy (cone half-angle)
	HipSpread = 0.3, -- standing still it is nearly exact
	AimSpread = 0.05,
	MoveSpread = 3.4, -- added at full run speed, or half of it at full aimed walking speed (all of it in a scope)
	JumpSpread = 14, -- added while in the air, aiming or not
	LandRecoverTime = 0.4, -- after landing, how long the jump spread takes to fade out
	HipBloomPerShot = 0.12, -- hip fire gets looser during a spray
	HipBloomMax = 1.5,

	-- Aiming down sights
	AimFov = 48,
	AimTime = 0.2,
	AimSensitivity = 0.6,
	AimWalkSpeed = 10,

	-- Recoil: each shot kicks the camera up and sideways, and the player has to pull down.
	Recoil = {
		Vertical = 0.95, -- first shot
		VerticalDecay = 0.05, -- less per following shot...
		VerticalMin = 0.5, -- ...down to this
		Horizontal = 0.3, -- side-to-side drift of the pattern
		HorizontalFreq = 0.55,
		HorizontalRandom = 0.12,
		HipMultiplier = 1.25,
		AimMultiplier = 0.6, -- on the sights or in a scope
		EasyShots = 3, -- the first this many shots of a spray kick only EasyMultiplier of the usual
		EasyMultiplier = 0.35,
		RecoverDelay = 0.14, -- after the last shot, before the camera comes back
		RecoverSpeed = 7,
		ResetTime = 0.35, -- pause that restarts the pattern
	},

	-- How the gun moves in the hands, and the camera with each shot. Speed: how fast it reacts. Damping: 1 settles without
	-- overshooting, less swings more.
	Springs = {
		Recoil = { Speed = 16, Damping = 0.65 },
		Kick = { Speed = 40, Damping = 0.55 }, -- the camera jumping up with a shot
		Sway = { Speed = 12, Damping = 0.5 }, -- trailing behind the mouse
		Move = { Speed = 10, Damping = 0.5 }, -- strafing, jumping and landing
		Jump = { Speed = 11, Damping = 0.25 }, -- bouncing after a jump and a landing; less damping bounces longer
		Walk = { Speed = 9, Damping = 0.8 }, -- easing in and out of the walking bob
		Equip = { Speed = 14, Damping = 0.6 }, -- coming up when drawn
		Reload = { Speed = 18, Damping = 0.85 }, -- turning toward the hand
		Aim = { Damping = 0.8 }, -- its speed comes from AimTime
	},

	-- Where the rear sight sits relative to the camera
	HipOffset = CFrame.new(0.6, -0.55, -1.7) * CFrame.Angles(0, math.rad(3), math.rad(-3)), -- turned a little toward the crosshair
	AimOffset = CFrame.new(0, 0, -0.75), -- the sight line goes through the middle of the screen, where bullets go
	-- During a reload the gun turns its magazine well toward the left hand (at the rear sight)
	ReloadTilt = CFrame.new(-0.15, 0.06, 0.05) * CFrame.Angles(math.rad(10), math.rad(6), math.rad(-24)),

	-- How other people see the character hold it (see CharacterPose). Positions are studs from the
	-- middle of the upper torso: +X right, +Y up, -Z ahead. The left hand goes to the gun's LeftGrip.
	BodyHold = {
		RightHand = Vector3.new(0.5, 0.1, -0.6), -- further ahead for guns with a long stock
		Stock = 0.2, -- how far the end of the stock may sink into the shoulder (Z)
		Stance = 40, -- degrees the shoulders turn, so the left arm reaches the handguard
		RightElbow = Vector3.new(0.7, -1, 0.3), -- the way the elbows bend
		LeftElbow = Vector3.new(-0.5, -1, 0),
	},

	-- First-person arms, in camera space (+X right, +Y up, -Z forward). The hands grab
	-- the RightGrip / LeftGrip attachments on the gun; the elbows bend toward the poles.
	Arms = {
		RightShoulder = Vector3.new(1.1, -1.35, 0.2),
		LeftShoulder = Vector3.new(-1.3, -1.35, -0.3),
		RightElbowPole = Vector3.new(1, -0.6, 0.2),
		LeftElbowPole = Vector3.new(-0.6, -1, 0),
		Scale = 1.4, -- the gun is big next to Rthro arms
	},
}

local Categories: { [string]: any } = {
	["Pistols"] = {
		Loudness = 0.8, -- heavier guns carry further
		Slot = "Sidearm",
		Sounds = { Fire = "Pistol Fire", Reload = "Pistol Reload" },
		Penetration = 2,
		FireInterval = 0.17,
		MagSize = 12,
		Magazines = 4,
		ReloadTime = 1.6,
		RackTime = 0.65,
		Damage = { Head = 78, Body = 26, Legs = 22 }, -- a light pistol; heavy ones are in Overrides
		Falloff = falloff(20),
		HipSpread = 0.25,
		AimFov = 58,
		AimTime = 0.14,
		AimWalkSpeed = 13,
		AimOffset = CFrame.new(0, 0, -1.3), -- held out at arm's length
		Arms = { Scale = 1.15 },
		BodyHold = { RightHand = Vector3.new(0.08, 0.35, -1.5), Stance = 0 }, -- both arms out
	},
	["Assault Rifles"] = {
		Loudness = 1.3, -- heavier guns carry further
		Sounds = { Fire = "AR Fire" },
		FireInterval = 0.092,
		Penetration = 4,
		Damage = { Head = 160, Body = 40, Legs = 34 },
		Falloff = falloff(30),
		Suppressed = suppressed(140, 30, 20, 20),
		AimFov = 45,
	},
	["Battle Rifles"] = {
		Loudness = 1.5, -- heavier guns carry further
		Sounds = { Fire = "DMR Fire", Reload = "DMR Reload", ReloadTactical = "DMR Reload Tactical" },
		FireInterval = 0.12,
		Penetration = 5,
		MagSize = 20,
		Damage = { Head = 100, Body = 50, Legs = 18 },
		AimFov = 42,
		Recoil = { Vertical = 1.3, VerticalMin = 0.8 },
	},
	["Snipers"] = {
		Loudness = 2.2, -- heavier guns carry further
		Sounds = { Fire = "Bolt Fire", Reload = "DMR Reload", ReloadTactical = "DMR Reload Tactical" },
		ModelScale = 0.6,
		FireInterval = 1.3,
		MagSize = 5,
		Magazines = 4,
		ReloadTime = 3,
		RackTime = 1.15,
		Range = 1500,
		Penetration = 9,
		TracerEvery = 1,
		Damage = { Head = 255, Body = 160, Legs = 120 },
		Falloff = falloff(50, 0.85),
		Suppressed = suppressed(180, 155, 110, 40),
		HipSpread = 5,
		AimSpread = 0,
		AimFov = 20,
		AimTime = 0.3,
		AimSensitivity = 0.3,
		AimWalkSpeed = 7,
		Scope = true, -- aiming looks through a scope instead of over the gun
		MoveSpread = 4,
		Recoil = { Vertical = 3, VerticalMin = 3 },
	},
	["SMGs"] = {
		Loudness = 1.0, -- heavier guns carry further
		Sounds = { Fire = "SMGFire" },
		FireInterval = 0.075,
		Damage = { Head = 100, Body = 26, Legs = 9 },
		AimFov = 52,
		AimWalkSpeed = 13,
	},
	["Light Machine Guns"] = {
		Loudness = 1.7, -- heavier guns carry further
		Sounds = { Fire = "LMGFire" },
		FireInterval = 0.095,
		Penetration = 6,
		MagSize = 100,
		ReloadTime = 4.5,
		Damage = { Head = 87, Body = 30, Legs = 32 },
		Falloff = falloff(30),
		Suppressed = suppressed(60, 25, 22, 20),
		HipSpread = 0.7,
		AimTime = 0.32,
		AimWalkSpeed = 7,
	},
	["Lever Rifles"] = {
		Loudness = 1.4, -- heavier guns carry further
		Sounds = { Fire = "Bolt Fire & QuickReload", Reload = "Pistol Revolver Reload" },
		FireInterval = 0.7,
		Penetration = 5,
		MagSize = 8,
		Magazines = 4,
		ReloadTime = 2.6,
		TracerEvery = 1,
		Damage = { Head = 100, Body = 70, Legs = 30 },
		AimFov = 40,
		Recoil = { Vertical = 2, VerticalMin = 2 },
	},
	["Shotguns"] = {
		Loudness = 1.5, -- heavier guns carry further
		Sounds = { Fire = "Pump Shotty Fire", Shell = "Pump Shotty Reload" },
		FireInterval = 0.4,
		MagSize = 7,
		Magazines = 4,
		Range = 200,
		Penetration = 1, -- each pellet
		TracerEvery = 1,

		Pellets = 8, -- per shell
		PelletSpread = 3, -- how wide they fan out (cone half-angle), on top of the aim spread below
		Damage = { Head = 22, Body = 14, Legs = 9 }, -- per pellet
		Falloff = { Start = 25, End = 90, Min = 0.25 }, -- full damage up to Start, Min of it from End on
		HipSpread = 1,
		AimSpread = 0.3,
		HipBloomPerShot = 0.3,

		-- Loads one shell at a time; firing stops the reload
		ShellStart = 0.35, -- before the first one
		ShellTime = 0.5, -- each
		CasingColor = Color3.fromRGB(170, 35, 30),
		Recoil = { Vertical = 2.4, VerticalMin = 2.2 },
	},
}

-- Changes for a single gun, by model name, e.g. ["Uzi"] = { FireInterval = 0.06 }
local Overrides: { [string]: any } = {
	["AWPer"] = {
		Sounds = { Fire = "Awp Fire" },
	},
	-- the heavy pistol: hits hard, kicks hard, slow
	["AceShot .45"] = {
		Damage = { Head = 160, Body = 55, Legs = 47 },
		Falloff = falloff(30),
		FireInterval = 0.4,
		MagSize = 7,
		Recoil = { Vertical = 2.6, VerticalMin = 2.2 },
	},
	-- a machine pistol that fires three rounds for each pull of the trigger
	["Tecci"] = {
		Slot = "Sidearm",
		RackTime = 0.65,
		Burst = 3,
		BurstInterval = 0.07,
		FireInterval = 0.4, -- from the last round of one burst to the next
		MagSize = 24,
		Damage = { Head = 78, Body = 26, Legs = 22 },
		Falloff = falloff(20),
	},
	["1887"] = {
		Sounds = { Cycle = "Default Reload" },
		FireInterval = 0.95,
		MagSize = 5,
		PelletSpread = 2.6,
		Damage = { Head = 28, Body = 18, Legs = 11 },
		CycleDelay = 0.3, -- lever action: worked this long after each shot, which throws out the casing
		Recoil = { Vertical = 3, VerticalMin = 3 },
	},
}

-- Guns that behave like another category than the folder they are in
local CategoryOf: { [string]: string } = {
	["1887"] = "Shotguns",
}

local Guns = { Base = Base } -- Base is for whatever else is held like a gun (GrenadeController)
return setmetatable(Guns :: any, {
	-- works out a model's entry the first time it is asked for
	__index = function(_, gunType: any): any
		local models = GunModels.folder()
		local model = if models and typeof(gunType) == "string" then models:FindFirstChild(gunType, true) else nil
		local category = model and model.Parent and Categories[CategoryOf[gunType] or model.Parent.Name]
		if not category then
			return nil
		end
		local cfg = merge(Base, { DisplayName = gunType:upper(), ModelScale = 0.65 })
		cfg = merge(merge(cfg, category), Overrides[gunType] or {})
		rawset(Guns, gunType, cfg)
		return cfg
	end,
}) :: any
