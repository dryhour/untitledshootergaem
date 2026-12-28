-- An agent's card in the grid (Lobby/Roster): their face, their signature ability, and what they cost if they aren't yours.
--   card.fit(size, small); card.pick(on); card.price(text, or nil)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local AgentCard = {}

local NEAR = 2.1 -- times as wide as the card: only their head and shoulders are seen

function AgentCard.new(id: string)
	local agent = Agents.All[id]
	local picture = New "ImageLabel" { Name = "Picture", Image = Pictures.Agents[id] or agent.Icon, AnchorPoint = Vector2.new(0.5, 0), ScaleType = Enum.ScaleType.Fit, ZIndex = 2 }
	local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.8)
	local mark = Kit.holder("Mark", { AnchorPoint = Vector2.new(0, 0.5), icon.frame })
	local name = Kit.text(18, { Name = "Label", Text = string.upper(agent.Name), TextTruncate = Enum.TextTruncate.AtEnd })
	local line = New "Frame" { Name = "Line", AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = agent.Color, ZIndex = 4 }
	local foot = Kit.foot(48)
	mark.Parent, name.Parent, line.Parent = foot, foot, foot
	local cost = Kit.text(14, { Name = "Cost", TextXAlignment = Enum.TextXAlignment.Center })
	local tag = New "Frame" { Name = "Tag", AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.25, ZIndex = 4, Visible = false, cost }
	local edge, rim = Kit.rim(4)
	local place, button = Kit.pressable(id, {
		BackgroundTransparency = 0.45,
		ClipsDescendants = true,
		New "UIGradient" { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 63, 70), Color3.fromRGB(255, 255, 255)) },
		Kit.checks(0.93, New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0, 1, 1) }),
		picture,
		foot,
		tag,
		edge,
	})
	Button.animate(button)
	icon.set(agent.Expensive.Item, agent.Expensive.Name)

	local card = { frame = place, button = button }
	function card.fit(size: Vector2, small: boolean)
		place.Size = offset(math.floor(size.X), math.floor(size.Y))
		local high = if small then 24 else 48
		foot.Size = UDim2.new(1, 0, 0, high)
		local wide = size.X * NEAR
		picture.Size = offset(wide, wide * 4 / 3)
		picture.Position = UDim2.new(0.5, 0, 0, math.floor(math.max(size.Y - high - wide * 0.95, 6)))
		local side = if small then 14 else 28
		mark.Position, mark.Size = UDim2.new(0, if small then 5 else 10, 0.5, 0), offset(side, side)
		name.TextSize = if small then (if #agent.Name > 8 then 9 else 11) elseif #agent.Name > 8 then 15 else 18
		name.Position, name.Size = offset(if small then 22 else 46, 0), UDim2.new(1, if small then -24 else -50, 1, 0)
		line.Position, line.Size = UDim2.new(0, if small then 5 else 10, 1, if small then -2 else -5), offset(if small then 28 else 58, if small then 2 else 4)
		rim.Thickness = if small then 2 else 4
		cost.TextSize = if small then 9 else 14
		tag.Position, tag.Size = UDim2.new(1, if small then -4 else -8, 0, if small then 4 else 8), offset(if small then 46 else 78, if small then 14 else 24)
	end
	function card.pick(on: boolean)
		rim.Color = if on then Parts.White else Parts.Line
		rim.Transparency = if on then 0 else 0.5
	end
	function card.price(text: string?)
		tag.Visible, cost.Text = text ~= nil, text or ""
		picture.ImageColor3 = if text then Color3.fromRGB(150, 152, 158) else Parts.White
	end
	return card
end

return AgentCard
