-- The pieces the menu's screens are made of (Interface/Lobby), in the look of the game's own UI: the Armory's window, the
-- shop cards' checkered footer, the round bar's corner marks and the prompts' bars. Sizes are in pixels of a screen 1080
-- high: Lobby/Stage scales all of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)

local Kit = {}

Kit.Soft = Color3.fromRGB(154, 158, 166) -- text that matters less
Kit.Good = Color3.fromRGB(80, 220, 150)
Kit.Bad = Color3.fromRGB(255, 96, 96)
Kit.Rim = Color3.fromRGB(150, 154, 162) -- the outer one of a double frame
Kit.Bar, Kit.Diamond = Color3.fromRGB(20, 22, 26), Color3.fromRGB(34, 37, 43)

-- 14,250
function Kit.comma(number: number): string
	local text = tostring(number):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

-- A see-through frame to put things in.
function Kit.holder(name: string, spec: { [any]: any }): Frame
	spec.Name = name
	spec.BackgroundTransparency = 1
	return New "Frame" (spec)
end

-- A line of text that fills what it is in, unless `spec` says otherwise.
function Kit.text(size: number, spec: { [any]: any }): TextLabel
	spec.Size = spec.Size or scale(1, 1)
	spec.Text = spec.Text or ""
	return Parts.shopText(size, spec)
end

-- The fine checks over a footer or a bar. `gradient` says where, if not everywhere.
function Kit.checks(transparency: number, gradient: UIGradient?): ImageLabel
	local checks = Parts.dots(offset(8, 8), transparency, gradient or New "UIGradient" {})
	checks.Name = "Checks" -- (a Texture is what a button shows only while hovered)
	return checks
end

-- The marks in the corners: the top two, or all four with `all`.
function Kit.marks(inset: number, all: boolean?): Frame
	local marks = Kit.holder("Marks", { Position = offset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), ZIndex = 4 })
	for _, corner in if all then { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } else { { 0, 0 }, { 1, 0 } } do
		for _, size in { offset(14, 2), offset(2, 14) } do
			New "Frame" {
				AnchorPoint = Vector2.new(corner[1], corner[2]),
				Position = scale(corner[1], corner[2]),
				Size = size,
				BackgroundTransparency = 0.35,
				Parent = marks,
			}
		end
	end
	return marks
end

-- A square with a number or a sign in it.
function Kit.square(size: number, text: string, spec: { [any]: any }): (Frame, TextLabel)
	local label = Kit.text(math.round(size * 0.47), { Text = text, TextXAlignment = Enum.TextXAlignment.Center })
	spec.Name = spec.Name or "Square"
	spec.Size = offset(size, size)
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = 0.5
	table.insert(spec, label)
	table.insert(spec, New "UIStroke" { Color = Parts.White, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter, BorderStrokePosition = Enum.BorderStrokePosition.Inner })
	return New "Frame" (spec), label
end

-- A thin bar that fills up: bar.set(0 to 1).
function Kit.bar(spec: { [any]: any })
	local fill = New "Frame" { Name = "Fill", Size = scale(0, 1) }
	spec.Name = "Bar"
	spec.BackgroundTransparency = 0.74
	table.insert(spec, fill)
	return {
		frame = New "Frame" (spec),
		fill = fill,
		set = function(part: number)
			fill.Size = scale(math.clamp(part, 0, 1), 1)
		end,
	}
end

local function corners(topRight: number, bottomLeft: number): UICorner
	return New "UICorner" {
		TopLeftRadius = UDim.new(0, 0),
		TopRightRadius = UDim.new(0, topRight),
		BottomLeftRadius = UDim.new(0, bottomLeft),
		BottomRightRadius = UDim.new(0, 0),
	}
end

-- The white line that fades away from a round corner.
local function edge(rotation: number, far: number): UIStroke
	return New "UIStroke" {
		BorderStrokePosition = Enum.BorderStrokePosition.Center,
		Color = Parts.White,
		Thickness = 3.5,
		New "UIGradient" { Rotation = rotation, Transparency = Parts.fade(0, 0, far, 1, 1, 1) },
	}
end

