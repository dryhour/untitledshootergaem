-- Opening a crate, over the whole page: the crate shakes and bursts, a row of its rewards runs past and stops on the
-- one that came out, and then that one is shown. Pressing anywhere skips to the end, and there goes back.
--   Opening.play(parent, { crate, index, condition, have, left, small, on, equip, next, again, inspect, done })
-- `index` is which of the crate's Rewards came out, `condition` in which of Skins.Conditions, `have` how many of it the
-- player now has. `on`: whether they already have it on. equip() puts it on, and returns whether it is (yields). next() is
-- what the button for another one says, or nothing if they can't have one. It is run by `again`, inspect(reward) looks at it
-- up close, and `done` is run when they go back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Config = require(Shared:WaitForChild("CrateConfig"))
local CrateView = require(script.Parent.CrateView)
local ItemTile = require(script.Parent.ItemTile)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local Layers = require(script.Parent.Parent.Menu:WaitForChild("Layers"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Pictures = require(script.Parent.Parent.Menu:WaitForChild("Pictures"))
local Skins = require(Shared:WaitForChild("Skins"))
local WeaponView = require(script.Parent.WeaponView)

local Opening = {}

local BIG, SMALL, GAP = Vector2.new(300, 236), Vector2.new(150, 112), 10
local COUNT, WINNER = 44, 38 -- tiles in the row, and which one it stops on
local AHEAD = 9 -- how many tiles before they are seen the weapons are put in: a wrap takes a moment to show on one
local SHAKE = 0.9 -- seconds
local RUN = TweenInfo.new(5.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local HUSH = 0.4 -- seconds: how the hiss ends when it is skipped
local GLOW = "rbxassetid://6673021984"
local GRACE = 0.8 -- seconds before a press goes back: it may have been meant to skip

local function tick()
	Audio.play("UITick")
end

-- Plays a sound that can be stopped before its end, which this returns.
local function play(name: string): AudioPlayer?
	return Audio.play("Crate", nil, { Sound = name })
end

-- One of the rewards for the row, as often as its chance. Only for show: the server has already picked.
local function filler(rewards: { Config.Reward }): any
	local roll = math.random() * 100
	local picked = rewards[1]
	for _, reward in rewards do
		roll -= reward.Chance
		if roll < 0 then
			picked = reward
			break
		end
	end
	return Config.describe(picked, Skins.rollCondition(math.random() * 100))
end

-- How many pixels one of the page's units is.
local function scaleOf(gui: GuiObject): number
	local scale = gui.Parent and gui.Parent:FindFirstChildOfClass("UIScale")
	return if scale then scale.Scale else 1
end

-- What is behind it all: the menu, dark and out of focus, past the edges and under Roblox's own bar too.
local function backdrop(): Frame
	return New "Frame" {
		Name = "Back",
		Position = UDim2.fromScale(-0.25, -0.25),
		Size = UDim2.fromScale(1.5, 1.5),
		BackgroundColor3 = Color3.fromRGB(8, 9, 11),
		BackgroundTransparency = 1,
		ZIndex = 0,
	}
end

-- The page at the end: what they got.
local function reveal(cover: GuiObject, info: any, layer: any)
	local small = info.small
	local reward = info.crate.Rewards[info.index]
	local shown = Config.describe(reward, info.condition)
	local color = shown.Rarity.Color
	local MIDDLE = Vector2.new(0.5, 0.5)

	-- the light behind it: a glow, and rays that turn slowly
	local light = Kit.holder("Light", { AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromScale(1.9, 1.9), ZIndex = 1, Parent = cover, Parts.aspect() })
	local glow = New "ImageLabel" { Name = "Glow", Image = GLOW, ImageColor3 = color, ImageTransparency = 1, AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), Parent = light }
	local rays = New "ImageLabel" { Name = "Rays", Image = Pictures.Rays, ImageColor3 = color:Lerp(Parts.White, 0.25), ImageTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = light }
	Kit.marks(if small then 14 else 34, true).Parent = cover

	local view = WeaponView.new(1.7, { AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.49), Size = UDim2.fromScale(0.62, 0.46), ZIndex = 3, Parent = cover })
	view.set(shown)
	local scale = New "UIScale" { Scale = 0.4, Parent = view.frame }

	-- its name over it
	local big, line = if small then 27 else 60, if small then 15 else 30
	local top = if small then 14 else 60
	local text = New "CanvasGroup" {
		Name = "Text",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, top),
		Size = UDim2.new(1, 0, 0, big * 1.5 + line * 3.6),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 4,
		Parent = cover,
	}
	local fade = Parts.fade(0, 1, 0.35, 0, 0.65, 0, 1, 1)
	New "Frame" {
		Name = "Strip",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(if small then 420 else 900, big * 1.5),
		BackgroundColor3 = Color3.fromRGB(58, 60, 66),
		BackgroundTransparency = 0.35,
		Parent = text,
		New "UIGradient" { Transparency = fade },
		Kit.checks(0.85, New "UIGradient" { Transparency = fade }),
		New "Frame" { Name = "Under", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, if small then 2 else 3), New "UIGradient" { Transparency = fade } },
	}
	local function words(size: number, y: number, what: string, tint: Color3)
		Kit.text(size, { Text = what, TextColor3 = tint, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, size * 1.2), Parent = text })
	end
	words(big, big * 0.15, string.upper(shown.Weapon), Parts.White)
	words(line, big * 1.5 + line * 0.45, string.upper(`{shown.Name}  ·  {Skins.Conditions[info.condition].Name}`), Parts.White)
	local less = if small then 11 else 19
	words(less, big * 1.5 + line * 1.8, `{shown.Rarity.Name}  ·  {Config.percent(Config.chanceIn(reward, info.condition))} CHANCE`, color)
	words(less, big * 1.5 + line * 1.8 + less * 1.4, if info.have > 1 then `YOU NOW HAVE {info.have}` else "NEW", if info.have > 1 then Kit.Soft else Kit.Good)

	-- and what to do with it
	local high = if small then 36 else 72
	local buttons = Kit.holder("Buttons", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if small then -34 else -106),
		Size = UDim2.new(1, 0, 0, high),
		ZIndex = 5,
		Parent = cover,
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, if small then 8 else 16),
		},
	})
	Kit.text(if small then 10 else 15, {
		Name = "Hint",
		Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "It's in your locker." else "It's in your locker. Press anywhere to go back.",
		TextColor3 = Kit.Soft,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, if small then -12 else -62),
		Size = UDim2.new(1, 0, 0, 20),
		ZIndex = 5,
		Parent = cover,
	})
	local function add(order: number, what: string, solid: boolean, wide: number): any
		local button = Kit.button(what, solid, if small then 14 elseif solid then 26 else 20)
		button.frame.Size = UDim2.new(0, if small then wide * 0.52 else wide, 1, 0)
		button.frame.LayoutOrder = order
		button.frame.Parent = buttons
		Button.animate(button.button)
		return button
	end
	local opened = os.clock()
	local pressed = false
	local function finish(callback: () -> ())
		if not pressed then
			pressed = true
			cover:Destroy()
			callback()
		end
	end
	local on = info.on
	local equip = add(1, if on then "EQUIPPED" else "EQUIP", true, 262)
	local equipping = false
	equip.button.Activated:Connect(function()
		if on or equipping then
			return
		end
		equipping = true
		equip.label.Text = "EQUIPPING..."
		on = info.equip()
		equipping = false
		equip.label.Text = if on then "EQUIPPED" else "TRY AGAIN"
	end)
	add(2, "INSPECT", false, 197).button.Activated:Connect(function()
		info.inspect(shown)
	end)
	local another = info.next()
	if another then
		add(3, another, false, 312).button.Activated:Connect(function()
			finish(info.again)
		end)
	end
	local function leave()
		if os.clock() - opened > GRACE then
			finish(info.done)
		end
	end
	(cover :: any).Activated:Connect(leave)
	cover.Selectable = false -- now it is the buttons
	layer.back, layer.words, layer.ready = leave, "GO BACK", opened + GRACE

	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local rise = TweenInfo.new(0.6, Enum.EasingStyle.Quad)
	TweenService:Create(glow, rise, { Size = UDim2.fromScale(1, 1), ImageTransparency = 1 - shown.Rarity.Glow * 0.5 }):Play()
	TweenService:Create(rays, rise, { ImageTransparency = 1 - shown.Rarity.Glow * 0.4 }):Play()
	TweenService:Create(rays, TweenInfo.new(90, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 }):Play()
	TweenService:Create(text, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.2), { GroupTransparency = 0 }):Play()
	local weapon = Skins.All[reward.Id].Weapon
	if weapon.Knife and not weapon.Plain then
		play("RareUnlock")
	end
