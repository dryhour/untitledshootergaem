-- The HUD's plain lines of text.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale
local GREY = Color3.fromRGB(98, 98, 98)

local Labels = {}

function Labels.credits(): TextLabel
	return New "TextLabel" {
		Name = "Credits",
		FontFace = Parts.MediumItalic,
		Text = "",
		TextScaled = true,
		TextTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		AnchorPoint = Vector2.new(0, 1),
		Position = scale(0, 1),
		Size = scale(0.3, 0.05),
		Visible = false,
	}
end

function Labels.ammo(): TextLabel
	return New "TextLabel" {
		Name = "AmmoCounter",
		FontFace = Parts.Bold,
		Text = "",
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = scale(1.0119, 1.0077),
		Size = scale(0.16, 0.06),
		Visible = false,
		Parts.textGlow(Parts.Black, 0.64, 6.66, 3.37),
	}
end

function Labels.gunStatus(): TextLabel
	return New "TextLabel" {
		Name = "GunStatus",
		FontFace = Parts.Bold,
		Text = "",
		TextScaled = true,
		TextTransparency = 0.49,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = scale(1.0023, 0.952),
		Size = scale(0.16, 0.03),
		Visible = false,
	}
end

-- Who you are watching, above the ability bar (theirs shows there meanwhile).
function Labels.spectateName(): TextLabel
	return New "TextLabel" {
		Name = "SpectateName",
		FontFace = Parts.Bold,
		Text = "",
		TextScaled = true,
		TextTransparency = 0.4,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = scale(0.5, 0.72),
		Size = scale(0.26, 0.04),
		Visible = false,
		Parts.textGlow(GREY, 0, 1.71),
	}
end

function Labels.spectateHint(): TextLabel
	return New "TextLabel" {
		Name = "SpectateHint",
		FontFace = Parts.Bold,
		Text = "CLICK TO SWITCH",
		TextScaled = true,
		TextTransparency = 0.45,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = scale(0.5, 0.75),
		Size = scale(0.18, 0.025),
		Visible = false,
		New "UIGradient" { Offset = Vector2.new(0, 0.2), Rotation = 90, Transparency = Parts.fade(0, 0, 1, 1) },
		Parts.textGlow(GREY, 0, 1.71),
	}
end

-- Just above the ability bar: your shield, and what an ability in use is doing.
function Labels.status(): TextLabel
	return New "TextLabel" {
		Name = "AbilitiesStatus",
		FontFace = Parts.Roboto,
		Text = "",
		TextScaled = true,
		TextTransparency = 0.2,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = scale(0.5, 0.79),
		Size = scale(0.4, 0.024),
		Visible = false,
	}
end

return Labels
