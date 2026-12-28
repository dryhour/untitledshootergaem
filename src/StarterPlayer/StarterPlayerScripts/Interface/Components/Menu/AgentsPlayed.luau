-- The card beside your career with the agents you play most: the first by name, and how often you played each of them.
--   card.set(what CareerStats.agents gives); card.frame, SIZE
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset = UDim2.fromOffset

local AgentsPlayed = {}

AgentsPlayed.SIZE = Vector2.new(518, 410)
local MOST = 4
local ROW, FACE = 54, 44
local NEAR = 1.7 -- times as wide as there is room for, so that the head can be seen

function AgentsPlayed.new()
	local name = Kit.text(42, { Name = "AgentName", Position = offset(24, 48), Size = UDim2.new(1, -48, 0, 46) })
	local role = Kit.text(17, { Name = "Role", TextColor3 = Kit.Soft, Position = offset(24, 100), Size = UDim2.new(1, -48, 0, 20) })
	local line = New "Frame" { Name = "Line", Position = offset(24, 132), Size = offset(128, 4) }
	local frame: Frame = New "Frame" {
		Name = "MostPlayed",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		Size = offset(AgentsPlayed.SIZE.X, AgentsPlayed.SIZE.Y),
		Visible = false,
		New "UIStroke" { Color = Parts.White, Transparency = 0.84, LineJoinMode = Enum.LineJoinMode.Miter },
		New "Frame" { Name = "Top", BackgroundTransparency = 0.4, Size = UDim2.new(1, 0, 0, 2) },
		Kit.text(16, { Name = "Title", Text = "MOST PLAYED", TextColor3 = Kit.Soft, Position = offset(24, 22), Size = offset(200, 20) }),
		name,
		role,
		line,
	}
	local rows = {}
	for index = 1, MOST do
		local face = New "ImageLabel" { Name = "Face", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = offset(FACE * NEAR, FACE * NEAR * 4 / 3) }
		local bar = Kit.bar({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 72, 0.5, 0), Size = UDim2.new(1, -216, 0, 8) })
		local count = Kit.text(16, { Name = "Count", TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -18, 1, 0) })
		rows[index] = {
			frame = New "Frame" {
				Name = "Agent",
				BackgroundColor3 = Parts.Black,
				BackgroundTransparency = 0.55,
				Position = offset(24, 154 + (index - 1) * (ROW + 6)),
				Size = UDim2.new(1, -48, 0, ROW),
				Kit.holder("Picture", { ClipsDescendants = true, Position = offset(12, ROW - FACE), Size = offset(FACE, FACE), face }),
				bar.frame,
				count,
				Parent = frame,
			},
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
		name.Text, role.Text, line.BackgroundColor3 = string.upper(agent.Name), string.upper(agent.Role), agent.Color
		for index, row in rows do
			local own = played[index]
			row.frame.Visible = own ~= nil
			if own then
				row.face.Image = Pictures.Agents[own.agent] or ""
				row.bar.set(own.matches / first.matches)
				row.count.Text = if own.matches == 1 then "1 MATCH" else `{own.matches} MATCHES`
			end
		end
		frame.Size = offset(AgentsPlayed.SIZE.X, 170 + math.min(#played, MOST) * (ROW + 6))
	end
	return card
end

return AgentsPlayed