-- A window's header: what the page is, a note on the right, and a button to go back that comes and goes.
-- header.fit(height, small, back): `back` says whether that button is there.
function Kit.header()
	local title = Kit.text(38, { Name = "Title", Position = offset(24, 0), Size = UDim2.new(0.6, 0, 1, 0) })
	local note = Kit.text(26, { Name = "Note", TextTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Right, Position = scale(0.4, 0), Size = UDim2.new(0.6, -26, 1, 0) })
	local arrow = Kit.text(26, { Name = "Arrow", Text = "‹", TextXAlignment = Enum.TextXAlignment.Center })
	local back, button = Kit.pressable("Back", { BackgroundColor3 = Parts.White, BackgroundTransparency = 0.82, arrow })
	back.Visible = false
	local frame: Frame = New "Frame" {
		Name = "Header",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.3,
		corners(22, 0),
		edge(165, 0.22),
		title,
		note,
		back,
	}
	local function fit(height: number, small: boolean, on: boolean)
		local size, from = if small then 26 else 40, if small then 8 else 24
		back.Visible = on
		back.Size, back.Position = offset(size, size), offset(from, (height - size) / 2)
		title.Position = offset(if on then from + size + (if small then 10 else 16) else 24, 0)
		title.TextSize, note.TextSize, arrow.TextSize = if small then 23 else 38, if small then 17 else 26, if small then 20 else 30
	end
	return { frame = frame, title = title, note = note, back = button, fit = fit }
end

-- A box to type in.
function Kit.search(words: string, spec: { [any]: any }): TextBox
	spec.Name = "Search"
	spec.Text = ""
	spec.PlaceholderText = words
	spec.PlaceholderColor3 = Kit.Soft
	spec.ClearTextOnFocus = false
	spec.FontFace = Parts.Roboto
	spec.TextSize = spec.TextSize or 16
	spec.TextColor3 = Parts.White
	spec.TextXAlignment = Enum.TextXAlignment.Left
	spec.TextTruncate = Enum.TextTruncate.AtEnd
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = 0.4
	table.insert(spec, New "UIPadding" { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 10) })
	table.insert(spec, New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.White, Transparency = 0.8, LineJoinMode = Enum.LineJoinMode.Miter })
	return New "TextBox" (spec)
end

-- A colour that rises from the bottom of a card, `most` at its strongest.
function Kit.wash(color: Color3, most: number): Frame
	return New "Frame" {
		Name = "Wash",
		Size = scale(1, 1),
		BackgroundColor3 = color,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 0.35, 1, 1, 1 - most) },
	}
end

-- A small title with a line under it.
function Kit.heading(words: string, size: number): Frame
	return Kit.holder("Heading", {
		AutomaticSize = Enum.AutomaticSize.X,
		Kit.text(size, { Name = "Words", Text = words, Size = scale(0, 1), AutomaticSize = Enum.AutomaticSize.X }),
		New "Frame" { Name = "Under", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 2), Size = UDim2.new(0, size * 2.4, 0, 2) },
	})
end

-- The dotted panel, with one round corner. `far`: how far along it the white line reaches.
function Kit.panel(spec: { [any]: any }, far: number?): Frame
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = spec.BackgroundTransparency or 0.55
	table.insert(spec, corners(0, 24))
	table.insert(spec, edge(-31, far or 0.18))
	local dots = Parts.dots(offset(26, 26), 0.72, New "UIGradient" { Rotation = 56, Transparency = Parts.fade(0, 0, 0.5, 1, 1, 0.3) })
	dots.Image = "rbxassetid://79037645246152"
	dots.ZIndex = 0
	corners(0, 24).Parent = dots
	table.insert(spec, dots)
	return New "Frame" (spec)
end

-- The checkered strip along the bottom of a card.
function Kit.foot(height: number): Frame
	return New "Frame" {
		Name = "Foot",
		AnchorPoint = Vector2.new(0, 1),
		Position = scale(0, 1),
		Size = UDim2.new(1, 0, 0, height),
		ZIndex = 3,
		New "UIGradient" {
			Rotation = 90,
			Color = ColorSequence.new(Color3.fromRGB(70, 73, 80), Color3.fromRGB(18, 19, 22)),
			Transparency = NumberSequence.new(0.14, 0.08),
		},
		Kit.checks(0.86),
	}
end

-- The line round a card, over what is in it: white while it is the one picked. The second is the line itself.
function Kit.rim(thickness: number): (Frame, UIStroke)
	local line = New "UIStroke" {
		Name = "Rim",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Color = Parts.Line,
		Transparency = 0.5,
		Thickness = thickness,
	}
	return Kit.holder("Edge", { Size = scale(1, 1), ZIndex = 5, line }), line
end

