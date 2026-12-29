-- Beside your career, the three operators you play most, side by side: who they are, and how you do with each.
--   card.set(what CareerStats.agents gives); card.fit(width, height, small); card.frame
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset = UDim2.fromOffset

local AgentsPlayed = {}

local MOST = 3
local WORDS = { "MATCHES", "WINS", "K/D" }
local HEAVY = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)

function AgentsPlayed.new()
	local heading = Kit.rule("BEST OPERATORS", 18)
	local frame = Kit.holder("BestOperators", { Visible = false, heading })
	local cards = {}
	for index = 1, MOST do
		local picture = New "ImageLabel" { Name = "Picture", AnchorPoint = Vector2.new(0.5, 1), ScaleType = Enum.ScaleType.Fit, ZIndex = 2 }
		local wash = Kit.wash(Parts.White, 0.7)
		local place = Kit.text(16, {
			Name = "Place",
			Text = tostring(index),
			BackgroundColor3 = if index == 1 then Parts.White else Parts.Black,
			BackgroundTransparency = if index == 1 then 0 else 0.3,
			TextColor3 = if index == 1 then Parts.Black else Parts.White,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		})
		local name = Kit.text(28, { Name = "AgentName", ZIndex = 5 })
		name.FontFace = HEAVY
		local role = Kit.text(13, { Name = "Role", ZIndex = 5 })
		local line = New "Frame" { Name = "Line", ZIndex = 5 }
		local foot = Kit.foot(120)
		local rows = {}
		for row, words in WORDS do
			rows[row] = {
				words = Kit.text(12, { Name = "Words", Text = words, TextColor3 = Kit.Soft, Parent = foot }),
				number = Kit.text(18, { Name = "Number", TextXAlignment = Enum.TextXAlignment.Right, Parent = foot }),
			}
		end
		local edge, rim = Kit.rim(if index == 1 then 3 else 1.5)
		if index == 1 then
			rim.Color, rim.Transparency = Parts.White, 0
		end
		cards[index] = {
			frame = New "Frame" {
				Name = "Operator",
				BackgroundColor3 = Parts.White,
				ClipsDescendants = true,
				Parent = frame,
				Kit.black(),
				Kit.dots(0.82),
				Kit.halo(if index == 1 then 0.6 else 0.78),
				wash,
				picture,
				Kit.rise(0.4, 0.95),
				place,
				name,
				role,
				line,
				foot,
				edge,
			},
			picture = picture,
			wash = wash,
			place = place,
			name = name,
			role = role,
			line = line,
			foot = foot,
			rows = rows,
		}
	end

	local card = { frame = frame }
	local small, wide = false, 200

	local function sized() -- (a long name is smaller, to fit)
		for _, each in cards do
			each.name.TextSize = math.min(if small then 15 else 34, (wide - (if small then 12 else 28)) / math.max(#each.name.Text, 1) / 0.64)
		end
	end
	function card.set(played: { any })
		frame.Visible = played[1] ~= nil
		for index, each in cards do
			local own = played[index]
			each.frame.Visible = own ~= nil
			if not own then
				continue
			end
			local agent = Agents.All[own.agent]
			each.picture.Image = Pictures.Agents[own.agent] or ""
			each.wash.BackgroundColor3, each.line.BackgroundColor3 = agent.Color, agent.Color
			each.name.Text, each.role.Text = string.upper(agent.Name), string.upper(agent.Role)
			each.role.TextColor3 = agent.Color:Lerp(Parts.White, 0.35)
			each.rows[1].number.Text = tostring(own.matches)
			each.rows[2].number.Text = `{math.round(own.wins / math.max(own.matches, 1) * 100)}%`
			each.rows[3].number.Text = string.format("%.2f", own.kills / math.max(own.deaths, 1))
		end
		sized()
	end
	function card.fit(width: number, height: number, compact: boolean)
		small = compact
		frame.Size = offset(width, height)
		local top, gap = if small then 21 else 36, if small then 5 else 12
		heading.Size = offset(width, if small then 15 else 26);
		(heading :: any).Words.TextSize = if small then 12 else 18
		wide = math.floor((width - gap * (MOST - 1)) / MOST)
		local high = height - top
		local pad, step = if small then 6 else 14, if small then 17 else 32
		local under = step * #WORDS + (if small then 8 else 20)
		for index, each in cards do
			each.frame.Position, each.frame.Size = offset((index - 1) * (wide + gap), top), offset(wide, high)
			each.foot.Size = UDim2.new(1, 0, 0, under)
			for row, item in each.rows do
				local y = (if small then 4 else 10) + (row - 1) * step
				item.words.Position, item.words.Size, item.words.TextSize = offset(pad, y), UDim2.new(1, -pad * 2, 0, step), if small then 8 else 13
				item.number.Position, item.number.Size, item.number.TextSize = offset(pad, y), UDim2.new(1, -pad * 2, 0, step), if small then 11 else 20
			end
			each.line.Position, each.line.Size = UDim2.new(0, 0, 1, -under - 3), UDim2.new(1, 0, 0, 3)
			local big, less = if small then 18 else 40, if small then 10 else 16
			each.name.Position, each.name.Size = UDim2.new(0, pad, 1, -under - big - (if small then 6 else 12)), UDim2.new(1, -pad, 0, big)
			each.role.Position, each.role.Size = UDim2.new(0, pad, 1, -under - big - less - (if small then 6 else 12)), UDim2.new(1, -pad, 0, less)
			each.role.TextSize = if small then 8 else 14
			local square = if small then 16 else 34
			each.place.Size, each.place.TextSize = offset(square, square), if small then 10 else 18
			-- from the hips up, behind their name
			local tall = (high - under) * (if small then 0.9 else 0.94)
			each.picture.Position, each.picture.Size = UDim2.new(0.5, 0, 1, -under), offset(tall * 0.75, tall)
		end
		sized()
	end
	return card
end

return AgentsPlayed
