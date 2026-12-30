-- Where things are on the models in ReplicatedStorage.Assets.Models.Guns.
-- The models all point along -X. Points are fractions of the model's side view:
-- { 0 = muzzle end .. 1 = stock end, 0 = bottom .. 1 = top }.
--   Grip = the right hand, Fore = the left hand, Muzzle = the barrel's height
--   ForeRoll = degrees the left hand is turned palm up: 0 for an upright foregrip, more for a handguard
--   ForeSide = studs the left hand sits off the middle (negative is left)
--   Mag = name of the magazine part, or the number of its mesh, when it isn't called "Mag" or "...Magazine..."
--   Magazine = one to put in the grip of a model that has none of its own: its Size, and At = where, in the space of the gun's body
--   Mount = where a sight goes on the gun (the middle of its underside); aiming lines up its window
--   MountRiser = studs a red dot sits higher on a block, to clear what's on top of the gun; ScopeRiser = the same for a scope
--   Sight = the one it comes with (see Attachments); without it the gun has its own irons or scope
--   Irons = for aiming without a sight on it: the top of the rear sight (or the middle of its hole) and the tip of
--     the front post, or two points in the middle of its own scope; aiming looks along the line through both. IronsSide = studs they (and the barrel, and
--     so a sight or suppressor put on it) sit off the middle
--   MuzzleBack = studs the end of the barrel is behind the front of the gun, when something else sticks out further
--   Remove = names of parts, or models of them, that come off when a sight goes on: what is in its way
--   Rack = what the left hand pulls when the gun is drawn (see RackPose): Part, the part's name, or its mesh's number
--     when it has no name of its own; Side, where its handle is (a key of RackPose.Hands); At, where on the part:
--     { 0 = its front .. 1 = its back, 0 = its bottom .. 1 = its top }. Without one there is nothing to pull.
--     Side = "Lever" is a lever the right hand works: it turns about At.
-- A model that isn't listed uses its category's values, so new models work right away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AR_HANDLE = { Part = "Charging Handle", Side = "Rear", At = { 0.96, 0.5 } }

