-- What every page of the menu shares: the screen they are drawn on, the bar along the top, the window the pages open in,
-- what darkens the world behind them, and the line of news under the bar. Menu puts it up; Pages says what is on it.
-- All of it is drawn for a screen 1080 high and scaled; on a phone it is laid out closer and drawn bigger.
--   Stage.arranged(f): f is called now, and again whenever the screen changes. Stage.width, height, scale and small say how
--     big the stage is then, and Stage.inside where the window's inside is (x, y, width, height).
local GuiService = game:GetService("GuiService")

local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local Parts = require(components:WaitForChild("Parts")) :: any
local Pop = require(components:WaitForChild("Pop")) :: any
local menu = components:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit")) :: any
local NavBar = require(menu:WaitForChild("NavBar")) :: any

local HIGH, WIDE, LEAST = 1022, 1640, 0.6 -- the room it is drawn for (without Roblox's own bar), and the smallest it gets
local SMALL_HIGH = 430 -- and on a phone
local EDGE, RAIL = 40, 88 -- free at the left, and at the right for the social bar (Social)
-- (NavBar has SETTINGS as well, at the end)
local LEFT = { { "home", "HOME" }, { "agents", "AGENTS" }, { "locker", "LOCKER" } }
local RIGHT = { { "cases", "CASES" }, { "market", "MARKET" }, { "career", "CAREER" } }

local Stage = {
	scale = 1,
	width = 1920,
	height = 1022,
	small = false,
	top = 112, -- where a page may start, under the bar
	inside = { x = 64, y = 200, width = 1744, height = 796 },
	nav = nil :: any,
	header = nil :: any,
	body = nil :: any, -- the pages go in here
	shades = nil :: any, -- behind everything: pictures a page wants behind the window go in here, at ZIndex 2
}

local gui: ScreenGui? = nil
local shades: ScreenGui
local canvas: Frame, window: Frame, strip: Frame, words: TextLabel, dark: Frame, side: Frame
local listeners: { () -> () } = {}
local goBack: (() -> ())? = nil -- what the header's button does, while it has one
local tall = 60 -- the header
local full, deep = 1792, 844 -- the window at its widest, and how high it is
local share = 1 -- of that width: a page may leave the world beside it
local tabs: any, tabsRight = nil, false -- in the header (Tabs)

-- The window and its header, as wide as the page wants them, and the tabs.
local function shape()
	local header, small = Stage.header, Stage.small
	local wide = math.floor(full * share)
	header.frame.Size, window.Size = UDim2.fromOffset(wide, tall), UDim2.fromOffset(wide, deep)
	header.fit(tall, small, goBack ~= nil)
	if tabs then
		local high = if small then 26 else 44
		local title = header.title
		local width = tabs.fit(high, if small then 11 else 16)
		local after = title.Position.X.Offset + #title.Text * title.TextSize * 0.53 + (if small then 14 else 34)
		tabs.frame.Position = UDim2.fromOffset(math.floor(if tabsRight then wide - width - (if small then 10 else 16) else after), (tall - high) / 2)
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

	local edge = if small then 10 else EDGE
	local under = GuiService.TopbarInset.Height -- the diamond may reach up beside Roblox's own buttons
	local top = if small then 12 elseif under > 0 then 14 else 24
	local high = if small then NavBar.SMALL else NavBar.HEIGHT
	local nav = Stage.nav
	nav.frame.Position = UDim2.fromOffset(edge, top)
	nav.frame.Size = UDim2.new(1, -edge * 2, 0, high)
	nav.fit(Stage.width - edge * 2, small)

	local y = top + high + (if small then 20 else 30)
	Stage.top = y
	local header, wide = Stage.header, math.floor(Stage.width - edge - (if small then 52 else RAIL))
	tall = if small then 36 else 60
	header.frame.Position = UDim2.fromOffset(edge, y)
	local from = y + tall + (if small then 6 else 10)
	window.Position = UDim2.fromOffset(edge, from)
	full, deep = wide, math.floor(Stage.height - from - (if small then 8 else 28))
	shape()
	local gap = if small then 10 else 24
	Stage.inside = { x = edge + gap, y = from + gap, width = wide - gap * 2, height = deep - gap * 2 }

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

-- Puts a page that has a gui of its own (the crates', the market's) where the window's inside is.
function Stage.place(page: GuiObject)
	local at, size = Stage.inside, Stage.scale
	page.AnchorPoint = Vector2.zero
	page.Position = UDim2.fromOffset(math.floor(at.x * size), math.floor(at.y * size))
	page.Size = UDim2.fromOffset(math.floor(at.width * size), math.floor(at.height * size))
end

-- The window, with what it says over it; nil for the home page, which has none. With `back`, a button that does that.
-- `more` can have tabs (Tabs), and whether they are on the right; and a share of the width, to leave the world beside it
-- (`dark`: and still have it dark and out of focus).
function Stage.window(title: string?, note: string?, back: (() -> ())?, more: { tabs: any, right: boolean?, share: number?, dark: boolean? }?)
	local on = title ~= nil
	share = more and more.share or 1
	window.Visible, Stage.header.frame.Visible = on, on
	dark.Visible = on and (share == 1 or more ~= nil and more.dark == true)
	side.Visible = not dark.Visible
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
		Stage.header.title.Text, Stage.header.note.Text = title, note or ""
		goBack = back
		shape()
	end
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
	words.Text = text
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
	window = Kit.panel({ Name = "Window", Visible = false })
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
		Kit.checks(0.9, New "UIGradient" { Transparency = Parts.fade(0, 1, 0.3, 0, 0.7, 0, 1, 1) }),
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
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		canvas,
	}
	-- the shades are a screen of their own, so that they reach the edges
	side = New "Frame" {
		Name = "Side",
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		Size = UDim2.fromScale(1, 1),
		New "UIGradient" { Transparency = Parts.fade(0, 0.4, 0.5, 0.85, 1, 0.75) },
	}
	dark = New "Frame" {
		Name = "Dark",
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		BackgroundTransparency = 0.42,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		New "UIBlur" { Strength = Enum.UIBlurStrength.Medium },
	}
	shades = New "ScreenGui" {
		Name = "MenuShade",
		DisplayOrder = -1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		side,
		dark,
	}
	Stage.shades = shades
	gui = screen
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	arrange()
	return screen, shades
end

return Stage
