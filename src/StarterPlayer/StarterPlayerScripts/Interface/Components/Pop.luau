-- Popups open by growing sideways out of their middle and close by shrinking back into it: the message near the
-- bottom, the round's receipt, the news line under the top bar and the settings panel.
--   Pop.open(box, size, pinned): grows `box` to `size`, or to a new size if it is open already.
--   Pop.close(box): shrinks it away, then hides it.
-- `box` needs AnchorPoint.X 0.5, so that it grows from the middle; what is in it is clipped while it grows.
-- `pinned`: something in it, sized to fill it, that should keep its full size while the box grows (text, so it is
-- uncovered rather than squeezed). It goes back to filling the box once it is open.
local TweenService = game:GetService("TweenService")

local OPEN = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local Pop = {}

type State = { tween: Tween?, open: boolean, pinned: GuiObject?, fill: UDim2?, full: UDim2? }
local states: { [GuiObject]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(box: GuiObject): State
	local state = states[box]
	if not state then
		state = { tween = nil, open = false, pinned = nil, fill = nil }
		states[box] = state
	end
	return state
end

local function play(box: GuiObject, state: State, info: TweenInfo, goal: UDim2, done: () -> ())
	if state.tween then
		state.tween:Cancel()
	end
	local tween = TweenService:Create(box, info, { Size = goal })
	state.tween = tween
	tween.Completed:Connect(function(how)
		if how == Enum.PlaybackState.Completed and state.tween == tween then
			state.tween = nil
			done()
		end
	end)
	tween:Play()
end

-- Puts the pinned thing back to filling the box.
local function unpin(state: State)
	if state.pinned and state.fill then
		state.pinned.Size = state.fill
	end
end

function Pop.open(box: GuiObject, size: UDim2, pinned: GuiObject?)
	local state = stateOf(box)
	box.ClipsDescendants = true
	if not state.open or not box.Visible then
		box.Size = UDim2.new(0, 0, size.Y.Scale, size.Y.Offset)
	end
	state.open = true
	box.Visible = true
	if pinned then
		if state.pinned ~= pinned then
			state.pinned, state.fill = pinned, pinned.Size
		end
		-- its full size, in pixels, from what the box will be
		local parent = box.Parent :: GuiObject?
		local room = if parent and parent:IsA("GuiBase2d") then parent.AbsoluteSize else Vector2.zero
		local full = Vector2.new(size.X.Scale * room.X + size.X.Offset, size.Y.Scale * room.Y + size.Y.Offset)
		local fill = state.fill :: UDim2
		pinned.AnchorPoint = Vector2.new(0.5, 0.5)
		pinned.Position = UDim2.fromScale(0.5, 0.5)
		state.full = UDim2.fromOffset(full.X * fill.X.Scale + fill.X.Offset, full.Y * fill.Y.Scale + fill.Y.Offset)
		pinned.Size = state.full :: UDim2
	end
	play(box, state, OPEN, size, function()
		unpin(state)
	end)
end

function Pop.close(box: GuiObject)
	local state = stateOf(box)
	if not state.open then
		return
	end
	state.open = false
	if state.pinned and state.full then -- keep it whole while the box closes over it
		state.pinned.Size = state.full
	end
	local size = box.Size
	play(box, state, CLOSE, UDim2.new(0, 0, size.Y.Scale, size.Y.Offset), function()
		box.Visible = false
		unpin(state)
	end)
end

-- Whether it is open, or opening.
function Pop.isOpen(box: GuiObject): boolean
	local state = states[box]
	return state ~= nil and state.open
end

return Pop
