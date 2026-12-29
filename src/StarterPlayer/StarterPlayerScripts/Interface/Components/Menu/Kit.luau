-- The pieces the menu's screens are made of (Interface/Lobby): pictures and dark see-through cards with a thin line round
-- them, white where something is picked, and grey steel behind weapons and agents. Sizes are in the pixels of Lobby/Stage,
-- which scales all of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Kit = {}

Kit.Soft = Color3.fromRGB(154, 158, 166) -- text that matters less
Kit.Good = Color3.fromRGB(80, 220, 150)
Kit.Bad = Color3.fromRGB(255, 96, 96)
Kit.Rim = Color3.fromRGB(150, 154, 162) -- the outer one of a double frame
Kit.Bar, Kit.Diamond = Color3.fromRGB(12, 13, 16), Color3.fromRGB(34, 37, 43)
Kit.Night = Color3.fromRGB(6, 7, 9) -- panels
Kit.Gold = Color3.fromRGB(236, 182, 84) -- Seige Points
Kit.Faint = 0.66 -- how see-through the line round a card is while it isn't picked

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

-- Puts words in a label. If they end in SP ("BUY FOR 500 SP"), the coin is there instead of the letters.
function Kit.put(label: TextLabel, text: string)
	local words = string.match(` {text}`, "^(.-)%s+SP$")
	label.Text = if words then string.sub(words, 2) else text
	local coin = label:FindFirstChild("Coin") :: ImageLabel?
	if coin then
		coin.Visible = words ~= nil
	elseif words then
		local room = New "UIPadding" { Name = "CoinRoom", Parent = label }
		local new: ImageLabel = New "ImageLabel" { Name = "Coin", Image = Pictures.Coin, AnchorPoint = Vector2.new(0, 0.5), ZIndex = label.ZIndex, Parent = label }
		local function place()
			local size = math.round(label.TextSize * 1.3)
			local gap = if label.Text == "" then 0 else math.round(label.TextSize * 0.4)
			room.PaddingRight = UDim.new(0, if new.Visible then size + gap else 0)
			local zoom, at = 1, label :: Instance? -- (TextBounds is in the screen's pixels)
			while at and at:IsA("GuiObject") do
				local grow = at:FindFirstChildOfClass("UIScale")
				zoom *= if grow then grow.Scale else 1
				at = at.Parent
			end
			local side = if label.TextXAlignment == Enum.TextXAlignment.Left then 0 elseif label.TextXAlignment == Enum.TextXAlignment.Right then 1 else 0.5
			new.Position = UDim2.new(side, label.TextBounds.X / math.max(zoom, 0.01) * (1 - side) + gap, 0.5, 0)
			new.Size = offset(size, size)
		end
		local waiting = false
		local function soon() -- (TextBounds is only right once the words have been drawn)
			place()
			if not waiting then
				waiting = true
				task.delay(0.05, function()
					waiting = false
					place()
				end)
			end
		end
		for _, what in { "Text", "TextBounds", "TextSize", "AbsoluteSize" } do
			label:GetPropertyChangedSignal(what):Connect(soon)
		end
		new:GetPropertyChangedSignal("Visible"):Connect(soon)
		soon()
	end
end

-- The words that can be read on a colour: black, or white on a dark one.
function Kit.on(color: Color3): Color3
	return if color.R * 0.3 + color.G * 0.59 + color.B * 0.11 > 0.5 then Parts.Black else Parts.White
end

-- The thin line round something, inside its edge.
function Kit.line(transparency: number, thickness: number?): UIStroke
	return New "UIStroke" {
		Name = "Line",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Color = Parts.White,
		Transparency = transparency,
		Thickness = thickness or 1.5, -- (thinner, and a small screen loses some of its sides)
	}
end

-- The small marks in a card's top corners.
function Kit.marks(inset: number): Frame
	local marks = Kit.holder("Marks", { Position = offset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), ZIndex = 4 })
	for side = 0, 1 do
		for _, size in { offset(13, 2), offset(2, 13) } do
			New "Frame" { AnchorPoint = Vector2.new(side, 0), Position = scale(side, 0), Size = size, BackgroundTransparency = 0.3, Parent = marks }
		end
	end
	return marks
