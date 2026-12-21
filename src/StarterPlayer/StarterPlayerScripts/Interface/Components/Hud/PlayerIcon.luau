-- One player in the top bar: their agent's picture (or colour and letters), faded when dead, with their health under it.
--   icon.set({ short, icon, color, alive, health })   health is 0 to 1, or nil to keep it secret
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale
local DEAD = Color3.fromRGB(55, 58, 64)
local MUTED = Color3.fromRGB(150, 154, 162)
local SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

export type State = { short: string, icon: string?, color: Color3?, alive: boolean, health: number? }

local PlayerIcon = {}

-- `rotation` of its corner marks: the two teams' lean opposite ways.
function PlayerIcon.new(order: number, rotation: number)
	local letters: TextLabel = New "TextLabel" {
		Name = "AgentShort",
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		Size = scale(1, 1),
	}
	local picture: ImageLabel = New "ImageLabel" {
		Name = "AgentIcon",
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Size = scale(1, 1),
		Visible = false,
	}
	local fill: Frame = New "Frame" { Name = "HealthFill", Size = scale(1, 1) }
	local health: Frame = New "Frame" {
		Name = "HealthBar",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.7,
		Position = scale(0, 1.5),
		Size = scale(1, 0.4),
		fill,
		New "UIPadding" {
			PaddingBottom = UDim.new(0, 3),
			PaddingLeft = UDim.new(0, 3),
			PaddingRight = UDim.new(0, 3),
			PaddingTop = UDim.new(0, 3),
		},
	}
	local frame: Frame = New "Frame" {
		Name = "Player",
		LayoutOrder = order,
		Parts.aspect(),
		letters,
		picture,
		health,
		Parts.outline(0.08, {
			New "UIGradient" {
				Rotation = rotation,
				Transparency = Parts.fade(0, 0, 0.194, 0, 0.1995, 1, 0.5437, 1, 0.8005, 1, 0.8046, 0, 1, 0),
			},
		}),
	}
	local goal = 1
	local function set(state: State)
		letters.Text = state.short
		letters.Visible = state.icon == nil
		picture.Visible = state.icon ~= nil
		picture.Image = state.icon or ""
		picture.ImageColor3 = if state.alive then Color3.new(1, 1, 1) else MUTED
		picture.ImageTransparency = if state.alive then 0 else 0.4
		letters.TextColor3 = if state.alive then Parts.White else MUTED
		frame.BackgroundColor3 = if state.alive and state.color then state.color else DEAD
		health.Visible = state.health ~= nil
		-- it slides to the new health (a heal, a hit) instead of jumping there
		if state.health and state.health ~= goal then
			goal = state.health
			TweenService:Create(fill, SLIDE, { Size = scale(goal, 1) }):Play()
		end
	end
	return { frame = frame, set = set }
end

return PlayerIcon
