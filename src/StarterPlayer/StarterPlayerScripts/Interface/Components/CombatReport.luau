-- The combat report: who killed you and with what, then a row for every enemy you traded damage with, the killer's
-- first and in red. Each row has the damage and the hits both ways, a hit's place shown by its mark (see the line at
-- the bottom). Built anew for each death.
--   CombatReport.new(report, onClose): { frame }   `report` is CombatReportService's
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Shop = require(Shared:WaitForChild("Shop"))
local ModelView = require(script.Parent.ModelView)
local New = require(script.Parent.New)
local Parts = require(script.Parent.Parts)
local Style = require(script.Parent.Crates.Style)

local WIDTH = 370 -- pixels, on a screen 1080 high
local ROW = 50
local RED = Color3.fromRGB(255, 82, 82)
local GREEN = Color3.fromRGB(110, 225, 165)
local DARK = Color3.fromRGB(14, 16, 20)
local BLOOD = Color3.fromRGB(92, 20, 24) -- behind the killer's row
local NAME, RECEIVED, DEALT = 56, 178, 274 -- where each column starts
local COLUMN = 92 -- how wide the last two are

local SOURCES = {
	EXPLOSION = "EXPLOSION",
	ABILITY = "ABILITY",
	MELEE = "MELEE",
	BACKSTAB = "BACKSTAB",
	FALL = "FALL DAMAGE",
}

export type Tally = { damage: number, head: number, body: number, legs: number }
export type Enemy = { name: string, agent: string?, killer: boolean, received: Tally, dealt: Tally }
export type Report = {
	name: string?,
	agent: string?,
	weapon: string?,
	gun: string?,
	source: string?,
	head: boolean,
	legs: boolean,
	lethal: number?,
	enemies: { Enemy },
}

local CombatReport = {}

