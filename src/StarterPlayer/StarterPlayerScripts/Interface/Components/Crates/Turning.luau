-- Turning a weapon round to look at it: drag on `surface` to turn it, drag with the right button to move it, and scroll
-- (or pinch) to zoom. Turning.on(surface, view, zoom) returns a function that puts it back as it was. `view` is a
-- WeaponView's, and `zoom` how close it starts.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Turning = {}

local DEGREES = 420 -- how far dragging as far as the surface is high turns it
local STEEPEST = 88 -- degrees it tips up or down
local NEAREST, FURTHEST = 3, 0.5
local WHEEL = 1.15 -- how much closer each click of the wheel comes
local FOLLOW = 16 -- how fast the weapon catches up with the mouse
local START = Vector2.new(-14, 8) -- degrees round and tipped, as it is in the lists
local STILL = 1e-3 -- it has caught up

function Turning.on(surface: GuiObject, view: any, closeness: number?): () -> ()
	local START_ZOOM = closeness or 0.85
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
	surface.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch then
			fingers += 1
			held = if fingers == 1 then input else nil -- two of them zoom
		elseif not held and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2) then
			held = input
		end
		last = Vector2.new(input.Position.X, input.Position.Y)
	end)
	surface.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomTo(zoom * WHEEL ^ input.Position.Z)
		end
	end)
	surface.TouchPinch:Connect(function(_, scale: number, _, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			pinchFrom = zoom
		elseif state == Enum.UserInputState.Change and pinchFrom then
			zoomTo(pinchFrom * scale)
		else
			pinchFrom = nil
		end
	end)
	-- these anywhere, so that a drag goes on when it leaves the surface
	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if not held or (input ~= held and input.UserInputType ~= Enum.UserInputType.MouseMovement) then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		local moved = (at - last) / math.max(surface.AbsoluteSize.Y, 1)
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
	table.insert(connections, RunService.PreRender:Connect(function(dt)
		if (turn - nowTurn).Magnitude < STILL and (shift - nowShift).Magnitude < STILL and math.abs(zoom - nowZoom) < STILL then
			return -- nothing to draw again
		end
		local share = 1 - math.exp(-FOLLOW * dt)
		nowTurn, nowShift = nowTurn:Lerp(turn, share), nowShift:Lerp(shift, share)
		nowZoom += (zoom - nowZoom) * share
		place()
	end))
	surface.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)

	return function()
		-- the short way back, however often it has been turned round
		nowTurn = Vector2.new((nowTurn.X - START.X + 180) % 360 - 180 + START.X, nowTurn.Y)
		turn, zoom, shift = START, START_ZOOM, Vector2.zero
	end
end

return Turning