local GunModels = {
	Categories = {
		["Pistols"] = { Grip = { 0.8, 0.38 }, Fore = { 0.74, 0.26 }, ForeSide = -0.08, Rack = { Part = "Slide", Side = "Slide", At = { 0.86, 1 } }, Muzzle = 0.88, Mount = { 0.72, 0.94 } },
		["Assault Rifles"] = { Grip = { 0.7, 0.33 }, Fore = { 0.34, 0.58 }, ForeRoll = 60, Muzzle = 0.71, Mount = { 0.6, 0.84 } },
		["Battle Rifles"] = { Grip = { 0.7, 0.28 }, Fore = { 0.36, 0.57 }, ForeRoll = 60, Muzzle = 0.68, Mount = { 0.6, 0.84 } },
		["Snipers"] = { Grip = { 0.76, 0.22 }, Fore = { 0.44, 0.42 }, ForeRoll = 60, Muzzle = 0.6, Mount = { 0.6, 0.7 } },
		["SMGs"] = { Grip = { 0.65, 0.42 }, Fore = { 0.2, 0.6 }, ForeRoll = 60, Muzzle = 0.75, Mount = { 0.5, 0.9 } },
		["Light Machine Guns"] = { Grip = { 0.7, 0.3 }, Fore = { 0.41, 0.45 }, ForeRoll = 60, Muzzle = 0.58, Mount = { 0.65, 0.8 } },
		["Lever Rifles"] = { Grip = { 0.7, 0.44 }, Fore = { 0.42, 0.68 }, ForeRoll = 60, Muzzle = 0.82, Mount = { 0.55, 0.92 } },
		["Shotguns"] = { Grip = { 0.71, 0.3 }, Fore = { 0.38, 0.5 }, ForeRoll = 60, Muzzle = 0.73, Mount = { 0.55, 0.92 } },
	} :: { [string]: any },

	Guns = {
		["Klobb XR177"] = { Rack = AR_HANDLE, Irons = { { 0.700, 0.970 }, { 0.166, 0.973 } }, Mount = { 0.645, 0.989 }, Sight = "EOTech", Muzzle = 0.699 },
		["Klobb M-16-A1"] = { Rack = AR_HANDLE, Irons = { { 0.690, 0.968 }, { 0.170, 0.941 } }, Mount = { 0.642, 0.985 }, Sight = "Aimpoint T2", Muzzle = 0.665 },
		["Klobb POLICE M4-A1"] = { Rack = AR_HANDLE, Irons = { { 0.675, 0.979 }, { 0.156, 0.972 } }, Mount = { 0.600, 0.831 }, MountRiser = 0.06, Sight = "EOTech", Remove = { "Carry Handle" }, Muzzle = 0.730 },
		["Bloxxing Hi-Power"] = { Irons = { { 0.842, 1.001 }, { 0.061, 0.994 } } },
		["Bernadetta M92FS"] = { Irons = { { 0.810, 0.998 }, { 0.066, 0.999 } } },
		["L35"] = { Mount = { 0.76, 0.95 }, Irons = { { 0.906, 0.999 }, { 0.065, 0.991 } } },
		["Wolfram PP7"] = { Irons = { { 0.789, 1.000 }, { 0.067, 0.997 } } },
		["Singuard Arms PBX-45"] = { Irons = { { 0.887, 1.000 }, { 0.144, 1.000 } } },
		["XRK Blox-Kite"] = { Irons = { { 0.832, 1.000 }, { 0.037, 0.997 } } },
		["Makarova"] = { Irons = { { 0.853, 1.000 }, { 0.059, 0.996 } }, IronsSide = 0.005 },
		["Hawk & Little P226"] = { Irons = { { 0.857, 1.000 }, { 0.107, 0.998 } }, Mount = { 0.72, 0.957 } },
		["Hawk & Little PX9109L"] = { Irons = { { 0.800, 0.999 }, { 0.055, 0.988 } } },
		["Klobb M1911"] = { Irons = { { 0.800, 0.999 }, { 0.056, 0.988 } } },
		["Geist 17"] = { Rack = { Part = "Meshes/Slide (7)", Side = "Slide", At = { 0.86, 1 } }, Irons = { { 0.867, 0.999 }, { 0.071, 0.999 } } },
		["AceShot .45"] = { Grip = { 0.88, 0.38 }, Fore = { 0.82, 0.26 }, Irons = { { 0.864, 0.999 }, { 0.042, 0.988 } } },
		["Kastet (One Hand)"] = {
			Mount = { 0.7, 0.885 },
			Grip = { 0.88, 0.38 },
			Fore = { 0.82, 0.26 },
			Magazine = { Size = Vector3.new(0.045, 0.36, 0.1), At = CFrame.new(-0.015, -0.085, 0.47) * CFrame.Angles(math.atan(-0.28), 0, 0) },
		},
		["Charlie and Satina USP .45"] = { Muzzle = 0.83, Irons = { { 0.862, 1.001 }, { 0.064, 0.999 } } },
		["CGS Takedown .30"] = { Muzzle = 0.83, MuzzleBack = 0.048, Irons = { { 0.905, 1.001 }, { 0.070, 0.980 } }, IronsSide = 0.005 },
		["AM D151"] = { Muzzle = 0.82, Irons = { { 0.815, 0.981 }, { 0.121, 0.977 } }, IronsSide = 0.004, Mount = { 0.680, 0.940 } },

		["KPFD-408"] = { Rack = { Part = "Handle", Side = "Left", At = { 0.85, 0.3 } }, Irons = { { 0.510, 0.986 }, { 0.056, 0.968 } }, Grip = { 0.56, 0.42 }, Fore = { 0.27, 0.65 }, Muzzle = 0.736, Mount = { 0.7, 0.898 }, Sight = "Holosun" },
		["C8-Tactical"] = { Rack = AR_HANDLE, Irons = { { 0.673, 0.979 }, { 0.181, 0.972 } }, Muzzle = 0.733, Mount = { 0.600, 0.842 }, MountRiser = 0.06, Sight = "Aimpoint T2", Remove = { "Carry Handle" } },
		["Forge Tac SCAR L"] = { Rack = { Part = "Bolt", Side = "Left", At = { 0.39, 0.9 } }, Irons = { { 0.739, 0.966 }, { 0.280, 0.966 } }, IronsSide = -0.005, Grip = { 0.7, 0.3 }, Fore = { 0.36, 0.55 }, Muzzle = 0.665, Mount = { 0.613, 0.836 }, Sight = "EOTech", Remove = { "Front Sight", "MeshPart" } },
		["E22"] = { Rack = { Part = "Bolt", Side = "Top", At = { 0.07, 1 } }, Irons = { { 0.707, 0.965 }, { 0.247, 0.969 } }, IronsSide = -0.017, Grip = { 0.68, 0.3 }, Fore = { 0.38, 0.6 }, Mount = { 0.550, 0.836 }, MountRiser = 0.06, Sight = "Holosun" },
		["Kalash-200"] = { Rack = { Part = "Bolt", Side = "Left", At = { 0.48, 0.85 } }, Irons = { { 0.710, 0.997 }, { 0.116, 0.970 } }, IronsSide = -0.0025, Grip = { 0.72, 0.43 }, Fore = { 0.41, 0.65 }, Muzzle = 0.773, Mount = { 0.588, 0.933 }, Sight = "Aimpoint T2" },

		["Klobb M4-A1 TACTICAL"] = { Rack = AR_HANDLE, Irons = { { 0.680, 0.978 }, { 0.205, 0.969 } }, Mount = { 0.653, 0.834 }, MountRiser = 0.06, Remove = { "Carry Handle" }, Sight = "EOTech", Muzzle = 0.727 },

		["FAL"] = { Rack = { Part = "Charging Handle", Side = "Left", At = { 0.06, 0.8 } }, Irons = { { 0.747, 0.967 }, { 0.269, 0.970 } }, IronsSide = -0.038, Grip = { 0.72, 0.27 }, Fore = { 0.42, 0.62 }, Muzzle = 0.750, Mount = { 0.669, 0.858 }, Sight = "Holosun" },
		["Forge Tac SCAR H"] = { Rack = { Part = "Bolt", Side = "Left", At = { 0.42, 0.9 } }, Irons = { { 0.742, 0.960 }, { 0.291, 0.961 } }, IronsSide = -0.009, Fore = { 0.36, 0.55 }, Mount = { 0.613, 0.798 }, Sight = "EOTech", Remove = { "Front Sight", "Back Sight", "Sight 2" }, Muzzle = 0.619 },
		["Bernadetta LK-160"] = { Rack = { Part = "Bolt", Side = "Left", At = { 0.06, 0.9 } }, Irons = { { 0.720, 0.987 }, { 0.229, 0.977 } }, Grip = { 0.67, 0.28 }, Fore = { 0.32, 0.53 }, Mount = { 0.600, 0.866 }, Sight = "Aimpoint T2", Remove = { "Iron" } },

		["AWPer"] = { Rack = { Part = "Bolt", Side = "Right", At = { 0.92, 0.1 } }, Mount = { 0.6, 0.7 }, Remove = { "XRK 14x Scope" }, Irons = { { 0.75, 0.846 }, { 0.5, 0.846 } }, Grip = { 0.72, 0.3 }, Fore = { 0.46, 0.42 }, Muzzle = 0.616 },
		["RC BALLISTA"] = { Rack = { Part = "113025557847131", Side = "Right", At = { 0.92, 0.5 } }, Mount = { 0.55, 1 }, Sight = "RC Scope", Grip = { 0.74, 0.22 }, Fore = { 0.45, 0.58 }, Muzzle = 0.837, Mag = "120634416094068" },
		["Forge Tac Inception"] = { Rack = { Part = "73008067575098", Side = "Right", At = { 0.75, 0.1 } }, Mount = { 0.62, 0.74 }, Remove = { "FORGE TAC 10x20 SCOPE" }, Irons = { { 0.75, 0.855 }, { 0.5, 0.855 } }, Grip = { 0.8, 0.18 }, Fore = { 0.5, 0.38 }, Mag = "119233569180120" },
		["M-82"] = { Rack = { Part = "Bolt", Side = "Right", At = { 0.04, 0.5 } }, Mount = { 0.64, 0.61 }, Remove = { "Tobastian and Sylla 8x15mm Scope" }, Irons = { { 0.8, 0.735 }, { 0.5, 0.735 } }, Grip = { 0.78, 0.18 }, Fore = { 0.5, 0.35 }, Muzzle = 0.5 },

		["Charlie and Satina MP-5"] = { Rack = { Part = "Handle", Side = "Left", At = { 0.3, 0.5 } }, Irons = { { 0.720, 0.982 }, { 0.097, 0.962 } }, Grip = { 0.76, 0.33 }, Fore = { 0.2, 0.72 }, Muzzle = 0.759, Mount = { 0.589, 0.908 }, Sight = "Aimpoint T2" },
		["Charlie & Satina MP-7"] = { Rack = { Part = "Charging Handle", Side = "Rear", At = { 0.96, 0.5 } }, Mount = { 0.6, 0.87 }, Remove = { "RearPart", "Rear", "FrontPart", "Front Sight" }, Grip = { 0.64, 0.45 }, Fore = { 0.19, 0.5 }, ForeRoll = 0, Muzzle = 0.705, Irons = { { 0.829, 0.985 }, { 0.213, 0.981 } }, IronsSide = -0.006 },
		["Bernadetta KPX"] = { Rack = { Part = "Bolt", Side = "Left", At = { 0.3, 0.5 } }, Mount = { 0.4, 0.84 }, Remove = { "PL Sights" }, Grip = { 0.54, 0.37 }, Fore = { 0.12, 0.57 }, Muzzle = 0.719, Irons = { { 0.547, 0.983 }, { 0.137, 0.985 } } },
		["Charlie and Satina UMP-45 LW"] = { Rack = { Part = "Handle", Side = "Left", At = { 0.1, 0.4 } }, Mount = { 0.42, 0.922 }, Grip = { 0.56, 0.41 }, Fore = { 0.12, 0.55 }, Irons = { { 0.574, 0.974 }, { 0.078, 0.963 } } },
		["Tecci"] = { Rack = { Part = "Bolt", Side = "Left", At = { 0.22, 0.5 } }, Mount = { 0.7, 0.97 }, Grip = { 0.88, 0.48 }, Fore = { 0.5, 0.5 }, ForeRoll = 0, Muzzle = 0.867, Irons = { { 0.935, 1.000 }, { 0.061, 0.990 } } },
		["Uzi"] = { Rack = { Part = "Handle", Side = "Top", At = { 0.07, 1 } }, Mount = { 0.5, 0.89 }, Grip = { 0.63, 0.45 }, Fore = { 0.26, 0.66 }, Muzzle = 0.790, Irons = { { 0.890, 0.960 }, { 0.238, 0.960 } } },

		["U-100 MK II"] = {
			Rack = { Part = "Handle", Side = "Left", At = { 0.07, 0.3 } },
			Sight = "EOTech",
			Irons = { { 0.771, 0.795 }, { 0.312, 0.797 } },
			IronsSide = -0.036,
			Grip = { 0.69, 0.32 },
			Fore = { 0.39, 0.46 },
			ForeRoll = 0,
			Muzzle = 0.625,
			Mount = { 0.658, 0.76 },
			MountRiser = 0.21, -- over the carry handle
			ScopeRiser = 0.24,
		},
		["M-60"] = { Rack = { Part = "Bolt", Side = "Right", At = { 0.03, 0.7 } }, Mount = { 0.685, 0.78 }, MountRiser = 0.1, ScopeRiser = 0.1, Grip = { 0.73, 0.23 }, Fore = { 0.43, 0.36 }, Muzzle = 0.574, Mag = "Box", Irons = { { 0.599, 0.936 }, { 0.107, 0.898 } }, IronsSide = -0.007 },

		["1887"] = { Rack = { Part = "Lever", Side = "Lever", At = { 0.2, 0.6 } }, Mount = { 0.612, 0.96 }, Grip = { 0.72, 0.42 }, Fore = { 0.48, 0.72 }, Muzzle = 0.927, Irons = { { 0.608, 1.008 }, { 0.021, 1.001 } } },
		["Bloxchester 1894"] = { Rack = { Part = "Lever", Side = "Lever", At = { 0.2, 0.6 } }, Irons = { { 0.468, 0.955 }, { 0.025, 0.953 } }, Grip = { 0.69, 0.46 }, Fore = { 0.42, 0.63 }, Muzzle = 0.863, Mount = { 0.594, 0.894 }, Sight = "Aimpoint T2" },
		["M1014"] = { Rack = { Part = "Bolt", Side = "Right", At = { 0.38, 0.7 } }, Irons = { { 0.647, 0.968 }, { 0.030, 0.954 } }, IronsSide = -0.007, Muzzle = 0.778, Mount = { 0.551, 0.929 }, Sight = "Holosun" },
	} :: { [string]: any },
}

-- The folder the guns are in, with one for each category; nil where there are none (the main menu).
function GunModels.folder(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = assets and assets:FindFirstChild("Models")
	return models and models:FindFirstChild("Guns")
end

return GunModels
