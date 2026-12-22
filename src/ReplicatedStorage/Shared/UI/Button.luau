-- The button component. Its size springs up while the mouse (or a gamepad's selection) is over it and springs
-- back after; holding it down (mouse button 1 or a touch) springs it in. If its UIStroke has a UIGradient, that gradient's Scale shrinks too, closing up its see-through
-- part. An ImageLabel called Texture, with a UIGradient, is shown only while hovered, the gradient sweeping
-- across it each time the mouse comes on. The sounds in Assets.Sounds.Interface play on hover and click.
-- Button.new makes one; Button.animate gives any button that already exists the same behaviour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Springs = require(script.Parent.Parent:WaitForChild("Utils"):WaitForChild("Springs"))

local HOVER = .98 -- times its normal size
local SWEEP = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) -- of a Texture's gradient
local PRESS = 0.93 -- and while held down
local STROKE_SHRINK = 0.35 -- a stroke gradient's Scale when hovered, times its normal one
local SPEED, DAMPING = 22, 0.5 -- of the spring; under 1 overshoots a little
local HOVER_SOUND, CLICK_SOUND = "UI - Hover 1", "minimal-pop-click-ui"

local Button = {}

type Entry = {
	button: GuiButton,
	scale: UIScale,
	base: number,
	spring: any, -- of the UIScale
	glow: any, -- 0 to 1: how far the stroke gradients are toward hovered
	hovered: boolean,
	pressed: boolean,
	texture: ImageLabel?,
	sweep: Tween?,
	gradients: { [any]: number }, -- on its strokes, and the Scale each had before
}
local animated: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local active: { [Entry]: boolean } = {} -- the ones hovered or still moving
local connection: RBXScriptConnection? = nil

local function onScreen(object: Instance?): boolean
	while object do
		if object:IsA("GuiObject") and not object.Visible then
			return false
		elseif object:IsA("LayerCollector") then
			return object.Enabled
		end
		object = object.Parent
	end
	return false
end

local function apply(entry: Entry, value: number, amount: number)
	entry.scale.Scale = value
	for gradient, normal in entry.gradients do
		gradient.Scale = normal * math.max(1 + (STROKE_SHRINK - 1) * amount, 0)
	end
end

-- Shows the texture and runs its gradient across from the start, or hides it.
local function shine(entry: Entry, on: boolean)
	local texture = entry.texture
	if not texture then
		return
	end
	if entry.sweep then
		entry.sweep:Cancel()
		entry.sweep = nil
	end
	texture.Visible = on
	local gradient = texture:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Offset = Vector2.new(-1, 0)
		if on then
			local sweep = TweenService:Create(gradient, SWEEP, { Offset = Vector2.new(1, 0) })
			entry.sweep = sweep
			sweep:Play()
		end
	end
end

local function step(dt: number)
	for entry in active do
		local spring, glow = entry.spring, entry.glow
		if not onScreen(entry.button) then
			-- hidden while hovered, so MouseLeave may never come
			entry.hovered, entry.pressed = false, false
			shine(entry, false)
			spring:reset(entry.base)
			glow:reset(0)
		end
		apply(entry, spring:step(dt), glow:step(dt))
		local still = math.abs(spring.value - spring.target) < 1e-3 and math.abs(spring.velocity) < 1e-2
			and math.abs(glow.value - glow.target) < 1e-3 and math.abs(glow.velocity) < 1e-2
		if still and not entry.hovered and not entry.pressed then
			apply(entry, spring.target, glow.target)
			active[entry] = nil
		end
	end
	if next(active) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function play(name: string)
	local object: Instance? = ReplicatedStorage
	for _, step in { "Assets", "Sounds", "Interface", name } do
		object = object and object:FindFirstChild(step)
	end
	if not object or not object:IsA("Sound") then
		return
	end
	local volume = script.Parent.Parent:FindFirstChild("Volume") -- the menu place has none
	if not volume then
		SoundService:PlayLocalSound(object)
		return
	end
	local sound = object:Clone()
	sound.SoundGroup = (require(volume) :: any).group() -- so the Settings slider turns it down too
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- UIScale grows a thing about its AnchorPoint, so move that to the middle without moving the button.
local function recentre(button: GuiButton)
	local x, y = 0.5 - button.AnchorPoint.X, 0.5 - button.AnchorPoint.Y
	local size = button.Size
	button.Position += UDim2.new(size.X.Scale * x, math.round(size.X.Offset * x), size.Y.Scale * y, math.round(size.Y.Offset * y))
	button.AnchorPoint = Vector2.new(0.5, 0.5)
end

function Button.animate(button: GuiButton, hoverScale: number?)
	if animated[button] then
		return
	end
	animated[button] = true
	recentre(button)
	local scale = button:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = button
	end
	local base = scale.Scale
	local entry: Entry = {
		button = button,
		scale = scale,
		base = base,
		spring = Springs.new(base, SPEED, DAMPING),
		glow = Springs.new(0, SPEED, DAMPING),
		hovered = false,
		pressed = false,
		gradients = {},
		texture = button:FindFirstChild("Texture") :: ImageLabel?,
	}
	shine(entry, false)
	local function set(hovered: boolean, pressed: boolean)
		if hovered ~= entry.hovered then
			shine(entry, hovered)
			if hovered then
				play(HOVER_SOUND)
			end
		end
		entry.hovered, entry.pressed = hovered, pressed
		-- looked for now rather than at the start, in case the stroke was added since
		for _, stroke in button:GetChildren() do
			local gradient = stroke:IsA("UIStroke") and stroke:FindFirstChildOfClass("UIGradient")
			if gradient and not entry.gradients[gradient] then
				entry.gradients[gradient] = (gradient :: any).Scale
			end
		end
		entry.spring.target = base * (if pressed then PRESS elseif hovered then hoverScale or HOVER else 1)
		entry.glow.target = if hovered or pressed then 1 else 0
		active[entry] = true
		connection = connection or RunService.PreRender:Connect(step)
	end
	button.MouseEnter:Connect(function()
		set(true, false)
	end)
	button.MouseLeave:Connect(function()
		set(false, false)
	end)
	button.SelectionGained:Connect(function()
		set(true, false)
	end)
	button.SelectionLost:Connect(function()
		set(false, false)
	end)
	button.Activated:Connect(function()
		play(CLICK_SOUND)
	end)
	button.MouseButton1Down:Connect(function()
		set(entry.hovered, true)
	end)
	button.MouseButton1Up:Connect(function()
		set(entry.hovered, false)
	end)
end

-- A TextButton with `props` set on it, already animated.
function Button.new(props: { [string]: any }): TextButton
	local button = Instance.new("TextButton")
	for key, value in props do
		if key ~= "Parent" then
			(button :: any)[key] = value
		end
	end
	button.Parent = props.Parent
	Button.animate(button)
	return button
end

return Button
