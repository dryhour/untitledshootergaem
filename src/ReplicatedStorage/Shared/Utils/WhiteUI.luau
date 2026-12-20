-- The plain white look of the match screens (lobby, agent select, top bar, shop, controls), and small helpers
-- to build them. `props` are properties to set on the new instance.
local Button = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Button"))

local WhiteUI = {
	White = Color3.new(1, 1, 1),
	Page = Color3.fromRGB(244, 245, 247), -- behind panels
	Soft = Color3.fromRGB(236, 238, 241), -- buttons that can't be used, empty slots
	Line = Color3.fromRGB(214, 217, 222),
	Text = Color3.fromRGB(30, 32, 36),
	Muted = Color3.fromRGB(125, 129, 137),
	Ours = Color3.fromRGB(45, 125, 255), -- your team
	Theirs = Color3.fromRGB(235, 75, 75), -- the other one
	Good = Color3.fromRGB(35, 165, 105), -- owned, on
	GoodSoft = Color3.fromRGB(232, 247, 239),
}

local function apply(instance: Instance, props: { [string]: any }?): any
	for key, value in props or {} do
		(instance :: any)[key] = value
	end
	return instance
end

function WhiteUI.gui(name: string, order: number, parent: Instance): ScreenGui
	return apply(Instance.new("ScreenGui"), {
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
end

function WhiteUI.corner(object: GuiObject, radius: number?)
	apply(Instance.new("UICorner"), { CornerRadius = UDim.new(0, radius or 8), Parent = object })
end

function WhiteUI.stroke(object: GuiObject, color: Color3?, thickness: number?): UIStroke
	return apply(Instance.new("UIStroke"), {
		Color = color or WhiteUI.Line,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = object,
	})
end

-- A white panel with rounded corners and a thin outline.
function WhiteUI.panel(parent: Instance, props: { [string]: any }?): Frame
	local frame = apply(Instance.new("Frame"), { BackgroundColor3 = WhiteUI.White, BorderSizePixel = 0, Parent = parent })
	WhiteUI.corner(frame)
	WhiteUI.stroke(frame)
	return apply(frame, props)
end

function WhiteUI.text(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local label = apply(Instance.new("TextLabel"), {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = size,
		TextColor3 = WhiteUI.Text,
		Text = text,
		Size = UDim2.new(1, 0, 0, size + 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = parent,
	})
	return apply(label, props)
end

function WhiteUI.button(parent: Instance, text: string, size: number, props: { [string]: any }?): TextButton
	local button = apply(Instance.new("TextButton"), {
		AutoButtonColor = true,
		BackgroundColor3 = WhiteUI.White,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = size,
		TextColor3 = WhiteUI.Text,
		Text = text,
		Parent = parent,
	})
	WhiteUI.corner(button, 6)
	apply(button, props)
	Button.animate(button) -- after `props`, which says where it goes
	return button
end

function WhiteUI.list(parent: Instance, horizontal: boolean, padding: number, props: { [string]: any }?): UIListLayout
	local layout = apply(Instance.new("UIListLayout"), {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, padding),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
	return apply(layout, props)
end

-- Puts a copy of `source` (a model or a part) in a viewport frame, from the side: long way across, thin way towards us.
-- Guns point along -X, so their barrel is on the right. `aspect` is the frame's width over its height.
function WhiteUI.frameModel(frame: ViewportFrame, source: Instance, aspect: number)
	local model = Instance.new("Model")
	source:Clone().Parent = model
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = frame
	local box, size = model:GetBoundingBox()
	local axes = { { box.XVector, size.X }, { box.YVector, size.Y }, { box.ZVector, size.Z } }
	table.sort(axes, function(a, b)
		return a[2] > b[2]
	end)
	local across, up, depth = axes[1], axes[2], axes[3]
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local half = math.max(up[2] / 2, across[2] / 2 / aspect) * 1.12
	local distance = half / math.tan(math.rad(camera.FieldOfView / 2)) + depth[2] / 2
	camera.CFrame = CFrame.lookAt(box.Position - depth[1] * distance, box.Position, up[1])
	camera.Parent = frame
	frame.CurrentCamera = camera
end

-- A picture of `source` in a frame of its own (see frameModel).
function WhiteUI.viewport(parent: Instance, source: Instance, aspect: number, props: { [string]: any }?): ViewportFrame
	local frame = apply(Instance.new("ViewportFrame"), {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(165, 165, 170),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.3, -1, 0.5),
		Parent = parent,
	})
	WhiteUI.frameModel(frame, source, aspect)
	return apply(frame, props)
end

-- 1:05
function WhiteUI.clock(seconds: number): string
	local left = math.max(0, math.ceil(seconds))
	return `{left // 60}:{string.format("%02d", left % 60)}`
end

-- 2,350
function WhiteUI.credits(amount: number): string
	local text = tostring(math.floor(amount))
	local result = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (result:gsub("^,", ""))
end

return WhiteUI
