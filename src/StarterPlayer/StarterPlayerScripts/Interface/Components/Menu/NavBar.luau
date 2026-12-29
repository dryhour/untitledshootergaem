-- The bar along the top of the menu: your level (with the mouse on it, how far it is to the next one), the pages, PLAY in the diamond (which shows how long you have been in the
-- queue), your points, and SETTINGS.
--   bar.onTab(name) and bar.onPlus() are called when they are pressed; bar.select(name) lights one up
--   bar.level(level, xp, most), bar.points(text), bar.queue(time, or nil), bar.fit(width, high, small, taken)
--   bar.tip: what shows how far the next level is. Stage puts it over the pages
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local NavBar = {}

NavBar.HEIGHT, NavBar.SMALL = 44, 38 -- where Roblox has no bar to be as high as
local TIP = 3 -- free over the diamond, which hangs from the top of the screen
local EDGE = 64 -- free at both ends, as the pages have it
local LETTER = 7 -- about how wide one is where there is little room
local SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out) -- the line under the pages, to another one
local TIP_FOR = 3 -- seconds the next level shows on a phone, where there is no mouse to take away

-- `left` and `right`: { { id, words }, ... } on either side of the diamond.
function NavBar.new(left: { { string } }, right: { { string } })
	local bar = { onTab = nil :: ((string) -> ())?, onPlus = nil :: (() -> ())? }
	local tabs: { [string]: { place: Frame, label: TextLabel } } = {}
	local selected = ""
	-- the level, and what shows with the mouse on it
	local badge, number = Kit.square(34, "1", { AnchorPoint = Vector2.new(0, 0.5), Position = scale(0, 0.5) })
	local levelText = Kit.text(15, { Name = "Words", Text = "LEVEL" })
	local rankPlace, rank = Kit.pressable("Level", { BackgroundTransparency = 1, badge, levelText }, false)
	local now = Kit.text(22, { Name = "Now", Text = "LEVEL 1", Position = offset(18, 14), Size = UDim2.new(1, -36, 0, 24) })
	local after = Kit.text(14, { Name = "Next", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Position = offset(18, 14), Size = UDim2.new(1, -36, 0, 24) })
	local progress = Kit.bar({ Position = offset(18, 50), Size = UDim2.new(1, -36, 0, 8) })
	local have = Kit.text(14, { Name = "XP", Position = offset(18, 68), Size = UDim2.new(1, -36, 0, 18) })
	local toGo = Kit.text(14, { Name = "ToNext", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Position = offset(18, 68), Size = UDim2.new(1, -36, 0, 18) })
	local tipAt = offset(EDGE, 60)
	bar.tip = Kit.card({ Name = "NextLevel", Size = offset(330, 100), Visible = false, now, after, progress.frame, have, toGo })
	local showing = 0
	local function tip(on: boolean)
		showing += 1
		if on and not bar.tip.Visible then
			bar.tip.Visible = true
			bar.tip.Position = tipAt - offset(0, 10)
			TweenService:Create(bar.tip, SLIDE, { Position = tipAt }):Play()
		elseif not on then
			bar.tip.Visible = false
		end
	end
	for signal, on in { [rank.MouseEnter] = true, [rank.SelectionGained] = true, [rank.MouseLeave] = false, [rank.SelectionLost] = false } do
		signal:Connect(function()
			if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
				tip(on)
			end
		end)
	end
	rank.Activated:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			tip(not bar.tip.Visible)
			local mine = showing
			task.delay(TIP_FOR, function()
				if showing == mine then
					tip(false)
				end
			end)
		end
	end)

	local points = Kit.text(17, {
		Name = "Points",
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = scale(0, 1),
		New "ImageLabel" { Name = "Coin", Image = Pictures.Coin, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -7, 0.5, 0), Size = offset(22, 22) },
	})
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
		rankPlace,
		points,
		plusPlace,
	})

	-- under the one that is open; it slides from one to the other
	local mark = Kit.holder("Mark", {
		Visible = false,
		Parent = frame,
		New "Frame" { Name = "Light", Size = scale(1, 1), New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 1, 0.84) } },
		New "Frame" { Name = "Line", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), Size = UDim2.new(1, 0, 0, 3) },
	})
	local function put(slide: boolean)
		local tab = tabs[selected]
		if tab and slide and mark.Visible then
			TweenService:Create(mark, SLIDE, { Position = tab.place.Position, Size = tab.place.Size }):Play()
		elseif tab then
			mark.Position, mark.Size = tab.place.Position, tab.place.Size
		end
		mark.Visible = tab ~= nil
	end

	local function add(id: string, words: string)
		local label = Kit.text(17, { Name = "Label", Text = words, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Kit.Soft, ZIndex = 2 })
		local place, button = Kit.pressable(id, { BackgroundTransparency = 1, label }, 5)
		place.Parent = frame
		button.Activated:Connect(function()
			if bar.onTab then
				bar.onTab(id)
			end
		end)
		tabs[id] = { place = place, label = label }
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
	local diamond, play = Kit.pressable("Play", { BackgroundTransparency = 1, gem.back, face, small, big }, false)
	for signal, on in { [play.MouseEnter] = true, [play.MouseLeave] = false } do -- (its hover line is the wider one round it)
		signal:Connect(function()
			gem.back.BackgroundColor3 = if on then Parts.White else Color3.fromRGB(104, 108, 116)
		end)
	end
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
			tab.label.TextColor3 = if other == id then Parts.White else Kit.Soft
		end
		put(true)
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
	function bar.level(level: number, xp: number, most: number)
		number.Text = tostring(level)
		number.TextSize = if level > 99 then 12 else 15
		now.Text, after.Text = `LEVEL {level}`, `NEXT: LEVEL {level + 1}`
		have.Text, toGo.Text = `{Kit.comma(xp)} / {Kit.comma(most)} XP`, `{Kit.comma(math.max(most - xp, 0))} TO GO`
		progress.set(xp / math.max(most, 1))
	end
	function bar.points(text: string)
		points.Text = (string.gsub(text, " SP$", "")) -- (the coin says what they are)
	end
	-- `taken`: how much of its left end is left to Roblox's own buttons.
	function bar.fit(width: number, high: number, compact: boolean, taken: number)
		local size = math.floor(high) + (if compact then 11 else 28) -- (any bigger and its tip would be over the title)
		diamond.Size = offset(size, size)
		small.TextSize, big.TextSize = if compact then 7 else 10, if compact then 13 else 16
		local edge = if compact then 14 else EDGE
		local side, start = if compact then 24 else 30, math.max(edge, taken)
		badge.Size = offset(side, side)
		local x = start + side + (if compact then 8 else 12)
		local wide = math.clamp((width / 2 - size / 2 - x - (if compact then 90 else 172)) / 3, if compact then 66 else 74, 124)
		-- where Roblox's buttons leave too little for that (a phone): smaller words, each only as wide as it needs, the diamond
		-- further on, and no points
		local tightly = width / 2 - size / 2 - 10 - wide * #left < start - 12
		local room = math.min(width / 2 - size / 2 - 10 - wide * #left - x - 16, 130)
		rankPlace.Visible, levelText.Visible = room > -20, room >= 44 -- (a narrow phone has none)
		rankPlace.Position, rankPlace.Size = offset(start, 0), UDim2.new(0, side + (if room >= 44 then 70 else 0), 1, 0)
		levelText.Position, levelText.TextSize = offset(x - start, 0), if compact then 12 else 15
		tipAt = offset(start, high + (if compact then 6 else 12))
		bar.tip.Position = tipAt

		local last = if tightly then 54 elseif compact then 66 else 96 -- SETTINGS
		local place = tabs.settings.place
		place.Position, place.Size = UDim2.new(1, -edge + 8 - last, 0, 0), UDim2.new(0, last, 1, 0)
		plusPlace.Position = UDim2.new(1, -edge - last - (if compact then 0 else 12), 0.5, 0)
		plusPlace.Size = if compact then offset(22, 22) else offset(24, 24)
		points.Position = UDim2.new(1, plusPlace.Position.X.Offset - (if compact then 28 else 38), 0, 0)
		points.TextSize = if compact then 13 else 17
		points.Visible = not tightly
		local coin = points:FindFirstChild("Coin") :: ImageLabel
		coin.Size = if compact then offset(17, 17) else offset(22, 22)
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
		local function row(side: { { string } }, most: number)
			for _, tab in side do
				local this = if tightly then #tab[2] * LETTER + spare else math.min(wide, most)
				local place = tabs[tab[1]].place
				place.Position, place.Size = offset(math.floor(at), 0), UDim2.new(0, math.floor(this), 1, 0)
				at += this
			end
		end
		row(left, wide)
		at += if tightly then 4 else 10
		diamond.Position = offset(math.floor(at + size / 2), TIP)
		at += size + (if tightly then 4 else 10)
		-- (the points must keep clear of the last one)
		row(right, (width + points.Position.X.Offset - #points.Text * 7 - coin.Size.X.Offset - 15 - at) / #right)
		put(false)
	end
	bar.frame = frame
	return bar
end

return NavBar
