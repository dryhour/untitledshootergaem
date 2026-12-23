-- A glitch for each part of the main HUD (see Hud) whenever its visibility changes.
-- Shown: the part is there at once, with a few thin white frames flickering over it at random positions for
-- a moment. Hidden: the same flicker over where it was. Only white. The minimap gets the menu's cube wave
-- (Lobby/Intro) instead of the flicker.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Hud = require(script.Parent.Hud)
local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))

local SOUND_GAP = 0.12 -- seconds between glitch sounds, so a whole HUD glitching at once is one sound
local PART_GAP = 2 -- seconds before the same part can glitch again: one a script switches on and off all the time stays quiet
local lastGlitch: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastSound = 0

-- Assets.Sounds.Glitch. A few copies are made once and played again, rather than a new one for each glitch.
local SOUND_COPIES = 4
local sounds: { Sound } = {}
local function playSound()
	if os.clock() - lastSound < SOUND_GAP then
		return
	end
	lastSound = os.clock()
	local sound: Sound? = nil
	for _, copy in sounds do
		if not copy.IsPlaying then
			sound = copy
			break
		end
	end
	if not sound then
		local folder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Sounds")
		local source = folder and folder:FindFirstChild("Glitch")
		if #sounds >= SOUND_COPIES or not source or not source:IsA("Sound") then
			return
		end
		sound = source:Clone()
		sound.Parent = SoundService
		table.insert(sounds, sound)
	end
	local playing = sound :: Sound
	playing.SoundGroup = Volume.group()
	playing.TimePosition = 0
	playing:Play()
end

local PIECES = 8 -- white frames flickering over each part
local LASTS = 0.4 -- seconds a glitch lasts
local REROLL = 0.05 -- seconds between new random positions
local THICKNESS = { 0.12, 0.35 } -- of a flicker frame's height, as a share of the part's (plus MIN_THICK pixels)
local MIN_THICK = 5 -- pixels
local WHITE = Color3.new(1, 1, 1)
-- These parts get the menu's cube effect instead: a wave of little squares crosses them from left to right.
local CUBE_PARTS = { Minimap = true }
local CUBE_SIZE = 18 -- pixels
local CUBE_SWEEP = 0.55 -- seconds for the wave to cross
local CUBE_FADE = 0.18 -- of one square, in and again out
local CUBE_TRANSPARENCY = 0.45 -- of a square at its brightest

local Glitch = {}

local rng = Random.new()
local layer: ScreenGui -- over the HUD, without its padding: positions here are the screen's own
local weak = { __mode = "k" } -- so parts that are destroyed don't pile up in these
local busy: { [GuiObject]: boolean } = setmetatable({}, weak) :: any -- the parts in the middle of a glitch
local shown: { [GuiObject]: boolean } = setmetatable({}, weak) :: any -- whether each was visible when last looked at
local rects: { [GuiObject]: { Vector2 } } = setmetatable({}, weak) :: any -- where each last was, for when it goes

-- The pieces go over the area, new places each time.
local function flicker(pieces: { Frame })
	for _, piece in pieces do
		piece.Visible = rng:NextNumber() < 0.85
		piece.Size = UDim2.new(rng:NextNumber(0.15, 0.9), 0, rng:NextNumber(THICKNESS[1], THICKNESS[2]), MIN_THICK)
		piece.Position = UDim2.fromScale(rng:NextNumber(-0.1, 0.9), rng:NextNumber(-0.05, 0.9))
		piece.BackgroundTransparency = rng:NextNumber(0.1, 0.6)
	end
end

-- Everything the effect is made of is kept for the next time (off the screen, with no parent) instead of being
-- made and destroyed each glitch: the frames it is drawn in, the flicker's pieces, and the cube wave's squares.
type Area = { frame: Frame, pieces: { Frame } }
type Square = { frame: Frame, scale: UIScale, tweens: { Tween }, use: number }
local flickerAreas: { Area } = {}
local cubeAreas: { Area } = {}
local squares: { Square } = {}

local function newFrame(): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Glitch"
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	frame.ZIndex = 50
	return frame
end

-- A frame to draw in, with the flicker's pieces in it when that is what is wanted.
local function takeArea(cubes: boolean): Area
	local free = if cubes then cubeAreas else flickerAreas
	local area = table.remove(free)
	if area then
		return area
	end
	area = { frame = newFrame(), pieces = {} }
	if not cubes then
		for _ = 1, PIECES do
			local piece = Instance.new("Frame")
			piece.BorderSizePixel = 0
			piece.BackgroundColor3 = WHITE
			piece.ZIndex = 50
			piece.Parent = area.frame
			table.insert(area.pieces, piece)
		end
	end
	return area