end

-- The dark that rises from the foot of a picture, for the words on it: from `top` (0 to 1, down) to the bottom.
function Kit.rise(top: number, most: number): Frame
	return New "Frame" {
		Name = "Rise",
		Size = scale(1, 1),
		BackgroundColor3 = Kit.Night,
		ZIndex = 3,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, top, 1, 1, 1 - most) },
	}
end

-- What is behind a weapon: steel, lighter at the top. For something white.
function Kit.steel(): UIGradient
	return New "UIGradient" { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(84, 91, 103), Color3.fromRGB(30, 33, 39)) }
end

-- What is behind a card that has to stand out: black, a little lighter at the top. For something white.
function Kit.black(): UIGradient
	return New "UIGradient" {
		Name = "Black",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(33, 35, 41)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(14, 15, 18)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 5, 6)),
		}),
	}
end

-- The soft white light round a card, which lifts it off what is behind it.
function Kit.halo(transparency: number?, blur: number?): any
	return New "UIShadow" { Name = "Halo", Color = Parts.White, BlurRadius = UDim.new(0, blur or 16), Transparency = transparency or 0.72 }
end

-- The soft light behind something on a card, in the middle of it.
function Kit.glow(color: Color3?, transparency: number?, blur: number?): Frame
	return New "Frame" {
		Name = "Glow",
		AnchorPoint = MIDDLE,
		Position = scale(0.5, 0.5),
		Size = scale(0.42, 0.06),
		BackgroundTransparency = 1, -- (only its shadow is seen)
		New "UIShadow" { Color = color or Parts.White, BlurRadius = UDim.new(0, blur or 60), Spread = UDim2.fromOffset(26, 26), Transparency = transparency or 0.5 },
	}
end

-- The dots in a card's top right corner.
function Kit.dots(transparency: number?): ImageLabel
	local dots = Parts.dots(offset(14, 14), transparency or 0.9, New "UIGradient" { Rotation = -35, Transparency = Parts.fade(0, 1, 0.62, 1, 1, 0) })
	dots.Name = "Dots" -- (a button only shows its Texture while the mouse is on it)
	return dots
end

-- A black card, with a line and a soft white light round it.
function Kit.card(spec: { [any]: any }): Frame
	spec.BackgroundColor3 = Parts.White
	spec.BackgroundTransparency = spec.BackgroundTransparency or 0.03
	for _, piece in { Kit.black(), Kit.line(0.78) } :: { any } do
		table.insert(spec, piece)
	end
	return New "Frame" (spec)
end

-- The title of a part of a card: a mark, the words, and a line on to the end of it. rule.Words is the text.
function Kit.rule(words: string, size: number): Frame
	return Kit.holder("Rule", {
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder },
		New "Frame" { Name = "Mark", LayoutOrder = 1, Rotation = 45, Size = offset(7, 7) },
		Kit.text(size, { Name = "Words", Text = words, LayoutOrder = 2, Size = scale(0, 1), AutomaticSize = Enum.AutomaticSize.X }),
		New "Frame" {
			Name = "Line",
			LayoutOrder = 3,
			BackgroundTransparency = 0.45,
			Size = offset(0, 2), -- (thinner, and it is lost on a small screen)
			New "UIFlexItem" { FlexMode = Enum.UIFlexMode.Fill },
			New "UIGradient" { Transparency = Parts.fade(0, 0.35, 1, 1) },
		},
	})
end

-- A square with a number or a sign in it.
function Kit.square(size: number, text: string, spec: { [any]: any }): (Frame, TextLabel)
	local label = Kit.text(math.round(size * 0.47), { Text = text, TextXAlignment = Enum.TextXAlignment.Center })
	spec.Name = spec.Name or "Square"
	spec.Size = offset(size, size)
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = spec.BackgroundTransparency or 0.5
	table.insert(spec, label)
	table.insert(spec, Kit.line(0.3))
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

