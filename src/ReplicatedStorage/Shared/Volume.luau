-- The master volume. Every sound plays through one SoundGroup, so the Settings menu can turn them all
-- up or down together. Client only: each player sets their own.
local SoundService = game:GetService("SoundService")

local DEFAULT = 0.5 -- full volume was too loud; players change it in Settings

local Volume = {}

local master: SoundGroup? = nil

-- The SoundGroup every sound goes through. Give it to a Sound before playing it (sound.SoundGroup);
-- SettingsController also puts any sound that has no group into it.
function Volume.group(): SoundGroup
	local group = master
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = "Master"
		group.Volume = DEFAULT
		group.Parent = SoundService
		master = group
	end
	return group
end

return Volume
