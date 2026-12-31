local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent
local CreditText = require(Components.CreditText)
local New = require(Components.New)
local Parts = require(Components.Parts)
local Style = require(Components.Crates.Style)
local PlayerIcon = require(Components.Hud.PlayerIcon)
local Theme = require(script.Parent.Theme)

local MEDIUM_PING, HIGH_PING = 60, 120
local MIDDLE = Vector2.new(0.5, 0.5)

local PlayerRow = {}

local function cell(column: any, size: number): TextLabel
	return Style.text(size, {
		Name = column.title,
		Position = UDim2.fromOffset(column.x, 0),
		Size = UDim2.new(0, column.width, 1, 0),
		TextXAlignment = column.align or Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
end

local function slash(rotation: number): Frame
	return New "Frame" {
		Name = "Slash",
		AnchorPoint = MIDDLE,
		BackgroundColor3 = Theme.High,
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = rotation,
		Size = UDim2.new(1, 0, 0, 3),
	}
end

local function pingColor(ping: number): Color3
	return if ping >= HIGH_PING then Theme.High elseif ping >= MEDIUM_PING then Theme.Medium else Theme.Low
end

function PlayerRow.new(order: number, color: Color3)
	local columns = Theme.Columns
	local icon = PlayerIcon.new(1, -45)
	icon.frame.Size = UDim2.fromScale(1, 1)
	local eliminated: Frame = New "Frame" {
		Name = "Eliminated",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		slash(45),
		slash(-45),
	}
	local name = cell(columns.Name, 16)
	local kills, deaths, assists = cell(columns.Kills, 17), cell(columns.Deaths, 17), cell(columns.Assists, 17)
	local credits, ping = cell(columns.Credits, 15), cell(columns.Ping, 14)
	local outline: UIStroke = New "UIStroke" {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = Parts.White,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Thickness = 1.5,
		Transparency = 0.35,
	}
	local frame: Frame = New "Frame" {
		Name = "PlayerRow",
		BackgroundColor3 = color,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, Theme.RowHeight),
		New "Frame" { Name = "Accent", BackgroundColor3 = color, Size = UDim2.new(0, 3, 1, 0) },
		New "Frame" {
			Name = "Status",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.new(0, columns.Status.x, 0.5, 0),
			Size = UDim2.fromOffset(columns.Status.width, columns.Status.width),
			icon,
			eliminated,
		},
		name,
		kills,
		deaths,
		assists,
		credits,
		ping,
		outline,
	}

	local function set(player: any, isLocal: boolean)
		local agent = if player.agent then Agents.All[player.agent] else nil
		icon.set({
			short = if agent then agent.Short else "?",
			icon = if agent then agent.Icon else nil,
			color = if agent then agent.Color else nil,
			alive = player.alive,
		})
		eliminated.Visible = not player.alive
		name.Text = player.name
		kills.Text = tostring(player.kills)
		deaths.Text = tostring(player.deaths)
		assists.Text = tostring(player.assists)
		CreditText.put(credits, if player.credits then "$" .. UI.credits(player.credits) else "–") -- (only matches have credits)
		ping.Text = if player.ping then `{player.ping} ms` else "BOT"
		ping.TextColor3 = if player.ping then pingColor(player.ping) else Theme.Soft
		local fade = if player.alive then 0 else 0.5
		for _, label in { name, kills, deaths, assists, credits, ping } do
			label.TextTransparency = fade
		end
		outline.Enabled = isLocal
		frame.BackgroundTransparency = if isLocal then 0.68 elseif player.alive then 0.86 else 0.94
	end

	return { frame = frame, set = set }
end

return PlayerRow
