-- What every page of the menu shares: the screen they are drawn on, the bar along the top, the title over a page,
-- what darkens the world behind them, and the line of news under the bar. Menu puts it up; Pages says what is on it.
-- All of it is drawn for a screen HIGH high and scaled; on a phone it is laid out closer and drawn bigger.
--   Stage.arranged(f): f is called now, and again whenever the screen changes. Stage.width, height, scale and small say how
--     big the stage is then, and Stage.inside where the window's inside is (x, y, width, height).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local Pop = require(components:WaitForChild("Pop")) :: any
local menu = components:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit")) :: any
local NavBar = require(menu:WaitForChild("NavBar")) :: any
local Rail = require(menu:WaitForChild("Rail")) :: any

local HIGH, WIDE, LEAST = 1090, 1820, 0.55 -- the room it is drawn for, and the smallest it gets
local SMALL_HIGH = 470 -- and on a phone
local EDGE, BESIDE, FOOT = 64, 42, 48 -- free at the left, beside the social bar on the right, and at the bottom
local GAP, CORNER, PAD = 10, 12, 16 -- in pixels: between Roblox's buttons and the bar, how round its end there is, and free inside that
local DARKEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LEAVING = 0.5 -- seconds before it does, from the home page: you are seen walking off (MenuCharacter)
local TAB = 44 -- the social bar on a phone, at most: as wide as the bar along the top is high
local ROW = 34 -- how high the tabs under the title are
-- on either side of the diamond, which is PLAY (NavBar has SETTINGS as well, at the end)
local LEFT = { { "home", "HOME" }, { "agents", "OPERATORS" }, { "locker", "LOCKER" } }
local RIGHT = { { "cases", "CASES" }, { "market", "MARKET" }, { "career", "CAREER" } }

local Stage = {
	SLIDE = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), -- from one page to another (Pages)
	at = "home", -- the page that is open (Pages)
	scale = 1,
	width = 1920,
	height = 1022,
	small = false,
	bar = 44, -- how high the bar along the top is
	side = Rail.WIDTH, -- and how wide the social bar is, closed
	top = 80, -- where a page may start, under the bar
	row = 54, -- what a page with tabs leaves free for them at its top (none on a phone: they are beside the title)
	inside = { x = 64, y = 200, width = 1744, height = 796 },
	free = nil :: Rect?, -- what the home page leaves free of buttons: you stand in the middle of that (MenuCamera)
	nav = nil :: any,
	header = nil :: any,
	body = nil :: any, -- the pages go in here
	shades = nil :: any, -- behind everything: pictures a page wants behind the window go in here, at ZIndex 2
}

local gui: ScreenGui? = nil
local shades: ScreenGui
local canvas: Frame, window: Frame, strip: Frame, words: TextLabel, dark: Frame, side: Frame, low: Frame, head: Frame, flank: Frame
local listeners: { () -> () } = {}
local darkens: thread? = nil -- it is about to
local goBack: (() -> ())? = nil -- what the header's button does, while it has one
local doAct: (() -> ())? = nil -- and the one on its right
local tall = 60 -- the header
local full, deep = 1792, 844 -- the window at its widest, and how high it is
local share = 1 -- of that width: a page may leave the world beside it
local tabs: any, tabsRight = nil, false -- in the header (Tabs)
local over: Frame -- what shows over the pages
local titleAt, sliding = UDim2.new(), nil :: Tween? -- where the header is, and what moves it there

-- How high the row of Roblox's own buttons is, in pixels, and how far right they reach: the bar along the top is as high,
-- and leaves them their corner. 0 where there are none.
local function robloxRow(): (number, number)
	local free = GuiService.TopbarInset
	local high = math.max(-GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets).Min.Y, free.Height)
	return high, if high > 0 then math.max(free.Min.X, high * 1.5) else 0
end

