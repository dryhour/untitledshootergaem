-- Everything that can go on a gun. A gun has one slot of each kind in Slots, and any gun takes any of
-- these. What is on one is written on its tool, in the attributes MuzzleAttachment and SightAttachment;
-- AttachmentService (server) puts them on, and GunStats works out what they do to the gun.
--   Slot = which slot it takes
--   Model = its model in Assets.Models.Attachments, pointing the way the guns do (along -X)
--   Optic = its folder of parts in Assets.Models.Optics instead, pointing along -Z: a red dot, whose reticle is on its
--     ProjectorSight part's back face, which aiming looks through. Mount = a part of Assets.Models.Optics.Mounts it
--     stands on; Size = how much bigger or smaller than the others its model is made
--   Tube = how far the middle of what you look through is off the middle of its model (its knobs count): to the right and up,
--     in studs at the model's own size
--   Config = what it changes in the gun's GunConfig entry
--   ScopedConfig = the same for guns that already look through a scope, instead of Config
--   Scale = numbers of the GunConfig entry it multiplies
-- With nothing in the Sight slot a gun has its own iron sights or scope.
local Attachments = {
	Slots = { "Muzzle", "Sight" },
	All = {} :: { [string]: any },
}

-- Heard less far off (Loudness), no flash and no tracers. Its shot is the suppressed recording, which
-- is quiet already, so it plays at its own volume (FireVolume) rather than turned down by Loudness too.
local function suppressor(model: string, loudness: number, recoil: number, aimTime: number): any
	return {
		Slot = "Muzzle",
		Model = model,
		Config = { Loudness = loudness, FireVolume = 1, Flash = false, Tracers = false },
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
	Tube = Vector2.new(-0.03, 0.004),
	Config = { Scope = true, AimFov = 24, AimSensitivity = 0.35, AimTime = 0.32, AimWalkSpeed = 8 },
	ScopedConfig = {},
}

-- Red dots: no zoom, and on a gun with a scope of its own they take its place
local function redDot(optic: string, mount: string?, size: number?): any
	return {
		Slot = "Sight",
		Optic = optic,
		Mount = mount,
		Size = size,
		ScopedConfig = { Scope = false, AimFov = 45, AimSensitivity = 0.6, AimTime = 0.25 },
	}
end
Attachments.All["EOTech"] = redDot("EOtech")
Attachments.All["Aimpoint T2"] = redDot("Aim point micro T2", "MeshPart")
Attachments.All["Holosun"] = redDot("Bruh forgot what this is called", nil, 0.75) -- (its model is made big)
Attachments.All["RMR"] = redDot("RMR")

-- The tool attribute that says what is in a slot.
local attributes: { [string]: string } = {}
for _, slot in Attachments.Slots do
	attributes[slot] = slot .. "Attachment"
end
function Attachments.attribute(slot: string): string
	return attributes[slot]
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
