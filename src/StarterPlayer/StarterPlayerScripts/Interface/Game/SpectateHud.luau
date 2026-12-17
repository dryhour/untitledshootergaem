-- Who you are watching, at the bottom of the screen (SpectateController).
local Players = game:GetService("Players")

local SpectateHud = {}

local label: TextLabel, hint: TextLabel

local function text(name: string, size: number, y: number, parent: Instance): TextLabel
	local new = Instance.new("TextLabel")
	new.Name = name
	new.AnchorPoint = Vector2.new(0.5, 1)
	new.Position = UDim2.new(0.5, 0, 1, y)
	new.Size = UDim2.fromOffset(500, size + 8)
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.GothamBold
	new.TextSize = size
	new.TextColor3 = Color3.new(1, 1, 1)
	new.TextStrokeTransparency = 0.5
	new.Text = ""
	new.Visible = false
	new.Parent = parent
	return new
end

local built = false
local function build()
	if built then
		return
	end
	built = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpectateHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	label = text("Name", 22, -70, gui)
	hint = text("Hint", 14, -48, gui)
	hint.Text = "CLICK TO SWITCH"
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- `name` nil hides it; `canSwitch` shows the hint.
function SpectateHud.set(name: string?, canSwitch: boolean?)
	build()
	label.Visible = name ~= nil
	label.Text = if name then `SPECTATING {name}` else ""
	hint.Visible = canSwitch == true
end

return SpectateHud
