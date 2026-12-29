-- The first screen of quickplay, over agent select's scene: the two sides of the match going on, red for the attackers and
-- blue for the defenders, each with its rounds won and who is on it. Click one to join it. The bots on a side don't take up
-- its places. AgentSelect shows it, until we have a side.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bots = require(Shared:WaitForChild("Bots"))
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))

local SIDES = {
	{ Name = "Attackers", Does = "PLANT THE BOMB", Color = Color3.fromRGB(176, 36, 36) },
	{ Name = "Defenders", Does = "STOP THEM", Color = Color3.fromRGB(32, 84, 184) },
}
local TEAM_SIZE = 5
local WIDTH, HEIGHT, GAP = 340, 400, 24 -- pixels
local NEED = Vector2.new(WIDTH * 2 + GAP + 80, HEIGHT + 260)

local SideSelect = {}

local function label(parent: Instance, size: number, spec: { [any]: any }): TextLabel
	spec.Parent = parent
	return Parts.shopText(size, spec)
end

local function panel(parent: Instance, index: number, side: any)
	local button: TextButton = New "TextButton" {
		Name = side.Name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = side.Color,
		BackgroundTransparency = 0.25,
		Position = UDim2.fromOffset((index - 1) * (WIDTH + GAP), 0),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Parent = parent,
		New "UIStroke" {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Parts.White,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Thickness = 1,
			Transparency = 0.6,
		},
		New "UIGradient" { Color = ColorSequence.new(Parts.White, Color3.fromRGB(110, 110, 110)), Rotation = 90 },
	}
	label(button, 36, { Name = "Side", Text = string.upper(side.Name), Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -90, 0, 42) })
	label(button, 14, { Name = "Does", Text = side.Does, TextTransparency = 0.25, Position = UDim2.fromOffset(20, 56), Size = UDim2.new(1, -90, 0, 18) })
	local score = label(button, 48, {
		Name = "Score",
		Text = "0",
		Position = UDim2.new(1, -80, 0, 16),
		Size = UDim2.fromOffset(60, 52),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	New "Frame" { Name = "Line", BackgroundColor3 = Parts.White, BackgroundTransparency = 0.6, Position = UDim2.fromOffset(20, 88), Size = UDim2.new(1, -40, 0, 1), Parent = button }
	local rows = {}
	for row = 1, TEAM_SIZE do
		rows[row] = label(button, 18, {
			Name = `Player{row}`,
			Position = UDim2.fromOffset(20, 100 + (row - 1) * 36),
			Size = UDim2.new(1, -40, 0, 30),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local join = label(button, 20, {
		Name = "Join",
		Text = "JOIN",
		BackgroundColor3 = Parts.White,
		BackgroundTransparency = 0,
		TextColor3 = Parts.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -20),
		Size = UDim2.new(1, -40, 0, 52),
	})
	Button.animate(button)

	local self = { button = button, full = false }
	function self.set(state: any)
		local squad = if side.Name == "Attackers" then state.attacking else 3 - state.attacking
		local everyone = Bots.squad(squad) -- (people first)
		local people = 0
		for row, line in rows do
			local who = everyone[row]
			local person = who ~= nil and who:IsA("Player")
			people += if person then 1 else 0
			line.Text = if person then Bots.nameOf(who) else "BOT"
			line.TextTransparency = if person then 0 else 0.55
		end
		self.full = people >= TEAM_SIZE
		score.Text = tostring(state.scores[squad])
		join.Text = if self.full then "FULL" else "JOIN"
		join.BackgroundTransparency = if self.full then 0.8 else 0
		join.TextColor3 = if self.full then Parts.White else Parts.Black
	end
	return self
end

-- `join`: called with "Attackers" or "Defenders" when one is clicked.
function SideSelect.new(join: (string) -> ())
	local gui: ScreenGui = UI.gui("SideSelect", 30, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Enabled = false
	local scale = New "UIScale" {}
	local holder: Frame = New "Frame" {
		Name = "Sides",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(WIDTH * 2 + GAP, HEIGHT),
		Parent = gui,
		scale,
	}
	local title = label(holder, 30, {
		Name = "Title",
		Text = "PICK A SIDE",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(0, -18),
		Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local panels = {}
	for index, side in SIDES do
		local made = panel(holder, index, side)
		made.button.Activated:Connect(function()
			if not made.full then
				join(side.Name)
			end
		end)
		panels[index] = made
	end
	local function arrange()
		local small = Parts.compact()
		local screen = workspace.CurrentCamera.ViewportSize
		-- on a phone the sides start under Roblox's own buttons, and the title is beside those
		local top = if small then 60 else 0
		scale.Scale = if small then math.min((screen.Y - top - 12) / HEIGHT, (screen.X - 40) / (WIDTH * 2 + GAP)) else Parts.pixels(NEED)
		holder.Position = if small then UDim2.new(0.5, 0, 0.5, top / 2 - 6) else UDim2.fromScale(0.5, 0.52)
		title.TextSize = if small then 34 else 30
	end
	Parts.onScreen(gui, arrange)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)

	local self = { gui = gui }
	function self.set(show: boolean, state: any)
		if show then
			for _, each in panels do
				each.set(state)
			end
		end
		gui.Enabled = show
	end
	return self
end

return SideSelect