end

local function putSquareBack(square: Square)
	square.use += 1 -- a wait still running for the last use no longer applies
	for _, tween in square.tweens do
		tween:Cancel()
	end
	table.clear(square.tweens)
	square.frame.BackgroundTransparency = 1
	square.scale.Scale = 0.3
	square.frame.Parent = nil
	table.insert(squares, square)
end

local function takeSquare(): Square
	local square = table.remove(squares)
	if square then
		return square
	end
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = WHITE
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.ZIndex = 50
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = frame
	return { frame = frame, scale = scale, tweens = {}, use = 0 }
end

-- The wave of squares, put in `area`. Returns the squares used, to be put back once it is over.
local function cubesIn(area: Frame, size: Vector2): { Square }
	local columns = math.max(math.round(size.X / CUBE_SIZE), 1)
	local rows = math.max(math.round(size.Y / CUBE_SIZE), 1)
	local used: { Square } = {}
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			local square = takeSquare()
			square.frame.Position = UDim2.fromScale((column + 0.5) / columns, (row + 0.5) / rows)
			square.frame.Size = UDim2.new(1 / columns, -2, 1 / rows, -2) -- a hairline between them
			square.frame.Parent = area
			table.insert(used, square)
			local use = square.use
			task.delay(CUBE_SWEEP * column / columns + rng:NextNumber(0, 0.08), function()
				if square.use ~= use or not square.frame.Parent then
					return -- it has already been put back
				end
				local fade = TweenInfo.new(CUBE_FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true, 0) -- and back
				local brighten = TweenService:Create(square.frame, fade, { BackgroundTransparency = CUBE_TRANSPARENCY })
				local grow = TweenService:Create(square.scale, TweenInfo.new(CUBE_FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
				square.tweens = { brighten, grow }
				brighten:Play()
				grow:Play()
			end)
		end
	end
	return used
end

-- The effect over a rectangle of the screen. `cubes` for the wave instead of the flicker.
local function effect(position: Vector2, size: Vector2, cubes: boolean, follow: GuiObject?, wrap: Frame?)
	if (size.X <= 0 or size.Y <= 0) and not follow and not wrap then
		return
	end
	playSound()
	local area = takeArea(cubes)
	local frame = area.frame
	if wrap then
		-- a frame of its own beside the element, in the same parent: the whole size of it, in its middle
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.new(0.5, 0, 0.5, 0)
		frame.Size = UDim2.new(1, 0, 1, 0)
		frame.Parent = wrap
		size = wrap.AbsoluteSize
	else
		frame.AnchorPoint = Vector2.zero
		frame.Position = UDim2.fromOffset(position.X, position.Y)
		frame.Size = UDim2.fromOffset(size.X, size.Y)
		frame.Parent = layer
	end
	-- a part that is moving or opening (the top bar) is followed as it goes
	local following = if follow
		then RunService.PreRender:Connect(function()
			frame.Position = UDim2.fromOffset(follow.AbsolutePosition.X, follow.AbsolutePosition.Y)
			frame.Size = UDim2.fromOffset(follow.AbsoluteSize.X, follow.AbsoluteSize.Y)
		end)
		else nil
	if cubes then
		local used = cubesIn(frame, size)
		task.wait(CUBE_SWEEP + CUBE_FADE)
		for _, square in used do
			putSquareBack(square)
		end
	else
		local ends = os.clock() + LASTS
		while os.clock() < ends do
			flicker(area.pieces)
			task.wait(REROLL)
		end
	end
	if following then
		following:Disconnect()
	end
	frame.Parent = nil
	table.insert(if cubes then cubeAreas else flickerAreas, area)
end

-- Where a part is on the screen, as a corner and a size. For a text label, only where its text is: the label's
-- own box is usually much bigger, with the text placed in it by TextXAlignment and TextYAlignment.
local function rectOf(part: GuiObject): (Vector2, Vector2)
	local position, size = part.AbsolutePosition, part.AbsoluteSize
	if part:IsA("TextLabel") and part.Text ~= "" then
		local text = part.TextBounds
		local width = math.min(text.X, size.X)
		local height = math.min(text.Y, size.Y)
		local x = if part.TextXAlignment == Enum.TextXAlignment.Left
			then 0
			elseif part.TextXAlignment == Enum.TextXAlignment.Right then size.X - width
			else (size.X - width) / 2
		local y = if part.TextYAlignment == Enum.TextYAlignment.Top
			then 0
			elseif part.TextYAlignment == Enum.TextYAlignment.Bottom then size.Y - height
			else (size.Y - height) / 2
		return position + Vector2.new(x, y), Vector2.new(width, height)
	end
	return position, size
end

-- Whether a part can be seen: it and everything it is in (up to the HUD) is visible.
local function seen(part: GuiObject, gui: ScreenGui): boolean
	local at: Instance? = part
	while at and at ~= gui do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return true
end

-- Puts a text label in a frame of its own (the same place, size and order as it had), so the glitch can have a
-- frame beside it in the same parent. Returns that frame.
local function wrapped(label: TextLabel): Frame?
	local parent = label.Parent
	if not parent then
		return nil
	end
	if parent:GetAttribute("GlitchWrap") then
		return parent :: Frame
	end
	local wrap = Instance.new("Frame")
	wrap.Name = label.Name .. "Wrap"
	wrap:SetAttribute("GlitchWrap", true)
	wrap.BackgroundTransparency = 1
	wrap.BorderSizePixel = 0
	wrap.AnchorPoint = label.AnchorPoint
	wrap.Position = label.Position
	wrap.Size = label.Size
	wrap.Rotation = label.Rotation
	wrap.LayoutOrder = label.LayoutOrder
	wrap.ZIndex = label.ZIndex
	wrap.SizeConstraint = label.SizeConstraint
	wrap.Parent = parent
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.new(0.5, 0, 0.5, 0)
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Rotation = 0
	label.LayoutOrder = 0
	label.SizeConstraint = Enum.SizeConstraint.RelativeXY
	label.Parent = wrap
	return wrap
end

-- Looks at one part: a change of its visibility plays the glitch, over the part itself when it was just shown.
local function watch(part: GuiObject, gui: ScreenGui)
	if busy[part] then
		return
	end
	local visible = seen(part, gui)
	if shown[part] == nil then
		-- first time it is looked at: the design's own parts start hidden, and a label the game has only just made
		-- (the top bar remakes its player cards all the time) is new, not shown, so no glitch
		shown[part] = visible
		if visible then
			local position, size = rectOf(part)
			rects[part] = { position, size }
		end
		return
	end
	if visible ~= (shown[part] == true) then
		shown[part] = visible
		if not ComfortSettings.hudglitch then
			return
		end
		if os.clock() - (lastGlitch[part] or -PART_GAP) < PART_GAP then
			return
		end
		lastGlitch[part] = os.clock()
		local position, size = rectOf(part)
		if not visible and not (part.Parent and part.Parent:GetAttribute("GlitchWrap")) then
			local rect = rects[part]
			if not rect then
				return
			end
			position, size = rect[1], rect[2]
		end
		busy[part] = true
		task.spawn(function()
			local parent = part.Parent
			local wrap = if parent and parent:GetAttribute("GlitchWrap") then parent :: Frame else nil
			effect(position, size, visible and CUBE_PARTS[part.Name] == true, if visible and part.Name == "TopBar" then part else nil, wrap)
			busy[part] = nil
		end)
	elseif visible then
		local position, size = rectOf(part)
		rects[part] = { position, size }
	end
end

function Glitch.start(_self)
	local gui = Hud.gui()
	layer = Instance.new("ScreenGui")
	layer.Name = "HudGlitch"
	layer.ResetOnSpawn = false
	layer.IgnoreGuiInset = gui.IgnoreGuiInset
	layer.DisplayOrder = gui.DisplayOrder + 1
	layer.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		layer.Enabled = gui.Enabled -- nothing glitches over the shop
	end)
	-- every text label of the design goes in a frame of its own first (see wrapped)
	for _, part in gui:GetDescendants() do
		if part:IsA("TextLabel") and not part:GetAttribute("NoGlitch") and not part.Parent:GetAttribute("GlitchWrap") then
			wrapped(part)
		end
	end
	-- only the text of the HUD (every TextLabel in it), and the minimap's cubes: whenever it is shown or hidden
	RunService.PreRender:Connect(function()
		for _, part in gui:GetDescendants() do
			if (part:IsA("TextLabel") and not part:GetAttribute("NoGlitch")) or (part.Parent == gui and part:IsA("GuiObject") and CUBE_PARTS[part.Name]) then
				watch(part :: GuiObject, gui)
			end
		end
	end)
end

return Glitch
