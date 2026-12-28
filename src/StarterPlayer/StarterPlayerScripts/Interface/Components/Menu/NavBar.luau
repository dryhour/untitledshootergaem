-- The bar along the top of the menu, made like the round bar in a match: your level, the pages, PLAY in the diamond (which
-- shows how long you have been in the queue), your points, and SETTINGS.
--   bar.onTab(name) and bar.onPlus() are called when they are pressed; bar.select(name) lights one up
--   bar.level(level, part), bar.points(text), bar.queue(time, or nil), bar.fit(width, small)
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)

local NavBar = {}

NavBar.HEIGHT, NavBar.SMALL = 54, 46

-- `left` and `right`: { { id, words }, ... } on either side of the diamond.
function NavBar.new(left: { { string } }, right: { { string } })
	local bar = { onTab = nil :: ((string) -> ())?, onPlus = nil :: (() -> ())? }
	local tabs: { [string]: { place: Frame, label: TextLabel, line: Frame } } = {}
	local selected = ""
	local have, tight = "", false -- the points, and whether there is only room for the number

	local badge, number = Kit.square(32, "1", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 26, 0.5, 0) })
	local levelText = Kit.text(15, { Name = "Level", Text = "LEVEL 1", Position = offset(70, 9), Size = offset(150, 18) })
	local progress = Kit.bar({ Position = UDim2.new(0, 70, 1, -20), Size = offset(150, 5) })
	local points = Kit.text(19, {
		Name = "Points",
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.new(0, 150, 1, 0),
	})
	local plusPlace, plus = Kit.pressable("Plus", {
		BackgroundTransparency = 0.5,
		New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.Line, Transparency = 0.4, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter },
		Kit.text(21, { Text = "+", TextXAlignment = Enum.TextXAlignment.Center }),
	})
	plusPlace.AnchorPoint, plusPlace.Size = Vector2.new(1, 0.5), offset(30, 30)
	plus.Activated:Connect(function()
		if bar.onPlus then
			bar.onPlus()
		end
	end)

	local frame: Frame = New "Frame" {
		Name = "NavBar",
		BackgroundColor3 = Kit.Bar,
		BackgroundTransparency = 0.25,
		ZIndex = 5,
		Kit.checks(0.93),
		New "UIStroke" { Color = Kit.Rim, Transparency = 0.45, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Miter },
		New "Frame" { -- the thin line inside that one
			Name = "Inner",
			BackgroundTransparency = 1,
			Size = scale(1, 1),
			New "UIStroke" { BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Parts.White, Transparency = 0.7, Thickness = 1, LineJoinMode = Enum.LineJoinMode.Miter },
		},
		Kit.marks(6, true),
		badge,
		levelText,
		progress.frame,
		points,
		plusPlace,
	}

	local function add(id: string, words: string)
		local label = Kit.text(19, { Name = "Label", Text = words, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Kit.Soft })
		local line = New "Frame" { Name = "Line", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(0.56, 0, 0, 3), Visible = false }
		local place, button = Kit.pressable(id, { BackgroundTransparency = 1, label, line })
		place.Parent = frame
		button.Activated:Connect(function()
			if bar.onTab then
				bar.onTab(id)
			end
		end)
		tabs[id] = { place = place, label = label, line = line }
	end
	for _, tab in left do
		add(tab[1], tab[2])
	end
	for _, tab in right do
		add(tab[1], tab[2])
	end
	add("settings", "SETTINGS")

	-- the diamond
	local gem = Kit.diamond("QUEUE", "PLAY")
	local face, small, big = gem.face, gem.small, gem.big
	small.Visible = false
	local diamond, play = Kit.pressable("Play", { BackgroundTransparency = 1, gem.back, face, small, big })
	diamond.AnchorPoint, diamond.Position, diamond.ZIndex = MIDDLE, scale(0.5, 0.5), 3
	diamond.Parent = frame
	play.Activated:Connect(function()
		if bar.onTab then
			bar.onTab("play")
		end
	end)

	local function paint()
		local on = selected == "play"
		face.BackgroundColor3 = if on then Parts.White else Kit.Diamond
		big.TextColor3 = if on then Parts.Black else Parts.White
		small.TextColor3 = big.TextColor3
	end

	function bar.select(id: string)
		selected = id
		for other, tab in tabs do
			tab.line.Visible = other == id
			tab.label.TextColor3 = if other == id then Parts.White else Kit.Soft
		end
		paint()
	end
	function bar.queue(time: string?)
		small.Visible = time ~= nil
		big.Text = time or "PLAY"
		big.Position = if time then scale(0, 0.06) else scale(0, 0)
	end
	function bar.level(level: number, part: number)
		number.Text = tostring(level)
		number.TextSize = if level > 99 then 12 else 15
		levelText.Text = `LEVEL {level}`
		progress.set(part)
	end
	function bar.points(text: string)
		have = text
		points.Text = if tight then (string.gsub(text, " SP$", "")) else text
	end
	function bar.fit(width: number, compact: boolean)
		local gem = if compact then 84 else 100
		diamond.Size = offset(gem, gem)
		local wide = math.clamp((width / 2 - gem / 2 - (if compact then 200 else 270)) / 3, if compact then 57 else 74, 118)
		local last, edge = if compact then 66 else 104, if compact then 10 else 20 -- SETTINGS, and what is free after it
		local place = tabs.settings.place
		place.AnchorPoint, place.Position, place.Size = Vector2.new(1, 0), UDim2.new(1, -edge, 0, 0), UDim2.new(0, last, 1, 0)
		plusPlace.Position = UDim2.new(1, -edge - last - (if compact then 6 else 14), 0.5, 0)
		plusPlace.Size = if compact then offset(24, 24) else offset(30, 30)
		points.Position = UDim2.new(1, plusPlace.Position.X.Offset - (if compact then 29 else 42), 0, 0)
		points.TextSize = if compact then 13 else 19
		tight = compact
		bar.points(have)
		for _, tab in tabs do
			tab.label.TextSize = if compact then 13 else 19
		end
		for order, tab in left do
			local place = tabs[tab[1]].place
			place.Position = UDim2.new(0.5, math.floor(-gem / 2 - 14 - wide * (#left - order + 1)), 0, 0)
			place.Size = UDim2.new(0, math.floor(wide), 1, 0)
		end
		for order, tab in right do
			local place = tabs[tab[1]].place
			place.Position = UDim2.new(0.5, math.floor(gem / 2 + 14 + wide * (order - 1)), 0, 0)
			place.Size = UDim2.new(0, math.floor(wide), 1, 0)
		end
		local room = math.clamp(width / 2 - gem / 2 - 14 - wide * 3 - 86, 40, 150)
		levelText.Size, progress.frame.Size = offset(room, 18), offset(room, 5)
		levelText.Position = offset(70, if compact then 6 else 9)
		progress.frame.Position = UDim2.new(0, 70, 1, if compact then -16 else -20)
	end
	bar.frame = frame
	return bar
end

return NavBar
