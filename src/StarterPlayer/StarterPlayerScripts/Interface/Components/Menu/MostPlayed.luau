-- The card on the home page with the agent you play most: their name, role and abilities, and how you do with them.
--   card.set(agent id, { matches, wins, kills, deaths }); card.button is all of it, and card.agent who is on it
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local Kit = require(script.Parent.Kit)

local offset = UDim2.fromOffset

local MostPlayed = {}

function MostPlayed.new()
	local name = Kit.text(42, { Name = "AgentName", Position = offset(24, 46), Size = offset(260, 44) })
	local role = Kit.text(17, { Name = "Role", TextColor3 = Kit.Soft, Position = offset(24, 94), Size = offset(240, 20) })
	local line = New "Frame" { Name = "Line", Position = offset(24, 126), Size = offset(128, 4) }
	local icons, boxes = {}, {}
	for index = 1, 3 do
		icons[index] = ItemIcon.new(UDim2.fromScale(0.5, 0.5), 1, 0, 0.72)
		boxes[index] = New "Frame" {
			Name = "Ability",
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 0.9,
			Position = UDim2.new(1, -24 - (3 - index) * 64, 0, 46),
			Size = offset(56, 56),
			(Kit.rim(2)),
			icons[index],
		}
	end
	local numbers = {}
	local row = Kit.holder("Stats", { Position = offset(24, 148), Size = UDim2.new(1, -48, 0, 78) })
	for index, words in { "MATCHES", "WINS", "K/D" } do
		numbers[index] = Kit.text(28, { Name = "Number", TextXAlignment = Enum.TextXAlignment.Center, Position = offset(0, 12), Size = UDim2.new(1, 0, 0, 32) })
		New "Frame" {
			Name = words,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.5,
			Position = UDim2.new((index - 1) / 3, if index == 1 then 0 else 4, 0, 0),
			Size = UDim2.new(1 / 3, if index == 2 then -8 else -4, 1, 0),
			Parent = row,
			numbers[index],
			Kit.text(13, { Text = words, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = offset(0, 48), Size = UDim2.new(1, 0, 0, 16) }),
		}
	end
	local scale = New "UIScale" {}
	local stroke = New "UIStroke" { Color = Parts.White, Transparency = 0.84, LineJoinMode = Enum.LineJoinMode.Miter }
	local button: TextButton = New "TextButton" { Name = "Open", BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 6 }
	for _, way in { "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" } do
		(button :: any)[way]:Connect(function()
			stroke.Transparency = if way == "MouseEnter" or way == "SelectionGained" then 0 else 0.84
		end)
	end
	local frame: Frame = New "Frame" {
		Name = "MostPlayed",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		Size = offset(470, 250),
		Visible = false,
		stroke,
		New "Frame" { Name = "Top", BackgroundTransparency = 0.4, Size = UDim2.new(1, 0, 0, 2) },
		Kit.text(16, { Name = "Title", Text = "MOST PLAYED", TextColor3 = Kit.Soft, Position = offset(24, 20), Size = offset(200, 20) }),
		name,
		role,
		line,
		boxes[1],
		boxes[2],
		boxes[3],
		row,
		scale,
		button,
	}
	local card = { frame = frame, scale = scale, button = button, agent = nil :: string? }

	function card.set(id: string, stats: any)
		local agent = Agents.All[id]
		frame.Visible = agent ~= nil and stats ~= nil
		if not frame.Visible then
			return
		end
		card.agent = id
		name.Text = string.upper(agent.Name)
		name.TextSize = if #agent.Name > 8 then 34 else 42 -- (GRAVEROBBER, beside the abilities)
		role.Text = string.upper(agent.Role)
		line.BackgroundColor3 = agent.Color
		for index, item in { agent.Gadget, agent.Ability, agent.Expensive } do
			icons[index].set(item.Item, item.Name)
		end
		numbers[1].Text = tostring(stats.matches)
		numbers[2].Text = `{math.round(stats.wins / math.max(stats.matches, 1) * 100)}%`
		numbers[3].Text = string.format("%.2f", stats.kills / math.max(stats.deaths, 1))
	end
	return card
end

return MostPlayed
