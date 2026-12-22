-- Tuning for the knife, in slot 3 of everyone's inventory. Times in seconds, distances in studs.
local KnifeConfig = {
	-- The knives there are: the first for everyone, the others from crates (Shared/Skins), put on in the main menu:
	--   Model = which one in Assets.Models.Knives, with its blade along -X
	--   Turn = degrees it is turned about the blade to stand on its edge, as the first does (edge down, flat to the side)
	--   Style = how it is swung (Shared/KnifeSwing)
	--   Spin = turns it makes in the hand as it is taken out (below 0: the other way round)
	--   Size = how much bigger or smaller than the others it is made
	--   Pivot = where it spins about (the finger it turns on), studs from the middle of the handle part: +X toward the end
	--     of the handle
	Skins = {
		{ Name = "Default", Model = "Default", Style = "Slash" },
		{ Name = "Skeleton", Model = "Skeleton", Turn = 90, Style = "Slash", Spin = 1, Pivot = Vector3.new(0.2, 0, 0) },
		{ Name = "T-Dagger", Model = "TDagger", Turn = 90, Style = "Stab", Size = 1.3 },
		{ Name = "Karambit", Model = "Karambit", Turn = 90, Style = "Hook", Spin = -1, Pivot = Vector3.new(0.3, 0, 0) },
	},
	SkinAttribute = "KnifeSkin", -- on the tool: the Name of its skin
	Scale = 0.55, -- how big it is in the world, next to the model

	Damage = 55,
	BackDamage = 200, -- from behind: enough for anyone
	BackAngle = 60, -- how far off straight behind them still counts, degrees
	Range = 7, -- from the eyes
	Width = 14, -- a swing also catches what is this many degrees to either side, or above and below
	Interval = 0.55, -- between swings
	Knock = 18, -- how hard a killed body is thrown

	SwingSound = "GrenadeThrow", -- in Assets.Sounds
	SoundNear = 8, -- full volume up to here
	SoundFar = 35, -- and silent past here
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
