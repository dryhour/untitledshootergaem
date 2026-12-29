-- The first screen of quickplay, over agent select's dark, which it cuts in two with a slanted line: red for the attackers and
-- blue for the defenders, each half a button to join that side. On it are two operators, the side's rounds won and who is on
-- it. The half the mouse is over grows. The bots on a side don't take up its places. AgentSelect shows it, until we have a side.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Bots = require(Shared:WaitForChild("Bots"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Pictures = require(Components:WaitForChild("Menu"):WaitForChild("Pictures"))

local rgb = Color3.fromRGB
local SIDES = {
	{
		Name = "Attackers",
		Does = "PLANT THE BOMB",
		Word = "ATTACK",
		Bright = rgb(255, 84, 76),
		Deep = rgb(150, 22, 24),
		Dark = rgb(28, 5, 7),
		Front = "Fragger1",
		Back = "Striker1",
	},
	{
		Name = "Defenders",
		Does = "HOLD THE SITES",
		Word = "DEFEND",
		Bright = rgb(92, 164, 255),
		Deep = rgb(22, 66, 160),
		Dark = rgb(4, 10, 28),
		Front = "Anchor1",
		Back = "Smokes1",
	},
}
local TEAM_SIZE = 5
local SLANT = 9 -- degrees the line between them leans
local SHIFT = 0.035 -- of the screen: how far it moves when one is hovered
local MOVE = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
-- in pixels, on a screen 1080 high
local WIDTH = 640
local SLOT, GAP = 120, 10
local BAND = 24 -- degrees the band behind who is in one leans
local JOIN = 66
local WORD = 2.2 -- the big word is drawn this much smaller and scaled up: a TextSize goes no higher than 100

local SideSelect = {}

local function label(size: number, spec: { [any]: any }): TextLabel
	return Parts.shopText(size, spec)
end

local function sound(name: string)
	Audio.play("Button", nil, { Sound = "Interface/" .. name })
end

