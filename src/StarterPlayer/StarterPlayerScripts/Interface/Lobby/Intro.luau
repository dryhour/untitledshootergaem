-- When the menu first loads, a wave of little squares runs across each button from left to right, and the
-- button appears behind it. Squares tick as they appear: not one each, which would be hundreds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))

local SQUARES = 5 -- down a button's height
local MIN_SIZE, MAX_SIZE = 8, 28 -- of a square, pixels
local WAIT = 1.5 -- seconds after the game has loaded before it starts
local SWEEP = 0.55 -- seconds for the wave to cross a button
local FADE = 0.18 -- of one square, in and again out
local APPEAR = 0.3 -- of the button, after the wave
local STAGGER = 0.35 -- between the leftmost button and the rightmost
local COLOR = Color3.new(1, 1, 1)
local TRANSPARENCY = 0.45 -- of a square at its brightest
local TICK_GAP = 0.045 -- seconds at least between ticks, however many squares appear

local Intro = {
	over = false, -- the buttons can be seen
}

type Faded = { object: any, property: string, value: number }

local lastTick = 0

local function tick()
	if os.clock() - lastTick >= TICK_GAP then
		lastTick = os.clock()
		Audio.play("IntroTick")
	end
end

-- Makes a button and everything in it invisible without moving anything, and says how to put it back.
local function hide(button: GuiButton): { Faded }
	local faded: { Faded } = {}
	local objects: { Instance } = button:GetDescendants()
	table.insert(objects, button)
	for _, object in objects do
		local properties = {}
		if object:IsA("GuiObject") then
			table.insert(properties, "BackgroundTransparency")
		end
		if object:IsA("TextLabel") or object:IsA("TextButton") then
			table.insert(properties, "TextTransparency")
			table.insert(properties, "TextStrokeTransparency")
		end
		if object:IsA("ImageLabel") or object:IsA("ImageButton") or object:IsA("ViewportFrame") then
			table.insert(properties, "ImageTransparency")
		end
		if object:IsA("UIStroke") then
			table.insert(properties, "Transparency")
		end
		for _, property in properties do
			local target = object :: any
			table.insert(faded, { object = target, property = property, value = target[property] })
			target[property] = 1
		end
	end
	return faded
end

local function onScreen(object: Instance): boolean
	local current: Instance? = object
	while current and current:IsA("GuiObject") do
		if not current.Visible then
			return false
		end
		current = current.Parent
	end
	return true
end

local function reveal(button: GuiButton, faded: { Faded }, layer: ScreenGui, delay: number)
	-- a button itself, so a click on the squares doesn't go through to what can't be seen yet
	local cover = Instance.new("TextButton")
	cover.BackgroundTransparency = 1
	cover.Text = ""
	cover.AutoButtonColor = false
	cover.Position = UDim2.fromOffset(button.AbsolutePosition.X - layer.AbsolutePosition.X, button.AbsolutePosition.Y - layer.AbsolutePosition.Y)
	cover.Size = UDim2.fromOffset(button.AbsoluteSize.X, button.AbsoluteSize.Y)
	cover.Parent = layer

	local size = math.clamp(button.AbsoluteSize.Y / SQUARES, MIN_SIZE, MAX_SIZE)
	local columns = math.max(math.round(button.AbsoluteSize.X / size), 1)
	local rows = math.max(math.round(button.AbsoluteSize.Y / size), 1)
	local random = Random.new()
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			local square = Instance.new("Frame")
			square.BorderSizePixel = 0
			square.BackgroundColor3 = COLOR
			square.BackgroundTransparency = 1
			square.AnchorPoint = Vector2.new(0.5, 0.5)
			square.Position = UDim2.fromScale((column + 0.5) / columns, (row + 0.5) / rows)
			square.Size = UDim2.new(1 / columns, -2, 1 / rows, -2) -- a hairline between them
			square.Parent = cover
			local scale = Instance.new("UIScale")
			scale.Scale = 0.3
			scale.Parent = square

			local at = delay + SWEEP * column / columns + random:NextNumber(0, 0.08)
			local info = TweenInfo.new(FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true, 0) -- and back
			local grow = TweenInfo.new(FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(at, function()
				TweenService:Create(square, info, { BackgroundTransparency = TRANSPARENCY }):Play()
				TweenService:Create(scale, grow, { Scale = 1 }):Play()
				tick()
			end)
		end
	end

	task.delay(delay + SWEEP, function()
		for _, entry in faded do
			TweenService:Create(entry.object, TweenInfo.new(APPEAR), { [entry.property] = entry.value }):Play()
		end
	end)
	task.delay(delay + SWEEP + APPEAR, cover.Destroy, cover)
end

function Intro.start(_self)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = playerGui:WaitForChild("MainMenu") :: ScreenGui

	-- hidden before anything yields, so no button flashes up first
	local hidden: { [GuiButton]: { Faded } } = {}
	for _, object in gui:GetDescendants() do
		if object:IsA("GuiButton") and onScreen(object) then
			hidden[object] = hide(object)
		end
	end

	if not game:IsLoaded() then
		game.Loaded:Wait() -- or it plays behind the loading screen
	end
	task.wait(WAIT)

	local layer = Instance.new("ScreenGui")
	layer.Name = "MenuIntro"
	layer.ResetOnSpawn = false
	layer.ScreenInsets = gui.ScreenInsets
	layer.DisplayOrder = gui.DisplayOrder + 10
	layer.Parent = playerGui

	local left, right = math.huge, -math.huge
	for button in hidden do
		left, right = math.min(left, button.AbsolutePosition.X), math.max(right, button.AbsolutePosition.X)
	end
	local longest = 0
	for button, faded in hidden do
		local delay = STAGGER * (button.AbsolutePosition.X - left) / math.max(right - left, 1)
		longest = math.max(longest, delay)
		reveal(button, faded, layer, delay)
	end
	task.delay(longest + SWEEP + APPEAR + 0.1, function()
		layer:Destroy()
		Intro.over = true
	end)
end

return Intro
