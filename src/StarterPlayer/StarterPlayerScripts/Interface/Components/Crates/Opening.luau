-- Opening a crate, over the whole page: the crate shakes and bursts, a row of its rewards runs past and stops on the
-- one that came out, and then that one is shown. Pressing anywhere skips to the end.
--   Opening.play(parent, { crate, index, condition, have, left, on, equip, again, done })
-- `index` is which of the crate's Rewards came out, `condition` in which of Skins.Conditions, `have` how many of it the
-- player now has, `left` how many more of the crate they have. `on`: whether they already have it on. equip() puts it on, and
-- returns whether it is (yields). It, `again` and `done` are run by the buttons at the end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local CrateView = require(script.Parent.CrateView)
local RewardTile = require(script.Parent.RewardTile)
local Style = require(script.Parent.Style)
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrateConfig"))
local Skins = require(ReplicatedStorage.Shared:WaitForChild("Skins"))

local Opening = {}

local TILE, GAP = Vector2.new(210, 160), 10
local COUNT, WINNER = 44, 38 -- tiles in the row, and which one it stops on
local AHEAD = 9 -- how many tiles before they are seen the weapons are put in: a wrap takes a moment to show on one
local SHAKE = 0.9 -- seconds
local RUN = TweenInfo.new(5.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local HUSH = 0.4 -- seconds: how the hiss ends when it is skipped
local GLOW = "rbxassetid://6673021984"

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

-- The page at the end: what they got.
local function reveal(cover: GuiObject, info: any)
	local reward = info.crate.Rewards[info.index]
	local shown = Config.describe(reward, info.condition)
	local color = shown.Rarity.Color

	local card = RewardTile.new(shown, Vector2.new(420, 220), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -70),
		ZIndex = 3,
	}, true)
	card.draw(true)
	local tile = card.frame
	New "UIStroke" { Color = color, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter, Parent = tile }
	local scale = New "UIScale" { Scale = 0.4, Parent = tile }
	local glow = New "ImageLabel" {
		Name = "Glow",
		Image = GLOW,
		ImageColor3 = color,
		ImageTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -70),
		Size = UDim2.fromOffset(300, 300),
		ZIndex = 2,
		Parent = cover,
	}
	tile.Parent = cover

	local text = New "CanvasGroup" {
		Name = "Text",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 66),
		Size = UDim2.new(1, 0, 0, 122),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 3,
		Parent = cover,
	}
	local function line(size: number, y: number, words: string, tint: Color3)
		Style.text(size, {
			Text = words,
			TextColor3 = tint,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, size + 6),
			Parent = text,
		})
	end
	line(15, 0, shown.Rarity.Name, color)
	line(30, 20, shown.Name, Parts.White)
	line(17, 54, `{shown.Weapon}  •  {Skins.Conditions[info.condition].Name}`, Parts.White)
	line(13, 80, `{shown.Info}  •  {info.crate.Name}  •  {Config.percent(Config.chanceIn(reward, info.condition))} CHANCE`, Style.Soft)
	line(13, 100, if info.have > 1 then `DUPLICATE: YOU NOW HAVE {info.have}` else "NEW", if info.have > 1 then Style.Soft else Style.Good)

	local buttons = New "Frame" {
		Name = "Buttons",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 198),
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = cover,
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		},
	}
	local pressed = false
	local function finish(callback: () -> ())
		if not pressed then
			pressed = true
			cover:Destroy()
			callback()
		end
	end
	local equip = Style.button("EQUIP", true, { Name = "Equip", Size = UDim2.new(0, 150, 1, 0), LayoutOrder = 0, Parent = buttons })
	local on = info.on
	local function drawEquip()
		equip.Text = if on then "EQUIPPED" else "EQUIP"
		equip.BackgroundColor3 = if on then Style.Good else Parts.White
	end
	drawEquip()
	local equipping = false
	equip.Activated:Connect(function()
		if on or equipping then
			return
		end
		equipping = true
		equip.Text = "EQUIPPING..."
		on = info.equip()
		equipping = false
		drawEquip()
		if not on then
			equip.Text = "TRY AGAIN"
		end
	end)
	if info.left > 0 then
		local again = Style.button(`OPEN ANOTHER ({info.left})`, true, { Size = UDim2.new(0, 190, 1, 0), LayoutOrder = 1, Parent = buttons })
		again.Activated:Connect(function()
			finish(info.again)
		end)
	end
	local done = Style.button("DONE", false, { Size = UDim2.new(0, 130, 1, 0), LayoutOrder = 2, Parent = buttons })
	done.Activated:Connect(function()
		finish(info.done)
	end)

	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(glow, TweenInfo.new(0.6, Enum.EasingStyle.Quad), {
		Size = UDim2.fromOffset(900, 700),
		ImageTransparency = 1 - shown.Rarity.Glow * 0.8,
	}):Play()
	TweenService:Create(text, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.2), { GroupTransparency = 0 }):Play()
	local weapon = Skins.All[reward.Id].Weapon
	if weapon.Knife and not weapon.Plain then
		play("RareUnlock")
	end
end

function Opening.play(parent: GuiObject, info: any)
	local cover = New "TextButton" {
		Name = "Opening",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 9, 11),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 30,
		Parent = parent,
	}
	TweenService:Create(cover, TweenInfo.new(0.25), { BackgroundTransparency = 0.06 }):Play()

	local stage = New "Frame" { Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = cover }
	Style.text(13, {
		Text = "PRESS ANYWHERE TO SKIP",
		TextColor3 = Parts.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -20),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = stage,
	})

	local over = false
	local running: Tween? = nil
	local hiss: AudioPlayer? = nil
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
		reveal(cover, info)
	end
	cover.Activated:Connect(finish)

	local view = CrateView.new(info.crate, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 320),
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
		tiles[i] = RewardTile.new(shown, TILE, { Position = UDim2.fromOffset((i - 1) * (TILE.X + GAP), 0), Parent = strip }, false, true)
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
			tile.draw(i - 1 >= middle - reach and i - 1 <= middle + reach + AHEAD)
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