-- One place on the team: who they play, before a slanted band in the side's color, and their name under it.
local function slot(parent: Instance, index: number, side: any)
	local tint: Frame = New "Frame" {
		Name = "Tint",
		BackgroundColor3 = Parts.White,
		Size = UDim2.fromScale(1, 1),
		New "UIGradient" { Rotation = 90, Color = ColorSequence.new(side.Dark, side.Deep) },
	}
	local band: Frame = New "Frame" { -- (and a thin line after it)
		Name = "Band",
		BackgroundColor3 = side.Bright,
		Size = UDim2.fromScale(1, 1),
		New "UIGradient" { Rotation = BAND, Transparency = Parts.fade(0, 1, 0.3, 1, 0.301, 0, 0.68, 0.4, 0.681, 1, 0.75, 1, 0.751, 0.25, 0.785, 0.25, 0.786, 1, 1, 1) },
	}
	local nobody = Parts.shopText(44, { -- until they have picked
		Name = "Nobody",
		Text = "?",
		Position = UDim2.fromScale(0, 0.06),
		Size = UDim2.fromScale(1, 0.66),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local picture: ImageLabel = New "ImageLabel" {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, -0.05),
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromScale(2 * 0.75, 2), -- (their shape: the head and shoulders are in the slot)
	}
	local name: TextLabel = New "TextLabel" {
		Name = "Who",
		FontFace = Parts.Roboto,
		TextScaled = true,
	}
	local mark: Frame = New "Frame" {
		Name = "Mark",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = side.Bright,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
	}
	local strip: Frame = New "Frame" {
		Name = "Strip",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.15,
		Position = UDim2.fromScale(0, 1),
		ZIndex = 2,
		name,
		mark,
	}
	local stroke: UIStroke = New "UIStroke" {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Thickness = 1.5,
		ZIndex = 3,
	}
	New "Frame" {
		Name = `Player{index}`,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.45,
		ClipsDescendants = true,
		Position = UDim2.fromOffset((index - 1) * (SLOT + GAP), 0),
		Size = UDim2.fromOffset(SLOT, SLOT),
		Parent = parent,
		tint,
		band,
		nobody,
		picture,
		strip,
		stroke,
	}
	return { picture = picture, name = name, strip = strip, stroke = stroke, tint = tint, band = band, mark = mark, nobody = nobody }
end

local function half(gui: Instance, index: number, side: any)
	local way = if index == 1 then -1 else 1 -- left or right of the middle
	local z = index * 10
	-- its color, up to the line: wider than the screen, so that it can move
	local solid, clear = 0.12, 1
	local tint: Frame = New "Frame" {
		Name = side.Name .. "Tint",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Parts.White,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.6, 1),
		Parent = gui,
		New "UIGradient" {
			Rotation = SLANT,
			Color = if index == 1
				then ColorSequence.new({ ColorSequenceKeypoint.new(0, side.Dark), ColorSequenceKeypoint.new(0.2, side.Dark), ColorSequenceKeypoint.new(0.38, side.Deep), ColorSequenceKeypoint.new(0.5, side.Dark), ColorSequenceKeypoint.new(1, side.Dark) })
				else ColorSequence.new({ ColorSequenceKeypoint.new(0, side.Dark), ColorSequenceKeypoint.new(0.5, side.Dark), ColorSequenceKeypoint.new(0.62, side.Deep), ColorSequenceKeypoint.new(0.8, side.Dark), ColorSequenceKeypoint.new(1, side.Dark) }),
			Transparency = if index == 1 then Parts.fade(0, solid, 0.5, solid, 0.5005, clear, 1, clear) else Parts.fade(0, clear, 0.4995, clear, 0.5, solid, 1, solid),
		},
	}
	local scale: UIScale = New "UIScale" {}
	local grow: UIScale = New "UIScale" {}
	-- all that is drawn on it, in pixels, from the middle of the bottom of its half
	local stand: Frame = New "Frame" {
		Name = side.Name .. "Stand",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5 + way * 0.25, 1),
		Size = UDim2.fromOffset(WIDTH, 1080),
		ZIndex = z,
		Parent = gui,
		scale,
	}
	New "TextLabel" {
		Name = "Word",
		Text = side.Word,
		AnchorPoint = Vector2.new(0.5, 0),
		FontFace = Parts.Roboto,
		Position = UDim2.new(0.5, way * -20, 0, 150),
		Size = UDim2.fromOffset(700 / WORD, 230 / WORD),
		TextColor3 = side.Bright,
		TextSize = 200 / WORD,
		TextTransparency = 0.7,
		Parent = stand,
		New "UIScale" { Scale = WORD },
	}
	local people: Frame = New "Frame" {
		Name = "Operators",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 1, -200),
		Size = UDim2.fromOffset(WIDTH, 760),
		ZIndex = 2,
		Parent = stand,
		grow,
	}
	local function operator(id: string, x: number, size: number, order: number, color: Color3): ImageLabel
		return New "ImageLabel" {
			Name = id,
			AnchorPoint = Vector2.new(0.5, 1),
			Image = Pictures.Agents[id],
			ImageColor3 = color,
			Position = UDim2.new(0.5, x, 1, 0),
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(size * 0.75, size), -- (their shape)
			ZIndex = order,
			Parent = people,
			New "UIGradient" { Transparency = Parts.fade(0, 1, 0.14, 0, 0.86, 0, 1, 1) }, -- (the pictures end at the elbows)
		}
	end
	local back = operator(side.Back, way * 165, 640, 1, side.Bright:Lerp(rgb(90, 90, 90), 0.55))
	local front = operator(side.Front, way * -70, 760, 2, Parts.White)
	-- and what is written on it, over the dark at the bottom
	local wordScale: UIScale = New "UIScale" {}
	local board: Frame = New "Frame" {
		Name = side.Name .. "Front",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5 + way * 0.25, 1),
		Size = UDim2.fromOffset(WIDTH, 1080),
		ZIndex = 25,
		Parent = gui,
		wordScale,
	}
	local words: Frame = New "Frame" {
		Name = "Words",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 1, -56),
		Size = UDim2.new(1, 0, 0, 350),
		Parent = board,
		New "Frame" { Name = "Mark", BackgroundColor3 = side.Bright, Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(46, 4) },
		label(24, { Name = "Does", Text = side.Does, TextColor3 = side.Bright, Position = UDim2.fromOffset(60, -4), Size = UDim2.fromOffset(400, 28) }),
		label(92, { Name = "Side", Text = string.upper(side.Name), Position = UDim2.fromOffset(-4, 22), Size = UDim2.fromOffset(530, 92) }),
	}
	local score = label(92, { Name = "Score", Text = "0", Position = UDim2.new(1, -120, 0, 22), Size = UDim2.fromOffset(120, 92), TextXAlignment = Enum.TextXAlignment.Right })
	score.Parent = words
	local places: Frame = New "Frame" { Name = "Places", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, SLOT), Parent = words }
	local slots = {}
	for place = 1, TEAM_SIZE do
		slots[place] = slot(places, place, side)
	end
	local fill: Frame = New "Frame" { Name = "Fill", BackgroundColor3 = side.Bright, Size = UDim2.fromScale(0, 1) }
	local joinWords = label(28, { Name = "Text", Text = "JOIN", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
	local bar: Frame = New "Frame" {
		Name = "Join",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Parts.White,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, JOIN),
		Parent = words,
		fill,
		joinWords,
	}
	local button: TextButton = New "TextButton" {
		Name = side.Name,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale((index - 1) * 0.5, 0),
		SelectionImageObject = New "Frame" { BackgroundTransparency = 1 }, -- (a pad's choice shows as the mouse's does)
		Size = UDim2.fromScale(0.5, 1),
		ZIndex = 50,
		Parent = gui,
	}

	local lean = 0 -- pixels: the line is further left at the bottom, where the words are
	local self = { button = button, full = false }
	-- `over`: the mouse is on this one (1), the other one (-1) or neither (0)
	function self.look(over: number, shift: number)
		local function go(what: Instance, goal: { [string]: any })
			TweenService:Create(what, MOVE, goal):Play()
		end
		go(tint, { Position = UDim2.fromScale(0.5 + shift, 0.5) })
		go(stand, { Position = UDim2.fromScale(0.5 + way * 0.25 + shift / 2, 1) })
		go(board, { Position = UDim2.new(0.5 + way * 0.25 + shift / 2, lean, 1, 0) })
		go(grow, { Scale = if over > 0 then 1.05 else 1 })
		go(front, { ImageColor3 = if over < 0 then rgb(120, 120, 125) else Parts.White })
		go(back, { ImageTransparency = if over < 0 then 0.35 else 0 })
		go(fill, { Size = UDim2.fromScale(if over > 0 and not self.full then 1 else 0, 1) })
		go(joinWords, { TextColor3 = if self.full or over > 0 then Parts.White else Parts.Black })
	end
	function self.fit(size: number, artSize: number, leaning: number, small: boolean)
		scale.Scale, wordScale.Scale, lean = artSize, size, leaning
		board.Position = UDim2.new(0.5 + way * 0.25, lean, 1, 0)
		words.Position = UDim2.new(0, 0, 1, if small then -28 else -56)
		for _, place in slots do -- on a phone the names are bigger, for their place
			local high = if small then 38 else 28
			place.strip.Size = UDim2.new(1, 0, 0, high)
			place.name.Position = UDim2.fromOffset(6, 5)
			place.name.Size = UDim2.new(1, -12, 1, -10)
		end
	end
	function self.set(state: any)
		local squad = if side.Name == "Attackers" then state.attacking else 3 - state.attacking
		local everyone = Bots.squad(squad) -- (people first)
		local count = 0
		for place, piece in slots do
			local who = everyone[place]
			local person = who ~= nil and who:IsA("Player")
			count += if person then 1 else 0
			local agent = who and who:GetAttribute("Agent") :: string?
			piece.picture.Image = if agent then Pictures.Agents[agent] or "" else ""
			piece.picture.ImageColor3 = if person then Parts.White else rgb(95, 97, 104)
			piece.nobody.Visible = agent == nil
			piece.nobody.TextTransparency = if person then 0.1 else 0.75
			piece.tint.BackgroundTransparency = if person then 0 else 0.75
			piece.band.BackgroundTransparency = if person then 0.1 else 0.85
			piece.mark.Visible = person
			piece.name.Text = if person then Bots.nameOf(who) else "BOT"
			piece.name.TextTransparency = if person then 0 else 0.45
			piece.stroke.Color = if person then side.Bright else Parts.White
			piece.stroke.Transparency = if person then 0.25 else 0.85
		end
		self.full = count >= TEAM_SIZE
		score.Text = tostring(state.scores[squad])
		joinWords.Text = if self.full then "FULL" else "JOIN"
		bar.BackgroundTransparency = if self.full then 0.85 else 0
		if self.full then
			joinWords.TextColor3 = Parts.White
		end
	end
	return self
end

-- `join`: called with "Attackers" or "Defenders" when one is clicked.
function SideSelect.new(join: (string) -> ())
	local gui: ScreenGui = UI.gui("SideSelect", 30, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local halves = {}
	local line: Frame = New "Frame" {
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Parts.White,
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = SLANT,
		Size = UDim2.new(0, 3, 1.4, 0),
		ZIndex = 30,
		Parent = gui,
	}
	New "Frame" { -- the dark at the bottom, so that what is over the operators can be read
		Name = "Ground",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = rgb(8, 8, 12),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.62),
		ZIndex = 22,
		Parent = gui,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 0.5, 0.22, 1, 0.05) },
	}
	local topScale: UIScale = New "UIScale" {}
	local map = label(24, { Name = "Map", Text = "", Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 28), TextTransparency = 0.25, TextXAlignment = Enum.TextXAlignment.Center })
	local top: Frame = New "Frame" {
		Name = "Top",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = rgb(10, 11, 14),
		BackgroundTransparency = 0.08,
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(420, 106),
		ZIndex = 31,
		Parent = gui,
		topScale,
		label(44, { Name = "Title", Text = "PICK A SIDE", Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 46), TextXAlignment = Enum.TextXAlignment.Center }),
		map,
		New "Frame" { Name = "Red", BackgroundColor3 = SIDES[1].Bright, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0.5, 0, 0, 3) },
		New "Frame" { Name = "Blue", BackgroundColor3 = SIDES[2].Bright, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0.5, 0, 0, 3) },
	}

	local chosen = 0 -- the one the mouse, or a pad's choice, is on
	local function look(index: number)
		if index ~= chosen then
			chosen = index
			if index > 0 then
				sound("UI - Hover 1")
			end
		end
		local shift = if index == 1 then SHIFT elseif index == 2 then -SHIFT else 0
		TweenService:Create(line, MOVE, { Position = UDim2.fromScale(0.5 + shift, 0.5) }):Play()
		for other, each in halves do
			each.look(if index == 0 then 0 elseif index == other then 1 else -1, shift)
		end
	end
	for index, side in SIDES do
		local made = half(gui, index, side)
		local function on()
			look(index)
		end
		local function off()
			if chosen == index then
				look(0)
			end
		end
		made.button.MouseEnter:Connect(on)
		made.button.SelectionGained:Connect(on)
		made.button.MouseLeave:Connect(off)
		made.button.SelectionLost:Connect(off)
		made.button.Activated:Connect(function()
			if not made.full then
				sound("minimal-pop-click-ui")
				join(side.Name)
			end
		end)
		halves[index] = made
	end
	task.spawn(function() -- so that they are there when it comes up
		local pictures = {}
		for _, picture in Pictures.Agents do -- (all of them: the slots show them too)
			table.insert(pictures, picture)
		end
		ContentProvider:PreloadAsync(pictures)
	end)
	Parts.onScreen(gui, function()
		local small = Parts.compact()
		local screen = workspace.CurrentCamera.ViewportSize
		local tilt = math.tan(math.rad(SLANT))
		-- (what is written has to stay on its side of the line)
		local size = math.min(screen.Y / (if small then 760 else 1080), screen.X / 2 / (WIDTH + 60 + 350 * tilt))
		for _, each in halves do
			each.fit(size, math.min(screen.Y / 1080, screen.X / 1500), -tilt * (screen.Y / 2 - 230 * size) / 2, small)
		end
		topScale.Scale = if small then size * 0.9 else size
	end)

	local self = { gui = gui }
	function self.set(show: boolean, state: any)
		if show then
			for _, each in halves do
				each.set(state)
			end
			local now = CurrentMap.get()
			map.Text = string.upper(`{if now then now.Name .. "  ·  " else ""}Round {state.scores[1] + state.scores[2] + 1}`)
			if not gui.Enabled then
				look(0)
			end
		end
		gui.Enabled = show
	end
	return self
end

return SideSelect
