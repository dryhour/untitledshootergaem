local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent
local New = require(Components.New)
local Parts = require(Components.Parts)
local Style = require(Components.Crates.Style)
local Theme = require(script.Parent.Theme)

local HEIGHT = 60

local Header = { Height = HEIGHT }

local function line(name: string, size: number, x: number, y: number, align: Enum.TextXAlignment, color: Color3?): TextLabel
	return Style.text(size, {
		Name = name,
		AnchorPoint = Vector2.new(x, 0),
		Position = UDim2.new(x, 0, 0, y),
		Size = UDim2.new(0.3, 0, 0, size + 4),
		TextColor3 = color or Parts.White,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = align,
	})
end

local function score(title: string, color: Color3, side: number): (Frame, TextLabel)
	local value = Style.text(38, {
		Name = "Score",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 0, 0, 40),
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local frame = New "Frame" {
		Name = title,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, side * 60, 0, 0),
		Size = UDim2.new(0, 100, 1, 0),
		value,
		Style.text(11, {
			Name = "Title",
			Text = title,
			Position = UDim2.fromOffset(0, 42),
			Size = UDim2.new(1, 0, 0, 14),
			TextColor3 = Theme.Soft,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	}
	return frame, value
end

function Header.new()
	local mode = line("Mode", 12, 0, 8, Enum.TextXAlignment.Left, Theme.Soft)
	local map = line("Map", 22, 0, 26, Enum.TextXAlignment.Left)
	local round = line("Round", 12, 1, 8, Enum.TextXAlignment.Right, Theme.Soft)
	local clock = line("Clock", 22, 1, 26, Enum.TextXAlignment.Right)
	local allyFrame, allyScore = score("ALLIES", Theme.Ally, -1)
	local enemyFrame, enemyScore = score("ENEMIES", Theme.Enemy, 1)
	local frame: Frame = New "Frame" {
		Name = "Header",
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, HEIGHT),
		mode,
		map,
		round,
		clock,
		allyFrame,
		enemyFrame,
		New "Frame" {
			Name = "Divider",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.6,
			Position = UDim2.new(0.5, 0, 0, 20),
			Size = UDim2.fromOffset(14, 3),
		},
	}

	local function set(view: any)
		mode.Text = string.upper(view.match.mode)
		map.Text = string.upper(view.match.map)
		round.Text = if view.match.round then `ROUND {view.match.round}` else ""
		allyScore.Text = tostring(view.allyScore)
		enemyScore.Text = tostring(view.enemyScore)
	end

	-- nil: nothing is being timed
	local function setTime(seconds: number?)
		clock.Text = if seconds then UI.clock(seconds) else ""
	end

	return { frame = frame, set = set, setTime = setTime }
end

return Header
