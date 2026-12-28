-- Beside your career, the agents you play most: the first by name, and how often you played each of them.
--   card.set(what CareerStats.agents gives); card.frame, SIZE
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset = UDim2.fromOffset

local AgentsPlayed = {}

AgentsPlayed.SIZE = Vector2.new(540, 316)
local MOST = 4
local ROW, FACE, TOP = 46, 40, 118
local NEAR = 1.7 -- times as wide as there is room for, so that the head can be seen

function AgentsPlayed.new()
	local title = Kit.text(14, { Name = "Title", Text = "MOST PLAYED", Size = UDim2.new(1, 0, 0, 18) })
	local name = Kit.text(72, { Name = "AgentName", Position = offset(-3, 20), Size = UDim2.new(1, 0, 0, 76) })
	name.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	local frame = Kit.holder("MostPlayed", { Size = offset(AgentsPlayed.SIZE.X, AgentsPlayed.SIZE.Y), Visible = false, title, name })
	local rows = {}
	for index = 1, MOST do
		local face = New "ImageLabel" { Name = "Face", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = offset(FACE * NEAR, FACE * NEAR * 4 / 3) }
		local bar = Kit.bar({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, FACE + 16, 0.5, 0), Size = UDim2.new(1, -FACE - 146, 0, 6) })
		local count = Kit.text(15, { Name = "Count", TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromScale(1, 1) })
		rows[index] = {
			frame = Kit.holder("Agent", {
				Position = offset(0, TOP + (index - 1) * (ROW + 4)),
				Size = UDim2.new(1, 0, 0, ROW),
				Parent = frame,
				Kit.holder("Picture", { ClipsDescendants = true, Position = offset(0, (ROW - FACE) / 2), Size = offset(FACE, FACE), face }),
				bar.frame,
				count,
			}),
			face = face,
			bar = bar,
			count = count,
		}
	end

	local card = { frame = frame }
	function card.set(played: { any })
		local first = played[1]
		frame.Visible = first ~= nil
		if not first then
			return
		end
		local agent = Agents.All[first.agent]
		name.Text, title.TextColor3 = string.upper(agent.Name), agent.Color:Lerp(Parts.White, 0.3)
		for index, row in rows do
			local own = played[index]
			row.frame.Visible = own ~= nil
			if own then
				row.face.Image = Pictures.Agents[own.agent] or ""
				row.bar.set(own.matches / first.matches)
				row.bar.fill.BackgroundColor3 = Agents.All[own.agent].Color
				row.count.Text = if own.matches == 1 then "1 MATCH" else `{own.matches} MATCHES`
			end
		end
		frame.Size = offset(AgentsPlayed.SIZE.X, TOP + math.min(#played, MOST) * (ROW + 4))
	end
	return card
end

return AgentsPlayed