-- A window's header: what the page is, a note on the right or a button there (header.act), and a button to go back that
-- comes and goes.
-- header.fit(height, small, back): `back` says whether that button is there. With words in header.crumb, they are over
-- the title: the way here.
function Kit.header()
	local title = Kit.text(32, { Name = "Title", Size = UDim2.new(0.6, 0, 1, 0) })
	local crumb = Kit.text(14, { Name = "Crumb", TextColor3 = Kit.Soft, Size = UDim2.new(0.6, 0, 0, 18) })
	local note = Kit.text(17, { Name = "Note", TextTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Right, Position = scale(0.4, 0), Size = scale(0.6, 1) })
	local arrow = Kit.text(26, { Name = "Arrow", Text = "‹", TextXAlignment = Enum.TextXAlignment.Center })
	local back, button = Kit.pressable("Back", { BackgroundTransparency = 0.5, arrow, Kit.line(0.55) })
	back.Visible = false
	local act = Kit.button("", true, 16)
	act.frame.Name, act.frame.Visible = "Act", false
	act.frame.AnchorPoint, act.frame.Position = Vector2.new(1, 0.5), scale(1, 0.5)
	local frame = Kit.holder("Header", { title, crumb, note, back, act.frame })
	local function fit(height: number, small: boolean, on: boolean)
		local two = crumb.Text ~= "" and not small
		local size = if small then 26 elseif two then 46 else 34
		back.Visible = on
		back.Size, back.Position = offset(size, size), offset(0, (height - size) / 2)
		local x = if on then size + (if small then 10 else 16) else 0
		crumb.Visible = two
		crumb.Position = offset(x, if title.Text == "" then (height - 18) / 2 else 0)
		title.Position, title.Size = offset(x, if two then 20 else 0), UDim2.new(0.6, 0, 1, if two then -20 else 0)
		title.TextSize = if small then 20 elseif two then (if on then 34 else 42) else 26
		note.TextSize, arrow.TextSize = if small then 13 else 16, if small then 20 else 28
		act.label.TextSize = if small then 12 else 16
		act.frame.Size = if small then offset(#act.label.Text * 8 + 20, 26) else offset(#act.label.Text * 11 + 48, 48)
	end
	return { frame = frame, title = title, crumb = crumb, note = note, back = button, act = act, fit = fit }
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
	spec.BackgroundTransparency = 0.5
	table.insert(spec, New "UIPadding" { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 10) })
	table.insert(spec, Kit.line(0.72))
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

-- A small title over a part of a page.
function Kit.heading(words: string, size: number): Frame
	return Kit.holder("Heading", {
		AutomaticSize = Enum.AutomaticSize.X,
		Kit.text(size, { Name = "Words", Text = words, Size = scale(0, 1), AutomaticSize = Enum.AutomaticSize.X }),
	})
end

-- A dark panel with a line round it.
function Kit.panel(spec: { [any]: any }): Frame
	spec.BackgroundColor3 = spec.BackgroundColor3 or Kit.Night
	spec.BackgroundTransparency = spec.BackgroundTransparency or 0.36
	table.insert(spec, Kit.line(0.8))
	return New "Frame" (spec)
end

-- The darker strip along the bottom of a card, for its name.
function Kit.foot(height: number): Frame
	return New "Frame" {
		Name = "Foot",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Kit.Bar,
		BackgroundTransparency = 0.15,
		Position = scale(0, 1),
		Size = UDim2.new(1, 0, 0, height),
		ZIndex = 3,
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
		Transparency = Kit.Faint,
		Thickness = thickness,
	}
	return Kit.holder("Edge", { Size = scale(1, 1), ZIndex = 5, line }), line
end

