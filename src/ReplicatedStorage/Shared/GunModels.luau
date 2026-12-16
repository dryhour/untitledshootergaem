-- Where things are on the models in ReplicatedStorage.Assets.Guns.
-- The models all point along -X. Points are fractions of the model's side view:
-- { 0 = muzzle end .. 1 = stock end, 0 = bottom .. 1 = top }.
--   Grip = the right hand, Fore = the left hand, Muzzle = the barrel's height
--   ForeRoll = degrees the left hand is turned palm up: 0 for an upright foregrip, more for a handguard
--   ForeSide = studs the left hand sits off the middle (negative is left)
--   Mag = name of the magazine part, when it isn't called "Mag" or "...Magazine..."
--   Holo = where a holo sight sits on the gun (the middle of its underside); aiming lines up its window
--   HoloRiser = studs the holo sits higher, to clear what's on top of the gun
--   Remove = names of parts the model loses, such as iron sights in the holo's way
-- A model that isn't listed uses its category's values, so new models work right away.
return {
	Categories = {
		["Pistols"] = { Grip = { 0.8, 0.38 }, Fore = { 0.74, 0.26 }, ForeSide = -0.08, Muzzle = 0.88 },
		["Assault Rifles"] = { Grip = { 0.7, 0.33 }, Fore = { 0.34, 0.58 }, ForeRoll = 60, Muzzle = 0.71 },
		["Battle Rifles"] = { Grip = { 0.7, 0.28 }, Fore = { 0.36, 0.57 }, ForeRoll = 60, Muzzle = 0.68 },
		["Snipers"] = { Grip = { 0.76, 0.22 }, Fore = { 0.44, 0.42 }, ForeRoll = 60, Muzzle = 0.6 },
		["SMGs"] = { Grip = { 0.65, 0.42 }, Fore = { 0.2, 0.6 }, ForeRoll = 60, Muzzle = 0.75 },
		["Light Machine Guns"] = { Grip = { 0.7, 0.3 }, Fore = { 0.41, 0.45 }, ForeRoll = 60, Muzzle = 0.58 },
		["Lever Rifles"] = { Grip = { 0.7, 0.44 }, Fore = { 0.42, 0.68 }, ForeRoll = 60, Muzzle = 0.82 },
		["Shotguns"] = { Grip = { 0.71, 0.3 }, Fore = { 0.38, 0.5 }, ForeRoll = 60, Muzzle = 0.73 },
	} :: { [string]: any },

	Guns = {
		["AceShot .45"] = { Grip = { 0.88, 0.38 }, Fore = { 0.82, 0.26 } },
		["Kastet (One Hand)"] = { Grip = { 0.88, 0.38 }, Fore = { 0.82, 0.26 } },
		["Charlie and Satina USP .45"] = { Muzzle = 0.83 },
		["CGS Takedown .30"] = { Muzzle = 0.83 },
		["AM D151"] = { Muzzle = 0.82 },

		["KPFD-408"] = { Grip = { 0.56, 0.42 }, Fore = { 0.27, 0.65 }, Muzzle = 0.76 },
		["C8-Tactical"] = { Muzzle = 0.74 },
		["Forge Tac SCAR L"] = { Grip = { 0.7, 0.3 }, Fore = { 0.36, 0.55 }, Muzzle = 0.64 },
		["E22"] = { Grip = { 0.68, 0.3 }, Fore = { 0.38, 0.6 } },
		["Kalash-200"] = { Grip = { 0.72, 0.43 }, Fore = { 0.41, 0.65 }, Muzzle = 0.79 },

		["Klobb M4-A1 TACTICAL"] = { Holo = { 0.653, 0.834 }, HoloRiser = 0.06, Remove = { "Carry Handle" } },

		["FAL"] = { Grip = { 0.72, 0.27 }, Fore = { 0.42, 0.62 }, Muzzle = 0.76, Holo = { 0.669, 0.89 } },
		["Forge Tac SCAR H"] = { Fore = { 0.36, 0.55 } },
		["Bernadetta LK-160"] = { Grip = { 0.67, 0.28 }, Fore = { 0.32, 0.53 } },

		["AWPer"] = { Grip = { 0.72, 0.3 }, Fore = { 0.46, 0.42 } },
		["RC BALLISTA"] = { Grip = { 0.74, 0.22 }, Fore = { 0.45, 0.58 }, Muzzle = 0.82 },
		["Forge Tac Inception"] = { Grip = { 0.8, 0.18 }, Fore = { 0.5, 0.38 } },
		["M-82"] = { Grip = { 0.78, 0.18 }, Fore = { 0.5, 0.35 }, Muzzle = 0.5 },

		["Charlie and Satina MP-5"] = { Grip = { 0.76, 0.33 }, Fore = { 0.2, 0.72 }, Muzzle = 0.77, Holo = { 0.589, 0.908 } },
		["Charlie & Satina MP-7"] = { Grip = { 0.64, 0.45 }, Fore = { 0.19, 0.5 }, ForeRoll = 0, Muzzle = 0.72 },
		["Bernadetta KPX"] = { Grip = { 0.54, 0.37 }, Fore = { 0.12, 0.57 }, Muzzle = 0.69 },
		["Charlie and Satina UMP-45 LW"] = { Grip = { 0.56, 0.41 }, Fore = { 0.12, 0.55 } },
		["Tecci"] = { Grip = { 0.88, 0.48 }, Fore = { 0.5, 0.5 }, ForeRoll = 0, Muzzle = 0.85 },
		["Uzi"] = { Grip = { 0.63, 0.45 }, Fore = { 0.26, 0.66 }, Muzzle = 0.78 },

		["U-100 MK II"] = {
			Grip = { 0.69, 0.32 },
			Fore = { 0.39, 0.46 },
			ForeRoll = 0,
			Muzzle = 0.6,
			Holo = { 0.658, 0.76 },
			HoloRiser = 0.21, -- over the carry handle
		},
		["M-60"] = { Grip = { 0.73, 0.23 }, Fore = { 0.43, 0.36 }, Muzzle = 0.54, Mag = "Box" },

		["1887"] = { Grip = { 0.72, 0.42 }, Fore = { 0.48, 0.72 }, Muzzle = 0.9 },
		["Bloxchester 1894"] = { Grip = { 0.69, 0.46 }, Fore = { 0.42, 0.63 }, Muzzle = 0.79, Holo = { 0.594, 0.894 } },
		["M1014"] = { Holo = { 0.551, 0.929 } },
	} :: { [string]: any },
}