-- Their agent's picture, or initials on its colour.
local function portrait(agentId: string?, name: string, size: number, position: UDim2, edge: Color3): Frame
	local agent = agentId and Agents.All[agentId]
	return New "Frame" {
		Name = "Agent",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = if agent then agent.Color else Color3.fromRGB(55, 58, 64),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		if agent and agent.Icon
			then New "ImageLabel" { Image = agent.Icon, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(1, 1) }
			else Style.text(size * 0.4, {
				Text = if agent then agent.Short else string.upper(string.sub(name, 1, 1)),
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
		New "UIStroke" { Color = edge, Thickness = 1.5, LineJoinMode = Enum.LineJoinMode.Miter },
	}
end

-- The mark for a hit to the head (a circle), the body (a block) or the legs (two bars).
local function mark(zone: string, color: Color3, order: number): Frame
	local box: Frame = New "Frame" { Name = zone, BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.fromOffset(9, 10) }
	local function piece(x: number, y: number, width: number, height: number): Frame
		return New "Frame" {
			BackgroundColor3 = color,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(width, height),
			Parent = box,
		}
	end
	if zone == "head" then
		local round = piece(0, 1, 8, 8)
		New "UICorner" { CornerRadius = UDim.new(1, 0), Parent = round }
	elseif zone == "body" then
		piece(0, 0, 8, 10)
	else
		piece(0, 0, 3, 10)
		piece(5, 0, 3, 10)
	end
	return box
end

local function line(spec: { [any]: any }): Frame
	spec.BackgroundTransparency = 1
	table.insert(spec, New "UIListLayout" {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
	})
	return New "Frame" (spec)
end

local function word(text: string, size: number, color: Color3, order: number): TextLabel
	return Style.text(size, {
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		Size = UDim2.fromScale(0, 1),
		Text = text,
		TextColor3 = color,
	})
end

-- One way of a row: the damage, and under it how many hits landed where.
local function exchange(tally: Tally, x: number, color: Color3): Frame
	local hits: Frame = line { Name = "Hits", Position = UDim2.fromOffset(0, 27), Size = UDim2.fromOffset(COLUMN, 14) }
	for index, zone in { "head", "body", "legs" } do
		local count = (tally :: any)[zone]
		local shade = if count == 0 then Parts.Muted elseif zone == "head" then color else Parts.White
		mark(zone, shade, index * 2).Parent = hits
		word(`{count} `, 12, shade, index * 2 + 1).Parent = hits
	end
	return New "Frame" {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.new(0, COLUMN, 1, 0),
		Style.text(19, {
			Name = "Damage",
			Position = UDim2.fromOffset(0, 6),
			Size = UDim2.new(1, 0, 0, 20),
			Text = tostring(tally.damage),
			TextColor3 = if tally.damage > 0 then color else Parts.Muted,
		}),
		hits,
	}
end

local function enemyRow(enemy: Enemy, order: number): Frame
	return New "Frame" {
		Name = "Enemy",
		BackgroundColor3 = if enemy.killer then BLOOD else DARK,
		BackgroundTransparency = if enemy.killer then 0.15 else 0.35,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW),
		New "Frame" { Name = "Accent", BackgroundColor3 = RED, Size = UDim2.new(0, 3, 1, 0), Visible = enemy.killer },
		portrait(enemy.agent, enemy.name, 34, UDim2.new(0, 12, 0.5, 0), if enemy.killer then RED else Parts.Muted),
		Style.text(14, {
			Name = "EnemyName",
			Position = UDim2.fromOffset(NAME, if enemy.killer then 7 else 0),
			Size = if enemy.killer then UDim2.fromOffset(RECEIVED - NAME - 8, 20) else UDim2.new(0, RECEIVED - NAME - 8, 1, 0),
			Text = enemy.name,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Style.text(11, {
			Name = "Killer",
			Position = UDim2.fromOffset(NAME, 27),
			Size = UDim2.fromOffset(RECEIVED - NAME, 14),
			Text = "KILLED YOU",
			TextColor3 = RED,
			Visible = enemy.killer,
		}),
		exchange(enemy.received, RECEIVED, RED),
		exchange(enemy.dealt, DEALT, GREEN),
	}
end

-- What finished you: a shot and where it hit, or the kind of damage.
local function sourceOf(report: Report): string?
	if report.source == "GUN" then
		return if report.head then "HEADSHOT" elseif report.legs then "LEG SHOT" else "BODY SHOT"
	end
	return report.source and SOURCES[report.source]
end

local function header(report: Report): Frame
	local gun = report.gun and Shop.modelOf(report.gun)
	local view = ModelView.new(120 / 44, {
		Name = "Weapon",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(120, 44),
		Visible = gun ~= nil,
	})
	view.set(gun, report.gun)
	local left = if report.name then 80 else 14
	local weapon = string.upper(report.weapon or "UNKNOWN")
	local source = sourceOf(report)
	local details: Frame = line { Name = "Elimination", Position = UDim2.fromOffset(left, 61), Size = UDim2.new(1, -left, 0, 16) }
	if source then
		word(source, 13, if report.head then RED else Parts.White, 1).Parent = details
	end
	if report.lethal and report.lethal > 0 then
		word(`{if source then "·  " else ""}{report.lethal} LETHAL DAMAGE`, 13, RED, 2).Parent = details
	end
	return New "Frame" {
		Name = "KilledBy",
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 86),
		New "Frame" { Name = "Accent", BackgroundColor3 = RED, Size = UDim2.new(1, 0, 0, 3) },
		if report.name then portrait(report.agent, report.name, 56, UDim2.new(0, 14, 0.5, 2), RED) else New "Frame" { Visible = false },
		Style.text(12, {
			Name = "Title",
			Position = UDim2.fromOffset(left, 10),
			Size = UDim2.fromOffset(120, 14),
			Text = "KILLED BY",
			TextColor3 = RED,
		}),
		Style.text(19, {
			Name = "Killer",
			Position = UDim2.fromOffset(left, 24),
			Size = UDim2.fromOffset(if gun then WIDTH - left - 140 else WIDTH - left - 12, 22),
			Text = report.name or weapon,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Style.text(13, {
			Name = "WeaponName",
			Position = UDim2.fromOffset(left, 45),
			Size = UDim2.new(1, -left - 12, 0, 15),
			Text = weapon,
			TextColor3 = Style.Soft,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Visible = report.name ~= nil,
		}),
		view,
		details,
	}
end

local function heading(text: string, x: number): TextLabel
	return Style.text(11, {
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.new(0, COLUMN, 1, 0),
		Text = text,
		TextColor3 = Style.Soft,
	})
end

function CombatReport.new(report: Report, onClose: () -> ())
	local legend: Frame = line { Name = "Legend", Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -110, 1, 0) }
	for index, zone in { "head", "body", "legs" } do
		mark(zone, Style.Soft, index * 2).Parent = legend
		word(`{string.upper(zone)}  `, 11, Style.Soft, index * 2 + 1).Parent = legend
	end
	local close: TextButton = New "TextButton" {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		FontFace = Parts.Bold,
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 90, 1, 0),
		Text = if Keybinds.device() == "Touch" then "CLOSE" else `[{Keybinds.label("CloseReport")}]  CLOSE`,
		TextColor3 = Parts.White,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
	}
	close.Activated:Connect(onClose)
	local frame: Frame = New "Frame" {
		Name = "CombatReport",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(WIDTH, 0),
		New "UIListLayout" { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) },
		header(report),
		New "Frame" {
			Name = "Headings",
			BackgroundColor3 = DARK,
			BackgroundTransparency = 0.2,
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 22),
			Visible = #report.enemies > 0,
			heading("ENEMY", 12),
			heading("RECEIVED", RECEIVED),
			heading("DEALT", DEALT),
		},
		New "Frame" {
			Name = "Footer",
			BackgroundColor3 = DARK,
			BackgroundTransparency = 0.2,
			LayoutOrder = 100,
			Size = UDim2.new(1, 0, 0, 26),
			legend,
			close,
		},
	}
	for index, enemy in report.enemies do
		enemyRow(enemy, index + 2).Parent = frame
	end
	return { frame = frame }
end

return CombatReport
