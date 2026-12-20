-- Everything that can go on a gun. A gun has one slot of each kind in Slots, and any gun takes any of
-- these. What is on one is written on its tool, in the attributes MuzzleAttachment and SightAttachment;
-- AttachmentService (server) puts them on, and GunStats works out what they do to the gun.
--   Slot = which slot it takes
--   Model = its model in Assets.Models.Guns.Attachments, pointing the way the guns do (along -X)
--   Reticle = it is a holo sight, built by GunBuilder, showing this entry of Reticles
--   Config = what it changes in the gun's GunConfig entry
--   ScopedConfig = the same for guns that already look through a scope, instead of Config
--   Scale = numbers of the GunConfig entry it multiplies
-- With nothing in the Sight slot a gun has its own iron sights or scope.
local Reticles = require(script.Parent:WaitForChild("Reticles"))

local Attachments = {
	Slots = { "Muzzle", "Sight" },
	All = {} :: { [string]: any },
}

-- Heard less far off (Loudness), no flash and no tracers. Its shot is the suppressed recording, which
-- is quiet already, so it plays at its own volume (FireVolume) rather than turned down by Loudness too.
local SUPPRESSED_SHOT = "SupressedShot" -- in Assets.Sounds
local function suppressor(model: string, loudness: number, recoil: number, aimTime: number): any
	return {
		Slot = "Muzzle",
		Model = model,
		Config = { Loudness = loudness, FireVolume = 1, Sounds = { Fire = SUPPRESSED_SHOT }, Flash = false, Tracers = false },
		Scale = { AimTime = aimTime, Recoil = { Vertical = recoil, VerticalMin = recoil } },
	}
end

-- The bigger ones hide more, but are slower to aim with
Attachments.All["ACR Suppressor"] = suppressor("ACR Suppressor", 0.3, 0.85, 1.15)
Attachments.All["Hi-Power Suppressor"] = suppressor("Hi-Power Suppressor", 0.4, 0.9, 1.1)
Attachments.All["AM D151 Suppressor"] = suppressor("AM D151 Suppressor", 0.45, 0.92, 1.08)
Attachments.All["PP7 Suppressor"] = suppressor("PP7 Suppresso", 0.5, 0.95, 1.05)

Attachments.All["RC Scope"] = {
	Slot = "Sight",
	Model = "RC Scope",
	Config = { Scope = true, AimFov = 24, AimSensitivity = 0.35, AimTime = 0.32, AimWalkSpeed = 8 },
	ScopedConfig = {},
}

-- One holo sight for each reticle: "Dot Holo", "Cross Holo" and so on
for name in Reticles do
	if name ~= "LineWidth" then
		Attachments.All[name .. " Holo"] = {
			Slot = "Sight",
			Reticle = name,
			ScopedConfig = { Scope = false, AimFov = 45, AimSensitivity = 0.6, AimTime = 0.25 },
		}
	end
end

-- The tool attribute that says what is in a slot.
function Attachments.attribute(slot: string): string
	return slot .. "Attachment"
end

-- What a tool has in each slot, by name.
function Attachments.on(tool: Instance): { [string]: string }
	local result = {}
	for _, slot in Attachments.Slots do
		result[slot] = tool:GetAttribute(Attachments.attribute(slot)) :: any
	end
	return result
end

return Attachments
