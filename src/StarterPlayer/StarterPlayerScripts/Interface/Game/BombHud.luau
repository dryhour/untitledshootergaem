-- What BombController shows: the banner at the top, and in the middle the plant or defuse prompt and its bar.
local Players = game:GetService("Players")

local BombHud = {}

local banner: TextLabel, prompt: TextLabel, barBack: Frame, barFill: Frame

local function text(name: string, size: number, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = size
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Visible = false
	label.Parent = parent
	return label
end

local built = false
local function build()
	if built then
		return
	end
	built = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4

	banner = text("Banner", 22, gui)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 112) -- under the mouse hint
	banner.Size = UDim2.fromOffset(700, 30)

	prompt = text("Prompt", 16, gui)
	prompt.AnchorPoint = Vector2.new(0.5, 0.5)
	prompt.Position = UDim2.fromScale(0.5, 0.68)
	prompt.Size = UDim2.fromOffset(400, 24)

	barBack = Instance.new("Frame")
	barBack.Name = "Progress"
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.new(0.5, 0, 0.68, 16)
	barBack.Size = UDim2.fromOffset(260, 8)
	barBack.BackgroundColor3 = Color3.new(0, 0, 0)
	barBack.BackgroundTransparency = 0.4
	barBack.BorderSizePixel = 0
	barBack.Visible = false
	barBack.Parent = gui
	barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- nil hides it.
function BombHud.banner(message: string?, color: Color3?)
	build()
	banner.Visible = message ~= nil
	banner.Text = message or ""
	banner.TextColor3 = color or Color3.new(1, 1, 1)
end

-- nil hides it.
function BombHud.prompt(message: string?)
	build()
	prompt.Visible = message ~= nil
	prompt.Text = message or ""
end

-- 0 to 1; nil hides it.
function BombHud.progress(alpha: number?)
	build()
	barBack.Visible = alpha ~= nil
	barFill.Size = UDim2.fromScale(alpha or 0, 1)
end

return BombHud
