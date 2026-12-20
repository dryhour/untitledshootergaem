-- Makes a text label animate by character, like a watch: the text is split into one slot per character, and
-- whenever a character changes the new one rolls in from the top while the old one rolls out the bottom, both
-- fading.
-- The label itself stays the source of truth (set its Text and colour as usual); its own text is hidden and
-- drawn here instead.
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local ROLL_TIME = 0.4 -- seconds a character takes to roll in
local FADE_OUT_TIME = 0.22 -- the old one fades out quickly, before it has rolled all the way out
local FADE_IN_TIME = 0.4 -- and the new one fades in over the whole roll

local RollingText = {}

type Slot = { frame: Frame, label: TextLabel, char: string }

local ROLL = TweenInfo.new(ROLL_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE_IN = TweenInfo.new(FADE_IN_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
local FADE_OUT = TweenInfo.new(FADE_OUT_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

-- A copy of the label's look, showing `char`.
local function glyph(source: TextLabel, char: string, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = source.Font
	label.TextSize = size
	label.Text = char
	label.TextColor3 = source.TextColor3
	label.TextStrokeColor3 = source.TextStrokeColor3
	label.TextStrokeTransparency = 0
	label.RichText = false
	label.ZIndex = source.ZIndex
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	return label
end

function RollingText.attach(source: TextLabel)
	local container = Instance.new("Frame")
	container.Name = source.Name .. "Rolling"
	container.BackgroundTransparency = 1
	container.Active = false
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = container

	local slots: { Slot } = {}
	local shownText: string? = nil
	local shownSize = 0
	local stroke = source.TextStrokeTransparency -- what the label had; its own text is hidden below

	local function fontSize(): number
		if source.TextScaled then
			return math.max(math.min(source.TextBounds.Y, source.AbsoluteSize.Y), 8)
		end
		return source.TextSize
	end

	local function widthOf(char: string, size: number): number
		return TextService:GetTextSize(char, size, source.Font, Vector2.new(1000, 1000)).X + 1
	end

	local function rebuild(text: string, size: number, fade: boolean?)
		for _, slot in slots do
			slot.frame:Destroy()
		end
		table.clear(slots)
		for index = 1, #text do
			local char = string.sub(text, index, index)
			local frame = Instance.new("Frame")
			frame.Name = "Slot" .. index
			frame.LayoutOrder = index
			frame.BackgroundTransparency = 1
			frame.ClipsDescendants = true
			frame.Size = UDim2.new(0, widthOf(char, size), 1, 0)
			local label = glyph(source, char, size)
			if fade then -- a different length: no roll, but it fades in instead of snapping
				label.TextTransparency = 1
				TweenService:Create(label, FADE_IN, { TextTransparency = 0 }):Play()
			end
			label.Parent = frame
			frame.Parent = container
			table.insert(slots, { frame = frame, label = label, char = char })
		end
	end

	RunService.PreRender:Connect(function()
		-- the label's own text is hidden; this draws it
		if source.TextTransparency ~= 1 then
			stroke = source.TextStrokeTransparency
			source.TextTransparency = 1
			source.TextStrokeTransparency = 1
		end
		local parent = source.Parent
		if not parent then
			container:Destroy()
			return
		end
		-- where the label is (it may be moved into another frame after this attached)
		if container.Parent ~= parent then
			container.Parent = parent
		end
		container.AnchorPoint = source.AnchorPoint
		container.Position = source.Position
		container.Size = source.Size
		container.Rotation = source.Rotation
		container.ZIndex = source.ZIndex
		container.Visible = source.Visible
		layout.HorizontalAlignment = if source.TextXAlignment == Enum.TextXAlignment.Left
			then Enum.HorizontalAlignment.Left
			elseif source.TextXAlignment == Enum.TextXAlignment.Right then Enum.HorizontalAlignment.Right
			else Enum.HorizontalAlignment.Center

		local text = source.Text
		local size = math.round(fontSize())
		if text ~= shownText or size ~= shownSize then
			if shownText == nil or #text ~= #slots or size ~= shownSize or not container.Visible then
				rebuild(text, size, shownText ~= nil and container.Visible) -- another length, a first look, or one nobody sees: no roll
			else
				for index, slot in slots do
					local char = string.sub(text, index, index)
					if char ~= slot.char then
						local old = slot.label
						local new = glyph(source, char, size)
						new.Position = UDim2.fromScale(0, -1) -- above, out of the slot
						new.TextTransparency = 1 -- and fading in
						new.TextStrokeTransparency = 1
						new.Parent = slot.frame
						TweenService:Create(new, ROLL, { Position = UDim2.fromScale(0, 0) }):Play()
						TweenService:Create(new, FADE_IN, { TextTransparency = 0 }):Play()
						local leaving = TweenService:Create(old, ROLL, { Position = UDim2.fromScale(0, 1) })
						TweenService:Create(old, FADE_OUT, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
						leaving.Completed:Once(function()
							old:Destroy()
						end)
						leaving:Play()
						slot.label = new
						slot.char = char
					end
				end
			end
			shownText, shownSize = text, size
		end
		for _, slot in slots do
			slot.label.TextColor3 = source.TextColor3
			-- the outline fades with the letter
			slot.label.TextStrokeTransparency = stroke + (1 - stroke) * slot.label.TextTransparency
		end
	end)
end

return RollingText
