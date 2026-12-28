-- The agent you play most, at the foot of the home page: their name, and how you do with them.
--   card.set(agent id, { matches, wins, kills, deaths }); card.button is all of it, and card.agent who is on it
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset = UDim2.fromOffset

local MostPlayed = {}

function MostPlayed.new()
	local title = Kit.text(14, { Name = "Title", Text = "MOST PLAYED", Size = UDim2.new(1, 0, 0, 18) })
	local name = Kit.text(68, { Name = "AgentName", Position = offset(-3, 18), Size = UDim2.new(1, 0, 0, 68) })
	name.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	local numbers, lines = {}, {}
	local row = Kit.holder("Stats", { Position = offset(0, 98), Size = UDim2.new(1, 0, 0, 78) })
	for index, words in { "MATCHES", "WINS", "K/D" } do
		numbers[index] = Kit.text(28, { Name = "Number", TextXAlignment = Enum.TextXAlignment.Center, Position = offset(0, 13), Size = UDim2.new(1, 0, 0, 30) })
		local box = Kit.panel({
			Name = words,
			Position = UDim2.new((index - 1) / 3, (index - 1) * 3, 0, 0),
			Size = UDim2.new(1 / 3, -6, 1, 0),
			Parent = row,
			numbers[index],
			Kit.text(12, { Text = words, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = offset(0, 47), Size = UDim2.new(1, 0, 0, 16) }),
		})
		lines[index] = box:FindFirstChild("Line") :: UIStroke
	end
	local scale = New "UIScale" {}
	local button: TextButton = New "TextButton" { Name = "Open", BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 6 }
	for _, way in { "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" } do
		(button :: any)[way]:Connect(function()
			for _, line in lines do
				line.Transparency = if way == "MouseEnter" or way == "SelectionGained" then 0.2 else 0.8
			end
		end)
	end
	local frame = Kit.holder("MostPlayed", { AnchorPoint = Vector2.new(0.5, 1), Size = offset(430, 176), Visible = false, title, name, row, scale, button })
	local card = { frame = frame, scale = scale, button = button, agent = nil :: string? }

	function card.set(id: string, stats: any)
		local agent = Agents.All[id]
		frame.Visible = agent ~= nil and stats ~= nil
		if not frame.Visible then
			return
		end
		card.agent = id
		name.Text = string.upper(agent.Name)
		name.TextSize = if #agent.Name > 8 then 54 else 68 -- (GRAVEROBBER)
		title.TextColor3 = agent.Color:Lerp(Parts.White, 0.3)
		numbers[1].Text = tostring(stats.matches)
		numbers[2].Text = `{math.round(stats.wins / math.max(stats.matches, 1) * 100)}%`
		numbers[3].Text = string.format("%.2f", stats.kills / math.max(stats.deaths, 1))
	end
	return card
end

return MostPlayed
