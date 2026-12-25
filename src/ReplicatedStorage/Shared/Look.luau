-- How far the view is being turned this frame, whatever turns it: the mouse, a controller's right stick or a finger. For
-- what we steer ourselves (the Dropcam, a drone, a placement map); on foot Roblox's own camera does it, and only
-- fingers that began on one of our buttons are added (Look.buttonDrag, SensitivityController). Client only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))

local TOUCH = 1.6 -- pixels of mouse that one of a finger's counts for
local STICK = 420 -- pixels of mouse a second, with the stick all the way over
local CURSOR = 650 -- and of a map's cursor
local DEADZONE = 0.15
local TAP_TIME, TAP_MOVE = 0.35, 14 -- a touch this short, that moves less than this many pixels, is a tap
local STICK_ZONE = Vector2.new(0.4, 1 / 3) -- Roblox's thumbstick has the screen left of and under this

local Look = {}

type Touch = { last: Vector2, from: Vector2, since: number, turns: boolean, button: boolean }
local touches: { [InputObject]: Touch } = {}
local tapped: { (Vector2) -> () } = {}
local frame = 1 / 60
local world, button = Vector2.zero, Vector2.zero -- dragged since the last frame, off and on our buttons
local worldNow, buttonNow = Vector2.zero, Vector2.zero -- and what this frame goes by

local function stick(): Vector2
	local pad = UserInputService:GetConnectedGamepads()[1]
	if not pad then
		return Vector2.zero
	end
	for _, input in UserInputService:GetGamepadState(pad) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local at = Vector2.new(input.Position.X, -input.Position.Y)
			local far = math.min(at.Magnitude, 1)
			if far <= DEADZONE then
				return Vector2.zero
			end
			local along = (far - DEADZONE) / (1 - DEADZONE)
			return at.Unit * along * along -- slow near the middle, to aim with
		end
	end
	return Vector2.zero
end

-- How far the mouse moved this frame, in pixels. MouseDeltaSensitivity is our own sensitivity (SensitivityController), and
-- Roblox has it in what it reports: it is taken out again here, for what has a sensitivity of its own or none.
function Look.mouse(): Vector2
	return UserInputService:GetMouseDelta() / math.max(UserInputService.MouseDeltaSensitivity, 1e-3)
end

-- This frame's turning, in pixels of mouse.
function Look.delta(): Vector2
	if Keybinds.device() == "Touch" then
		return (worldNow + buttonNow) * TOUCH
	end
	return Look.mouse() + stick() * STICK * frame
end

-- How far a cursor of our own moves this frame, in pixels; `speed` is how fast the mouse moves it.
function Look.cursor(speed: number): Vector2
	if Keybinds.device() == "Touch" then
		return Vector2.zero -- it is put where they tap (Look.onTap)
	end
	return Look.mouse() * speed + stick() * CURSOR * frame
end

-- This frame's turning by fingers that are holding one of our buttons, in pixels of mouse.
function Look.buttonDrag(): Vector2
	return buttonNow * TOUCH
end

-- A finger that went down on one of our buttons: dragging it turns the view too.
function Look.grab(input: InputObject)
	local at = Vector2.new(input.Position.X, input.Position.Y)
	touches[input] = { last = at, from = at, since = os.clock(), turns = true, button = true }
end

-- Calls `listener(position)` for each tap, wherever it is, in the same pixels as AbsolutePosition.
function Look.onTap(listener: (Vector2) -> ())
	table.insert(tapped, listener)
end

if RunService:IsClient() then
	UserInputService.TouchStarted:Connect(function(input, processed)
		if touches[input] then
			return -- (on one of our buttons)
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		local screen = workspace.CurrentCamera.ViewportSize
		local walking = at.X < screen.X * STICK_ZONE.X and at.Y > screen.Y * STICK_ZONE.Y
		touches[input] = { last = at, from = at, since = os.clock(), turns = not processed and not walking, button = false }
	end)
	UserInputService.TouchMoved:Connect(function(input)
		local touch = touches[input]
		if not touch then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if touch.button then
			button += at - touch.last
		elseif touch.turns then
			world += at - touch.last
		end
		touch.last = at
	end)
	UserInputService.TouchEnded:Connect(function(input)
		local touch = touches[input]
		touches[input] = nil
		if not touch or touch.button or os.clock() - touch.since > TAP_TIME or (touch.last - touch.from).Magnitude > TAP_MOVE then
			return
		end
		for _, listener in tapped do
			task.spawn(listener, touch.from)
		end
	end)
	RunService:BindToRenderStep("Look", Enum.RenderPriority.First.Value, function(dt: number)
		frame = math.min(dt, 0.1)
		worldNow, buttonNow = world, button
		world, button = Vector2.zero, Vector2.zero
	end)
end

return Look
