-- Tuning for the knife, in slot 3 of everyone's inventory. Times in seconds, distances in studs.
local KnifeConfig = {
	-- The knives there are: the first for everyone, the others from crates (Shared/Skins), put on in the main menu:
	--   Model = which one in Assets.Models.Knives, with its blade along -X
	--   Turn = degrees it is turned about the blade to stand on its edge, as the first does (edge down, flat to the side)
	--   Style = how it is swung (Shared/KnifeSwing)
	--   Swing = and how in first person, if not like that
	--   Heavy = how its heavy attack is swung (the right button), for one that has that
	--   Spin = turns it makes in the hand as it is taken out (below 0: the other way round)
	--   Size = how much bigger or smaller than the others it is made
	--   Pivot = where it spins about: the middle of the hole its finger goes through, studs from the middle of the handle
	--     part: +X toward the end of the handle, +Y toward the spine
	--   Hook = it is held in the fist, and slides out to the index finger to spin; the others have that in it already
	--   Folds = the pins it folds about, studs from the middle of the handle part, as Pivot: Blade, the blade's on the handle
	--     that stays in the hand, and Bite, the other handle's on the blade. Parts = which mesh each of those two is
	Skins = {
		{ Name = "Default", Model = "Default", Style = "Slash", Swing = "Wide", Heavy = "Heavy" },
		{ Name = "Skeleton", Model = "Skeleton", Turn = 90, Style = "Slash", Swing = "Side", Heavy = "Jab", Spin = 1, Pivot = Vector3.new(-0.194, 0, 0), Hook = true },
		{ Name = "T-Dagger", Model = "TDagger", Turn = 90, Style = "Stab", Heavy = "Uppercut", Size = 1.3 },
		{ Name = "Karambit", Model = "Karambit", Turn = 90, Style = "Hook", Heavy = "Reap", Spin = -1, Pivot = Vector3.new(0.214, -0.169, 0) },
		{ Name = "Combat", Model = "Combat", Turn = 90, Style = "Combat", Swing = "Hack", Heavy = "Plunge" },
		{
			Name = "Butterfly",
			Model = "Butterfly",
			Turn = 90,
			Style = "Butterfly",
			Swing = "Flip",
			Heavy = "Spike",
			Folds = { Blade = Vector3.new(-0.315, 0.081, 0), Bite = Vector3.new(-0.37, 0.007, 0) },
			Parts = { ["Butterfly_knife.001_Plane.010"] = "Blade", ["Butterfly_knife.002_Plane.011"] = "Bite" },
		},
	},
	SkinAttribute = "KnifeSkin", -- on the tool: the Name of its skin
	FoldAttribute = "Fold", -- on its parts that fold: which of its Folds they turn about
	Scale = 0.55, -- how big it is in the world, next to the model

	Damage = 55,
	BackDamage = 200, -- from behind: enough for anyone
	BackAngle = 60, -- how far off straight behind them still counts, degrees
	Range = 5, -- from the eyes
	Width = 14, -- a swing also catches what is this many degrees to either side, or above and below
	Interval = 0.55, -- between swings
	HeavyDamage = 80, -- of the heavy attack from the front; from behind it is BackDamage too
	HeavyInterval = 1.1, -- and until the next swing. When it lands is in KnifeSwing (Lands)
	Knock = 18, -- how hard a killed body is thrown
	HitStop = 0.045, -- the blade hangs in whoever it hits for this long, on the screen of who swung it
	DeepStop = 0.08, -- and if that killed them, or was from behind
}

-- The skin of that name, or the first.
function KnifeConfig.skin(name: any): any
	for _, skin in KnifeConfig.Skins do
		if skin.Name == name then
			return skin
		end
	end
	return KnifeConfig.Skins[1]
end

return KnifeConfig
