-- The bar along the top of the menu: your level, the pages, PLAY in the diamond (which shows how long you have been in the
-- queue), your points, and SETTINGS.
--   bar.onTab(name) and bar.onPlus() are called when they are pressed; bar.select(name) lights one up
--   bar.level(level, part), bar.points(text), bar.queue(time, or nil), bar.fit(width, high, small, taken)
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local NavBar = {}

NavBar.HEIGHT, NavBar.SMALL = 44, 38 -- where Roblox has no bar to be as high as
local TIP = 3 -- free over the diamond, which hangs from the top of the screen
local EDGE = 64 -- free at both ends, as the pages have it
local LETTER = 7 -- about how wide one is where there is little room

-- `left` and `right`: { { id, words }, ... } on either side of the diamond.
function NavBar.new(left: { { string } }, right: { { string } })
	local bar = { onTab = nil :: ((string) -> ())?, onPlus = nil :: (() -> ())? }
	local tabs: { [string]: { place: Frame, label: TextLabel, line: Frame, light: Frame } } = {}
	local selected = ""
	local have, tight = "", false -- the points, and whether there is only room for the number

	local badge, number = Kit.square(34, "1", { AnchorPoint = Vector2.new(0, 0.5) })
	local levelText = Kit.text(13, { Name = "Level", Text = "LEVEL 1" })
	local progress = Kit.bar({})
	local points = Kit.text(17, { Name = "Points", Text = "", TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 150, 1, 0) })
	local plusPlace, plus = Kit.pressable("Plus", {
		BackgroundTransparency = 0.5,
		Kit.line(0.4),
		Kit.text(19, { Text = "+", TextXAlignment = Enum.TextXAlignment.Center }),
	})
	plusPlace.AnchorPoint = Vector2.new(1, 0.5)
	plus.Activated:Connect(function()
		if bar.onPlus then
			bar.onPlus()
		end
	end)

	local frame = Kit.holder("NavBar", { -- (what is behind it is Stage's, which goes on up to the edge of the screen)
		ZIndex = 5,
		badge,
		levelText,
		progress.frame,
		points,
		plusPlace,
	})

	local function add(id: string, words: string)
		local label = Kit.text(17, { Name = "Label", Text = words, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Kit.Soft, ZIndex = 2 })
		local light = New "Frame" { Name = "Light", Size = scale(1, 1), Visible = false, New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 1, 0.84) } }
		local line = New "Frame" { Name = "Line", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), Size = UDim2.new(1, 0, 0, 3), Visible = false }
		local place, button = Kit.pressable(id, { BackgroundTransparency = 1, light, label, line })
		place.Parent = frame
		button.Activated:Connect(function()
			if bar.onTab then
				bar.onTab(id)
			end
		end)
		tabs[id] = { place = place, label = label, line = line, light = light }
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
	diamond.AnchorPoint, diamond.Position, diamond.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, TIP), 3
	diamond.Parent = frame
	play.Activated:Connect(function()
		if bar.onTab then
			bar.onTab("play")
		end
	end)

	function bar.select(id: string)
		selected = id
		for other, tab in tabs do
			tab.line.Visible, tab.light.Visible = other == id, other == id
			tab.label.TextColor3 = if other == id then Parts.White else Kit.Soft
		end
		local on = selected == "play"
		face.BackgroundColor3 = if on then Parts.White else Kit.Diamond
		big.TextColor3 = if on then Parts.Black else Parts.White
		small.TextColor3 = big.TextColor3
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
	-- `taken`: how much of its left end is left to Roblox's own buttons.
	function bar.fit(width: number, high: number, compact: boolean, taken: number)
		local size = math.floor(high) + (if compact then 11 else 28) -- (any bigger and its tip would be over the title)
		diamond.Size = offset(size, size)
		small.TextSize, big.TextSize = if compact then 7 else 10, if compact then 13 else 16
		local edge = if compact then 14 else EDGE
		local side, start = if compact then 24 else 30, math.max(edge, taken)
		badge.Position, badge.Size = UDim2.new(0, start, 0.5, 0), offset(side, side)
		local x = start + side + (if compact then 8 else 12)
		local wide = math.clamp((width / 2 - size / 2 - x - (if compact then 90 else 172)) / 3, if compact then 66 else 74, 124)
		-- where Roblox's buttons leave too little for that (a phone): smaller words, each only as wide as it needs, the diamond
		-- further on, and no points
		local tightly = width / 2 - size / 2 - 10 - wide * #left < start - 12
		local room = math.min(width / 2 - size / 2 - 10 - wide * #left - x - 16, 130)
		badge.Visible, levelText.Visible, progress.frame.Visible = room > -20, room >= 44, room >= 44 -- (a narrow phone has none)
		levelText.Position, levelText.Size, levelText.TextSize = UDim2.new(0, x, 0.5, if compact then -12 else -14), offset(room, 16), if compact then 11 else 13
		progress.frame.Position, progress.frame.Size = UDim2.new(0, x, 0.5, 6), offset(room, 4)

		local last = if tightly then 54 elseif compact then 66 else 96 -- SETTINGS
		local place = tabs.settings.place
		place.AnchorPoint, place.Position, place.Size = Vector2.new(1, 0), UDim2.new(1, -edge + 8, 0, 0), UDim2.new(0, last, 1, 0)
		plusPlace.Position = UDim2.new(1, -edge - last - (if compact then 0 else 12), 0.5, 0)
		plusPlace.Size = if compact then offset(22, 22) else offset(24, 24)
		points.Position = UDim2.new(1, plusPlace.Position.X.Offset - (if compact then 28 else 38), 0, 0)
		points.TextSize = if compact then 13 else 17
		points.Visible = not tightly
		tight = compact
		bar.points(have)
		for id, tab in tabs do
			tab.label.TextSize = if tightly then 11 elseif id == "settings" then (if compact then 12 else 15) elseif compact then 13 else 17
		end
		local spare = 0
		if tightly then
			spare = width - edge - last - 26 - (start - 12) - size - 8
			for _, side in { left, right } do
				for _, tab in side do
					spare -= #tab[2] * LETTER
				end
			end
			spare = math.max(spare / (#left + #right), 0)
		end
		local at = if tightly then start - 12 else width / 2 - size / 2 - 10 - wide * #left
		local function row(side: { { string } })
			for _, tab in side do
				local this = if tightly then #tab[2] * LETTER + spare else wide
				local place = tabs[tab[1]].place
				place.Position, place.Size = offset(math.floor(at), 0), UDim2.new(0, math.floor(this), 1, 0)
				at += this
			end
		end
		row(left)
		at += if tightly then 4 else 10
		diamond.Position = offset(math.floor(at + size / 2), TIP)
		at += size + (if tightly then 4 else 10)
		row(right)
	end
	bar.frame = frame
	return bar
end

return NavBar