end

function Opening.play(parent: GuiObject, info: any)
	local TILE = if info.small then SMALL else BIG
	local cover = New "TextButton" {
		Name = "Opening",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		SelectionImageObject = New "Frame" { BackgroundTransparency = 1 }, -- on a controller all of it is selected, for A to skip
		ZIndex = 30,
		Parent = parent,
	}
	local back = backdrop()
	back.Parent = cover
	New "UIBlur" { Strength = Enum.UIBlurStrength.Medium, Parent = back }
	TweenService:Create(back, TweenInfo.new(0.25), { BackgroundTransparency = 0.04 }):Play()

	local stage = New "Frame" { Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = cover }
	Kit.text(if info.small then 11 else 16, {
		Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "" else "PRESS ANYWHERE TO SKIP",
		TextColor3 = Kit.Soft,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -20),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = stage,
	})

	local over = false
	local skipping: RBXScriptConnection
	local running: Tween? = nil
	local hiss: AudioPlayer? = nil
	local layer: any
	local function finish()
		if over or not cover.Parent then
			return
		end
		over = true
		if running then
			running:Cancel()
		end
		if hiss and hiss.Parent then
			Audio.fade(hiss, HUSH)
		end
		stage:Destroy()
		skipping:Disconnect()
		reveal(cover, info, layer)
	end
	skipping = cover.Activated:Connect(finish)
	layer = Layers.add(cover, finish, "SKIP")

	local view = CrateView.new(info.crate, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = if info.small then UDim2.fromOffset(300, 230) else UDim2.fromOffset(640, 490),
		Parent = stage,
	})
	view.open(SHAKE, function()
		play("CrateOpen")
	end)
	if over then
		return
	end
	hiss = play("CrateHiss")
	view.frame:Destroy()

	local strip = New "Frame" { Name = "Strip", Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 }
	local tiles = {}
	for i = 1, COUNT do
		local shown = if i == WINNER then Config.describe(info.crate.Rewards[info.index], info.condition) else filler(info.crate.Rewards)
		local tile = ItemTile.new({ title = string.upper(shown.Name), line = string.upper(shown.Weapon), still = true, flat = true })
		tile.fit(TILE.X, TILE.Y, if info.small then 30 else 56, if info.small then 11 else 16)
		tile.tone(shown.Rarity.Color)
		tile.badge(string.upper(shown.Condition.Name), Kit.Soft)
		tile.frame.Position = UDim2.fromOffset((i - 1) * (TILE.X + GAP), 0)
		tile.frame.Parent = strip
		tiles[i] = { tile = tile, shown = shown }
	end
	New "Frame" {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, TILE.Y),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = stage,
		strip,
	}
	New "Frame" { -- what it stops at
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(3, TILE.Y + 34),
		ZIndex = 5,
		Parent = stage,
	}

	-- the marker ends up somewhere on the winner, not always in its middle
	local stop = (WINNER - 1) * (TILE.X + GAP) + TILE.X * (0.5 + (math.random() - 0.5) * 0.7)
	local last = 0
	-- only the tiles on the screen, and the next AHEAD to come, have their weapon in them
	local function drawn(middle: number)
		local reach = math.ceil(cover.AbsoluteSize.X / scaleOf(cover) / 2 / (TILE.X + GAP)) + 1
		for i, tile in tiles do
			tile.tile.set(if i - 1 >= middle - reach and i - 1 <= middle + reach + AHEAD then tile.shown else nil)
		end
	end
	drawn(0)
	strip:GetPropertyChangedSignal("Position"):Connect(function()
		local passed = math.floor(-strip.Position.X.Offset / (TILE.X + GAP))
		if passed ~= last then
			last = passed
			drawn(passed)
			tick()
		end
	end)
	local tween = TweenService:Create(strip, RUN, { Position = UDim2.new(0.5, -math.round(stop), 0, 0) })
	running = tween
	tween:Play()
	tween.Completed:Wait()
	if not over then
		task.wait(0.35)
		finish()
	end
end

return Opening
