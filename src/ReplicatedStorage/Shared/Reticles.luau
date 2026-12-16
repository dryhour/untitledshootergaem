-- What the holo sights show; there is one for each (see Attachments). Sizes are degrees as the eye sees them,
-- from the middle of the window, where the bullets go: { 0, 0 }, +X right, +Y up.
--   Dot = radius of the middle dot
--   Rings = { radius, from, to }: an arc, in degrees counterclockwise from the right; a full ring without them
--   Lines = { x1, y1, x2, y2 }
--   Dots = { x, y }: more dots the size of the middle one
local RED = Color3.fromRGB(255, 40, 40)
local GREEN = Color3.fromRGB(60, 255, 90)
local AMBER = Color3.fromRGB(255, 170, 40)

return {
	LineWidth = 0.1,

	-- Assault rifles
	Ticked = { -- a ring with a tick at each quarter
		Color = RED,
		Dot = 0.09,
		Rings = { { 1.1 } },
		Lines = { { 1.1, 0, 1.45, 0 }, { -1.1, 0, -1.45, 0 }, { 0, 1.1, 0, 1.45 }, { 0, -1.1, 0, -1.45 } },
	},
	Dot = { Color = RED, Dot = 0.11 },
	Ring = { Color = GREEN, Dot = 0.09, Rings = { { 0.9 } } },
	Chevron = { Color = RED, Lines = { { 0, 0, -0.55, -0.6 }, { 0, 0, 0.55, -0.6 } } }, -- aim with the tip
	Cross = { -- a crosshair with an open middle
		Color = GREEN,
		Dot = 0.09,
		Lines = { { 0.35, 0, 1.2, 0 }, { -0.35, 0, -1.2, 0 }, { 0, 0.35, 0, 1.2 }, { 0, -0.35, 0, -1.2 } },
	},
	Tee = { Color = RED, Dot = 0.09, Lines = { { 0.4, 0, 1.4, 0 }, { -0.4, 0, -1.4, 0 }, { 0, -0.4, 0, -1.4 } } },
	Triangle = {
		Color = AMBER,
		Dot = 0.09,
		Lines = { { 0, 0.8, -0.7, -0.45 }, { 0, 0.8, 0.7, -0.45 }, { -0.7, -0.45, 0.7, -0.45 } },
	},

	-- Battle rifles
	Drops = { Color = RED, Dot = 0.09, Dots = { { 0, -0.5 }, { 0, -1 }, { 0, -1.5 } }, Rings = { { 0.9, 20, 160 } } },
	Brackets = {
		Color = GREEN,
		Dot = 0.09,
		Lines = {
			{ -1, 1, -0.6, 1 }, { -1, 1, -1, 0.6 }, { 1, 1, 0.6, 1 }, { 1, 1, 1, 0.6 },
			{ -1, -1, -0.6, -1 }, { -1, -1, -1, -0.6 }, { 1, -1, 0.6, -1 }, { 1, -1, 1, -0.6 },
		},
	},
	Quarters = { Color = RED, Dot = 0.09, Rings = { { 1, 20, 70 }, { 1, 110, 160 }, { 1, 200, 250 }, { 1, 290, 340 } } },
	Ladder = { -- a chevron over range marks
		Color = AMBER,
		Lines = {
			{ 0, 0, -0.4, -0.4 }, { 0, 0, 0.4, -0.4 }, { 0, -0.6, 0, -1.6 },
			{ -0.3, -0.8, 0.3, -0.8 }, { -0.22, -1.2, 0.22, -1.2 }, { -0.14, -1.6, 0.14, -1.6 },
		},
	},
	Diamond = { Color = RED, Dot = 0.09, Lines = { { 0, 0.8, 0.8, 0 }, { 0.8, 0, 0, -0.8 }, { 0, -0.8, -0.8, 0 }, { -0.8, 0, 0, 0.8 } } },

	-- Everything else
	Plus = { Color = AMBER, Lines = { { -0.6, 0, 0.6, 0 }, { 0, -0.6, 0, 0.6 } } },
	Sides = { Color = RED, Dot = 0.09, Rings = { { 0.8, -50, 50 }, { 0.8, 130, 230 } } },
	Wings = { Color = GREEN, Dot = 0.09, Rings = { { 0.7 } }, Lines = { { 0.7, 0, 1.7, 0 }, { -0.7, 0, -1.7, 0 } } },
	Double = { Color = AMBER, Dot = 0.09, Rings = { { 0.6 }, { 1.5 } } },
} :: { [string]: any }