-- A button in a frame of its own: place the frame, and the button (which moves when it is pressed) stays in its middle.
function Kit.pressable(name: string, spec: { [any]: any }): (Frame, TextButton)
	spec.Name = name
	spec.Text = ""
	spec.AutoButtonColor = false
	spec.AnchorPoint = MIDDLE
	spec.Position = scale(0.5, 0.5)
	spec.Size = scale(1, 1)
	spec.BackgroundColor3 = spec.BackgroundColor3 or Parts.Black
	local button: TextButton = New "TextButton" (spec)
	return Kit.holder(name .. "Place", { button }), button
end

-- A button with words on it: white for the main thing to do, or dark with a bar down each side.
function Kit.button(words: string, solid: boolean, size: number)
	local label = Kit.text(size, {
		Name = "Label",
		Text = words,
		TextColor3 = if solid then Parts.Black else Parts.White,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local place, button = Kit.pressable("Button", {
		BackgroundColor3 = if solid then Parts.White else Parts.Black,
		BackgroundTransparency = if solid then 0 else 0.4,
		label,
	})
	local sides = {}
	for _, side in { 0, 1 } do
		table.insert(sides, New "Frame" { Name = "Side", AnchorPoint = Vector2.new(side, 0), Position = scale(side, 0), Size = UDim2.new(0, 4, 1, 0), Visible = not solid, Parent = button })
	end
	local function look(on: boolean) -- white, or dark
		button.BackgroundColor3, button.BackgroundTransparency = if on then Parts.White else Parts.Black, if on then 0 else 0.4
		label.TextColor3 = if on then Parts.Black else Parts.White
		for _, side in sides do
			side.Visible = not on
		end
	end
	return { frame = place, button = button, label = label, look = look }
end

-- The X in a window's corner.
function Kit.close(size: number): (Frame, TextButton)
	local place, button = Kit.pressable("Close", {
		BackgroundTransparency = 0.5,
		Kit.text(math.round(size * 0.75), { Text = "×", TextXAlignment = Enum.TextXAlignment.Center }),
		New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Parts.White, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter },
	})
	place.Size = offset(size, size)
	button.SelectionOrder = 2 -- a controller starts on what is in the window
	return place, button
end

-- The diamond in the middle of a bar, with a small line of text over a big one: put its four pieces in something square.
function Kit.diamond(small: string, big: string)
	local function square(name: string, size: UDim2, color: Color3): Frame
		return New "Frame" { Name = name, AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Rotation = 45, Size = size, BackgroundColor3 = color }
	end
	local back = square("Back", UDim2.new(0.64, 8, 0.64, 8), Color3.fromRGB(104, 108, 116)) -- the wider, grey line round it
	local face = square("Face", scale(0.64, 0.64), Kit.Diamond)
	face.BackgroundTransparency, face.ZIndex = 0.04, 2
	New "UIStroke" { BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Parts.White, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter, Parent = face }
	return {
		back = back,
		face = face,
		small = Kit.text(12, { Name = "Small", Text = small, TextXAlignment = Enum.TextXAlignment.Center, Position = scale(0, 0.27), Size = scale(1, 0.16), ZIndex = 3 }),
		big = Kit.text(22, { Name = "Big", Text = big, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 }),
	}
end

-- A picture with corner marks (`mark` long): someone's head, with a line under it for whether they are there.
function Kit.head(id: number, size: number, tone: Color3?, mark: number?): Frame
	local long = mark or 16
	local head = Kit.holder("Head", {
		Size = offset(size, size + 9),
		New "ImageLabel" {
			Name = "Picture",
			Image = `rbxthumb://type=AvatarHeadShot&id={math.max(id, 1)}&w=150&h=150`,
			BackgroundColor3 = Color3.fromRGB(58, 61, 68),
			BackgroundTransparency = 0.2,
			Size = offset(size, size),
		},
	})
	for _, corner in { 0, 1 } do
		local at = if corner == 0 then offset(size + 4, -4) else offset(-4, size + 4)
		for _, line in { offset(long, 3), offset(3, long) } do
			New "Frame" { Name = "Mark", AnchorPoint = Vector2.new(1 - corner, corner), Position = at, Size = line, Parent = head }
		end
	end
	if tone then
		New "Frame" { Name = "Tone", BackgroundColor3 = tone, Position = offset(0, size + 7), Size = offset(size, 5), Parent = head }
	end
	return head
end

return Kit
