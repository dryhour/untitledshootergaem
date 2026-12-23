-- A skin looked at up close, over whatever is behind: drag to turn it round, drag with the right button to move it, and
-- scroll (or pinch) to zoom. InspectPanel.show(parent, reward): `reward` is what CrateConfig.describe gives.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Style = require(script.Parent.Style)
local WeaponView = require(script.Parent.WeaponView)

local InspectPanel = {}

local HEIGHT = 0.74 -- how much of the screen's height the weapon has
local DEGREES = 420 -- how far dragging across the whole height of the screen turns it
local STEEPEST = 88 -- degrees it tips up or down
local NEAREST, FURTHEST, START_ZOOM = 3, 0.5, 0.8
local WHEEL = 1.15 -- how much closer each click of the wheel comes
local FOLLOW = 16 -- how fast the weapon catches up with the mouse
local START = Vector2.new(-14, 8) -- degrees round and tipped, as it is in the lists

function InspectPanel.show(parent: GuiObject, reward: any)
	local room = parent.AbsoluteSize
	local view = WeaponView.new(room.X / math.max(room.Y * HEIGHT, 1), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, HEIGHT),
	})
	view.set(reward)

	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local cover = New "TextButton" {
		Name = "Inspect",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = parent,
		view.frame,
		Style.text(26, {
			Name = "Title",
			Text = string.upper(reward.Name),
			Position = UDim2.fromOffset(32, 26),
			Size = UDim2.new(1, -64, 0, 30),
			ZIndex = 2,
		}),
		Style.text(15, {
			Name = "Weapon",
			Text = if reward.Condition then `{reward.Weapon}  •  {reward.Condition.Name}` else reward.Weapon,
			TextColor3 = Style.Soft,
			Position = UDim2.fromOffset(32, 58),
			Size = UDim2.new(1, -64, 0, 20),
			ZIndex = 2,
		}),
		Style.text(15, {
			Name = "Rarity",
			Text = string.upper(reward.Rarity.Name),
			TextColor3 = reward.Rarity.Color,
			Position = UDim2.fromOffset(32, 80),
			Size = UDim2.new(1, -64, 0, 20),
			ZIndex = 2,
		}),
		Style.text(13, {
			Name = "Hint",
			Text = if touch then "DRAG TO ROTATE  •  PINCH TO ZOOM" else "DRAG TO ROTATE  •  RIGHT-DRAG TO MOVE  •  SCROLL TO ZOOM",
			TextColor3 = Style.Soft,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -72),
			Size = UDim2.new(1, 0, 0, 18),
			ZIndex = 2,
		}),
	}

	-- where it should be, and where it is by now: degrees round and tipped, how close, and how far off the middle
	local turn, zoom, shift = START, START_ZOOM, Vector2.zero
	local nowTurn, nowZoom, nowShift = turn, zoom, shift
	local function place()
		view.turn(CFrame.Angles(math.rad(nowTurn.Y), 0, 0) * CFrame.Angles(0, math.rad(nowTurn.X), 0), nowZoom, nowShift)
	end
	place()
	local function zoomTo(goal: number)
		zoom = math.clamp(goal, FURTHEST, NEAREST)
	end

	local held: InputObject? = nil -- the button or finger that is dragging
	local last = Vector2.zero
	local fingers, pinchFrom = 0, nil :: number?
	local connections = {}
	cover.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch then
			fingers += 1
			held = if fingers == 1 then input else nil -- two of them zoom
		elseif not held and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2) then
			held = input
		end
		last = Vector2.new(input.Position.X, input.Position.Y)
	end)
	cover.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomTo(zoom * WHEEL ^ input.Position.Z)
		end
	end)
	cover.TouchPinch:Connect(function(_, scale: number, _, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			pinchFrom = zoom
		elseif state == Enum.UserInputState.Change and pinchFrom then
			zoomTo(pinchFrom * scale)
		else
			pinchFrom = nil
		end
	end)
	-- these anywhere, so that a drag goes on when it leaves the panel
	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if not held or (input ~= held and input.UserInputType ~= Enum.UserInputType.MouseMovement) then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		local moved = (at - last) / math.max(cover.AbsoluteSize.Y, 1)
		last = at
		if held.UserInputType == Enum.UserInputType.MouseButton2 then
			shift = (shift + moved):Max(-Vector2.one / 2):Min(Vector2.one / 2)
		else
			turn = Vector2.new(turn.X + moved.X * DEGREES, math.clamp(turn.Y + moved.Y * DEGREES, -STEEPEST, STEEPEST))
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			fingers = math.max(fingers - 1, 0)
		end
		if held and (input == held or input.UserInputType == held.UserInputType) then
			held = nil
		end
	end))
	table.insert(connections, RunService.RenderStepped:Connect(function(dt)
		local share = 1 - math.exp(-FOLLOW * dt)
		nowTurn, nowShift = nowTurn:Lerp(turn, share), nowShift:Lerp(shift, share)
		nowZoom += (zoom - nowZoom) * share
		place()
	end))
	cover.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)

	local reset = Style.button("RESET VIEW", false, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(0.5, -5, 1, -24),
		Size = UDim2.fromOffset(140, 38),
		ZIndex = 2,
		Parent = cover,
	})
	reset.Activated:Connect(function()
		-- the short way back, however often it has been turned round
		nowTurn = Vector2.new((nowTurn.X - START.X + 180) % 360 - 180 + START.X, nowTurn.Y)
		turn, zoom, shift = START, START_ZOOM, Vector2.zero
	end)
	local close = Style.button("CLOSE", true, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0.5, 5, 1, -24),
		Size = UDim2.fromOffset(140, 38),
		ZIndex = 2,
		Parent = cover,
	})
	close.Activated:Connect(function()
		cover:Destroy()
	end)
	TweenService:Create(cover, TweenInfo.new(0.15), { BackgroundTransparency = 0.12 }):Play()
end

return InspectPanel
