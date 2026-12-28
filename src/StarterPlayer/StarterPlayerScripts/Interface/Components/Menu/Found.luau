-- What is over the map's loading screen when a match was found (MatchFound): the round bar with the two teams, your party
-- filled in, MATCH FOUND, your party under the map's name, and a bar that creeps along while you are sent there.
--   Found.new(mode, party { { id, display, level } }).Parent = the screen
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local HIGH = 1080
local AMBER = Color3.fromRGB(255, 166, 26)
local MODES = { -- the words in the diamond, and how many on each side
	match = { "MATCH", "5V5", 5 },
	duel = { "DUEL", "1V1", 1 },
	practice = { "MODE", "DM", 5 },
	gungame = { "MODE", "GG", 5 },
}

local Found = {}

local function seat(person: any): Frame
	if person then
		return Kit.head(person.id, 42)
	end
	return (Kit.square(42, "?", { Name = "Empty", BackgroundTransparency = 0.4 }))
end

function Found.new(mode: string, party: { any }): CanvasGroup
	local words = MODES[mode] or MODES.match
	local gem = Kit.diamond(words[1], words[2])
	local bar: Frame = New "Frame" {
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 54),
		Size = offset(1080, 58),
		BackgroundColor3 = Kit.Bar,
		BackgroundTransparency = 0.25,
		Kit.checks(0.93),
		New "UIStroke" { Color = Kit.Rim, Transparency = 0.45, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Miter },
		Kit.marks(6, true),
		Kit.holder("Diamond", { AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(0.5, 0.5), Size = offset(126, 126), ZIndex = 3, gem.back, gem.face, gem.small, gem.big }),
	}
	gem.small.TextSize, gem.big.TextSize = 14, 30
	for index = 1, words[3] do
		local mine = seat(party[index])
		mine.AnchorPoint, mine.Position = Vector2.zero, UDim2.new(0, 56 + (index - 1) * 68, 0, 8)
		mine.Parent = bar
		local other = seat(nil)
		other.AnchorPoint, other.Position = Vector2.new(1, 0), UDim2.new(1, -56 - (index - 1) * 68, 0, 8)
		other.Parent = bar
	end

	local people = Kit.holder("Party", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.665, 0),
		Size = offset(1400, 72),
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder },
	})
	for index = 1, math.min(#party, 5) do
		local person = party[index]
		local head = Kit.head(person.id, 44)
		head.Position = offset(14, 14)
		New "Frame" {
			Name = "Player",
			LayoutOrder = index,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.45,
			Size = offset(256, 72),
			Parent = people,
			head,
			Kit.text(19, { Name = "PlayerName", Text = person.display, TextTruncate = Enum.TextTruncate.AtEnd, Position = offset(76, if person.level then 14 else 0), Size = UDim2.new(1, -88, if person.level then 0 else 1, if person.level then 24 else 0) }),
			Kit.text(14, { Name = "Level", Text = if person.level then `LEVEL {person.level}` else "", TextColor3 = Kit.Soft, Position = offset(76, 40), Size = UDim2.new(1, -88, 0, 18) }),
		}
	end

	local progress = Kit.bar({ AnchorPoint = Vector2.new(0.5, 0), Position = scale(0.5, 0.81), Size = offset(800, 9) })
	progress.fill.BackgroundColor3 = AMBER
	New "Frame" { Name = "End", AnchorPoint = Vector2.new(0.5, 0.5), Position = scale(1, 0.5), Size = offset(5, 21), Parent = progress.fill }
	-- nobody says how far along it is, so it only slows down
	TweenService:Create(progress.fill, TweenInfo.new(14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = scale(0.92, 1) }):Play()

	local size = New "UIScale" {}
	local canvas = Kit.holder("Canvas", {
		size,
		bar,
		New "Frame" {
			Name = "Strip",
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Color3.fromRGB(24, 26, 30),
			BackgroundTransparency = 0.12,
			Position = scale(0.5, 0.2),
			Size = offset(800, 60),
			New "UIGradient" { Transparency = Parts.fade(0, 1, 0.25, 0, 0.75, 0, 1, 1) },
			Kit.checks(0.9, New "UIGradient" { Transparency = Parts.fade(0, 1, 0.3, 0, 0.7, 0, 1, 1) }),
			New "Frame" { Name = "Under", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), Size = UDim2.new(1, 0, 0, 2), New "UIGradient" { Transparency = Parts.fade(0, 1, 0.3, 0, 0.7, 0, 1, 1) } },
			Kit.text(28, { Name = "Words", Text = "MATCH FOUND", TextXAlignment = Enum.TextXAlignment.Center }),
		},
		people,
		Kit.text(16, { Name = "Joining", Text = "JOINING THE SERVER", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.81, -8), Size = offset(800, 20) }),
		progress.frame,
	})
	local layer: CanvasGroup = New "CanvasGroup" { Name = "Found", BackgroundTransparency = 1, Size = scale(1, 1), ZIndex = 5, canvas }
	Parts.onScreen(layer, function()
		local screen = workspace.CurrentCamera.ViewportSize
		local times = math.max(math.min(screen.Y / HIGH, screen.X / 1160), 0.1)
		size.Scale = times
		canvas.Size = scale(1 / times, 1 / times)
	end)
	return layer
end

return Found