-- The window and its header, as wide as the page wants them, and the tabs.
local function shape()
	local header, small = Stage.header, Stage.small
	local wide = math.floor(full * share)
	header.frame.Size, window.Size = UDim2.fromOffset(wide, tall), UDim2.fromOffset(wide, deep)
	header.fit(tall, small, goBack ~= nil)
	if tabs then
		local high = if small then 26 else ROW
		local title = header.title
		local width = tabs.fit(high, if small then 11 else 14)
		if small then
			local after = title.Position.X.Offset + (if title.Text == "" then 0 else #title.Text * title.TextSize * 0.62 + 14)
			tabs.frame.Position = UDim2.fromOffset(math.floor(if tabsRight then wide - width else after), (tall - high) / 2)
		else
			tabs.frame.Position = UDim2.fromOffset(0, tall + 20)
		end
	end
end

local function arrange()
	local screen = (gui :: ScreenGui).AbsoluteSize
	if screen.X <= 0 or screen.Y <= 0 then
		return
	end
	local small = Parts.compact()
	local size = if small then screen.Y / SMALL_HIGH else math.max(math.min(screen.Y / HIGH, screen.X / WIDE), LEAST)
	Stage.scale, Stage.small = size, small
	Stage.width, Stage.height = screen.X / size, screen.Y / size
	canvas.Size = UDim2.fromScale(1 / size, 1 / size);
	(canvas:FindFirstChildOfClass("UIScale") :: UIScale).Scale = size
	over.Size = canvas.Size;
	(over:FindFirstChildOfClass("UIScale") :: UIScale).Scale = size

	local row, reach = robloxRow()
	local high = if row > 0 then row / size elseif small then NavBar.SMALL else NavBar.HEIGHT
	Stage.side = if small then math.min(high, TAB) else Rail.WIDTH -- (on a phone there is only a tab to press)
	local nav = Stage.nav
	nav.frame.Size = UDim2.new(1, 0, 0, high)
	-- it is in the row Roblox keeps for its own buttons, so it starts to the right of those, with a round end; its dark goes
	-- on down the right, behind the friends, all one piece with one line along it
	local from = (gui :: ScreenGui).AbsolutePosition - shades.AbsolutePosition
	local down = math.floor(from.Y + high * size)
	local right = math.floor(from.X + screen.X - Stage.side * size)
	local left = if reach > 0 then math.floor(from.X + reach + GAP) else -CORNER
	nav.fit(Stage.width, high, small, if reach > 0 then (reach + GAP + PAD) / size else 0)
	-- (its other three corners are off the screen)
	local long = math.max(shades.AbsoluteSize.X - left + CORNER, 1)
	head.Position, head.Size = UDim2.fromOffset(left, -down), UDim2.fromOffset(long, down * 2)
	local ends = math.clamp((right - left) / long, 0.01, 0.98);
	(head:FindFirstChildOfClass("UIStroke") :: any).UIGradient.Transparency = Parts.fade(0, 0, ends, 0, ends + 0.001, 1, 1, 1)
	flank.Position, flank.Size = UDim2.fromOffset(right, down), UDim2.new(1, -right, 1, -down)

	local edge = if small then 16 else EDGE
	local y = high + (if small then 17 else 34)
	Stage.bar, Stage.top, Stage.row = high, y, if small then 0 else ROW + 20
	local header, wide = Stage.header, math.floor(Stage.width - edge - Stage.side - (if small then 20 else BESIDE))
	tall = if small then 30 else 64
	if sliding then
		sliding:Cancel()
	end
	titleAt = UDim2.fromOffset(edge, y)
	header.frame.Position = titleAt
	local start = y + tall + (if small then 6 else 20)
	window.Position = UDim2.fromOffset(edge, start)
	full, deep = wide, math.floor(Stage.height - start - (if small then 10 else FOOT))
	shape()
	Stage.inside = { x = edge, y = start, width = wide, height = deep }

	local thick = if small then 30 else 40
	strip.Position = UDim2.new(0.5, 0, 0, y + (tall - thick) / 2) -- on the header, when there is one
	strip.Size = UDim2.fromOffset(if small then 420 else 640, thick)
	words.TextSize = if small then 15 else 19
	for _, listener in listeners do
		listener()
	end
end

function Stage.arranged(listener: () -> ())
	table.insert(listeners, listener)
	if gui then
		listener()
	end
end

-- Stage.free as a share of the whole screen, Roblox's bar and all.
function Stage.open(): Rect?
	local free = Stage.free
	local whole = if shades then shades.AbsoluteSize else Vector2.zero
	if not free or whole.X <= 0 or whole.Y <= 0 then
		return nil
	end
	local from = (gui :: ScreenGui).AbsolutePosition - shades.AbsolutePosition
	return Rect.new((from + free.Min * Stage.scale) / whole, (from + free.Max * Stage.scale) / whole)
end

-- Puts a page that has a gui of its own (the crates', the market's) where the window's inside is.
function Stage.place(page: GuiObject)
	local at, size = Stage.inside, Stage.scale
	page.AnchorPoint = Vector2.zero
	page.Position = UDim2.fromOffset(math.floor(at.x * size), math.floor(at.y * size))
	page.Size = UDim2.fromOffset(math.floor(at.width * size), math.floor(at.height * size))
end

-- The window, with what it says over it; nil for the home page, which has none. With `back`, a button that does that.
-- `more` can have tabs (Tabs), and whether they are on the right on a phone; the way here (`crumb`); a button in place of the note (`act`: its words, and what it does); and a share of the width, to leave the world beside it
-- (`dark`: and still have it dark and out of focus).
function Stage.window(title: string?, note: string?, back: (() -> ())?, more: { tabs: any, right: boolean?, share: number?, dark: boolean?, crumb: string?, act: { words: string, run: () -> () }? }?)
	local on = title ~= nil
	local fromHome = not window.Visible
	share = more and more.share or 1
	window.Visible, Stage.header.frame.Visible = on, on
	local wanted = on and (share == 1 or more ~= nil and more.dark == true)
	local function darken()
		darkens = nil
		dark.Visible, side.Visible, low.Visible = true, false, false
		dark.BackgroundTransparency = 1
		TweenService:Create(dark, DARKEN, { BackgroundTransparency = 0.3 }):Play()
	end
	if not wanted then
		if darkens then
			task.cancel(darkens)
			darkens = nil
		end
		dark.Visible, side.Visible, low.Visible = false, true, true
	elseif not dark.Visible and not darkens then
		if fromHome then
			darkens = task.delay(LEAVING, darken)
		else
			darken()
		end
	end
	local new = more and more.tabs
	if tabs and tabs ~= new then
		tabs.frame.Visible = false
	end
	tabs, tabsRight = new, more ~= nil and more.right == true
	if new then
		new.frame.Visible = true
		new.frame.Parent = Stage.header.frame
	end
	if title then
		title = string.upper(title)
		Stage.header.title.Text = title
		Kit.put(Stage.header.note, note or "")
		Stage.header.crumb.Text = more and more.crumb or `HOME / {title}`
		goBack = back
		local act = more and more.act
		Stage.header.act.frame.Visible, Stage.header.act.label.Text = act ~= nil, if act then act.words else ""
		doAct = act and act.run
		shape()
	end
end

-- The header comes in from the side with its page: from the right (1) or the left (-1).
function Stage.slide(way: number)
	if sliding then
		sliding:Cancel()
	end
	local frame = Stage.header.frame
	frame.Position = titleAt + UDim2.fromOffset(way * Stage.width, 0)
	sliding = TweenService:Create(frame, Stage.SLIDE, { Position = titleAt });
	(sliding :: Tween):Play()
end

-- What goes back from here, if anything does; and the tabs in the header, if it has any.
function Stage.way(): (() -> ())?
	return if window.Visible then goBack else nil
end

function Stage.tabs(): any
	return if window.Visible then tabs else nil
end

-- A line of news under the bar, for `seconds` if they are given; nil takes it away.
local newsId = 0
function Stage.news(text: string?, seconds: number?)
	newsId += 1
	local mine = newsId
	if not text then
		Pop.close(strip)
		return
	end
	Kit.put(words, text)
	if not Pop.isOpen(strip) then
		Pop.open(strip, strip.Size)
	end
	if seconds then
		task.delay(seconds, function()
			if newsId == mine then
				Stage.news(nil)
			end
		end)
	end
end

function Stage.build(): (ScreenGui, ScreenGui)
	if gui then
		return gui, shades
	end
	Stage.nav = NavBar.new(LEFT, RIGHT)
	Stage.header = Kit.header()
	Stage.header.back.Activated:Connect(function()
		if goBack then
			goBack()
		end
	end)
	Button.animate(Stage.header.act.button)
	Stage.header.act.button.Activated:Connect(function()
		if doAct then
			doAct()
		end
	end)
	window = Kit.holder("Window", { Visible = false })
	Stage.header.frame.Visible = false
	Stage.body = Kit.holder("Body", { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	words = Kit.text(19, { Name = "Words", TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
	strip = New "Frame" {
		Name = "News",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(24, 26, 30),
		BackgroundTransparency = 0.12,
		Visible = false,
		ZIndex = 8,
		New "UIGradient" { Transparency = Parts.fade(0, 1, 0.25, 0, 0.75, 0, 1, 1) },
		New "Frame" {
			Name = "Under",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 2),
			New "UIGradient" { Transparency = Parts.fade(0, 1, 0.3, 0, 0.7, 0, 1, 1) },
		},
		words,
	}
	canvas = Kit.holder("Main", { Size = UDim2.fromScale(1, 1), New "UIScale" {}, window, Stage.header, Stage.body, Stage.nav, strip })
	local screen: ScreenGui = New "ScreenGui" {
		Name = "MainMenu", -- (MenuCamera, MenuCharacter, Intro and Buttons look for it by this name, and for Main/Body/HomePage)
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		canvas,
	}
	-- the shades are a screen of their own, so that they reach the edges
	side = New "Frame" {
		Name = "Side",
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		Size = UDim2.fromScale(1, 1),
		New "UIGradient" { Transparency = Parts.fade(0, 0.25, 0.45, 0.75, 0.8, 0.85, 1, 0.45) },
	}
	low = New "Frame" {
		Name = "Low",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.45),
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 1, 0.12) },
	}
	dark = New "Frame" {
		Name = "Dark",
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		BackgroundTransparency = 0.3,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		New "UIBlur" { Strength = Enum.UIBlurStrength.Medium },
	}
	head = New "Frame" {
		Name = "Head",
		BackgroundColor3 = Kit.Night,
		ZIndex = 5,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0.08, 0.5, 0.08, 1, 0.26) }, -- (only its lower half is on the screen)
		New "UICorner" { CornerRadius = UDim.new(0, CORNER) },
		New "UIStroke" { BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Parts.White, Transparency = 0.8, New "UIGradient" {} },
	}
	flank = New "Frame" {
		Name = "Flank",
		BackgroundColor3 = Kit.Night,
		BackgroundTransparency = 0.26,
		ZIndex = 5,
		New "Frame" { Name = "Edge", BackgroundTransparency = 0.8, Position = UDim2.fromOffset(0, -1), Size = UDim2.new(0, 1, 1, 1) },
	}
	shades = New "ScreenGui" {
		Name = "MenuShade",
		DisplayOrder = -1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		side,
		low,
		dark,
		head,
		flank,
	}
	Stage.shades = shades
	over = Kit.holder("Over", { New "UIScale" {}, Stage.nav.tip })
	New "ScreenGui" {
		Name = "MenuOver",
		DisplayOrder = 4,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		over,
	}
	gui = screen
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)
	arrange()
	return screen, shades
end

return Stage