-- The white line round a button while the mouse is on it: inside its edge, or outside a white one, where it wouldn't be seen.
-- `inset`: how much lower than the button it is. (A controller has its own line: PadMenu.)
function Kit.hover(button: GuiButton, inset: number?)
	local stroke = New "UIStroke" {
		Name = "HoverLine",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Color = Parts.White,
		Thickness = 2.5,
		Transparency = 1,
	}
	local ring = Kit.holder("Hover", { AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Size = scale(1, 1), ZIndex = 20, Parent = button, stroke })
	local on = false
	local function set(now: boolean)
		if now == on then
			return
		end
		on = now
		if on then
			local white = button.BackgroundColor3 == Parts.White and button.BackgroundTransparency < 0.5 and not button:FindFirstChildOfClass("UIGradient")
			ring.Size = if white then UDim2.new(1, 11, 1, 11) else UDim2.new(1, 0, 1, -(inset or 0) * 2)
			task.spawn(function() -- (hidden under the mouse, it isn't told that the mouse has left)
				while on do
					task.wait(0.2)
					local at: Instance? = button
					while at and at:IsA("GuiObject") and at.Visible do
						at = at.Parent
					end
					if not at or at:IsA("GuiObject") then
						set(false)
					end
				end
			end)
		end
		TweenService:Create(stroke, HOVER, { Transparency = if on then 0 else 1 }):Play()
	end
	button.MouseEnter:Connect(function()
		set(button.Interactable)
	end)
	button.MouseLeave:Connect(function()
		set(false)
	end)
end

-- A button in a frame of its own: place the frame, and the button (which moves when it is pressed) stays in its middle.
-- `ring`: how much lower than the button its hover line is, or false for none.
function Kit.pressable(name: string, spec: { [any]: any }, ring: any): (Frame, TextButton)
	spec.Name = name
	spec.Text = ""
	spec.AutoButtonColor = false
	spec.AnchorPoint = MIDDLE
	spec.Position = scale(0.5, 0.5)
	spec.Size = scale(1, 1)
	spec.BackgroundColor3 = spec.BackgroundColor3 or Parts.Black
	local button: TextButton = New "TextButton" (spec)
	if ring ~= false then
		Kit.hover(button, ring)
	end
	return Kit.holder(name .. "Place", { button }), button
end

-- A button with words on it: white for the main thing to do, or dark with a line round it.
function Kit.button(words: string, solid: boolean, size: number)
	local label = Kit.text(size, { Name = "Label", Text = words, TextXAlignment = Enum.TextXAlignment.Center })
	local edge = Kit.line(0.55)
	local place, button = Kit.pressable("Button", { label, edge })
	local function look(on: boolean) -- white, or dark
		button.BackgroundColor3, button.BackgroundTransparency = if on then Parts.White else Parts.Black, if on then 0 else 0.5
		label.TextColor3, edge.Enabled = if on then Parts.Black else Parts.White, not on
	end
	look(solid)
	return { frame = place, button = button, label = label, look = look }
end

-- The X in a window's corner.
function Kit.close(size: number): (Frame, TextButton)
	local place, button = Kit.pressable("Close", {
		BackgroundTransparency = 0.5,
		Kit.line(0.55),
		Kit.text(math.round(size * 0.75), { Text = "×", TextXAlignment = Enum.TextXAlignment.Center }),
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

-- A picture of someone's head, with a small square in its corner for whether they are there.
function Kit.head(id: number, size: number, tone: Color3?): Frame
	local head = Kit.holder("Head", {
		Size = offset(size, size),
		New "ImageLabel" {
			Name = "Picture",
			Image = `rbxthumb://type=AvatarHeadShot&id={math.max(id, 1)}&w=150&h=150`,
			BackgroundColor3 = Color3.fromRGB(58, 61, 68),
			BackgroundTransparency = 0.2,
			Size = offset(size, size),
		},
	})
	if tone then
		local dot = math.max(math.round(size * 0.24), 7)
		New "Frame" {
			Name = "Tone",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = tone,
			Position = UDim2.new(1, -1, 1, -1),
			Size = offset(dot, dot),
			ZIndex = 2,
			Parent = head,
			New "UIStroke" { Color = Kit.Night, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter },
		}
	end
	return head
end

return Kit
